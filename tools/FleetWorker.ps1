# FleetWorker.ps1 - crash-bisection fleet worker (serialized game execution).
# The game is strictly single-instance: a second concurrent instance silently
# exits(1). All workers share one global launch lock; packing is parallel,
# game execution is serialized.
# Usage: FleetWorker.ps1 -WorkerId W1 -Tests "T_CTRL,S04,M1"
param(
  [Parameter(Mandatory=$true)][string]$WorkerId,
  [Parameter(Mandatory=$true)][string]$Tests
)
$ErrorActionPreference = 'Continue'
$w = (Get-Location).Path
$game = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $game 'Generals.exe'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$blkDir = Join-Path $w 'mod\work\bisect\blocks'
$genRoot = Join-Path $w 'mod\work\bisect\gen'
$distTest = Join-Path $w 'mod\dist\test'
$manifestPath = Join-Path $w 'mod\work\bisect\manifest.tsv'
$logDir = Join-Path $w 'mod\work\bisect\results'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
$logFile = Join-Path $logDir "$WorkerId.log"
Set-Content -Path $logFile -Value '' -Encoding ASCII
$lockPath = Join-Path $logDir 'LAUNCH_LOCK'

function Say($m) { Write-Output $m; Add-Content -Path $logFile -Value $m -Encoding ASCII }

# ---- global launch lock: a REAL kernel mutex ----
# The old file lock was fundamentally broken: [System.IO.File]::Open with
# FileMode.Create SUCCEEDS on an existing file (it truncates it), and the
# file was closed milliseconds after being written - so ALL workers
# "acquired" the lock simultaneously and ran games concurrently.
# A named kernel mutex is atomic, needs no file/OneDrive, and the kernel
# auto-releases it if a worker process dies (no stale-lock logic needed).
$launchLockName = 'OpenCodeGeneralsFleetLaunchLock'
$script:launchLockHandle = [System.IntPtr]::Zero
function Acquire-LaunchLock([int]$timeoutSec = 900) {
  if ($script:launchLockHandle -ne [System.IntPtr]::Zero) { return $true }
  $h = [GC.MutexCanary]::CreateMutexW([System.IntPtr]::Zero, $false, $launchLockName)
  if ($h -eq [System.IntPtr]::Zero) { return $false }
  $deadline = (Get-Date).AddSeconds($timeoutSec)
  while ((Get-Date) -lt $deadline) {
    $r = [GC.MutexCanary]::WaitForSingleObject($h, 5000)
    if ($r -eq 0) { $script:launchLockHandle = $h; return $true }  # WAIT_OBJECT_0
  }
  [void][GC.MutexCanary]::CloseHandle($h)
  return $false
}
function Release-LaunchLock() {
  if ($script:launchLockHandle -ne [System.IntPtr]::Zero) {
    [void][GC.MutexCanary]::ReleaseMutex($script:launchLockHandle)
    [void][GC.MutexCanary]::CloseHandle($script:launchLockHandle)
    $script:launchLockHandle = [System.IntPtr]::Zero
  }
}
# Patient kill: a game writing its 160MB crash dump can take 10-30s to die.
# Returns remaining (unkillable) processes.
function Kill-GeneralsAll() {
  $g = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($g.Count -eq 0) { return @() }
  foreach ($s in $g) { Stop-Process -Id $s.Id -Force -ErrorAction SilentlyContinue }
  $deadline = (Get-Date).AddSeconds(15)
  while ((Get-Date) -lt $deadline) {
    if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -eq 0) { return @() }
    Start-Sleep -Milliseconds 500
  }
  $g2 = @(Get-Process Generals -ErrorAction SilentlyContinue)
  foreach ($s in $g2) {
    $c = Get-CimInstance Win32_Process -Filter "ProcessId=$($s.Id)" -ErrorAction SilentlyContinue
    if ($c) { $null = Invoke-CimMethod -CimInstance $c -MethodName Terminate -ErrorAction SilentlyContinue }
  }
  $deadline = (Get-Date).AddSeconds(20)
  while ((Get-Date) -lt $deadline) {
    if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -eq 0) { return @() }
    Start-Sleep -Milliseconds 500
  }
  return @(Get-Process Generals -ErrorAction SilentlyContinue)
}

