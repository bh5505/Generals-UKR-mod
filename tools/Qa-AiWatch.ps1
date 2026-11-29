# Qa-AiWatch.ps1 - ONE-SHOT: does the Ukraine skirmish AI build, leave base, and attack?
#
# WHY A SINGLE SCRIPT: this machine has parallel agents and Generals.exe has a single-instance
# mutex. Separate "wait for lease" then "launch" steps lose the lease in between (measured
# twice in this project). Acquire, launch, drive, sample and classify inside ONE process.
#
# WHAT IT MEASURES, AND WHAT IT CANNOT
#   Live observation can only see what the camera/radar can see. Fog of war means an AI base
#   out of our vision is invisible, so "I saw no enemy units" is a WEAK negative and this script
#   does not treat it as proof of anything.
#   The fog-independent oracle is the END-OF-MATCH SCORE SCREEN, which reports exact
#   per-player Units Built / Buildings Built / Units Killed (CSF keys GUI:UnitsBuiltStat,
#   GUI:BuildingsBuiltStat, GUI:UnitsKilledStat). This script therefore ENDS the match on
#   purpose (sell the human's only building) so the score screen appears, and keeps frames of it.
#
#   Radar rect is MEASURED, not guessed:
#     ControlBar.wnd -> NAME "ControlBar.wnd:LeftHUD"  SCREENRECT (7,443)..(174,595) @800x600
#     and the engine binds the radar to it: Generals.exe contains "RadarObject.ControlBar.wnd:LeftHUD"
#
#   Difficulty prefix of the AI slot in Skirmish.ini is the FIRST character of the slot token:
#     CE = Easy Army, CM = Medium Army, CH = Hard Army   (GUI:EasyAI / GUI:MediumAI / GUI:HardAI)
#   Every prior run in this project seeded "CE", so every prior run was ALREADY Easy.
param(
  [int]$HumanTemplate = 15,
  [int]$AiTemplate = 17,
  [ValidateSet('E','M','H')][string]$AiDifficulty = 'E',
  [string]$Map = 'maps\twilight flame\twilight flame.map',
  [int]$Cash = 50000,
  [int]$ObserveSeconds = 165,
  [int]$SampleMs = 9000,
  [int]$LeaseTimeoutSec = 900,
  [int]$XRes = 800,
  [int]$YRes = 600,
  [string]$Tag = 'aiwatch',
  [string]$ExtraArgs = '',
  [ValidateSet('Sell','Wait')][string]$EndMode = 'Sell',
  [int]$EndPollSec = 90,
  [ValidateSet('','Up','Down','Left','Right')][string]$PanDir = '',
  [int]$PanPresses = 0,
  [switch]$SkipSell,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class AiW {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc e, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int m);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int m);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,int d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref PT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][AiW]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}

$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
$ud  = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$lock = Join-Path $w 'mod\work\.gamelock'
$outDir = Join-Path $w 'mod\work\qa\aiwatch'
New-Item -ItemType Directory -Force $outDir | Out-Null
$script:LogPath = Join-Path $outDir ("{0}-{1}.log" -f $Tag, (Get-Date -Format 'HHmmss'))
function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $script:LogPath -Value $line
  Write-Host $line
}
Log ("=== Qa-AiWatch human={0} ai={1} diff={2} map={3} cash={4}" -f $HumanTemplate,$AiTemplate,$AiDifficulty,$Map,$Cash)
Log ("log: " + $script:LogPath)

