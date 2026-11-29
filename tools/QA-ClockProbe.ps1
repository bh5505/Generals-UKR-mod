# QA-ClockProbe.ps1 - does the LOAD CLOCK ADVANCE? Two configs, bounded, kill by PID.
#
# WHY THIS EXISTS (2026-11-29)
#   QaCap.ps1 refuses a loading frame (correctly - it is a static screen), so the one measurement
#   that decides "loader hang" vs "slow load" was unavailable: does the clock stay at 00:00:00?
#   This tool does NOT certify visual evidence. It answers exactly one question:
#
#       after PLAY GAME, does the loading screen CHANGE at all between t+15s and t+75s?
#
#   A Ukraine loading splash was measured at 10:20:23 showing BOTH slots as base "Ukraine" and
#   the clock at 00:00:00. One frame cannot distinguish "loading" from "hung". Three frames can.
#
#   It is a DIAGNOSTIC. Any claim about pixels still needs QaCap + a human.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QA-ClockProbe.ps1 -SelfTest
#   ... -Tag A -HumanTemplate 15 -AiTemplate 15   # base Ukr vs base Ukr
#   ... -Tag B -HumanTemplate 15 -AiTemplate 4    # base Ukr vs GLA (control)
#
# EXIT 0 = LOADED / CHANGING, 1 = FROZEN-ON-LOADER, 2 = PROCESS-DIED, 3 = NEVER-GOT-TO-LOADER,
#      8 = selftest failure, 9 = preflight failure
param(
  [string]$Tag = 'clock',
  [string]$Mod = 'UkraineMod',
  [int]$HumanTemplate = 15,
  [int]$AiTemplate = 15,
  [string]$Map = 'maps\twilight flame\twilight flame.map',
  [int[]]$AtSec = @(15, 45, 75),
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$env:QACAP_NO_KEYPROBE = '1'
$stamp = Get-Date -Format 'HHmmss'
$logDir = Join-Path $w 'mod\work\qa\hang'
$capDir = Join-Path $w 'mod\work\qa\captures\clockprobe'
New-Item -ItemType Directory -Force -Path $logDir, $capDir | Out-Null
$logFile = Join-Path $logDir ("clock-$Tag-$stamp.log")
$T0 = Get-Date

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $logFile -Value $line
  Write-Host $line
}

Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public class Qp {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  public struct PT { public int X; public int Y; }
  public struct RECT { public int L, T, R, B; }
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
}
'@

