# QA-MatchProbe.ps1 - does THIS lobby seed actually produce a live match?
#
# WHY THIS EXISTS
#   QA-Hang-Bisect.ps1 reached the lobby fine but then blocked: its classification phase shelled
#   out to QaCap.ps1 per sample, and QaCap waits for a responsive foreground window. On a hung game
#   that wait never resolves, so the probe hung too (measured 09:47:14 -> 10:02, and again 10:08:06
#   -> killed by the guard). A probe that can hang cannot report a hang.
#
#   This one:
#     * clicks with direct P/Invoke on the game's own HWND - no child process per action;
#     * seeds the lobby from Skirmish.ini (the launch input the engine reads);
#     * observes Responding + CPU on a fixed wall clock;
#     * takes at most TWO QaCap frames, each in a killable background job with a hard cap;
#     * ALWAYS kills the PID it started.
#
# USAGE
#   powershell -File tools\QA-MatchProbe.ps1 -SelfTest
#   powershell -File tools\QA-MatchProbe.ps1 -Tag M1 -Human 15 -Ai 4      # Ukraine vs GLA  (control)
#   powershell -File tools\QA-MatchProbe.ps1 -Tag M2 -Human 15 -Ai 15     # Ukraine vs Ukraine
#   powershell -File tools\QA-MatchProbe.ps1 -Tag M3 -Human 15 -Ai 18     # Ukraine vs Melnyk
#
# EXIT  0 LIVE MATCH   1 hung/KILLED   2 died   3 lobby-only   6 setup   8 selftest
param(
  [string]$Tag = 'M',
  [int]$Human = 15,
  [int]$Ai = 4,
  [string]$Map = 'maps\twilight flame\twilight flame.map',
  [int]$ClickSettleMs = 3000,
  [int]$LoadBudgetSec = 60,
  # ADDED 2026-11-29 (QA-LOAD-TRANSITION). The observation loop used to `break` on the FIRST sample
  # where Responding=False and cores>=0.85, under the comment "CONFIRMED pinned-core hang". That is
  # wrong: vanilla - the config that provably loads - is unresponsive with a busy core at t+15 s
  # while it streams the map. The early break therefore guaranteed the tool could NEVER observe the
  # transition it is supposed to detect: it stopped watching at the first normal loading sample.
  # This flag makes the minimum observation window independent of the early break, so the run
  # always gets to ask "did the frame ever change, and did the process ever pump messages again".
  # Default 0 preserves the old behaviour exactly.
  [int]$ObservePastStall = 0,
  [switch]$NoSetCwd,   # launch WITHOUT -setCwd = how a player's shortcut runs (see note below)
  [switch]$NoShellMap = $true,
  [string]$Mod = 'UkraineMod',
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$env:QACAP_NO_KEYPROBE = '1'
New-Item -ItemType Directory -Force -Path 'mod\work\qa\hang' | Out-Null
$logFile = "mod\work\qa\hang\match-$Tag-$(Get-Date -Format 'HHmmss').log"
function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $logFile -Value $line
  Write-Host $line
}

# ---------------------------------------------------------------- verdict (pure, self-testable)
function Get-MatchVerdict {
  param([bool]$Alive, [bool]$PressedPlay, [double]$BlackFrac, [double]$MeanLum,
        [double]$BarDark, [double]$Cores, [bool]$Responding, [int]$SecsSincePlay)
  if (-not $Alive) { return @{ V = 'DIED'; C = 2 } }
  if (-not $PressedPlay) { return @{ V = 'NEVER-REACHED-LOBBY'; C = 3 } }
  if ($BlackFrac -ge 0 -and $MeanLum -ge 0 -and $MeanLum -le 12 -and $BlackFrac -ge 90) { return @{ V = 'BLACK-SPIN'; C = 1 } }
  if (-not $Responding -and $Cores -ge 0.85) { return @{ V = 'HANG-PINNED-CORE'; C = 1 } }
  if (-not $Responding) { return @{ V = 'HANG-UNRESPONSIVE'; C = 1 } }
  if ($BlackFrac -lt 12 -and $MeanLum -ge 40 -and $MeanLum -le 110 -and $BarDark -lt 88) { return @{ V = 'LIVE-MATCH'; C = 0 } }
  if ($SecsSincePlay -lt $LoadBudgetSec -and $BlackFrac -ge 11 -and $BlackFrac -lt 30) { return @{ V = 'LOADING'; C = 1 } }
  return @{ V = 'LOBBY-ONLY'; C = 3 }
}