# ---- single-instance mutex canary (DEFINITIVE environment-clear test) ----
# Generals' single-instance gate is a named kernel mutex with a CONSTANT name
# (ClientInstance.cpp: GENERALS_GUID). The kernel keeps it alive until every
# handle is closed, including a dying/zombie process mid-teardown - that is
# exactly the window where new launches die instantly (exit 1/-1 at 1-2s).
# OpenMutex() from here tells us with certainty whether any live or dying
# instance is still blocking new launches.
$null = Add-Type -Namespace GC -Name MutexCanary -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)]
public static extern System.IntPtr OpenMutex(uint dwDesiredAccess, bool bInheritHandle, System.String lpName);
[DllImport("kernel32.dll", SetLastError=true)]
public static extern System.IntPtr CreateMutexW(System.IntPtr lpMutexAttributes, [System.Runtime.InteropServices.MarshalAs(System.Runtime.InteropServices.UnmanagedType.Bool)] bool bInitialOwner, System.String lpName);
[DllImport("kernel32.dll", SetLastError=true)]
public static extern uint WaitForSingleObject(System.IntPtr hHandle, uint dwMilliseconds);
[DllImport("kernel32.dll", SetLastError=true)]
[return: System.Runtime.InteropServices.MarshalAs(System.Runtime.InteropServices.UnmanagedType.Bool)]
public static extern bool ReleaseMutex(System.IntPtr hMutex);
[DllImport("kernel32.dll", SetLastError=true)]
[return: System.Runtime.InteropServices.MarshalAs(System.Runtime.InteropServices.UnmanagedType.Bool)]
public static extern bool CloseHandle(System.IntPtr hObject);
'@ -PassThru
$generalsMutex = '685EAFF2-3216-4265-B047-251C5F4B82F3'
function Test-GameMutexClear() {
  $h = [GC.MutexCanary]::OpenMutex(0x1F0000, $false, $generalsMutex)
  if ($h -ne [System.IntPtr]::Zero) { [void][GC.MutexCanary]::CloseHandle($h); return $false }
  return $true
}
# Under the lock: kill strays, wait for processes to vanish, wait for the
# single-instance mutex to be released. True only when environment is
# definitively clear (nothing can make the next launch die at single-instance).
function Wait-EnvClear([int]$timeoutSec) {
  $deadline = (Get-Date).AddSeconds($timeoutSec)
  while ((Get-Date) -lt $deadline) {
    $g = @(Get-Process Generals -ErrorAction SilentlyContinue)
    if ($g.Count -gt 0) {
      foreach ($s in $g) { Stop-Process -Id $s.Id -Force -ErrorAction SilentlyContinue }
      $d2 = (Get-Date).AddSeconds(30)
      while ((Get-Date) -lt $d2 -and @(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) {
        Start-Sleep -Milliseconds 400
      }
      $g2 = @(Get-Process Generals -ErrorAction SilentlyContinue)
      foreach ($s in $g2) {
        $c = Get-CimInstance Win32_Process -Filter "ProcessId=$($s.Id)" -ErrorAction SilentlyContinue
        if ($c) { $null = Invoke-CimMethod -CimInstance $c -MethodName Terminate -ErrorAction SilentlyContinue }
      }
    }
    $procsLeft = @(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0
    if (-not $procsLeft -and (Test-GameMutexClear)) { return $true }
    Start-Sleep -Seconds 2
  }
  return $false
}

# ---- manifest ----
$manifest = @{}
foreach ($line in (Get-Content $manifestPath)) {
  if ($line -match '^\s*(;|$)') { continue }
  $parts = @($line -split '\s+')
  if ($parts.Count -lt 2) { continue }
  $mut = ''
  if ($parts.Count -ge 3) { $mut = $parts[2] }
  $manifest[$parts[0]] = @($parts[1], $mut)
}

function Expand-Blocks([string]$spec) {
  $sel = @()
  foreach ($part in ($spec -split ',')) {
    $part = $part.Trim()
    if ($part -eq '') { continue }
    if ($part -match '^(\d+)-(\d+)$') {
      for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) { $sel += $i }
    } elseif ($part -match '^\d+$') {
      $sel += [int]$part
    } else { throw "bad block spec: $part" }
  }
  return (@($sel | Sort-Object -Unique))
}

function Get-BlockText([int]$n) {
  $f = Get-ChildItem $blkDir -Filter ("blk{0:D3}_*.ini" -f $n) | Select-Object -First 1
  if (-not $f) { throw "block $n not found" }
  return (Get-Content $f.FullName -Raw)
}

function Apply-Op([string[]]$lines, [string]$spec) {
  if ($spec -match '^del:(\w+)$') {
    $field = $Matches[1]
    $pat = '^\s*' + $field + '\s*='
    return @($lines | Where-Object { $_ -notmatch $pat })
  }
  if ($spec -match '^side:(\S+)$') {
    $val = $Matches[1]
    $done = $false
    for ($k = 0; $k -lt $lines.Count; $k++) {
      if ($lines[$k] -match '^(\s*)Side\s*=') {
        $lines[$k] = "$($Matches[1]) Side = $val"
        $done = $true
        break
      }
    }
    if (-not $done) { throw "side: no Side field found" }
    return $lines
  }
  if ($spec -match '^delmod:(\w+)$') {
    $mod = $Matches[1]
    $out = New-Object System.Collections.ArrayList
    $skip = $false
    foreach ($ln in $lines) {
      if (-not $skip -and $ln -match ('^  Behavior\s*=\s*' + $mod + '\s+ModuleTag')) { $skip = $true; continue }
      if ($skip) { if ($ln -match '^  End$') { $skip = $false }; continue }
      [void]$out.Add($ln)
    }
    return @($out)
  }
  if ($spec -match '^delsec:(\w+)$') {
    $sec = $Matches[1]
    $out = New-Object System.Collections.ArrayList
    $skip = $false
    foreach ($ln in $lines) {
      if (-not $skip -and $ln -match ('^  ' + $sec + '$')) { $skip = $true; continue }
      if ($skip) { if ($ln -match '^  End$') { $skip = $false }; continue }
      [void]$out.Add($ln)
    }
    return @($out)
  }
  if ($spec -match '^rename:(\w+)$') {
    $new = $Matches[1]
    for ($k = 0; $k -lt $lines.Count; $k++) {
      if ($lines[$k] -match '^(Object|ObjectReskin)\s+\S+') {
        $lines[$k] = [regex]::Replace($lines[$k], '^((?:Object|ObjectReskin)\s+)\S+', ('$1' + $new))
        break
      }
    }
    return $lines
  }
  throw "unknown op: $spec"
}

function Cleanup-ModDir([string]$d) {
  for ($k = 0; $k -lt 6; $k++) {
    if (-not (Test-Path $d)) { return }
    Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
  }
}

# Returns: 'OK' | 'ABORT'
function Test-One([string]$testId, [string]$blocksSpec, [string]$mutations) {
  $t0 = Get-Date
  Say ("TEST {0} start" -f $testId)
  # 1. build object file
  $sel = Expand-Blocks $blocksSpec
  $opsList = @()
  if ($mutations) { foreach ($o in ($mutations -split ',')) { if ($o.Trim() -ne '') { $opsList += $o.Trim() } } }
  $objLines = @('; fleet test ' + $testId + ' blocks: ' + ($sel -join ','))
  foreach ($i in $sel) {
    $text = Get-BlockText $i
    foreach ($op in $opsList) {
      $m = [regex]::Match($op, '^blk(\d+):(.+)$')
      if ($m.Success -and $m.Groups[1].Value -eq ("{0}" -f $i)) {
        $text = ((Apply-Op -Lines ($text -split "`r`n") -Spec $m.Groups[2].Value) -join "`r`n")
      }
    }
    $objLines += @($text -split "`r`n")
    $objLines += ''
  }
  # 2. tree
  $tree = Join-Path $genRoot $testId
  if (Test-Path $tree) { Remove-Item $tree -Recurse -Force }
  robocopy (Join-Path $w 'mod\uk') $tree /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed: $LASTEXITCODE" }
  $objPath = Join-Path $tree 'Data\INI\Object\UkraineFaction.ini'
  $objLines | Set-Content $objPath -Encoding ASCII
  # 3. pack
  $big = Join-Path $distTest "$testId.big"
  if (Test-Path $big) { Remove-Item $big -Force }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $tree | Out-Null
  if (-not (Test-Path $big)) { throw "pack failed for $testId" }
  $bigSize = (Get-Item $big).Length
  $bigHash = ((Get-FileHash $big -Algorithm SHA256).Hash).Substring(0, 8)
  # 4. install into private mod dir
  $modDir = Join-Path $ud ("F_" + $testId)
  if (Test-Path $modDir) { Remove-Item $modDir -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Path $modDir -Force | Out-Null
  $inst = Join-Path $modDir ("F_" + $testId + ".big")
  Copy-Item $big $inst -Force
  $chk = [System.IO.File]::ReadAllBytes($inst)
  if ($chk.Count -ne $bigSize) { throw "install size mismatch for $testId" }
  # 5. launch under global lock
  if (-not (Acquire-LaunchLock)) {
    Say ("RESULT {0} LOCKTIMEOUT" -f $testId)
    return 'OK'
  }
  try {
    # definitive gate: no process AND single-instance mutex released
    if (-not (Wait-EnvClear 240)) {
      Say ("RESULT {0} ABORT env-not-clear (game mutex held >240s)" -f $testId)
      return 'ABORT'
    }
    $proc = $null
    for ($attempt = 1; $attempt -le 4; $attempt++) {
      try {
        $proc = Start-Process -FilePath $exe -ArgumentList ('-headless -mod F_' + $testId) -WorkingDirectory $game -PassThru -ErrorAction Stop
        break
      } catch {
        Start-Sleep -Milliseconds 800
        $now = Get-Date
        $strays = @(Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { ($now - $_.StartTime).TotalSeconds -lt 20 })
        if ($strays.Count -eq 1) { $proc = $strays[0]; break }
      }
    }
    if ($null -eq $proc) {
      $dt = [Math]::Round(((Get-Date) - $t0).TotalSeconds)
      Say ("RESULT {0} LAUNCHFAIL t={1}s" -f $testId, $dt)
      return 'OK'
    }
    # 6. oracle: exit within 45s => FAIL/EXIT0 ; alive at 45s => PASS
    # contamination guard: any OTHER Generals pid appearing = invalid test
    $deadline = (Get-Date).AddSeconds(45)
    $exited = $false
    $contaminated = $false
    while ((Get-Date) -lt $deadline) {
      if ($proc.HasExited) { $exited = $true; break }
      $others = @(Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $proc.Id })
      if ($others.Count -gt 0) { $contaminated = $true; break }
      Start-Sleep -Milliseconds 200
    }
    if ($contaminated -and -not $exited) {
      Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
      Say ("RESULT {0} INVALID other-game-alive during test (will retry)" -f $testId)
      $left = @(Kill-GeneralsAll)
      if ($left.Count -gt 0) { return 'ABORT' }
      return 'RETRY'
    }
    $crashHint = ''
    $cf = Join-Path $ud 'ReleaseCrashInfo.txt'
    if ($exited) {
      $exitCode = $proc.ExitCode
      if (Test-Path $cf) {
        $cw = (Get-Item $cf).LastWriteTime
        if ($cw -gt $t0.AddSeconds(-5)) {
          $rl = Get-Content $cf -TotalCount 3
          $crashHint = ' crash="' + (($rl | Where-Object { $_ -match 'Reason' } | Select-Object -First 1) -replace ';', '').Trim() + '"'
        }
      }
      $dt = [Math]::Round(((Get-Date) - $t0).TotalSeconds)
      if ($exitCode -eq 0) {
        Say ("RESULT {0} EXIT0 t={1}s big={2}:{3}" -f $testId, $dt, $bigSize, $bigHash)
      } else {
        Say ("RESULT {0} FAIL exit={1} t={2}s big={3}:{4}{5}" -f $testId, $exitCode, $dt, $bigSize, $bigHash, $crashHint)
      }
    } else {
      Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
      $killOk = $false
      for ($k = 0; $k -lt 10; $k++) {
        if ($proc.HasExited) { $killOk = $true; break }
        Start-Sleep -Milliseconds 500
      }
      if (-not $killOk) {
        $c = Get-CimInstance Win32_Process -Filter "ProcessId=$($proc.Id)" -ErrorAction SilentlyContinue
        if ($c) { $null = Invoke-CimMethod -CimInstance $c -MethodName Terminate -ErrorAction SilentlyContinue }
        for ($k = 0; $k -lt 10; $k++) {
          if ($proc.HasExited) { $killOk = $true; break }
          Start-Sleep -Milliseconds 500
        }
      }
      $dt = [Math]::Round(((Get-Date) - $t0).TotalSeconds)
      if ($killOk) {
        Say ("RESULT {0} PASS t={1}s big={2}:{3}" -f $testId, $dt, $bigSize, $bigHash)
      } else {
        Say ("RESULT {0} PASS-KILLFAIL pid={1} t={2}s big={3}:{4}" -f $testId, $proc.Id, $dt, $bigSize, $bigHash)
        return 'ABORT'
      }
    }
    # wait until environment is DEFINITIVELY clear (process gone AND mutex
    # released) before handing the lock to the next worker
    if (-not (Wait-EnvClear 120)) {
      Say ("RESULT {0} ABORT env-not-clear post-test (mutex held >120s)" -f $testId)
      return 'ABORT'
    }
    # delete crash dumps (hints already logged) so OneDrive stops holding
    # and re-syncing 144MB files between tests
    try {
      $dd = Join-Path $ud 'CrashDumps'
      if (Test-Path $dd) {
        Get-ChildItem $dd -Filter 'Crash*.dmp' -ErrorAction SilentlyContinue | ForEach-Object {
          for ($k = 0; $k -lt 4; $k++) {
            Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path $_.FullName)) { break }
            Start-Sleep -Milliseconds 300
          }
        }
      }
    } catch {}
  } finally {
    & Release-LaunchLock
  }
  # 7. cleanup
  try { if ($proc) { $proc.Dispose() | Out-Null } } catch {}
  Cleanup-ModDir $modDir
  if (Test-Path $tree) { Remove-Item $tree -Recurse -Force -ErrorAction SilentlyContinue }
  if (Test-Path $big) { Remove-Item $big -Force -ErrorAction SilentlyContinue }
  return 'OK'
}

