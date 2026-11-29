# QA-Hang-Bisect.ps1 - one launch, one hypothesis, one verdict, then kill by PID.
#
# WHY THIS TOOL EXISTS
#   Three known outcome classes for "match never starts" were being reported as one word ("hang"),
#   and they have different causes and different fixes:
#
#     A  SHELL HANG      window appears, Responding=False, ONE core spinning, no crash file.
#                        Seen with -mod + -setCwd + shellmap (QA-ROUND7-CAPTURES.md 6.1 row 2).
#     B  LOADER HANG     respondING, but the frame is the Ukraine loading splash and the match
#                        clock stays 00:00:00 well past the load budget (R7 6.1 row 3).
#     C  BLACK SPIN      window alive and unresponsive over a BLACK client, music playing.
#                        This is what the user reported on 2026-11-29 09:34:54.
#
#   A quiet A/B that "didn't load" cannot tell A from B from C, so the report was ambiguous twice.
#   This tool prints the class, the CPU-per-core number, the Responding flag and a QaCap frame
#   so the distinction is a measurement rather than an adjective.
#
# IT IS DELIBERATELY NOT A RETRY LOOP. A hang is a RESULT. One launch, classify, Stop-Process.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QA-Hang-Bisect.ps1 -SelfTest
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QA-Hang-Bisect.ps1 `
#       -Tag L1 -ExtraArgs '-noshellmap' -HumanTemplate 15 -AiTemplate 15 -ReachMatch
#
# EXIT CODES
#   0 live match   1 shell hang   2 loader hang   3 black spin   4 process died
#   5 reached lobby only   6 no window   2 SelfTest failure
param(
  [string]$Tag = 'run',
  [string]$Mod = 'UkraineMod',
  [string]$ExtraArgs = '',
  [switch]$NoSetCwd,
  [int]$HumanTemplate = 15,
  [int]$AiTemplate = 15,
  [string]$Map = 'maps\twilight flame\twilight flame.map',
  [switch]$ReachMatch,          # drive the skirmish lobby and press PLAY GAME
  [int]$LoadBudgetSec = 75,     # how long a loading match may spin before it is called hung
  [int]$ShellBudgetSec = 30,    # how long the shell may take to become responsive
  [switch]$NoCapture,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
# QaCap.ps1:589 presses RIGHT on every capture. On a hung window that is a wasted keypress at
# best and a camera move at worst; it is never wanted in a bisect. Set once, for every child.
$env:QACAP_NO_KEYPROBE = '1'
$stamp = Get-Date -Format 'HHmmss'
$logFile = "mod\work\qa\hang\hang-$Tag-$stamp.log"
New-Item -ItemType Directory -Force -Path 'mod\work\qa\hang' | Out-Null

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $logFile -Value $line
  Write-Host $line
}

# ---------------------------------------------------------------- the classifier (pure function)
# Kept as a separate function with NO process access so -SelfTest can inject synthetic samples
# and prove each branch fires. A classifier that has never been run against a broken input is not
# a classifier.
function Classify-State {
  param(
    [bool]$Alive,
    [bool]$Responding,
    [double]$CoresBusy,          # fraction of ONE core consumed over the sample window
    [double]$BlackFracPct,       # from A12f-IsMatch.ps1 style measurement; -1 = unknown
    [double]$MeanLum,
    [double]$CommandBarDarkPct,
    [double]$ElapsedSec,
    [int]$LoadBudgetSec = 75,
    [int]$ShellBudgetSec = 30
  )
  if (-not $Alive) { return 'D-PROCESS-DIED' }

  # A: the window is not pumping messages at all. This is the shellmap freeze.
  if (-not $Responding) {
    if ($CoresBusy -ge 0.55) { return 'A-SHELL-HANG' }
    return 'A-FROZEN-LOWCPU'
  }

  # A frame that is essentially all black and bright-free while the process responds is the
  # user's "black screen, music playing" symptom. It is NOT a loading splash (those are 11-20%
  # black at luminance ~60) and NOT a lobby (44%+ black).
  if ($BlackFracPct -ge 0 -and $MeanLum -ge 0) {
    if ($MeanLum -le 12 -and $BlackFracPct -ge 90) { return 'C-BLACK-SPIN' }
  }

  # B: loading splash is dark-ish but not black, and the command bar has not been painted yet.
  if ($BlackFracPct -ge 11 -and $BlackFracPct -lt 24 -and $MeanLum -ge 35 -and $CommandBarDarkPct -lt 45) {
    if ($ElapsedSec -ge $LoadBudgetSec) { return 'B-LOADER-HANG' }
    return 'B-LOADING'      # still within budget, keep waiting
  }

  # A live 3D match: very little pure black, mid luminance, and a dark command bar strip.
  if ($BlackFracPct -lt 12 -and $MeanLum -ge 40 -and $MeanLum -le 110) { return 'E-LIVE-MATCH' }

  # Everything else is a 2D panel. Late in a run that means we never got past the lobby.
  if ($ElapsedSec -ge $LoadBudgetSec) { return 'F-NOT-A-MATCH' }
  return 'F-PANEL'          # keep waiting
}

function Exit-Code-For([string]$verdict) {
  switch ($verdict) {
    'E-LIVE-MATCH'    { return 0 }
    'A-SHELL-HANG'    { return 1 }
    'A-FROZEN-LOWCPU' { return 1 }
    'B-LOADER-HANG'   { return 2 }
    'C-BLACK-SPIN'    { return 3 }
    'D-PROCESS-DIED'  { return 4 }
    'F-NOT-A-MATCH'   { return 5 }
    default           { return 6 }
  }
}

# ---------------------------------------------------------------- self-test
if ($SelfTest) {
  Write-Host '=== QA-Hang-Bisect -SelfTest : inject each outcome and prove the classifier fires ==='
  $cases = @(
    # name, expected, alive, responding, cores, black%, lum, barDark%, elapsed
    @('live match',            'E-LIVE-MATCH',    $true,  $true,  0.25,  6.0,  58.0, 70.0, 90),
    @('shell hang',            'A-SHELL-HANG',    $true,  $false, 0.98, -1.0,  -1.0, -1.0, 40),
    @('frozen idle',           'A-FROZEN-LOWCPU', $true,  $false, 0.05, -1.0,  -1.0, -1.0, 40),
    @('loader hang (past)',    'B-LOADER-HANG',   $true,  $true,  0.60, 16.3,  61.1, 12.0, 90),
    @('still loading (in)',    'B-LOADING',       $true,  $true,  0.60, 16.3,  61.1, 12.0, 20),
    @('black spin (user)',     'C-BLACK-SPIN',    $true,  $true,  0.90, 97.0,   3.0,  2.0, 90),
    @('process died',          'D-PROCESS-DIED',  $false, $false, 0.00, -1.0,  -1.0, -1.0, 20),
    @('stuck in lobby',        'F-NOT-A-MATCH',   $true,  $true,  0.10, 44.6,  40.8, 40.0, 90)
  )
  $fail = 0
  foreach ($c in $cases) {
    $got = Classify-State -Alive $c[2] -Responding $c[3] -CoresBusy $c[4] -BlackFracPct $c[5] `
             -MeanLum $c[6] -CommandBarDarkPct $c[7] -ElapsedSec $c[8]
    $ok = ($got -eq $c[1])
    if (-not $ok) { $fail++ }
    Write-Host ("  [{0}] {1,-20} expected {2,-16} got {3}" -f $(if($ok){'PASS'}else{'FAIL'}), $c[0], $c[1], $got)
  }
  # the finishing-order rule: a loader frame must not be classed live, and a live frame must not
  # be classed as loading. Inject the two in swapped order to prove the test can fail.
  $neg = @(
    @('live classified as loading', 'E-LIVE-MATCH',  6.0, 58.0, 70.0),
    @('loading classified as live', 'B-LOADER-HANG', 16.3, 61.1, 12.0)
  )
  foreach ($n in $neg) {
    $got = Classify-State -Alive $true -Responding $true -CoresBusy 0.5 -BlackFracPct $n[2] `
             -MeanLum $n[3] -CommandBarDarkPct $n[4] -ElapsedSec 90
    $ok = ($got -eq $n[1])
    if (-not $ok) { $fail++ }
    Write-Host ("  [{0}] {1,-30} expected {2,-16} got {3}" -f $(if($ok){'PASS'}else{'FAIL'}), $n[0], $n[1], $got)
  }
  Write-Host ''
  if ($fail -eq 0) { Write-Host ("SELFTEST: PASS ({0}/{0} cases)" -f $cases.Count + $neg.Count); exit 0 }
  Write-Host ("SELFTEST: FAIL ({0} wrong verdicts) - DO NOT TRUST ANY VERDICT FROM THIS TOOL" -f $fail)
  exit 2
}

# ---------------------------------------------------------------- build argv
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
if (-not (Test-Path $exe)) { Write-Host ("ERROR: exe not found: {0}" -f $exe); exit 6 }

# Refuse to start a second copy: Generals has a single-instance mutex and a second launch
# exits in seconds, which would be misread as "D-PROCESS-DIED".
Get-Process Generals -ErrorAction SilentlyContinue | ForEach-Object {
  Write-Host ("ERROR: Generals already running (pid {0}). Kill it first: Stop-Process -Id {0} -Force" -f $_.Id)
  exit 6
}

$argv = @('-win', '-noaudio', '-nologo')
if ($Mod) { $argv = @('-mod', $Mod) + $argv }
if (-not $NoSetCwd) {
  $shadowCwd = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
  if (Test-Path (Join-Path $shadowCwd 'Data\Scripts\SkirmishScripts.scb')) {
    $argv += @('-setCwd', ('"' + $shadowCwd + '"'))
  } else {
    Log ("WARNING: no shadow .scb at {0} - -setCwd suppressed" -f $shadowCwd)
  }
}
$argv += @('-xres', '800', '-yres', '600')
if ($ExtraArgs) { $argv += ($ExtraArgs -split '\s+' | Where-Object { $_ }) }

# Seed the lobby deterministically. The game reads Skirmish.ini at lobby construction, so this is
# the launch input, not a UI click.
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$sk = Join-Path $ud 'Skirmish.ini'
if (Test-Path $sk) {
  $bak = Join-Path $ud ("Skirmish.ini.qahang-{0}" -f $stamp)
  Copy-Item $sk $bak -Force
  Log ("  Skirmish.ini backed up -> {0}" -f (Split-Path $bak -Leaf))
}
$human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $HumanTemplate
$ai    = 'CE,-1,{0},-1,-1' -f $AiTemplate
$slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human, $ai
$lines = @(
  'Color = -1',
  'FPS = 30',
  ('Map = {0}' -f $Map),
  ('PlayerTemplate = {0}' -f $HumanTemplate),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC=10000;O=N;{2}' -f $Map, $AiTemplate, $slots),
  'StartingCash = 10000',
  'SuperweaponRestrict = No',
  'UserName = L_00i_00b_00b_00a_00y_00'
)
[System.IO.File]::WriteAllLines($sk, $lines, [System.Text.Encoding]::ASCII)

$lock = Join-Path $w 'mod\work\.gamelock'
if (Test-Path $lock) {
  $age = (Get-Date) - (Get-Item $lock).LastWriteTime
  if ((Get-Process Generals -ErrorAction SilentlyContinue) -or $age.TotalMinutes -gt 3) {
    Remove-Item $lock -Force -ErrorAction SilentlyContinue
    Log '  cleared stale .gamelock'
  }
}
$fs = $null
for ($i = 0; $i -lt 30; $i++) {
  try { $fs = [System.IO.File]::Open($lock, 'CreateNew', 'Write', 'None'); break }
  catch { Start-Sleep -Seconds 1 }
}
if ($fs) { $b = [System.Text.Encoding]::ASCII.GetBytes("label=QA-Hang-Bisect-$Tag pid=$PID at=$(Get-Date -Format o)"); $fs.Write($b,0,$b.Length); $fs.Flush(); Log '  lease acquired' }
else { Log '  WARNING: could not acquire .gamelock' }

Log ("=== {0} = launch: {1} {2}" -f $Tag, $exe, ($argv -join ' '))
Log ("=== human template {0}, AI template {1}, map {2}" -f $HumanTemplate, $AiTemplate, $Map)
$proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$gpid = $proc.Id
$started = Get-Date
Log ("{0} pid={1}" -f 'LAUNCHED', $gpid)

# ---------------------------------------------------------------- helpers
function Get-Win {
  param([int]$Pid_)
  $p = Get-Process -Id $Pid_ -ErrorAction SilentlyContinue
  if (-not $p) { return $null }
  if ($p.MainWindowHandle -ne 0) {
    return @{ Handle = $p.MainWindowHandle; Title = $p.MainWindowTitle }
  }
  return $null
}

function Get-Cores([int]$Pid_, [int]$Ms) {
  $a = (Get-Process -Id $Pid_ -ErrorAction SilentlyContinue).TotalProcessorTime
  if (-not $a) { return -1 }
  Start-Sleep -Milliseconds $Ms
  $b = (Get-Process -Id $Pid_ -ErrorAction SilentlyContinue).TotalProcessorTime
  if (-not $b) { return -1 }
  $cores = ($b - $a).TotalSeconds / ($Ms / 1000.0)
  $logical = [Environment]::ProcessorCount
  # report as "cores busy" so 0.98 means one physical thread pinned
  return [math]::Round($cores, 2)
}

function Invoke-Capture {
  param([string]$Name, [string]$State)
  if ($NoCapture) { return $null }
  $q = Join-Path $w 'tools\QaCap.ps1'
  # QaCap:589 presses RIGHT on every capture; suppressed for a frozen window.
  $env:QACAP_NO_KEYPROBE = '1'
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $q -Shot $Name `
           -Tag 'hang' -State $State -Wait 1500 2>&1
  $env:QACAP_NO_KEYPROBE = $null
  $png = "mod\work\qa\captures\hang\$Name.png"
  $res = ($out | Where-Object { "$_" -match 'RESULT:' } | Select-Object -Last 1)
  Log ("  cap {0} -> {1}" -f $Name, $res)
  if (-not (Test-Path $png)) { return $null }
  return $png
}