# ---------------------------------------------------------------- window resolution
# MainWindowHandle is NOT used for classification: it resolves to a crash dialog, not the game
# window (recorded in QA-VERDICT-AI-LIVE.md section 8). Enumerate and require class 'Game Window'.
function Get-GameWindow([int]$pid_) {
  $found = $null
  $cb = [AiW+EnumProc]{
    param($h, $l)
    $p = 0; [void][AiW]::GetWindowThreadProcessId($h, [ref]$p)
    if ($p -eq $script:scanPid) {
      $cn = New-Object System.Text.StringBuilder 256; [void][AiW]::GetClassName($h, $cn, 256)
      if ($cn.ToString() -eq 'Game Window') {
        $tt = New-Object System.Text.StringBuilder 256; [void][AiW]::GetWindowText($h, $tt, 256)
        $script:foundHwnd = $h; $script:foundTitle = $tt.ToString()
      }
    }
    return $true
  }
  $script:scanPid = $pid_; $script:foundHwnd = [IntPtr]::Zero; $script:foundTitle = ''
  [void][AiW]::EnumWindows($cb, [IntPtr]::Zero)
  if ($script:foundHwnd -ne [IntPtr]::Zero) {
    return [pscustomobject]@{ HWND = $script:foundHwnd; Title = $script:foundTitle }
  }
  return $null
}
function Get-CrashDialog([int]$pid_) {
  $script:scanPid = $pid_; $script:dlg = ''
  $cb = [AiW+EnumProc]{
    param($h, $l)
    $p = 0; [void][AiW]::GetWindowThreadProcessId($h, [ref]$p)
    if ($p -eq $script:scanPid -and [AiW]::IsWindowVisible($h)) {
      $cn = New-Object System.Text.StringBuilder 256; [void][AiW]::GetClassName($h, $cn, 256)
      if ($cn.ToString() -eq '#32770') {
        $tt = New-Object System.Text.StringBuilder 256; [void][AiW]::GetWindowText($h, $tt, 256)
        $script:dlg = $tt.ToString()
      }
    }
    return $true
  }
  [void][AiW]::EnumWindows($cb, [IntPtr]::Zero)
  return $script:dlg
}

# ---------------------------------------------------------------- radar / frame metrics
# LeftHUD rect in 800x600 design space, MEASURED from ControlBar.wnd.
$script:RadarRect = @(7, 443, 174, 595)

function Grab([IntPtr]$h) {
  $rc = New-Object AiW+RC; [void][AiW]::GetClientRect($h, [ref]$rc)
  $pt = New-Object AiW+PT; [void][AiW]::ClientToScreen($h, [ref]$pt)
  if ($rc.R -le 0 -or $rc.B -le 0) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $g.Dispose()
  return $bmp
}

function Measure-Radar([System.Drawing.Bitmap]$b) {
  $r = $script:RadarRect
  $sx = $b.Width / 800.0; $sy = $b.Height / 600.0
  $x0 = [int]($r[0]*$sx); $x1 = [int]($r[2]*$sx)
  $y0 = [int]($r[1]*$sy); $y1 = [int]($r[3]*$sy)
  $nCyan=0; $nBright=0; $n=0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  # Sampled signature of the radar region, for a change-vs-previous-sample measurement.
  $sig = New-Object 'int[]' 256
  for ($y=$y0; $y -lt $y1; $y+=2) {
    for ($x=$x0; $x -lt $x1; $x+=2) {
      if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
      $p = $b.GetPixel($x,$y); $n++
      [void]$set.Add($p.ToArgb())
      $bin = (($p.R -shr 5) -shl 5) -bor (($p.G -shr 5) -shl 2) -bor ($p.B -shr 6)
      if ($bin -lt 256) { $sig[$bin]++ }
      # hard cyan = the radar's un-revealed / offline fill
      if ($p.B -gt 110 -and $p.G -gt 110 -and $p.R -lt 80 -and ([Math]::Abs($p.B-$p.G) -lt 70)) { $nCyan++; continue }
      # 'bright' = clearly brighter than the muddy terrain base, i.e. a possible object blip
      if ((0.299*$p.R + 0.587*$p.G + 0.114*$p.B) -gt 110) { $nBright++ }
    }
  }
  # change vs the previous radar sample (0 on the first sample)
  $chg = -1
  if ($script:prevRadarSig) {
    $sa=0; $sb=0
    foreach ($v in $script:prevRadarSig) { $sa+=$v }
    foreach ($v in $sig) { $sb+=$v }
    if ($sa -gt 0 -and $sb -gt 0) {
      $d=0.0; for ($i=0;$i -lt 256;$i++) { $d += [Math]::Abs($script:prevRadarSig[$i]/$sa - $sig[$i]/$sb) }
      $chg = [Math]::Round(100.0*$d/2, 2)
    }
  }
  $script:prevRadarSig = $sig
  return [pscustomobject]@{
    Cyan   = if ($n) { [Math]::Round(100.0*$nCyan/$n,2) } else { 0 }
    Bright = if ($n) { [Math]::Round(100.0*$nBright/$n,2) } else { 0 }
    Change = $chg
    Colours= $set.Count
  }
}