# ---------------------------------------------------------------- pure comparison function
# Compare two frames by (a) distinct-colour count and (b) black fraction, over a CROP that
# excludes the debug HUD clock at top-left, because the clock ticks on a frozen frame
# (CAPTURE-PROTOCOL 1.4). A loader that is frozen differs by ~0% scene change.
function Measure-Frame([string]$png) {
  if (-not (Test-Path $png)) { return $null }
  $img = [System.Drawing.Image]::FromFile($png)
  $bmp = New-Object System.Drawing.Bitmap($img)
  $img.Dispose()
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $black = 0; $n = 0; $lum = 0.0
  # crop: skip the top 8% (HUD clock) and the right 20% (in-game clock corner)
  $y0 = [int]($bmp.Height * 0.08); $y1 = $bmp.Height
  $x0 = 0; $x1 = [int]($bmp.Width * 0.80)
  for ($y = $y0; $y -lt $y1; $y += 3) {
    for ($x = $x0; $x -lt $x1; $x += 3) {
      $c = $bmp.GetPixel($x, $y)
      [void]$set.Add(($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B)
      $l = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
      $lum += $l
      if ($l -lt 20) { $black++ }
      $n++
    }
  }
  # also read the in-game MATCH clock corner (top-right) for the human record
  $bmp.Dispose()
  return @{ colours = $set.Count; blackFracPct = [math]::Round(100.0*$black/$n,2); meanLum = [math]::Round($lum/$n,1) }
}

function Test-FramesDiffer($A, $B, [double]$MinColourPct = 4.0, [double]$MinBlackPp = 2.5) {
  if (-not $A -or -not $B) { return $false }
  $cp = [math]::Abs($A.colours - $B.colours) / [math]::Max($A.colours, $B.colours) * 100.0
  $bp = [math]::Abs($A.blackFracPct - $B.blackFracPct)
  return (($cp -ge $MinColourPct) -or ($bp -ge $MinBlackPp))
}

# ---------------------------------------------------------------- self-test
if ($SelfTest) {
  Write-Host '=== QA-ClockProbe -SelfTest : the comparison must separate frozen from changing ==='
  $fail = 0
  $a = @{ colours = 2100; blackFracPct = 17.0 }
  $frozenSame = @{ colours = 2100; blackFracPct = 17.0 }
  $loadingGrew = @{ colours = 3400; blackFracPct = 9.0 }
  $jitter = @{ colours = 2104; blackFracPct = 17.1 }

  $r1 = Test-FramesDiffer $a $frozenSame
  if ($r1) { $fail++ }
  Write-Host ("  [{0}] identical loading frames -> differ={1} (want False)" -f $(if(-not $r1){'PASS'}else{'FAIL'}), $r1)

  $r2 = Test-FramesDiffer $a $loadingGrew
  if (-not $r2) { $fail++ }
  Write-Host ("  [{0}] progress (2100/17% -> 3400/9%) -> differ={1} (want True)" -f $(if($r2){'PASS'}else{'FAIL'}), $r2)

  $r3 = Test-FramesDiffer $a $jitter
  if ($r3) { $fail++ }
  Write-Host ("  [{0}] clock-only jitter -> differ={1} (want False)" -f $(if(-not $r3){'PASS'}else{'FAIL'}), $r3)

  # prove Measure-Frame reads a real file and the crop excludes the HUD clock band
  $probe = Join-Path $capDir '_selftest.png'
  function New-SolidPng([string]$p, [int]$v, [int]$wpx = 400, [int]$hpx = 300) {
    $bm = New-Object System.Drawing.Bitmap($wpx, $hpx)
    $g = [System.Drawing.Graphics]::FromImage($bm)
    $g.Clear([System.Drawing.Color]::FromArgb($v, $v, $v))
    $g.Dispose(); $bm.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $bm.Dispose()
  }
  # CASE 4: an UNAMBIGUOUSLY near-black frame must read as near-black.
  # (First version of this case used RGB(20,20,20) - luminance exactly 20 against a '< 20'
  #  threshold - so it tested a boundary, not blackness, and failed for the wrong reason.)
  New-SolidPng $probe 16
  $mA = Measure-Frame $probe
  $ok4 = $mA -and $mA.blackFracPct -ge 90 -and $mA.colours -le 4
  if (-not $ok4) { $fail++ }
  Write-Host ("  [{0}] near-black frame (RGB16) -> black={1}% colours={2}" -f $(if($ok4){'PASS'}else{'FAIL'}), $(if($mA){$mA.blackFracPct}else{'-'}), $(if($mA){$mA.colours}else{'-'}))

  # CASE 5: pin the threshold's exclusivity so it cannot drift silently.
  New-SolidPng $probe 20
  $mB = Measure-Frame $probe
  $ok5 = $mB -and $mB.blackFracPct -eq 0
  if (-not $ok5) { $fail++ }
  Write-Host ("  [{0}] boundary RGB20 is NOT near-black (threshold is exclusive) -> black={1}%" -f $(if($ok5){'PASS'}else{'FAIL'}), $(if($mB){$mB.blackFracPct}else{'-'}))

  # CASE 6: a bright frame must not be classified black (guards a metric that always says black)
  New-SolidPng $probe 200
  $mC = Measure-Frame $probe
  $ok6 = $mC -and $mC.blackFracPct -eq 0 -and $mC.meanLum -ge 150
  if (-not $ok6) { $fail++ }
  Write-Host ("  [{0}] bright frame (RGB200) is not black -> black={1}% lum={2}" -f $(if($ok6){'PASS'}else{'FAIL'}), $(if($mC){$mC.blackFracPct}else{'-'}), $(if($mC){$mC.meanLum}else{'-'}))
  Remove-Item $probe -Force -ErrorAction SilentlyContinue

  Write-Host ''
  if ($fail -eq 0) { Write-Host 'SELFTEST: PASS (6/6)'; exit 0 }
  Write-Host ("SELFTEST: FAIL ({0} wrong of 6)" -f $fail); exit 8
}

# ---------------------------------------------------------------- preflight
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
if (-not (Test-Path $exe)) { Log 'ERROR exe missing'; exit 9 }
if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) { Log 'PREFLIGHT FAIL: Generals running'; exit 9 }

$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$sk = Join-Path $ud 'Skirmish.ini'
if (Test-Path $sk) { Copy-Item $sk (Join-Path $ud ("Skirmish.ini.clock-$stamp")) -Force }
$human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $HumanTemplate
$ai    = 'CE,-1,{0},-1,-1' -f $AiTemplate
$slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human, $ai
[System.IO.File]::WriteAllLines($sk, @(
  'Color = -1','FPS = 30',('Map = {0}' -f $Map),('PlayerTemplate = {0}' -f $HumanTemplate),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC=10000;O=N;{2}' -f $Map,$AiTemplate,$slots),
  'StartingCash = 10000','SuperweaponRestrict = No','UserName = L_00i_00b_00b_00a_00y_00'
), [System.Text.Encoding]::ASCII)