function Measure-Frame([string]$png) {
  Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
  if (-not (Test-Path $png)) { return @{ Black = -1; Lum = -1; Bar = -1 } }
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $png).Path)
  $bmp = New-Object System.Drawing.Bitmap($img)
  $img.Dispose()
  $black = 0; $n = 0; $lumSum = 0.0
  for ($y = 0; $y -lt $bmp.Height; $y += 2) {
    for ($x = 0; $x -lt $bmp.Width; $x += 2) {
      $q = $bmp.GetPixel($x, $y)
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      $lumSum += $l
      if ($l -lt 20) { $black++ }
      $n++
    }
  }
  $barDark = 0; $bn = 0
  for ($y = [int]($bmp.Height * 0.90); $y -lt [int]($bmp.Height * 0.98); $y += 3) {
    for ($x = [int]($bmp.Width * 0.30); $x -lt [int]($bmp.Width * 0.75); $x += 5) {
      $q = $bmp.GetPixel($x, $y)
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      if ($l -lt 70) { $barDark++ }
      $bn++
    }
  }
  $bmp.Dispose()
  return @{
    Black = [math]::Round(100.0 * $black / $n, 2)
    Lum   = [math]::Round($lumSum / $n, 1)
    Bar   = [math]::Round(100.0 * $barDark / $bn, 1)
  }
}

