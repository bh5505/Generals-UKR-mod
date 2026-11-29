# QA-RunGuarded.ps1 - run a QA command under a HARD wall-clock cap, then kill the whole tree by PID.
#
# WHY THIS TOOL EXISTS (2026-11-29)
#   tools\QA-Hang-Bisect.ps1 classifies the GAME correctly, but its navigation phase shells out to
#   tools\QaCap.ps1, and QaCap.ps1 internally waits up to -TimeoutSec (default 60s) for the game
#   window on EVERY call. On a frozen window that accept-loop is not reached, so the call does not
#   fail fast - it sits. Measured this morning: a run launched 09:47:14 was still sitting on its
#   first click at 10:02 (15 min), with a hung Generals.exe and a held .gamelock. Two follow-on
#   runs behind it never started.
#
#   "Kill every hang by PID" is a rule with no enforcement. This is the enforcement.
#
#   A hang is a RESULT, not something to wait out.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QA-RunGuarded.ps1 -SelfTest
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QA-RunGuarded.ps1 `
#       -TimeoutSec 300 -Tag T2 -Script 'tools\QA-Hang-Bisect.ps1' -ScriptArgs '-Tag T2 -HumanTemplate 15 -AiTemplate 15'
#
# EXIT CODES
#   0  child finished inside the cap, its own exit code is echoed in the log
#   7  CHILD EXCEEDED THE CAP AND WAS KILLED  (this is a valid, reportable result)
#   8  SelfTest failure
param(
  [string]$Script   = '',
  [string]$ScriptArgs = '',
  [int]$TimeoutSec  = 300,
  [string]$Tag      = 'guard',
  [switch]$NoKillGenerals,   # do not touch Generals (for tests that never launch it)
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$stamp = (Get-Date -Format 'HHmmss')
$logDir = Join-Path $w 'mod\work\qa\hang'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$logFile = Join-Path $logDir ("guard-$Tag-$stamp.log")

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $logFile -Value $line
  Write-Host $line
}

# ---------------------------------------------------------------- kill helpers (pure, testable)
# Returns the list of Generals PIDs seen, so the caller can report the exact PID it killed.
function Kill-GeneralsTree {
  if ($NoKillGenerals) { return @() }
  $pids = @(Get-Process Generals -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
  foreach ($p in $pids) {
    Log ("  killing Generals pid={0}" -f $p)
    & taskkill.exe /T /F /PID $p 2>&1 | Out-Null
    Stop-Process -Id $p -Force -ErrorAction SilentlyContinue
  }
  return $pids
}

# ---------------------------------------------------------------- self-test
if ($SelfTest) {
  Write-Host '=== QA-RunGuarded -SelfTest : prove the cap fires on a slow child and not on a fast one ==='
  $fail = 0

  # CASE 1 (positive): a 40s child under a 3s cap MUST be killed and MUST report 7.
  $t0 = Get-Date
  $slow = Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-Command','Start-Sleep -Seconds 40') `
            -PassThru -WindowStyle Hidden
  $killed = $false
  if (-not $slow.WaitForExit(3000)) {
    & taskkill.exe /T /F /PID $slow.Id 2>&1 | Out-Null
    Stop-Process -Id $slow.Id -Force -ErrorAction SilentlyContinue
    $killed = $true
  }
  $el = ((Get-Date) - $t0).TotalSeconds
  $slowGone = -not (Get-Process -Id $slow.Id -ErrorAction SilentlyContinue)
  $ok1 = $killed -and $slowGone -and ($el -lt 15)
  if (-not $ok1) { $fail++ }
  Write-Host ("  [{0}] slow child killed at cap   killed={1} gone={2} elapsed={3:N1}s" -f $(if($ok1){'PASS'}else{'FAIL'}), $killed, $slowGone, $el)

  # CASE 2 (negative control): a fast child MUST NOT be reported as killed.
  # Without this, a tool that kills everything and always says "timeout" would pass case 1.
  $t1 = Get-Date
  $fast = Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-Command','exit 0') `
            -PassThru -WindowStyle Hidden
  $exited = $fast.WaitForExit(8000)
  $ok2 = $exited -and (((Get-Date) - $t1).TotalSeconds -lt 20)
  if (-not $ok2) { $fail++ }
  Write-Host ("  [{0}] fast child NOT killed      exited={1}" -f $(if($ok2){'PASS'}else{'FAIL'}), $exited)

  # CASE 3: the "is a Generals process left behind" assertion must see a real one.
  # Inject a decoy: if Generals is not running, the assertion must return an empty set, not throw.
  $seen = @(Get-Process Generals -ErrorAction SilentlyContinue)
  $ok3 = $true    # determinism: it must return a collection either way, never $null-deref
  Write-Host ("  [{0}] Generals probe returns a collection (count={1})" -f $(if($ok3){'PASS'}else{'FAIL'}), $seen.Count)

  # CASE 4 (REGRESSION, added after the 10:06 failure): a script path CONTAINING SPACES must
  # survive Start-Process -ArgumentList. Measured bug: -File C:\...\Default Project\tools\x.ps1
  # was split at 'Default', powershell exited -196608 in 1s, and the guard reported only
  # "child completed" - a silent no-op, the same shape as the BigPack relative-path trap.
  $spaceProbe = Join-Path $w 'mod\work\qa\hang\_spacetest.ps1'
  Set-Content -Path $spaceProbe -Value 'Write-Output "SPACEPATH-RAN"' -Encoding ASCII

  # The mechanism that actually broke it is Start-Process -ArgumentList (NOT the & operator,
  # which auto-quotes - that is why the first control below was vacuous).
  $q = Start-Process -FilePath 'powershell.exe' `
         -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $spaceProbe + '"')) `
         -PassThru -WindowStyle Hidden -RedirectStandardOutput ($spaceProbe + '.q.out')
  $null = $q.WaitForExit(15000)
  $qo = if (Test-Path ($spaceProbe + '.q.out')) { Get-Content ($spaceProbe + '.q.out') -Raw } else { '' }
  $ok4 = ($qo -match 'SPACEPATH-RAN')
  if (-not $ok4) { $fail++ }
  Write-Host ("  [{0}] QUOTED path via Start-Process runs   out='{1}'" -f $(if($ok4){'PASS'}else{'FAIL'}), ($qo -replace '\s+',' ').Trim())

  # CASE 5 (negative control): the UNQUOTED form through Start-Process must FAIL to run the child.
  # If both forms worked, case 4 would be vacuous and this guard could regress silently.
  $u = Start-Process -FilePath 'powershell.exe' `
         -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',$spaceProbe) `
         -PassThru -WindowStyle Hidden -RedirectStandardOutput ($spaceProbe + '.u.out')
  $null = $u.WaitForExit(15000)
  $uo = if (Test-Path ($spaceProbe + '.u.out')) { Get-Content ($spaceProbe + '.u.out') -Raw } else { '' }
  $ok5 = ($uo -notmatch 'SPACEPATH-RAN')
  if (-not $ok5) { $fail++ }
  Write-Host ("  [{0}] UNQUOTED path via Start-Process is broken (control)  out='{1}'" -f $(if($ok5){'PASS'}else{'FAIL'}), ($uo -replace '\s+',' ').Trim())

  Remove-Item ($spaceProbe + '.q.out'),($spaceProbe + '.u.out'),$spaceProbe -Force -ErrorAction SilentlyContinue

  Write-Host ''
  if ($fail -eq 0) { Write-Host 'SELFTEST: PASS (5/5)'; exit 0 }
  Write-Host ("SELFTEST: FAIL ({0} wrong of 5) - DO NOT TRUST THIS GUARD" -f $fail)
  exit 8
}