# Whole-frame stats + a 64-bin colour signature, used to tell UI screens apart.
function Classify-Frame([System.Drawing.Bitmap]$b) {
  $black=0; $n=0; $lum=0.0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $hist = New-Object 'int[]' 64
  for ($y=0; $y -lt $b.Height; $y+=3) {
    for ($x=0; $x -lt $b.Width; $x+=3) {
      $q = $b.GetPixel($x,$y); [void]$set.Add($q.ToArgb())
      $l = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B; $lum += $l
      if ($l -lt 20) { $black++ }
      $bin = (($q.R -shr 6) -shl 4) -bor (($q.G -shr 6) -shl 2) -bor ($q.B -shr 6)
      $hist[$bin]++; $n++
    }
  }
  $bf = if ($n) { 100.0*$black/$n } else { 0 }
  $ml = if ($n) { $lum/$n } else { 0 }
  # world region richness (above the command bar, i.e. not HUD)
  $wset = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y=[int]($b.Height*0.05); $y -lt [int]($b.Height*0.72); $y+=3) {
    for ($x=[int]($b.Width*0.05); $x -lt [int]($b.Width*0.95); $x+=3) { [void]$wset.Add($b.GetPixel($x,$y).ToArgb()) }
  }
  return [pscustomobject]@{
    BlackFrac=[Math]::Round($bf,2); MeanLum=[Math]::Round($ml,1)
    Colours=$set.Count; WorldCols=$wset.Count; Hist=$hist
  }
}
function Hist-Diff($a, $b) {
  $sa=0; $sb=0
  foreach ($v in $a) { $sa+=$v }; foreach ($v in $b) { $sb+=$v }
  if ($sa -eq 0 -or $sb -eq 0) { return 0 }
  $d=0.0; for ($i=0;$i -lt 64;$i++) { $d += [Math]::Abs($a[$i]/$sa - $b[$i]/$sb) }
  return [Math]::Round(100.0*$d/2, 1)
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  $bad = 0
  # Case 1: a rect of pure hard cyan must score 100% cyan, and ZERO bright blips.
  $bit = New-Object System.Drawing.Bitmap(800,600)
  $g = [System.Drawing.Graphics]::FromImage($bit); $g.Clear([System.Drawing.Color]::FromArgb(0,160,170)); $g.Dispose()
  $script:prevRadarSig = $null
  $r1 = Measure-Radar $bit
  if (-not ($r1.Cyan -gt 95 -and $r1.Bright -eq 0)) { $bad++; Log ("SELFTEST FAIL cyan-only: cyan=$($r1.Cyan) bright=$($r1.Bright)") }
  else { Log ("SELFTEST OK  cyan-only radar -> cyan={0}% bright={1}% (expect >95 / 0)" -f $r1.Cyan,$r1.Bright) }

  # Case 2: CHANGE must fire. Add a bright blob and prove the change metric rises.
  $script:prevRadarSig = $null
  $null = Measure-Radar $bit                      # establishes the baseline signature
  $g = [System.Drawing.Graphics]::FromImage($bit); $g.FillRectangle([System.Drawing.Brushes]::White, 40,470,16,16); $g.Dispose()
  $r2 = Measure-Radar $bit
  if (-not ($r2.Change -gt 0.3 -and $r2.Bright -gt 0)) { $bad++; Log ("SELFTEST FAIL change: chg=$($r2.Change) bright=$($r2.Bright)") }
  else { Log ("SELFTEST OK  blob appeared -> change={0}% bright={1}% (expect >0.3 / >0)" -f $r2.Change,$r2.Bright) }

  # Case 3: an IDENTICAL second frame must score ~0% change (no false positives).
  $script:prevRadarSig = $null
  $null = Measure-Radar $bit
  $r3 = Measure-Radar $bit
  if ($r3.Change -gt 0.01) { $bad++; Log ("SELFTEST FAIL stability: identical frame scored change=$($r3.Change)") }
  else { Log ("SELFTEST OK  identical frame -> change={0}% (expect 0)" -f $r3.Change) }

  $bit.Dispose()
  if ($bad -eq 0) { Log 'RESULT: SELFTEST PASS'; exit 0 }
  Log ("RESULT: SELFTEST FAIL ({0})" -f $bad); exit 1
}