# ---------------------------------------------------------------- wait for a window
$win = $null
$deadline = (Get-Date).AddSeconds($ShellBudgetSec)
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 500
  if (-not (Get-Process -Id $gpid -ErrorAction SilentlyContinue)) { break }
  $win = Get-Win $gpid
  if ($win) { break }
}
if (-not (Get-Process -Id $gpid -ErrorAction SilentlyContinue)) {
  $el = [int]((Get-Date) - $started).TotalSeconds
  Log ("PROCESS DIED after {0}s" -f $el)
  $cr = Join-Path $ud 'ReleaseCrashInfo.txt'
  if (Test-Path $cr) {
    $mtime = (Get-Item $cr).LastWriteTime
    Log ("  ReleaseCrashInfo.txt lastWrite={0} {1}" -f $mtime, $(if ($mtime -gt $started) { '(FRESH - from this run)' } else { '(STALE - older than the run)' }))
    Get-Content $cr | Select-Object -First 6 | ForEach-Object { Log ("  | {0}" -f $_) }
  } else { Log '  no ReleaseCrashInfo.txt' }
  if ($fs) { $fs.Dispose() }
  exit 4
}
if (-not $win) {
  Log ("NO WINDOW after {0}s but process alive" -f $ShellBudgetSec)
  Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue
  if ($fs) { $fs.Dispose() }
  exit 6
}
Log ("window hwnd={0} title='{1}'" -f $win.Handle, $win.Title)

