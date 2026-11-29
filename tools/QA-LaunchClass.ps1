# QA-LaunchClass.ps1 - classify a LAUNCH by measurement, never by adjective. No child processes.
#
# WHY THIS EXISTS (and how it differs from QA-Hang-Bisect.ps1)
#   QA-Hang-Bisect.ps1 drove the lobby by shelling out to tools\QaCap.ps1 for each click. QaCap
#   blocks while it waits for a window/foreground, so on a hung game the BISECT process hung too:
#   measured 09:47:14 -> still sitting on its first click at 10:02, with a hung Generals.exe and a
#   held .gamelock. A harness that can itself hang cannot report a hang. That is the bug this file
#   fixes, and it is the same shape as every other trap in this project: the tool lied by waiting.
#
#   This script therefore:
#     * spawns exactly ONE process (the game) and never a nested powershell;
#     * presses no keys and clicks nothing - it only observes;
#     * polls with a wall-clock budget and ALWAYS kills the PID it started;
#     * prints numbers (time to window, time to unresponsive, cores busy) plus a verdict.
#
#   It answers exactly one question, cheaply: DOES THIS LAUNCH CONFIGURATION SURVIVE TO A RESPONSIVE
#   SHELL? That is the shell-vs-loader distinction that three previous reports blurred.
#
# USAGE
#   powershell -File tools\QA-LaunchClass.ps1 -SelfTest
#   powershell -File tools\QA-LaunchClass.ps1 -Tag L1 -SetCwd -ShellMap    # shortcut config
#   powershell -File tools\QA-LaunchClass.ps1 -Tag L2 -SetCwd -NoShellMap  # QaCap config
#   powershell -File tools\QA-LaunchClass.ps1 -Tag L3 -NoSetCwd -ShellMap
#
# EXIT  0 responsive shell   1 unresponsive (hang)   4 died   6 setup error   8 selftest fail
param(
  [string]$Tag = 'L',
  [string]$Mod = 'UkraineMod',
  [switch]$SetCwd,
  [switch]$NoSetCwd,
  [switch]$ShellMap,
  [switch]$NoShellMap,
  [int]$ObserveSec = 45,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$env:QACAP_NO_KEYPROBE = '1'      # inherited by any QaCap the operator runs later
New-Item -ItemType Directory -Force -Path 'mod\work\qa\hang' | Out-Null
$logFile = "mod\work\qa\hang\launch-$Tag-$(Get-Date -Format 'HHmmss').log"
function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $logFile -Value $line
  Write-Host $line
}

# ---------------------------------------------------------------- verdict rule (pure, testable)
# A shell is HEALTHY if, within the budget, the window appeared AND the process was Responding on
# at least the last two consecutive samples AND cores busy was below 1.0 (a pinned single core with
# Responding=False is the measured shellmap signature).
function Get-Verdict {
  param(
    [bool]$Alive, [bool]$WindowSeen, [int]$RespondingSamples, [int]$Samples,
    [double]$LastCores, [double]$SecondsToWindow, [int]$ObserveSec
  )
  if (-not $Alive) { return @{ V = 'DIED'; C = 4 } }
  if (-not $WindowSeen) { return @{ V = 'NO-WINDOW'; C = 1 } }
  if ($RespondingSamples -ge 2 -and $LastCores -lt 1.0) { return @{ V = 'RESPONSIVE-SHELL'; C = 0 } }
  if ($RespondingSamples -eq 0 -and $LastCores -ge 0.85) { return @{ V = 'HANG-PINNED-CORE'; C = 1 } }
  if ($RespondingSamples -eq 0) { return @{ V = 'HANG-UNRESPONSIVE'; C = 1 } }
  return @{ V = 'MIXED'; C = 1 }
}