# ---- main ----
Say ("WORKER {0} START tests={1}" -f $WorkerId, $Tests)
$myTests = @($Tests -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
foreach ($t in $myTests) {
  if (-not $manifest.ContainsKey($t)) { Say ("RESULT {0} MISSING_MANIFEST" -f $t); continue }
  $blocksSpec = $manifest[$t][0]
  $mutations = $manifest[$t][1]
  $rc = 'OK'
  for ($try = 0; $try -le 1; $try++) {
    try {
      $rc = Test-One $t $blocksSpec $mutations
      if ($rc -eq 'RETRY') { Say ("RETRY {0} (attempt {1})" -f $t, ($try + 1)); continue }
      $tail = (Get-Content $logFile -Tail 1)
      if ($tail -match ('RESULT {0} EXIT0' -f $t)) {
        Say ("RETRY {0} (EXIT0, attempt {1})" -f $t, ($try + 1))
        $rc = 'RETRY'
      }
      break
    } catch {
      Say ("RESULT {0} ERROR {1}" -f $t, ($_.Exception.Message -replace "`n", ' '))
      break
    }
  }
  if ($rc -eq 'RETRY') { Say ("RESULT {0} INVALID exhausted retries" -f $t) }
  if ($rc -eq 'ABORT') {
    Say ("WORKER {0} ABORTED - stopping remaining tests" -f $WorkerId)
    break
  }
}
# final cleanup under the lock (never kill a game that holds the lock)
if (Acquire-LaunchLock) {
  if (Wait-EnvClear 120) { Say ("WORKER {0} env clean at end" -f $WorkerId) }
  else { Say "WARN leftover game/mutex at worker end" }
  & Release-LaunchLock
}
Say ("WORKER {0} DONE" -f $WorkerId)