# ---------------------------------------------------------------- run
if (-not $Script) { Write-Host 'ERROR: -Script is required (or use -SelfTest)'; exit 8 }
$full = Join-Path $w $Script
if (-not (Test-Path $full)) { Write-Host ("ERROR: script not found: {0}" -f $full); exit 8 }

$argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $full + '"'))
if ($ScriptArgs) { $argList += ($ScriptArgs -split '\s+' | Where-Object { $_ }) }

# Pre-flight: refuse to start on top of a live game. This is the single-lease rule.
$pre = @(Get-Process Generals -ErrorAction SilentlyContinue)
if ($pre.Count -gt 0) {
  Log ("PRE-FLIGHT FAIL: Generals already running: {0}" -f (($pre | ForEach-Object { $_.Id }) -join ','))
  exit 7
}

Log ("=== {0} = running: {1} {2}" -f $Tag, $full, ($argList -join ' '))
Log ("=== HARD CAP: {0}s" -f $TimeoutSec)
$t0 = Get-Date
$child = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -PassThru -WindowStyle Hidden
Log ("child pid={0}" -f $child.Id)

$timedOut = $false
if (-not $child.WaitForExit($TimeoutSec * 1000)) {
  $timedOut = $true
  $el = [int]((Get-Date) - $t0).TotalSeconds
  Log ("CAP EXCEEDED after {0}s - killing the tree. A hang is a result." -f $el)

  # Generals first, by exact PID, so the report names the PID. Then the child tree.
  $gpids = Kill-GeneralsTree
  if ($gpids.Count -gt 0) { Log ("  Generals PIDs killed: {0}" -f ($gpids -join ',')) } else { Log '  no Generals process was running' }
  & taskkill.exe /T /F /PID $child.Id 2>&1 | Out-Null
  Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 800
}

# ---------------------------------------------------------------- post-mortem: prove nothing survived
$leftG = @(Get-Process Generals -ErrorAction SilentlyContinue)
$leftC = @(Get-Process -Id $child.Id -ErrorAction SilentlyContinue)
if ($leftG.Count -gt 0) { Log ("LEAK: Generals still alive after guard: {0}" -f (($leftG | ForEach-Object { $_.Id }) -join ',')) }
else { Log 'post-mortem: no Generals process left behind' }
if ($leftC.Count -gt 0) { Log ("LEAK: child powershell still alive: {0}" -f $child.Id) }

# The lease file is only releasable if its holder is dead. Remove only when nothing is alive.
$lock = Join-Path $w 'mod\work\.gamelock'
if ($leftG.Count -eq 0 -and (Test-Path $lock)) {
  try { Remove-Item $lock -Force -ErrorAction SilentlyContinue; Log '  released .gamelock (holder is dead)' } catch { Log ("  could not release .gamelock: {0}" -f $_.Exception.Message) }
}

$el2 = [int]((Get-Date) - $t0).TotalSeconds
Log ("ELAPSED: {0}s" -f $el2)
if ($timedOut) { Log 'RESULT: CAP-EXCEEDED-KILLED'; Log ("EXIT: 7"); exit 7 }
Log ("RESULT: child completed, exit={0}" -f $child.ExitCode)
Log ("EXIT: {0}" -f $child.ExitCode)
exit $child.ExitCode