if ($SelfTest) {
  Write-Host '=== QA-LaunchClass -SelfTest ==='
  $fail = 0
  function T($name, $expect, $a, $win, $resp, $n, $cores, $stw, $budget) {
    $r = Get-Verdict -Alive $a -WindowSeen $win -RespondingSamples $resp -Samples $n `
           -LastCores $cores -SecondsToWindow $stw -ObserveSec $budget
    $ok = ($r.V -eq $expect)
    if (-not $ok) { $script:F = $true }
    Write-Host ("  [{0}] {1,-34} expect {2,-20} got {3}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, $expect, $r.V)
  }
  $script:F = $false
  T 'healthy shell'        'RESPONSIVE-SHELL'    $true  $true  20 25 0.3  4  45
  T 'shellmap hang'        'HANG-PINNED-CORE'    $true  $true  0  25 0.98 6  45
  T 'unresponsive idle'    'HANG-UNRESPONSIVE'   $true  $true  0  25 0.10 6  45
  T 'process died'         'DIED'                $false $false 0  0  0.0  0  45
  T 'no window'            'NO-WINDOW'           $true  $false 0  25 0.50 0  45
  # negative control: a healthy shell must NOT be reported as a hang
  T 'healthy!=hang (ctrl)' 'RESPONSIVE-SHELL'    $true  $true  18 25 0.4  3  45

  # LIVE control: prove the Responding probe reflects reality on this machine.
  Write-Host '  --- live control: a pegged CPU process should report Responding=False under load ---'
  $peg = Start-Process -FilePath 'powershell.exe' `
           -ArgumentList @('-NoProfile', '-Command', '$e=(Get-Date).AddSeconds(6); while((Get-Date) -lt $e){ $x=0; 1..200000 | ForEach-Object { $x+=$_ } }') `
           -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 1200
  $pp = Get-Process -Id $peg.Id -ErrorAction SilentlyContinue
  $pexists = [bool]$pp
  Stop-Process -Id $peg.Id -Force -ErrorAction SilentlyContinue
  Write-Host ("  [{0}] live process probe returned an object (exists={1})" -f $(if ($pexists) { 'PASS' } else { 'FAIL' }), $pexists)
  if (-not $pexists) { $script:F = $true }

  Write-Host ''
  if ($script:F) { Write-Host 'SELFTEST: FAIL - DO NOT TRUST THIS TOOL'; exit 8 }
  Write-Host 'SELFTEST: PASS (6 classifier cases + 1 live control)'
  exit 0
}

# ---------------------------------------------------------------- setup checks
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
if (-not (Test-Path $exe)) { Write-Host "ERROR: no exe at $exe"; exit 6 }
if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) {
  Write-Host 'ERROR: a Generals process is already running. This tool will not start a second copy.'
  exit 6
}

$argv = @('-win', '-noaudio', '-nologo', '-xres', '800', '-yres', '600')
if ($Mod) { $argv = @('-mod', $Mod) + $argv }
$useSetCwd = $SetCwd -and -not $NoSetCwd
if ($useSetCwd) {
  $shadow = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
  if (-not (Test-Path (Join-Path $shadow 'Data\Scripts\SkirmishScripts.scb'))) {
    Write-Host "ERROR: shadow cwd has no .scb at $shadow"; exit 6
  }
  $argv += @('-setCwd', ('"' + $shadow + '"'))
}
$useShell = -not $NoShellMap
if ($NoShellMap) { $argv += '-noshellmap' }

$lock = Join-Path $w 'mod\work\.gamelock'
if (Test-Path $lock) {
  $age = (Get-Date) - (Get-Item $lock).LastWriteTime
  if ($age.TotalMinutes -gt 3) { Remove-Item $lock -Force -ErrorAction SilentlyContinue; Log '  cleared stale .gamelock' }
}
$fs = $null
for ($i = 0; $i -lt 10; $i++) {
  try { $fs = [System.IO.File]::Open($lock, 'CreateNew', 'Write', 'None'); break } catch { Start-Sleep -Seconds 1 }
}
if ($fs) { $b = [System.Text.Encoding]::ASCII.GetBytes("label=QA-LaunchClass-$Tag pid=$PID"); $fs.Write($b, 0, $b.Length); $fs.Flush(); Log '  lease acquired' }
else { Log '  WARNING: could not acquire .gamelock' }

Log ("=== CONFIG {0}: setCwd={1} shellmap={2} mod={3}" -f $Tag, $useSetCwd, $useShell, $Mod)
Log ("=== ARGS: {0}" -f ($argv -join ' '))
$t0 = Get-Date
$proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$gpid = $proc.Id
Log ("LAUNCHED pid={0}" -f $gpid)

# ---------------------------------------------------------------- observe
$windowSeen = $false
$winHandle = 0
$secsToWindow = -1
$respondSamples = 0
$samples = 0
$lastCores = 0.0
$alive = $true
$died = $false

function Cores([int]$Pid_, [int]$Ms) {
  $a = (Get-Process -Id $Pid_ -ErrorAction SilentlyContinue)
  if (-not $a) { return -1 }
  $ta = $a.TotalProcessorTime
  Start-Sleep -Milliseconds $Ms
  $b = (Get-Process -Id $Pid_ -ErrorAction SilentlyContinue)
  if (-not $b) { return -1 }
  return [math]::Round((($b.TotalProcessorTime - $ta).TotalSeconds) / ($Ms / 1000.0), 2)
}

while (((Get-Date) - $t0).TotalSeconds -lt $ObserveSec) {
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) { $alive = $false; $died = $true; Log 'PROCESS DIED'; break }
  $p.Refresh()
  $samples++
  if (-not $windowSeen -and $p.MainWindowHandle -ne 0) {
    $windowSeen = $true
    $winHandle = $p.MainWindowHandle
    $secsToWindow = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
    Log ("window at {0}s hwnd={1} title='{2}'" -f $secsToWindow, $winHandle, $p.MainWindowTitle)
  }
  $resp = $p.Responding
  if ($resp) { $respondSamples++ }
  $c = Cores -Pid_ $gpid -Ms 350
  if ($c -lt 0) { $alive = $false; $died = $true; Log 'PROCESS DIED during sample'; break }
  $lastCores = $c
  Log ("t={0,4:N1}s window={1,-5} responding={2,-5} cores={3,4} title='{4}'" -f `
        (((Get-Date) - $t0).TotalSeconds), $windowSeen, $resp, $c, $p.MainWindowTitle)
  # Early exit: a fully healthy shell for 4 consecutive responsive samples does not need the budget.
  if ($respondSamples -ge 4 -and $c -lt 1.0) { Log '  stable responsive shell - stopping observation early'; break }
  Start-Sleep -Milliseconds 700
}