# ---------------------------------------------------------------- 1. lease
$fs = $null
$deadline = (Get-Date).AddSeconds($LeaseTimeoutSec)
$waited = 0
while ((Get-Date) -lt $deadline) {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) { try { $fs = [System.IO.File]::Open($lock,'CreateNew','Write','None'); break } catch { } }
  Start-Sleep -Milliseconds 700; $waited += 0.7
  if ([int]$waited % 20 -eq 0) { Log ("  waiting for the game: generals={0} waited={1:N0}s" -f $procs.Count,$waited) }
}
if (-not $fs) { Log 'RESULT: COULD-NOT-DETERMINE (never got the game lease)'; exit 2 }
$msg = [System.Text.Encoding]::ASCII.GetBytes("label=Qa-AiWatch pid=$PID at=$(Get-Date -Format o)")
$fs.Write($msg,0,$msg.Length); $fs.Flush()
Log ("LEASE ACQUIRED after {0:N0}s" -f $waited)

$script:gamePid = 0
try {
  # ---------------- 2. seed
  $sk = Join-Path $ud 'Skirmish.ini'
  Copy-Item $sk ($sk + '.aiwatch-bak') -Force -ErrorAction SilentlyContinue
  $human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $HumanTemplate
  $ai    = 'C{0},-1,{1},-1,-1' -f $AiDifficulty, $AiTemplate
  $slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human,$ai
  $lines = @(
    'Color = -1','FPS = 30',('Map = {0}' -f $Map),('PlayerTemplate = {0}' -f $HumanTemplate),
    ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC={1};O=N;{2}' -f $Map,$Cash,$slots),
    ('StartingCash = {0}' -f $Cash),'SuperweaponRestrict = No','UserName = L_00i_00b_00b_00a_00y_00'
  )
  [System.IO.File]::WriteAllLines($sk, $lines, [System.Text.Encoding]::ASCII)
  Log ("seeded AI slot '{0}' (C{1} = {2} Army) cash={3}" -f $ai,$AiDifficulty,@{E='Easy';M='Medium';H='Hard'}[$AiDifficulty],$Cash)

  $opt = Join-Path $ud 'options.ini'
  if (Test-Path $opt) {
    $txt = Get-Content $opt -Raw
    $new = $txt -replace '(?m)^Resolution\s*=.*$', ("Resolution = {0} {1}" -f $XRes,$YRes)
    if ($new -ne $txt) { Set-Content -Path $opt -Value $new -Encoding ASCII }
  }

  # ---------------- 3. launch
  $shadowCwd = Join-Path $ud 'UkraineMod\cwd'
  $extra = @()
  if (Test-Path (Join-Path $shadowCwd 'Data\Scripts\SkirmishScripts.scb')) { $extra = @('-setCwd', ('"'+$shadowCwd+'"')) }
  else { Log 'WARNING: no shadow .scb - the retail loose .scb will be read' }
  $argv = @('-mod','UkraineMod') + $extra + @('-win','-noaudio','-novideo','-nologo','-noshellmap','-xres',"$XRes",'-yres',"$YRes")
  if ($ExtraArgs) { $argv += ($ExtraArgs -split '\s+' | Where-Object { $_ }) }
  Log ("argv: " + ($argv -join ' '))
  $proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
  $script:gamePid = $proc.Id
  Log ("launched pid={0}" -f $proc.Id)

  # ---------------- 4. resolve window by class (never MainWindowHandle)
  $wnd = $null
  for ($i=0; $i -lt 120; $i++) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED during startup'; break }
    $wnd = Get-GameWindow $script:gamePid
    if ($wnd) { break }
  }
  if (-not $wnd) {
    $dlg = Get-CrashDialog $script:gamePid
    Log ("RESULT: COULD-NOT-DETERMINE (no 'Game Window' appeared). dialog='{0}'" -f $dlg)
    $ci = Join-Path $ud 'ReleaseCrashInfo.txt'
    if (Test-Path $ci) { Get-Content $ci | Select-Object -First 4 | ForEach-Object { Log ("  crash: " + $_) } }
    exit 2
  }
  $hwnd = $wnd.HWND
  Log ("WINDOW pid={0} hwnd={1} class='Game Window' title='{2}'" -f $script:gamePid,$hwnd,$wnd.Title)
  Start-Sleep -Milliseconds 8000

  function Focus {
    $p = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
    if (-not $p) { return $false }
    $h = (Get-GameWindow $script:gamePid)
    if (-not $h) { return $false }
    $h = $h.HWND
    [void][AiW]::ShowWindow($h,9); [void][AiW]::BringWindowToTop($h); [void][AiW]::SetForegroundWindow($h)
    Start-Sleep -Milliseconds 300
    if ([AiW]::GetForegroundWindow() -ne $h) {
      $pt = New-Object AiW+PT; [void][AiW]::ClientToScreen($h,[ref]$pt)
      [void][AiW]::SetCursorPos(($pt.X+40),($pt.Y+300)); Start-Sleep -Milliseconds 200
      [AiW]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 80
      [AiW]::mouse_event(4,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 600
    }
    return ([AiW]::GetForegroundWindow() -eq $h)
  }
  function Click([int]$x,[int]$y) {
    if (-not (Focus)) { Log '  click: could not focus - retrying'; Start-Sleep -Milliseconds 900; if (-not (Focus)) { Log '  click: STILL no focus - dropped'; return $false } }
    $g = Get-GameWindow $script:gamePid
    if (-not $g) { return $false }
    $h = $g.HWND
    $pt = New-Object AiW+PT; [void][AiW]::ClientToScreen($h,[ref]$pt)
    $rc = New-Object AiW+RC; [void][AiW]::GetClientRect($h,[ref]$rc)
    $sx = $pt.X + [int]([double]$x/$XRes*$rc.R)
    $sy = $pt.Y + [int]([double]$y/$YRes*$rc.B)
    [void][AiW]::SetCursorPos($sx,$sy); Start-Sleep -Milliseconds 240
    [AiW]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [AiW]::mouse_event(4,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 250
    Log ("  click({0},{1}) -> screen({2},{3})" -f $x,$y,$sx,$sy)
    return $true
  }
  function Key([int]$vk) {
    if (-not (Focus)) { return }
    [AiW]::keybd_event([byte]$vk,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [AiW]::keybd_event([byte]$vk,0,2,[IntPtr]::Zero); Start-Sleep -Milliseconds 400
  }
  function Sig {
    $g = Get-GameWindow $script:gamePid
    if (-not $g) { return $null }
    $b = Grab $g.HWND
    if (-not $b) { return $null }
    $h = (Classify-Frame $b).Hist
    $b.Dispose()
    return ,$h
  }
  function Nav([int]$x,[int]$y,[string]$what) {
    for ($att=1; $att -le 4; $att++) {
      $before = Sig
      if (-not (Click $x $y)) { Start-Sleep -Milliseconds 1200; continue }
      Start-Sleep -Milliseconds 2200
      $after = Sig
      $delta = Hist-Diff $before $after
      Log ("  nav[{0}] attempt {1} ({2},{3}): screen delta {4}%" -f $what,$att,$x,$y,$delta)
      if ($delta -gt 20.0) { return $true }
      Start-Sleep -Milliseconds 700
    }
    Log ("  nav[{0}]: screen NEVER changed" -f $what)
    return $false
  }

  # ---------------- 5. drive to the match
  Log 'driver: SOLO PLAY (664,134)'
  if (-not (Nav 664 134 'solo-play')) { Log 'RESULT: COULD-NOT-DETERMINE (never left main menu)'; exit 2 }
  Log 'driver: SKIRMISH (664,302)'
  if (-not (Nav 664 302 'skirmish')) { Log 'RESULT: COULD-NOT-DETERMINE (never reached lobby)'; exit 2 }
  Start-Sleep -Milliseconds 2500

  # save the lobby so the AI faction/difficulty claim is checkable afterwards
  $stampTag = ("h{0}-a{1}{2}-{3}" -f $HumanTemplate,$AiDifficulty,$AiTemplate,(Get-Date -Format 'HHmmss'))
  $g0 = Get-GameWindow $script:gamePid
  $lb = Grab $g0.HWND
  if ($lb) { $lb.Save((Join-Path $outDir ("{0}-lobby.png" -f $stampTag)), [System.Drawing.Imaging.ImageFormat]::Png); $lb.Dispose() }
  Log ("lobby frame: {0}-lobby.png  (AI slot must read a Ukraine general)" -f $stampTag)

  Log 'driver: PLAY GAME (183,531)'
  Click 183 531 | Out-Null
  Start-Sleep -Milliseconds 2500

  # ---------------- 6. observe
  $samples = New-Object System.Collections.ArrayList
  $t0 = Get-Date
  $idx = 0
  $firstHome = $true
  while (((Get-Date)-$t0).TotalSeconds -lt $ObserveSeconds) {
    if (-not (Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue)) {
      Log ("PROCESS DIED at t={0:N1}s" -f ((Get-Date)-$t0).TotalSeconds); break
    }
    $g = Get-GameWindow $script:gamePid
    if (-not $g) { Log '  no Game Window (dialog?)'; break }
    $b = Grab $g.HWND
    if ($b) {
      $c = Classify-Frame $b
      $rd = Measure-Radar $b
      $el = [Math]::Round(((Get-Date)-$t0).TotalSeconds,1)
      [void]$samples.Add([pscustomobject]@{ T=$el; Black=$c.BlackFrac; Lum=$c.MeanLum; Colours=$c.Colours; World=$c.WorldCols; Cyan=$rd.Cyan; Bright=$rd.Bright; Change=$rd.Change; RadColours=$rd.Colours })
      Log ("  t={0,6:N1}s black={1,6:N2}% lum={2,6:N1} world={3,6} | radar cyan={4,6}% bright={5,5}% change={6,6}% colours={7}" -f $el,$c.BlackFrac,$c.MeanLum,$c.WorldCols,$rd.Cyan,$rd.Bright,$rd.Change,$rd.Colours)
      if ($idx -eq 0 -or $idx -eq 8) {
        # NOTE: $el is a DOUBLE, so "{1:d3}" throws FormatException. Cast to int first.
        $b.Save((Join-Path $outDir ("{0}-t{1:D3}.png" -f $stampTag,[int]$el)), [System.Drawing.Imaging.ImageFormat]::Png)
      }
      $b.Dispose()
      $idx++
    }
    # keep the camera anchored on OUR base so the radar local view is comparable
    if ($firstHome) { Key 0x24; $firstHome = $false }
    # Optional pan: move the camera toward the AI's start corner and keep a frame per step.
    # player_2 start on Twilight Flame is (460.33,1679.01) vs ours (1733.30,4204.72) - the AI is
    # down and to the left. Arrow keys pan the camera; each press is ~1/8 of the view.
    if ($PanDir -and $PanPresses -gt 0 -and $idx -eq 1) {
      $vk = @{ Left=0x25; Up=0x26; Right=0x27; Down=0x28 }[$PanDir]
      for ($pi=0; $pi -lt $PanPresses; $pi++) {
        Key $vk
        Start-Sleep -Milliseconds 260
        if (($pi % 3) -eq 0) {
          $gp = Get-GameWindow $script:gamePid
          if ($gp) {
            $bp = Grab $gp.HWND
            if ($bp) { $bp.Save((Join-Path $outDir ("{0}-pan{1}.png" -f $stampTag,$pi)), [System.Drawing.Imaging.ImageFormat]::Png); $bp.Dispose() }
          }
        }
      }
      Log ("pan {0} x{1} frames: {2}-pan*.png" -f $PanDir,$PanPresses,$stampTag)
    }
    Start-Sleep -Milliseconds $SampleMs
  }

  # ---------------- 7. end the match on purpose to reach the score screen
  $scoreShots = New-Object System.Collections.ArrayList
  if ($EndMode -eq 'Sell' -and -not $SkipSell) {
    Log 'END: Home (camera anchor only) -> click the Command Center -> verify selection -> sell slot 14'
    Key 0x24
    Start-Sleep -Milliseconds 1200
    # Home only centres the camera; it does NOT select. The start building then sits near
    # client centre. Click it, keep the frame so the selection is checkable, then sell.
    Click 400 235 | Out-Null
    Start-Sleep -Milliseconds 900
    $gs = Get-GameWindow $script:gamePid
    if ($gs) { $bs = Grab $gs.HWND; if ($bs) { $bs.Save((Join-Path $outDir ("{0}-sel.png" -f $stampTag)), [System.Drawing.Imaging.ImageFormat]::Png); $bs.Dispose() } }
    Log 'selected (frame <tag>-sel.png saved); clicking Command_Sell at slot 14 (578,567)'
    Click 578 567 | Out-Null
    Start-Sleep -Milliseconds 2000
    $ga = Get-GameWindow $script:gamePid
    if ($ga) { $ba = Grab $ga.HWND; if ($ba) { $ba.Save((Join-Path $outDir ("{0}-sold.png" -f $stampTag)), [System.Drawing.Imaging.ImageFormat]::Png); $ba.Dispose() } }
  } elseif ($EndMode -eq 'Wait') {
    Log 'END: NOT ending the match - waiting for the AI to win (its victory produces the score screen)'
  }

  # ---------------- 7b. poll for the score / defeat screen and keep frames
  $dl = (Get-Date).AddSeconds($EndPollSec)
  $k = 0
  while ((Get-Date) -lt $dl) {
    if (-not (Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue)) { Log 'PROCESS EXITED while polling for the score screen'; break }
    $g = Get-GameWindow $script:gamePid
    if (-not $g) { Log '  no Game Window while polling for the score screen'; break }
    $b = Grab $g.HWND
    if ($b) {
      $c = Classify-Frame $b
      $tag = ("{0}-post{1:D2}" -f $stampTag,$k)
      $b.Save((Join-Path $outDir ($tag + '.png')), [System.Drawing.Imaging.ImageFormat]::Png)
      [void]$scoreShots.Add([pscustomobject]@{ K=$k; Black=$c.BlackFrac; Lum=$c.MeanLum; Colours=$c.Colours; World=$c.WorldCols })
      Log ("  post{0,2}: black={1,6:N2}% lum={2,6:N1} colours={3,6} world={4,6}  ({5}.png)" -f $k,$c.BlackFrac,$c.MeanLum,$c.Colours,$c.WorldCols,$tag)
      $b.Dispose()
      $k++
    }
    Start-Sleep -Milliseconds 3000
  }

  # ---------------- 8. summary
  Log ''
  $nMatch = @($samples | Where-Object { $_.Black -lt 12 -and $_.Lum -ge 40 -and $_.Lum -le 110 -and $_.World -gt 8500 }).Count
  $span = 0.0
  if ($samples.Count -ge 2) { $span = $samples[$samples.Count-1].T - $samples[0].T }
  Log ("SAMPLES: {0} total, {1} classified live-match, span {2:N1}s" -f $samples.Count,$nMatch,$span)
  if ($samples.Count -gt 0) {
    $cy0 = ($samples | Measure-Object -Property Cyan -Minimum).Minimum
    $cy1 = ($samples | Measure-Object -Property Cyan -Maximum).Maximum
    Log ("RADAR cyan range {0}%..{1}%  (high = radar not yet up / shroud fill)" -f $cy0,$cy1)
    $ch = @($samples | Where-Object { $_.Change -ge 0 } | Select-Object -ExpandProperty Change)
    if ($ch.Count -gt 0) {
      $chMax = ($ch | Measure-Object -Maximum).Maximum
      $chMin = ($ch | Measure-Object -Minimum).Minimum
      $chAvg = [Math]::Round((($ch | Measure-Object -Average).Average),2)
      Log ("RADAR change-vs-previous: min={0}% avg={1}% max={2}%  (a MOVING minimap view; 0 everywhere = static art)" -f $chMin,$chAvg,$chMax)
    }
    $br = @($samples | Select-Object -ExpandProperty Bright)
    Log ("RADAR bright(range 0-100): min={0}% max={1}%" -f ($br|Measure-Object -Minimum).Minimum,($br|Measure-Object -Maximum).Maximum)
  }
  Log ("score-screen candidate frames: " + $scoreShots.Count)
  Log 'NOTE: this log reports numbers only. Whether the AI BUILT anything is read from the'
  Log '      post-match score screen frames saved above; those frames must be looked at.'
}
finally {
  if ($script:gamePid) { Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 1200
  if ($fs) { try { $fs.Dispose() } catch { } }
  Remove-Item $lock -Force -ErrorAction SilentlyContinue
  Log 'lease released'
}