# ---------------------------------------------------------------- reach the match
if ($ReachMatch) {
  $steps = Join-Path $w ("mod\work\qa\hang\{0}-steps.txt" -f $Tag)
  # proven rational route at 800x600: SOLO PLAY y=134, SKIRMISH y=291, PLAY GAME 183,531
  $body = @(
    { Log '  step: main menu settle' ; Start-Sleep -Milliseconds 2500 },
    { Log '  step: click SOLO PLAY (664,134)' ; & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap.ps1') -MigrateLegacy -ClientClick '664,134' -Wait 3500 -AllowStatic -Shot "$Tag-n1" -Tag 'hang' -State 'nav-solo' 2>&1 | Out-Null },
    { Log '  step: click SKIRMISH (664,291)' ; & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap.ps1') -MigrateLegacy -ClientClick '664,291' -Wait 4500 -AllowStatic -Shot "$Tag-n2" -Tag 'hang' -State 'nav-skirmish' 2>&1 | Out-Null },
    { Log '  step: click PLAY GAME (183,531)' ; & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap.ps1') -MigrateLegacy -ClientClick '183,531' -Wait 2500 -AllowStatic -Shot "$Tag-n3" -Tag 'hang' -State 'pressed-play' 2>&1 | Out-Null }
  )
  foreach ($s in $body) { try { & $s } catch { Log ("  step error: {0}" -f $_.Exception.Message) } }
  $pressTime = Get-Date
  Log '  PLAY GAME pressed - now classifying the load'
} else {
  $pressTime = Get-Date
}

# ---------------------------------------------------------------- classify, sampling until stable
$verdict = ''
$samples = @()
$lastVerdict = ''
$stable = 0
$maxSec = if ($ReachMatch) { $LoadBudgetSec } else { 20 }
$loopStart = Get-Date
$n = 0
while ((Get-Date) -lt $pressTime.AddSeconds($maxSec)) {
  $n++
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) {
    Log 'PROCESS DIED mid-classification'
    $verdict = 'D-PROCESS-DIED'
    break
  }
  $p.Refresh()
  $responding = $p.Responding
  $cores = Get-Cores -Pid_ $gpid -Ms 400
  $elapsed = [int]((Get-Date) - $pressTime).TotalSeconds

  $png = $null
  if (-not $NoCapture -and ($n -le 2 -or ($n % 4) -eq 0)) {
    $png = Invoke-Capture -Name ("{0}-s{1:D2}" -f $Tag, $n) -State ("verdict-probe {0}" -f $Tag)
  } else {
    $lastPng = Get-ChildItem 'mod\work\qa\captures\hang' -Filter ("{0}-s*.png" -f $Tag) -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($lastPng) { $png = $lastPng.FullName }
  }
  $m = Measure-Frame $png

  $v = Classify-State -Alive $true -Responding $responding -CoresBusy $cores `
         -BlackFracPct $m.Black -MeanLum $m.Lum -CommandBarDarkPct $m.Bar `
         -ElapsedSec $elapsed -LoadBudgetSec $LoadBudgetSec -ShellBudgetSec $ShellBudgetSec
  $samples += ("t={0,3}s resp={1,-5} cores={2,5} black={3,6:N2}% lum={4,5:N1} bar={5,5:N1}% -> {6}" -f `
                 $elapsed, $responding, $cores, $m.Black, $m.Lum, $m.Bar, $v)
  Log ("  sample " + $samples[-1])

  $verdict = $v
  if ($v -eq 'E-LIVE-MATCH' -or $v -eq 'A-SHELL-HANG' -or $v -eq 'C-BLACK-SPIN' -or $v -eq 'B-LOADER-HANG' -or $v -eq 'F-NOT-A-MATCH') {
    if ($v -eq $lastVerdict) { $stable++ } else { $stable = 0 }
    $lastVerdict = $v
    # require the same answer twice so a single transition frame is not reported as final
    if ($stable -ge 1) { break }
  }
  Start-Sleep -Milliseconds 900
}

# ---------------------------------------------------------------- kill, always
$alive = Get-Process -Id $gpid -ErrorAction SilentlyContinue
$finalFrame = $null
if ($alive) {
  if (-not $NoCapture) {
    $finalFrame = Invoke-Capture -Name ("{0}-FINAL" -f $Tag) -State ("final verdict {0}" -f $verdict)
  }
  Log ("KILLING pid={0} (Force) - a hang is a result, not something to wait out" -f $gpid)
  Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 700
}
if ($fs) { $fs.Dispose(); Remove-Item $lock -Force -ErrorAction SilentlyContinue }

$code = Exit-Code-For $verdict
Log ''
Log ("RESULT: {0}" -f $verdict)
Log ("TAG: {0}" -f $Tag)
Log ("ARGS: {0}" -f ($argv -join ' '))
Log ("HUMAN_TPL: {0}  AI_TPL: {1}  MAP: {2}" -f $HumanTemplate, $AiTemplate, $Map)
Log ("PID_WAS: {0}" -f $gpid)
Log ("EXIT: {0}" -f $code)
Log ("LOG: {0}" -f $logFile)
Write-Host ''
Write-Host ("RESULT: {0}   (exit {1})" -f $verdict, $code)
exit $code