$argv = @('-noshellmap','-nologo','-noaudio','-xres','800','-yres','600')
if ($Mod) { $argv = @('-mod', $Mod) + $argv }
$shadow = Join-Path $ud 'UkraineMod\cwd'
if (Test-Path (Join-Path $shadow 'Data\Scripts\SkirmishScripts.scb')) { $argv += @('-setCwd',('"' + $shadow + '"')) }
$proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$gpid = $proc.Id
$script:pictCrop = @{}
Log ("LAUNCHED pid={0}" -f $gpid)
# 2026-11-29 BUGFIX (QA-LOAD-TRANSITION): this tool defaulted -Mod 'UkraineMod', did not print the
# mod it used, and produced a log named `clock-V-VANILLA` that was read for an hour as a VANILLA
# control. It was not vanilla. A measurement whose configuration is not recorded cannot be cited.
Log ("ARGS: {0}" -f ($argv -join ' '))
Log ("MOD: '{0}'  setCwd={1}" -f $Mod, (Test-Path (Join-Path $shadow 'Data\Scripts\SkirmishScripts.scb')))
Log ("SLOTS human={0} ai={1} map={2}" -f $HumanTemplate, $AiTemplate, $Map)

$verdict = 'UNSET'; $code = 9
try {
  # ---- wait for window
  $hwnd = [IntPtr]::Zero
  $dl = (Get-Date).AddSeconds(45)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 500
    $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
    if (-not $p) { break }
    if ($p.MainWindowHandle -ne 0) { $hwnd = $p.MainWindowHandle; break }
  }
  $p = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if (-not $p) { Log 'PROCESS DIED before window'; $verdict='PROCESS-DIED'; $code=2; throw 'died' }
  Log ("window hwnd={0}" -f $hwnd)
  Start-Sleep -Milliseconds 3000

  # ---- foreground + click helpers (same technique QaCap uses; a synthetic click beats the lock)
  function Focus-Game {
    [void][Qp]::ShowWindow($hwnd, 5)
    [void][Qp]::BringWindowToTop($hwnd)
    [void][Qp]::SetForegroundWindow($hwnd)
    Start-Sleep -Milliseconds 400
    if ([Qp]::GetForegroundWindow() -ne $hwnd) {
      $pt = New-Object Qp+PT; [void][Qp]::ClientToScreen($hwnd, [ref]$pt)
      [void][Qp]::SetCursorPos(($pt.X + 400), ($pt.Y + 300))
      Start-Sleep -Milliseconds 250
      [Qp]::mouse_event([Qp]::LEFTDOWN,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 110
      [Qp]::mouse_event([Qp]::LEFTUP,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 800
    }
    return ([Qp]::GetForegroundWindow() -eq $hwnd)
  }
  function ClickAt([int]$cx, [int]$cy) {
    if (-not (Focus-Game)) { Log '  WARNING: could not take foreground before click' }
    $pt = New-Object Qp+PT; [void][Qp]::ClientToScreen($hwnd, [ref]$pt)
    [void][Qp]::SetCursorPos(($pt.X + $cx), ($pt.Y + $cy))
    Start-Sleep -Milliseconds 260
    [Qp]::mouse_event([Qp]::LEFTDOWN,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 110
    [Qp]::mouse_event([Qp]::LEFTUP,0,0,0,[IntPtr]::Zero)
    Start-Sleep -Milliseconds 1200
    Log ("  click client({0},{1})" -f $cx, $cy)
  }
  function GrabFrame([string]$name) {
    if (-not (Focus-Game)) { Log ("  {0}: NO FOREGROUND - frame may be another window" -f $name) }
    $r = New-Object Qp+RECT
    [void][Qp]::GetClientRect($hwnd, [ref]$r)
    $pt = New-Object Qp+PT; [void][Qp]::ClientToScreen($hwnd, [ref]$pt)
    $cw = $r.R - $r.L; $ch = $r.B - $r.T
    if ($cw -lt 200 -or $ch -lt 150) { Log ("  {0}: implausible client {1}x{2}" -f $name,$cw,$ch); return $null }
    $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($pt.X, $pt.Y, 0, 0, (New-Object System.Drawing.Size($cw,$ch)))
    $g.Dispose()
    $out = Join-Path $capDir ("{0}-{1}.png" -f $Tag, $name)
    $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    $m = Measure-Frame $out
    Log ("  {0}: colours={1} black={2}% lum={3}  -> {4}" -f $name, $m.colours, $m.blackFracPct, $m.meanLum, (Split-Path $out -Leaf))
    return $m
  }

  # ---- navigate with verified transitions (coords proven by QA-MatchProbe 10:19:39 run)
  $m0 = GrabFrame 't0-menu'
  ClickAt 664 134
  $m1 = GrabFrame 't1-solo'
  ClickAt 664 294
  $m2 = GrabFrame 't2-lobby'
  if (-not (Test-FramesDiffer $m1 $m2)) { Log 'NAV FAILED: lobby did not appear after the SKIRMISH click' ; $verdict='NAV-FAILED'; $code=3; throw 'nav' }
  Log 'lobby reached (verified: screen changed)'
  ClickAt 183 531
  $pressTime = Get-Date
  Log 'PLAY GAME pressed'

  # ---- the measurement: sample the loading screen at fixed offsets
  $frames = @()
  foreach ($off in $AtSec) {
    $remain = $off - [int]((Get-Date) - $pressTime).TotalSeconds
    if ($remain -gt 0) { Start-Sleep -Seconds $remain }
    if (-not (Get-Process -Id $gpid -ErrorAction SilentlyContinue)) { Log ("process DIED before t+{0}s" -f $off); break }
    $pp = Get-Process -Id $gpid; $pp.Refresh()
    Log ("t+{0}s responding={1}" -f $off, $pp.Responding)
    # NOTE: during load the game blocks its message loop, so Focus-Game cannot succeed and
    # GrabFrame would block forever on a foreground assert. Sample the CLIENT RECT ONLY and
    # capture without touching the window; responsiveness + the rect are the measurement.
    try {
      $r = New-Object Qp+RECT; [void][Qp]::GetClientRect($hwnd, [ref]$r)
      $pt = New-Object Qp+PT; [void][Qp]::ClientToScreen($hwnd, [ref]$pt)
      $cw = $r.R - $r.L; $ch = $r.B - $r.T
      $out = Join-Path $capDir ("{0}-t{1}s.png" -f $Tag, $off)
      if ($cw -ge 200 -and $ch -ge 150) {
        $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
        $g2 = [System.Drawing.Graphics]::FromImage($bmp)
        $g2.CopyFromScreen($pt.X, $pt.Y, 0, 0, (New-Object System.Drawing.Size($cw,$ch)))
        $g2.Dispose(); $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
        $f = Measure-Frame $out
        Log ("  t+{0}s frame: colours={1} black={2}% lum={3}" -f $off, $f.colours, $f.blackFracPct, $f.meanLum)
        if ($f) { $frames += ,@{ at = $off; m = $f } }
      } else { Log ("  t+{0}s implausible client {1}x{2}" -f $off, $cw, $ch) }
    } catch { Log ("  t+{0}s capture error: {1}" -f $off, $_.Exception.Message) }
  }

  if ($frames.Count -lt 2) {
    $alive = Get-Process -Id $gpid -ErrorAction SilentlyContinue
    if (-not $alive) { Log 'PROCESS DIED during load - see the WER Application Error event'; $verdict='PROCESS-DIED'; $code=2 }
    else { Log 'only one frame obtained'; $verdict='INCONCLUSIVE'; $code=3 }
    throw 'done'
  }

  # ---- decide: did the loading screen move at all between the first and last sample?
  $first = $frames[0].m; $last = $frames[-1].m
  $allSame = $true
  for ($i = 1; $i -lt $frames.Count; $i++) {
    if (Test-FramesDiffer $frames[0].m $frames[$i].m) { $allSame = $false; break }
  }
  Log ''
  Log ("COMPARE t+{0}s vs t+{1}s : colours {2} -> {3}, black {4}% -> {5}%" -f `
        $frames[0].at, $frames[-1].at, $first.colours, $last.colours, $first.blackFracPct, $last.blackFracPct)
  if ($allSame) {
    $verdict = 'FROZEN-ON-LOADER'; $code = 1
    Log 'Every sample is the same screen. The load is NOT progressing.'
  } else {
    $verdict = 'LOAD-PROGRESSING'; $code = 0
    Log 'The screen changed between samples - the load IS progressing.'
  }
}
catch { }
finally {
  $alive = Get-Process -Id $gpid -ErrorAction SilentlyContinue
  if ($alive) { Log ("KILLING pid={0} (Force)" -f $gpid); Stop-Process -Id $gpid -Force -ErrorAction SilentlyContinue; Start-Sleep -Milliseconds 800 }
  if (Get-Process -Id $gpid -ErrorAction SilentlyContinue) { Log 'WARNING alive after kill' } else { Log 'post-mortem: no Generals left behind' }
  $lock = Join-Path $w 'mod\work\.gamelock'; if (Test-Path $lock) { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
  $cr = Join-Path $ud 'ReleaseCrashInfo.txt'
  if (Test-Path $cr) { $mt = (Get-Item $cr).LastWriteTime; Log ("ReleaseCrashInfo {0} {1}" -f $mt, $(if($mt -gt $T0){'FRESH'}else{'stale'})) }
  Log ("RESULT: {0}" -f $verdict)
  Log ("LOG: {0}" -f $logFile)
  Log ("EXIT: {0}" -f $code)
  Write-Host ("RESULT: {0}   (exit {1})" -f $verdict, $code)
}
exit $code