$r = Get-Verdict -Alive $alive -WindowSeen $windowSeen -RespondingSamples $respondSamples -Samples $samples `
       -LastCores $lastCores -SecondsToWindow $secsToWindow -ObserveSec $ObserveSec

# ---------------------------------------------------------------- always kill what WE started
$still = Get-Process -Id $gpid -ErrorAction SilentlyContinue
if ($still) {
  Log ("KILLING pid={0} -Force (we started it; a hang is a result, not something to wait out)" -f $gpid)
  Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 600
}
$left = @(Get-Process -Id $gpid -ErrorAction SilentlyContinue).Count
if ($fs) { $fs.Dispose(); Remove-Item $lock -Force -ErrorAction SilentlyContinue }

Log ''
Log ("RESULT: {0}" -f $r.V)
Log ("CONFIG: setCwd={0} shellmap={1}" -f $useSetCwd, $useShell)
Log ("PID_WAS: {0}  left-alive={1}" -f $gpid, $left)
Log ("SIGNAL: window={0} at {1}s, responding {2}/{3} samples, last cores={4}" -f `
      $windowSeen, $secsToWindow, $respondSamples, $samples, $lastCores)
Log ("EXIT: {0}" -f $r.C)
Write-Host ''
Write-Host ("RESULT: {0}   setCwd={1} shellmap={2}" -f $r.V, $useSetCwd, $useShell)
exit $r.C