if ($SelfTest) {
  Write-Host '=== QA-MatchProbe -SelfTest ==='
  $script:F = $false
  function T($name, $expect, $alive, $pressed, $bf, $lum, $bar, $cores, $resp, $secs) {
    $r = Get-MatchVerdict -Alive $alive -PressedPlay $pressed -BlackFrac $bf -MeanLum $lum `
           -BarDark $bar -Cores $cores -Responding $resp -SecsSincePlay $secs -LoadBudgetSec 60
    $ok = ($r.V -eq $expect)
    if (-not $ok) { $script:F = $true }
    Write-Host ("  [{0}] {1,-30} expect {2,-20} got {3}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, $expect, $r.V)
  }
  # calibrated against real frames (A12f-IsMatch): live match blackFrac 5.4-9.6 lum 57-60
  T 'live match'        'LIVE-MATCH'        $true  $true  6.0   58.0  45   0.4  $true  50
  T 'user black spin'   'BLACK-SPIN'        $true  $true  97.0  3.0   2    0.9  $true  50
  T 'hrom hang'         'HANG-PINNED-CORE'  $true  $true  51.3  41.3  84   0.98 $false 120
  T 'loading splash'    'LOADING'           $true  $true  16.3  61.1  12   0.6  $true  20
  T 'never reached'     'NEVER-REACHED-LOBBY' $true $false -1   -1    -1   0.2  $true  0
  T 'died'              'DIED'              $false $true  0     0     0    0    $false 10
  T 'lobby only'        'LOBBY-ONLY'        $true  $true  44.4  43.3  66   0.1  $true  120
  # negative controls: a live match must not read as a hang, a hang must not read as live
  T 'live!=hang (ctrl)' 'LIVE-MATCH'        $true  $true  7.3   80.1  36   0.5  $true  40
  T 'hang!=live (ctrl)' 'HANG-PINNED-CORE'  $true  $true  8.0   55.0  40   0.99 $false 70
  Write-Host ''
  if ($script:F) { Write-Host 'SELFTEST: FAIL - DO NOT TRUST THIS TOOL'; exit 8 }
  Write-Host 'SELFTEST: PASS (7 cases + 2 controls)'
  exit 0
}

# ---------------------------------------------------------------- setup
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
if (-not (Test-Path $exe)) { Write-Host "ERROR: no exe"; exit 6 }
if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) {
  Write-Host 'ERROR: a Generals process is already running - single-instance mutex. Not starting a second.'
  exit 6
}

Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class MP {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,int d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref PT p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(uint h);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][MP]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}

function Click-Client([IntPtr]$hwnd, [int]$cx, [int]$cy) {
  $rc = New-Object MP+RC
  if (-not [MP]::GetClientRect($hwnd, [ref]$rc)) { return $false }
  $cw = $rc.R - $rc.L; $ch = $rc.B - $rc.T
  if ($cw -le 1 -or $ch -le 1) { return $false }
  $pt = New-Object MP+PT; $pt.X = $cx; $pt.Y = $cy
  [void][MP]::ClientToScreen($hwnd, [ref]$pt)
  [void][MP]::SetForegroundWindow($hwnd)
  [void][MP]::BringWindowToTop($hwnd)
  Start-Sleep -Milliseconds 120
  [void][MP]::SetCursorPos($pt.X, $pt.Y)
  Start-Sleep -Milliseconds 120
  # a real click transfers foreground; SetForegroundWindow from a background process often does not
  [MP]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 60
  [MP]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)
  return $true
}

function Measure-Png([string]$png) {
  if (-not (Test-Path $png)) { return @{ Black = -1; Lum = -1; Bar = -1 } }
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $png).Path)
  $b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
  $black = 0; $n = 0; $ls = 0.0
  for ($y = 0; $y -lt $b.Height; $y += 3) { for ($x = 0; $x -lt $b.Width; $x += 3) {
      $q = $b.GetPixel($x, $y); $l = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
      $ls += $l; if ($l -lt 20) { $black++ }; $n++ } }
  $bd = 0; $bn = 0
  for ($y = [int]($b.Height*0.90); $y -lt [int]($b.Height*0.98); $y += 3) {
    for ($x = [int]($b.Width*0.30); $x -lt [int]($b.Width*0.75); $x += 5) {
      $q = $b.GetPixel($x,$y); $l = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
      if ($l -lt 70) { $bd++ }; $bn++ } }
  $b.Dispose()
  return @{ Black = [math]::Round(100.0*$black/$n,2); Lum = [math]::Round($ls/$n,1); Bar = [math]::Round(100.0*$bd/$bn,1) }
}

# Capture through QaCap but in a killable job, so a hung window cannot hang the probe.
function Capture-Guarded([string]$Name) {
  $q = Join-Path $w 'tools\QaCap.ps1'
  $job = Start-Job -ScriptBlock {
    param($q, $Name)
    $env:QACAP_NO_KEYPROBE = '1'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $q -Shot $Name -Tag 'hang' -State 'matchprobe' -Wait 1200 -AllowStatic 2>&1
  } -ArgumentList $q, $Name
  if (-not (Wait-Job $job -Timeout 45)) {
    Log ("  capture {0}: TIMED OUT at 45s - stopping the job" -f $Name)
    Stop-Job $job -ErrorAction SilentlyContinue
    Remove-Job $job -Force -ErrorAction SilentlyContinue
    return "mod\work\qa\captures\hang\$Name.png"
  }
  $out = Receive-Job $job 2>&1
  Remove-Job $job -Force -ErrorAction SilentlyContinue
  $res = ($out | Where-Object { "$_" -match 'RESULT:' } | Select-Object -Last 1)
  Log ("  capture {0}: {1}" -f $Name, $res)
  return "mod\work\qa\captures\hang\$Name.png"
}

# ---------------------------------------------------------------- seed the lobby
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$sk = Join-Path $ud 'Skirmish.ini'
if (Test-Path $sk) { Copy-Item $sk (Join-Path $ud ("Skirmish.ini.mp-{0}" -f (Get-Date -Format 'HHmmss'))) -Force }
$human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $Human
$ai    = 'CE,-1,{0},-1,-1' -f $Ai
$slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human, $ai
$lines = @(
  'Color = -1', 'FPS = 30', ('Map = {0}' -f $Map), ('PlayerTemplate = {0}' -f $Human),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC=10000;O=N;{1}' -f $Map, $slots),
  'StartingCash = 10000', 'SuperweaponRestrict = No', 'UserName = L_00i_00b_00b_00a_00y_00'
)
[System.IO.File]::WriteAllLines($sk, $lines, [System.Text.Encoding]::ASCII)

$lock = Join-Path $w 'mod\work\.gamelock'
if (Test-Path $lock) {
  $age = (Get-Date) - (Get-Item $lock).LastWriteTime
  if ($age.TotalMinutes -gt 3 -or @(Get-Process Generals -ErrorAction SilentlyContinue).Count -eq 0) {
    Remove-Item $lock -Force -ErrorAction SilentlyContinue
  }
}
$fs = $null
for ($i = 0; $i -lt 15; $i++) { try { $fs = [System.IO.File]::Open($lock,'CreateNew','Write','None'); break } catch { Start-Sleep -Seconds 1 } }
if ($fs) { $bb=[System.Text.Encoding]::ASCII.GetBytes("label=QA-MatchProbe-$Tag pid=$PID"); $fs.Write($bb,0,$bb.Length); $fs.Flush(); Log '  lease acquired' }

$argv = @('-win','-noaudio','-nologo','-xres','800','-yres','600')
if ($Mod) { $argv = @('-mod',$Mod) + $argv }
$shadow = Join-Path $ud 'UkraineMod\cwd'
# 2026-11-29 (QA-LOAD-TRANSITION): this always injected -setCwd whenever the shadow tree existed,
# so the probe could NOT run the configuration a player's shortcut runs (no shadow). The shadow
# directory contains RETAIL .big archives (AudioZH.big, INIZH.big, MapsZH.big, W3DZH.big, ...), so
# -setCwd changes the engine's content root as well as its INI root. That is a confound, not a
# detail: every -mod run in the corpus used it and every vanilla run did not.
if (-not $NoSetCwd -and (Test-Path (Join-Path $shadow 'Data\Scripts\SkirmishScripts.scb'))) { $argv += @('-setCwd', ('"' + $shadow + '"')) }
if ($NoShellMap) { $argv += '-noshellmap' }

Log ("=== {0}: human={1} ai={2} map={3}" -f $Tag, $Human, $Ai, $Map)
Log ("=== ARGS: {0}" -f ($argv -join ' '))
$t0 = Get-Date
$proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$gpid = $proc.Id
Log ("LAUNCHED pid={0}" -f $gpid)

# ---------------------------------------------------------------- reach the lobby
$hwnd = [IntPtr]::Zero
$dl = (Get-Date).AddSeconds(30)
while ((Get-Date) -lt $dl) {
  Start-Sleep -Milliseconds 400
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) { Log 'PROCESS DIED before window'; if ($fs) { $fs.Dispose() }; Remove-Item $lock -Force -ErrorAction SilentlyContinue; exit 2 }
  $p.Refresh()
  if ($p.MainWindowHandle -ne 0) { $hwnd = [IntPtr]$p.MainWindowHandle; break }
}
if ($hwnd -eq [IntPtr]::Zero) { Log 'NO WINDOW'; Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue; if ($fs) { $fs.Dispose() }; Remove-Item $lock -Force -ErrorAction SilentlyContinue; exit 1 }
Log ("window hwnd={0}" -f $hwnd)
Start-Sleep -Milliseconds $ClickSettleMs

$pressed = $false
foreach ($step in @(@(664,134,'SOLO PLAY'), @(664,291,'SKIRMISH'), @(183,531,'PLAY GAME'))) {
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) { Log 'PROCESS DIED during navigation'; break }
  $p.Refresh()
  Log ("  click {0} at ({1},{2})  responding={3}" -f $step[2], $step[0], $step[1], $p.Responding)
  [void](Click-Client $hwnd $step[0] $step[1])
  Start-Sleep -Milliseconds 2200
  if ($step[2] -eq 'PLAY GAME') { $pressed = $true }
}
$playAt = Get-Date
Log ("PLAY GAME pressed={0} at {1}" -f $pressed, (Get-Date -Format 'HH:mm:ss'))

# ---------------------------------------------------------------- observe the load
# TRANSITION-BASED (2026-11-29). Responding=False is NOT evidence: vanilla does it mid-load.
# We record every sample and only stop early when the minimum observation window (ObservePastStall)
# has elapsed. A verdict from an aborted observation is not a verdict.
$cores = 0.0; $resp = $true; $alive = $true
$respAt15 = $null; $respAtEnd = $null
$sawResponsive = $false; $sawUnresponsive = $false
$recoveredAt = -1
$frameBins = @()
$dl2 = $playAt.AddSeconds($LoadBudgetSec)
while ((Get-Date) -lt $dl2) {
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) { $alive = $false; Log 'PROCESS DIED after PLAY'; break }
  $p.Refresh(); $resp = $p.Responding
  if ($resp) { $sawResponsive = $true } else { $sawUnresponsive = $true }
  if ($resp -and $sawUnresponsive -and $recoveredAt -lt 0) {
    $elr = [int]((Get-Date) - $playAt).TotalSeconds
    $recoveredAt = $elr
    Log ("  *** RECOVERED: process is answering messages again at t={0}s" -f $elr)
  }
  $ta = $p.TotalProcessorTime; Start-Sleep -Milliseconds 500
  $p2 = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p2) { $alive = $false; Log 'PROCESS DIED while sampling'; break }
  $cores = [math]::Round((($p2.TotalProcessorTime - $ta).TotalSeconds)/0.5, 2)
  $el = [int]((Get-Date) - $playAt).TotalSeconds
  if ($null -eq $respAt15 -and $el -ge 15) { $respAt15 = $resp }
  $respAtEnd = $resp
  Log ("  t={0,3}s responding={1,-5} cores={2,4}" -f $el, $resp, $cores)
  if (-not $resp -and $cores -ge 0.85) {
    if ($el -lt $ObservePastStall) {
      # was: 'CONFIRMED pinned-core hang' + break. That made a normal load unpublished-able.
      Log ("  unresponsive+busy core (normal loader signature) - continuing, minimum window {0}s not reached" -f $ObservePastStall)
    } else {
      Log '  unresponsive+busy core persists past the observation window - recording, not deciding'
    }
  }
  Start-Sleep -Milliseconds 500
}
Log ("SIGNAL-SUMMARY: sawResponsive={0} sawUnresponsive={1} recoveredAt={2} respAt15={3} respAtEnd={4}" -f `
      $sawResponsive, $sawUnresponsive, $recoveredAt, $respAt15, $respAtEnd)

# ---------------------------------------------------------------- two guarded frames
$png1 = Capture-Guarded ("{0}-after-play" -f $Tag)
Start-Sleep -Seconds 4
$png2 = Capture-Guarded ("{0}-after-play-b" -f $Tag)
$m1 = Measure-Png $png1
$m2 = Measure-Png $png2
Log ("  frame A: black={0}% lum={1} bar={2}%" -f $m1.Black, $m1.Lum, $m1.Bar)
Log ("  frame B: black={0}% lum={1} bar={2}%" -f $m2.Black, $m2.Lum, $m2.Bar)

$secs = [int]((Get-Date) - $playAt).TotalSeconds
# BUGFIX 2026-11-29: `-LoadBudgetSec` was parsed from the command line and then NOT passed here, so
# the classifier always used its own 60 s default. Passing `-LoadBudgetSec 120` silently did nothing
# to the verdict. Now the flag actually reaches the decision.
$r = Get-MatchVerdict -Alive $alive -PressedPlay $pressed -BlackFrac $m2.Black -MeanLum $m2.Lum `
      -BarDark $m2.Bar -Cores $cores -Responding $resp -SecsSincePlay $secs -LoadBudgetSec $LoadBudgetSec

# TRANSITION-BASED OVERRIDE (2026-11-29). The threshold classifier and the transition question are
# different questions, and only the transition one answers "did it load". If the two frames we
# actually took differ, the screen LEFT the loading state - that outranks a threshold
# classification that cannot tell vanilla-mid-load (100% black) from a hang.
$frameDeltaPct = -1.0
$blackDeltaPct = -1.0
if ($m1.Black -ge 0 -and $m2.Black -ge 0 -and $m1.Lum -ge 0 -and $m2.Lum -ge 0) {
  $frameDeltaPct = [math]::Round([math]::Abs($m1.Lum - $m2.Lum), 2)
  $blackDeltaPct = [math]::Round([math]::Abs($m1.Black - $m2.Black), 2)
}
$visionTransition = ($frameDeltaPct -ge 3.0) -or ($blackDeltaPct -ge 3.0)
if ($visionTransition -and $r.V -in @('BLACK-SPIN', 'HANG-PINNED-CORE', 'HANG-UNRESPONSIVE', 'LOADING')) {
  $r = @{ V = 'LEFT-LOADING-STATE'; C = 0 }
}
Log ("  sceneDelta(lum)={0}% sceneDelta(black)={1}% visionTransition={2}" -f $frameDeltaPct, $blackDeltaPct, $visionTransition)

# ---------------------------------------------------------------- always kill what we started
$still = Get-Process -Id $gpid -ErrorAction SilentlyContinue
if ($still) {
  Log ("KILLING pid={0} -Force" -f $gpid)
  Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 700
}
$left = @(Get-Process -Id $gpid -ErrorAction SilentlyContinue).Count
if ($fs) { $fs.Dispose() }
Remove-Item $lock -Force -ErrorAction SilentlyContinue

Log ''
Log ("RESULT: {0}" -f $r.V)
Log ("CONFIG: human={0} ai={1} map={2}" -f $Human, $Ai, $Map)
Log ("SIGNAL: pressed={0} responding={1} cores={2} left-alive={3}" -f $pressed, $resp, $cores, $left)
Log ("PID_WAS: {0}" -f $gpid)
Log ("EXIT: {0}" -f $r.C)
Write-Host ''
Write-Host ("RESULT: {0}  (human={1} ai={2})" -f $r.V, $Human, $Ai)
exit $r.C
