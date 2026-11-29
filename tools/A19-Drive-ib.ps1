# A19-Drive.ps1 - A-19 capture driver. Adapted from tools\A12-DriveSession.ps1 (A-12 owns the
# proven menu-nav, DPI and focus logic); extended with the ops a photo session needs:
#
#   wheel:D          mouse wheel at screen centre (zoom; cursor parked at client centre)
#   ctrl:N           Ctrl+N   -> assign control group N to the current selection
#   group:N          N,N      -> double-tap: select group N and centre the camera on it
#   click:x,y        client-pixel click (800x600 enforced like A-12)
#   nav:x,y          click with screen-change proof (A-12 logic)
#   keys:esc,1,...   plain keys
#   wait:ms
#   shot:name        driving aid (CopyFromScreen, NOT evidence)
#   cap:name         QaCap evidence capture (tool of record)
#   preset:N         rewrite Skirmish.ini for PlayerTemplate N (15..18)
#   find             numeric report: where are the strong blue / yellow subject pixels?
#
# Every 'cap' shells to tools\QaCap.ps1 - so all evidence is QaCap output with sidecars.
param(
  [string]$StepsFile = '',
  [string]$Steps = '',
  [string]$Mod = 'UkraineMod',
  [int]$XRes = 800,
  [int]$YRes = 600,
  [switch]$Attach,
  [string]$Log = 'mod\work\qa\a19-drive.log'
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w

Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class A19W {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,int d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref PT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][A19W]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][A19W]::SetProcessDPIAware() } catch {}
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $Log -Value $line
  Write-Host $line
}
function Get-GameProc { return @(Get-Process Generals -ErrorAction SilentlyContinue | Select-Object -First 1) }

if (-not $Attach) {
  $lock = Join-Path $w 'mod\work\.gamelock'
  $fs = $null
  for ($i = 0; $i -lt 360; $i++) {
    try { $fs = [System.IO.File]::Open($lock, 'CreateNew', 'Write', 'None'); break }
    catch {
      if (Test-Path $lock) {
        $age = (Get-Date) - (Get-Item $lock).LastWriteTime
        if ($age.TotalMinutes -gt 3 -and (Get-GameProc).Count -eq 0) { Remove-Item $lock -Force -ErrorAction SilentlyContinue; continue }
      }
      Start-Sleep -Milliseconds 500
    }
  }
  if (-not $fs) { Log 'FATAL no lease'; exit 2 }
  $b = [System.Text.Encoding]::ASCII.GetBytes("label=A19-Drive pid=$PID at=$(Get-Date -Format o)")
  $fs.Write($b, 0, $b.Length); $fs.Flush()
  Log 'LEASE ACQUIRED'
  $foreign = Get-GameProc
  if ($foreign) { Log ("evicting foreign pid {0}" -f $foreign.Id); $foreign | Stop-Process -Force -ErrorAction SilentlyContinue }
  for ($i = 0; $i -lt 40; $i++) { if ((Get-GameProc).Count -eq 0) { break }; Start-Sleep -Milliseconds 400 }
  Start-Sleep -Milliseconds 1200

  $argv = @('-win', '-noaudio', '-novideo', '-nologo', '-noshellmap', '-xres', "$XRes", '-yres', "$YRes")
  if ($Mod -ne 'vanilla') { $argv = @('-mod', $Mod) + $argv }
  # -setCwd IS LOAD-BEARING. Without it the engine reads the LOOSE RETAIL SkirmishScripts.scb from
  # Program Files (2,272,629 B, 0 Ukraine sides) instead of ours (2,013,170 B), which produces an
  # INSTANT DEFEAT ~4-7 s into the match. Proven 4/4 without vs 3/3 with in QA-INSTANTWIN-002124.md.
  # This driver went the whole 2026-11-29 night without it, so every match it produced ended on the
  # "Tactical Analysis" panel before the camera question could be asked. Mirrors QaCap.ps1 exactly.
  if ($Mod -ne 'vanilla') {
    $shadowCwd = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
    if (Test-Path (Join-Path $shadowCwd 'Data\Scripts\SkirmishScripts.scb')) {
      $argv += @('-setCwd', ('"' + $shadowCwd + '"'))
    } else {
      Log ("WARNING: no shadow .scb at {0} - match WILL instantly defeat (retail script group)" -f $shadowCwd)
    }
  }

  $ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
  $opt = Join-Path $ud 'options.ini'
  if (Test-Path $opt) {
    $txt = Get-Content $opt -Raw
    $new = $txt -replace '(?m)^Resolution\s*=.*$', ("Resolution = {0} {1}" -f $XRes, $YRes)
    if ($new -ne $txt) { Set-Content -Path $opt -Value $new -Encoding ASCII; Log "options.ini Resolution preset to $XRes $YRes" }
  }
  $p = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
  $script:gamePid = $p.Id
  $script:proc = $p
  Log ("launched pid={0} args={1}" -f $p.Id, ($argv -join ' '))
  for ($i = 0; $i -lt 120; $i++) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED during startup'; break }
    if ($p.MainWindowHandle -ne 0) { break }
    $p.Refresh()
  }
  Start-Sleep -Milliseconds 9000
  $p2 = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
  if (-not $p2) { Log 'PROCESS DIED after settle'; exit 1 }
  Log ("WINDOW pid={0} hwnd={1}" -f $p2.Id, $p2.MainWindowHandle)
} else {
  $g = Get-GameProc
  if (-not $g) { Log 'FATAL no game to attach to'; exit 2 }
  $script:gamePid = $g.Id
  Log ("attached to pid={0}" -f $g.Id)
}

$script:VkTable = @{ esc=0x1B; enter=0x0D; space=0x20; home=0x24; end=0x23; left=0x25; up=0x26; right=0x27; down=0x28; tab=0x09; pgup=0x21; pgdn=0x22; del=0x2E }
$DigitVk = @{ '0'=0x30; '1'=0x31; '2'=0x32; '3'=0x33; '4'=0x34; '5'=0x35; '6'=0x36; '7'=0x37; '8'=0x38; '9'=0x39 }

function Focus {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  if ($h -eq 0) { return $false }
  [void][A19W]::ShowWindow($h, 9)
  [void][A19W]::BringWindowToTop($h)
  [void][A19W]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 350
  if ([A19W]::GetForegroundWindow() -ne $h) {
    $pt = New-Object A19W+PT
    [void][A19W]::ClientToScreen($h, [ref]$pt)
    [void][A19W]::SetCursorPos(($pt.X + 40), ($pt.Y + 300))   # park cursor left of the world view, not centre
    Start-Sleep -Milliseconds 250
    [A19W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
    [A19W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 700
    $rc2 = New-Object A19W+RC
    [void][A19W]::GetClientRect($h, [ref]$rc2)
    [void][A19W]::SetCursorPos(($pt.X + [int]($rc2.R / 2)), ($pt.Y + [int]($rc2.B / 2))) # park at world centre
  }
  return ([A19W]::GetForegroundWindow() -eq $h)
}

function Park-Centre {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return }
  $rc = New-Object A19W+RC
  [void][A19W]::GetClientRect($g.MainWindowHandle, [ref]$rc)
  $pt = New-Object A19W+PT
  [void][A19W]::ClientToScreen($g.MainWindowHandle, [ref]$pt)
  [void][A19W]::SetCursorPos(($pt.X + [int]($rc.R / 2)), ($pt.Y + [int]($rc.B / 2)))
  Start-Sleep -Milliseconds 120
}

function Click([int]$x, [int]$y) {
  if (-not (Focus)) { Log '  click: could not focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A19W+PT
  [void][A19W]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object A19W+RC
  [void][A19W]::GetClientRect($h, [ref]$rc)
  $sx = $pt.X + [int]([double]$x / 800.0 * $rc.R)
  $sy = $pt.Y + [int]([double]$y / 600.0 * $rc.B)
  [void][A19W]::SetCursorPos($sx, $sy)
  Start-Sleep -Milliseconds 260
  [A19W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
  [A19W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
  Log ("  click({0},{1}) -> screen({2},{3}) client={4}x{5}" -f $x, $y, $sx, $sy, $rc.R, $rc.B)
  Start-Sleep -Milliseconds 1100
}

function RClick([int]$x, [int]$y) {
  # right-click = ORDER (move/attack). mouse_event 8 = RIGHTDOWN, 16 = RIGHTUP.
  if (-not (Focus)) { Log '  rclick: could not focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A19W+PT
  [void][A19W]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object A19W+RC
  [void][A19W]::GetClientRect($h, [ref]$rc)
  $sx = $pt.X + [int]([double]$x / 800.0 * $rc.R)
  $sy = $pt.Y + [int]([double]$y / 600.0 * $rc.B)
  [void][A19W]::SetCursorPos($sx, $sy)
  Start-Sleep -Milliseconds 260
  [A19W]::mouse_event(8, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
  [A19W]::mouse_event(16, 0, 0, 0, [IntPtr]::Zero)
  Log ("  rclick({0},{1}) -> screen({2},{3})" -f $x, $y, $sx, $sy)
  Start-Sleep -Milliseconds 1100
}

function SendKeys2([string]$spec) {
  if (-not (Focus)) { return }
  foreach ($k in ($spec -split ',')) {
    $kk = $k.Trim().ToLower()
    if ($script:VkTable.ContainsKey($kk)) { $vkc = $script:VkTable[$kk] }
    elseif ($DigitVk.ContainsKey($kk)) { $vkc = $DigitVk[$kk] }
    else { continue }
    [A19W]::keybd_event([byte]$vkc, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 80
    [A19W]::keybd_event([byte]$vkc, 0, 2, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 400
  }
}

function CtrlGroup([string]$d) {
  if (-not (Focus)) { return }
  if (-not $DigitVk.ContainsKey($d)) { return }
  [A19W]::keybd_event(0x11, 0, 0, [IntPtr]::Zero)          # ctrl down
  Start-Sleep -Milliseconds 80
  [A19W]::keybd_event([byte]$DigitVk[$d], 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 80
  [A19W]::keybd_event([byte]$DigitVk[$d], 0, 2, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 80
  [A19W]::keybd_event(0x11, 0, 2, [IntPtr]::Zero)          # ctrl up
  Start-Sleep -Milliseconds 400
  Log ("  ctrl+{0}" -f $d)
}

function GroupJump([string]$d) {
  # double-tap: both presses INLINE (no Focus between them) so the gap is ~150 ms and the
  # engine sees a double-tap: first press selects the group, second press centres the camera.
  if (-not (Focus)) { return }
  if (-not $DigitVk.ContainsKey($d)) { return }
  $vkc = $DigitVk[$d]
  [A19W]::keybd_event([byte]$vkc, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 70
  [A19W]::keybd_event([byte]$vkc, 0, 2, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 150
  [A19W]::keybd_event([byte]$vkc, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 70
  [A19W]::keybd_event([byte]$vkc, 0, 2, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 500
  Log ("  group {0} double-tap (select + centre)" -f $d)
}

function Wheel([int]$delta) {
  if (-not (Focus)) { Log '  wheel: no focus'; return }
  # zoom pivots on the world point under the CURSOR (verified) - park the cursor at the world
  # centre by default so zoom is predictable; use move: first to pivot on a subject.
  Park-Centre
  [A19W]::mouse_event(0x0800, 0, 0, $delta, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 450
}

function Move-Cursor([int]$x, [int]$y) {
  if (-not (Focus)) { Log '  move: no focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A19W+PT
  [void][A19W]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object A19W+RC
  [void][A19W]::GetClientRect($h, [ref]$rc)
  $sx = $pt.X + [int]([double]$x / 800.0 * $rc.R)
  $sy = $pt.Y + [int]([double]$y / 600.0 * $rc.B)
  [void][A19W]::SetCursorPos($sx, $sy)
  Start-Sleep -Milliseconds 200
}

function Drag([string]$arg) {
  # arg = x1,y1,x2,y2 in 800x600 design space; box-select
  $v = $arg -split ','
  if ($v.Count -ne 4) { Log '  drag: bad args'; return }
  if (-not (Focus)) { Log '  drag: no focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A19W+PT
  [void][A19W]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object A19W+RC
  [void][A19W]::GetClientRect($h, [ref]$rc)
  $sx1 = $pt.X + [int]([double]$v[0] / 800.0 * $rc.R); $sy1 = $pt.Y + [int]([double]$v[1] / 600.0 * $rc.B)
  $sx2 = $pt.X + [int]([double]$v[2] / 800.0 * $rc.R); $sy2 = $pt.Y + [int]([double]$v[3] / 600.0 * $rc.B)
  [void][A19W]::SetCursorPos($sx1, $sy1)
  Start-Sleep -Milliseconds 250
  [A19W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 200
  $steps = 12
  for ($i = 1; $i -le $steps; $i++) {
    $mx = [int]($sx1 + ($sx2 - $sx1) * $i / $steps)
    $my = [int]($sy1 + ($sy2 - $sy1) * $i / $steps)
    [void][A19W]::SetCursorPos($mx, $my)
    Start-Sleep -Milliseconds 45
  }
  Start-Sleep -Milliseconds 200
  [A19W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
  Log ("  drag ({0},{1})->({2},{3})" -f $v[0], $v[1], $v[2], $v[3])
  Start-Sleep -Milliseconds 900
}

function Get-FrameSig {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $null }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32 -or $rc.B -lt 32) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $grid = New-Object 'double[]' (24 * 18)
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($gy = 0; $gy -lt 18; $gy++) {
    for ($gx2 = 0; $gx2 -lt 24; $gx2++) {
      $x0 = [int]($gx2 / 24.0 * $rc.R); $x1 = [int](($gx2 + 1) / 24.0 * $rc.R)
      $y0 = [int]($gy / 18.0 * $rc.B); $y1 = [int](($gy + 1) / 18.0 * $rc.B)
      $s = 0.0; $c = 0
      for ($y = $y0; $y -lt $y1; $y += 4) { for ($x = $x0; $x -lt $x1; $x += 4) { $p = $bmp.GetPixel($x, $y); $s += (0.299*$p.R + 0.587*$p.G + 0.114*$p.B); $c++ } }
      $grid[$gy * 24 + $gx2] = if ($c) { $s / $c } else { 0 }
    }
  }
  for ($y = 0; $y -lt $rc.B; $y += 11) { for ($x = 0; $x -lt $rc.R; $x += 11) { [void]$set.Add($bmp.GetPixel($x, $y).ToArgb()) } }
  $bmp.Dispose()
  return @{ Grid = $grid; Colours = $set.Count }
}

function Test-MenuReady($sig) {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32) { return $false }
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $bright = 0; $n = 0
  for ($y = [int]($rc.B * 0.08); $y -lt [int]($rc.B * 0.75); $y += 5) {
    for ($x = [int]($rc.R * 0.66); $x -lt [int]($rc.R * 0.99); $x += 5) {
      $p = $bmp.GetPixel($x, $y)
      $l = 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
      if ($l -gt 100) { $bright++ }
      $n++
    }
  }
  $bmp.Dispose()
  $pct = if ($n) { 100.0 * $bright / $n } else { 0 }
  return ($pct -gt 2.0)
}

function Compare-Sig($a, $b) {
  if ($null -eq $a -or $null -eq $b) { return 100.0 }
  $d = 0
  for ($i = 0; $i -lt $a.Grid.Length; $i++) {
    if ([Math]::Abs($a.Grid[$i] - $b.Grid[$i]) -gt 8) { $d++ }
  }
  return [Math]::Round(100.0 * $d / $a.Grid.Length, 1)
}

function Nav([int]$x, [int]$y) {
  for ($att = 1; $att -le 3; $att++) {
    $before = Get-FrameSig
    if (-not $before) { Log '  nav: no frame'; return }
    if (-not (Test-MenuReady $before)) {
      Log ("  nav: menu not drawn yet, waiting for the button column")
      Start-Sleep -Milliseconds 1500
      continue
    }
    Click $x $y
    Start-Sleep -Milliseconds 1500
    $after = Get-FrameSig
    $delta = Compare-Sig $before $after
    Log ("  nav({0},{1}) attempt {2}: screen delta {3}%" -f $x, $y, $att, $delta)
    if ($delta -gt 20.0) { return }
    if ($att -lt 3) { Start-Sleep -Milliseconds 1000 }
  }
  Log ("  nav({0},{1}): screen never changed" -f $x, $y)
}

function PlainShot([string]$name) {
  if (-not (Focus)) { Log '  shot: no focus'; return }
  $dir = Join-Path $w 'mod\work\shots\a19'
  New-Item -ItemType Directory -Force $dir | Out-Null
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $out = Join-Path $dir ($name + '.png')
  $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Log ("  shot: {0} ({1}x{2})" -f $out, $rc.R, $rc.B)
}

function Test-WaitMatch([int]$TimeoutMs) {
  # poll until the match is actually playing: the bottom command bar is drawn (dark strip) and
  # the world region is rich in colours. Ported from the concurrent agent's waitmatch usage.
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $deadline = (Get-Date).AddMilliseconds($TimeoutMs)
  $poll = 0
  while ((Get-Date) -lt $deadline) {
    $poll++
    $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
    $gx = [System.Drawing.Graphics]::FromImage($bmp)
    $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
    $gx.Dispose()
    # bar darkness: bottom 15% mean luminance
    $bl = 0.0; $bn = 0
    for ($y = [int]($rc.B * 0.86); $y -lt $rc.B; $y += 4) {
      for ($x = [int]($rc.R * 0.3); $x -lt [int]($rc.R * 0.7); $x += 6) {
        $q = $bmp.GetPixel($x, $y); $bl += (0.299*$q.R + 0.587*$q.G + 0.114*$q.B); $bn++
      }
    }
    $barLum = if ($bn) { $bl / $bn } else { 255 }
    # world colour richness: distinct sampled colours above y 80%
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = 0; $y -lt [int]($rc.B * 0.80); $y += 6) {
      for ($x = 0; $x -lt $rc.R; $x += 6) { [void]$set.Add($bmp.GetPixel($x, $y).ToArgb()) }
    }
    $bmp.Dispose()
    $ready = ($barLum -lt 60) -and ($set.Count -gt 1200)
    Log ("  waitmatch poll {0}: barLum={1:N0} colours={2} -> {3}" -f $poll, $barLum, $set.Count, $(if ($ready) { 'READY' } else { 'wait' }))
    if ($ready) { return $true }
    Start-Sleep -Milliseconds 1500
  }
  Log '  waitmatch: TIMEOUT'
  return $false
}

function Find-Subject {
  # numeric scan: report the centroid and extent of strongly-blue and strongly-yellow pixels
  # in the WORLD view. Region scales to the live client: the command bar occupies the bottom
  # ~17% of the client height at any resolution (100/600 at 800x600, verified 165/960 at
  # 1280x960), so the world scan is y < H*0.82, full width.
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $maxY = [int]($rc.B * 0.82); $maxX = $rc.R - 2
  $br=0;$bg=0;$bb=0;$bn=0; $yr=0;$yg=0;$yb=0;$yn=0
  $bminx=9999;$bmaxx=-1;$bminy=9999;$bmaxy=-1; $yminx=9999;$ymaxx=-1;$yminy=9999;$ymaxy=-1
  for ($y = 0; $y -lt $maxY; $y += 2) {
    for ($x = 0; $x -lt $maxX; $x += 2) {
      $p = $bmp.GetPixel($x, $y)
      if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) {
        $br+=$p.R;$bg+=$p.G;$bb+=$p.B;$bn++
        if ($x -lt $bminx){$bminx=$x}; if ($x -gt $bmaxx){$bmaxx=$x}
        if ($y -lt $bminy){$bminy=$y}; if ($y -gt $bmaxy){$bmaxy=$y}
      }
      if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) {
        $yr+=$p.R;$yg+=$p.G;$yb+=$p.B;$yn++
        if ($x -lt $yminx){$yminx=$x}; if ($x -gt $ymaxx){$ymaxx=$x}
        if ($y -lt $yminy){$yminy=$y}; if ($y -gt $ymaxy){$ymaxy=$y}
      }
    }
  }
  $bmp.Dispose()
  $bcent = if ($bn) { '{0},{1}' -f [int]($br/$bn), [int]($bg/$bn) } else { '-' }
  $ycent = if ($yn) { '{0},{1}' -f [int]($yr/$yn), [int]($yg/$yn) } else { '-' }
  $bcx = if ($bn) { [int](($bminx+$bmaxx)/2) } else { -1 }; $bcy = if ($bn) { [int](($bminy+$bmaxy)/2) } else { -1 }
  $ycx = if ($yn) { [int](($yminx+$ymaxx)/2) } else { -1 }; $ycy = if ($yn) { [int](($yminy+$ymaxy)/2) } else { -1 }
  Log ("  find blue n={0} centroid={1} bbox=({2},{3})..({4},{5}) centre=({6},{7})" -f $bn, $bcent, $bminx, $bminy, $bmaxx, $bmaxy, $bcx, $bcy)
  Log ("  find yell n={0} centroid={1} bbox=({2},{3})..({4},{5}) centre=({6},{7})" -f $yn, $ycent, $yminx, $yminy, $ymaxx, $ymaxy, $ycx, $ycy)
}

function Find-Diff([string]$baseName) {
  # numeric diff: what changed since the named shot? Reports the biggest change blob in the
  # world view (excludes the HUD money/clock strip and the command bar). Used to locate a
  # freshly spawned unit next to a building of known position.
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $cur = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($cur)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $cur.Size)
  $gx.Dispose()
  $base = Join-Path $w ("mod\work\shots\a19\" + $baseName + '.png')
  if (-not (Test-Path $base)) { Log ("  diff: no base shot {0}" -f $baseName); $cur.Dispose(); return }
  $img = [System.Drawing.Image]::FromFile($base)
  $old = New-Object System.Drawing.Bitmap($img); $img.Dispose()
  if ($old.Width -ne $cur.Width -or $old.Height -ne $cur.Height) { Log '  diff: size mismatch'; $old.Dispose(); $cur.Dispose(); return }
  $maxY = [int]($cur.Height * 0.80); $yTop = [int]($cur.Height * 0.08)
  $cw = 80; $chh = 80
  $cols = [int]([Math]::Ceiling($cur.Width / $cw)); $rowsN = [int]([Math]::Ceiling($cur.Height / $chh))
  $cellCount = New-Object 'int[]' ($cols * $rowsN)
  for ($y = $yTop; $y -lt $maxY; $y += 2) {
    for ($x = 1; $x -lt $cur.Width - 2; $x += 2) {
      $p = $cur.GetPixel($x, $y); $q = $old.GetPixel($x, $y)
      if (([Math]::Abs($p.R-$q.R) + [Math]::Abs($p.G-$q.G) + [Math]::Abs($p.B-$q.B)) -gt 90) {
        $cx = [int]($x / $cw); $cy = [int]($y / $chh)
        $cellCount[$cy * $cols + $cx]++
      }
    }
  }
  $old.Dispose(); $cur.Dispose()
  $tops = @()
  for ($k = 0; $k -lt 3; $k++) {
    $best = -1; $bi = -1
    for ($i = 0; $i -lt $cellCount.Count; $i++) { if ($cellCount[$i] -gt $best) { $best = $cellCount[$i]; $bi = $i } }
    if ($bi -lt 0 -or $best -lt 8) { break }
    $ccx = ($bi % $cols) * $cw + [int]($cw / 2); $ccy = [int]($bi / $cols) * $chh + [int]($chh / 2)
    $tops += ("({0},{1})n={2}" -f $ccx, $ccy, $best)
    $cellCount[$bi] = 0
  }
  if ($tops.Count -gt 0) { Log ("  diff vs {0}: top cells {1}" -f $baseName, ($tops -join ' ')) }
  else { Log ("  diff vs {0}: no change" -f $baseName) }
}

function Find-MinimapBlob([switch]$doClick) {
  # scan the minimap region (bottom-left) for the faction-coloured cluster and report/click it.
  # The minimap is a linear map->screen transform, so clicking the cluster centroid centres
  # the camera on the cluster (precision ~1 minimap px = ~5 screen px at deep zoom).
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return }
  $h = $g.MainWindowHandle
  $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A19W+PT; [void][A19W]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  # minimap occupies roughly the left 12% of the bottom 20% of the client
  $mx0 = [int]($rc.R * 0.005); $mx1 = [int]($rc.R * 0.125)
  $my0 = [int]($rc.B * 0.795); $my1 = [int]($rc.B * 0.955)
  $sx=0;$sy=0;$n=0
  for ($y = $my0; $y -lt $my1; $y += 2) {
    for ($x = $mx0; $x -lt $mx1; $x += 2) {
      $q = $bmp.GetPixel($x, $y)
      $hit = $false
      if ($q.B -gt 90 -and $q.B -gt $q.R + 40 -and $q.B -gt $q.G + 20) { $hit = $true }
      if (-not $hit -and $q.R -gt 140 -and $q.G -gt 110 -and $q.B -lt 90 -and $q.R -gt $q.B + 80) { $hit = $true }
      if ($hit) { $sx += $x; $sy += $y; $n++ }
    }
  }
  $bmp.Dispose()
  if ($n -lt 6) { Log '  mmfind: no cluster on minimap'; return }
  $cx = [int]($sx / $n); $cy = [int]($sy / $n)
  $dx = [int]($cx / $rc.R * 800.0); $dy = [int]($cy / $rc.B * 600.0)
  Log ("  mmfind: cluster n={0} phys=({1},{2}) design=({3},{4})" -f $n, $cx, $cy, $dx, $dy)
  if ($doClick) { Click $dx $dy }
}

function Cap([string]$arg, [switch]$Static) {
  Log ("  cap: {0}" -f $arg)
  $extra = @()
  if ($Static) { $extra += '-AllowStatic' }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap-nokey.ps1') -Shot $arg -Tag evidence -State $arg -Interactive @extra 2>&1 |
    ForEach-Object { $s = "$_"; if ($s -match 'RESULT|stats |fresh |shot :|state:|BLOCK|warn ') { Log ("    " + $s) } }
}

# ---------- run steps ----------
if ($StepsFile) {
  if (-not (Test-Path $StepsFile)) { Log "FATAL no steps file $StepsFile"; exit 2 }
  $Steps = (Get-Content $StepsFile) -join "`n"
}
$stepList = @($Steps -split "`n")
foreach ($raw in $stepList) {
  $s = $raw.Trim()
  if (-not $s -or $s.StartsWith('#')) { continue }
  $i = $s.IndexOf(':')
  if ($i -lt 0) { $op = $s.ToLower(); $arg = '' }
  else {
    $op = $s.Substring(0, $i).Trim().ToLower()
    $arg = $s.Substring($i + 1).Trim()
  }
  switch ($op) {
    'click'  { $xy = $arg -split ','; if ($xy.Count -eq 2) { Click ([int]$xy[0]) ([int]$xy[1]) } }
    'move'   { $xy = $arg -split ','; if ($xy.Count -eq 2) { Move-Cursor ([int]$xy[0]) ([int]$xy[1]) } }
    'drag'   { Drag $arg }
    'rclick' { $xy = $arg -split ','; if ($xy.Count -eq 2) { RClick ([int]$xy[0]) ([int]$xy[1]) } }
    'nav'    { $xy = $arg -split ','; if ($xy.Count -eq 2) { Nav ([int]$xy[0]) ([int]$xy[1]) } }
    'keys'   { SendKeys2 $arg }
    'ctrl'   { CtrlGroup $arg }
    'group'  { GroupJump $arg }
    'wheel'  { Wheel ([int]$arg) }
    'wait'   { Start-Sleep -Milliseconds ([int]$arg) }
    'waitmatch' { if (-not (Test-WaitMatch ([int]$arg))) { Log '  waitmatch FAILED - continuing anyway' } }
    'shot'   { PlainShot $arg }
    'find'   { Find-Subject }
    'diff'   { Find-Diff $arg }
    'mmfind' { if ($arg -eq 'click') { Find-MinimapBlob -doClick } else { Find-MinimapBlob } }
    'size'   {
      $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      if ($g) { $rc = New-Object A19W+RC; [void][A19W]::GetClientRect($g.MainWindowHandle, [ref]$rc); Log ("  client size = {0}x{1}" -f $rc.R, $rc.B) }
    }
    'preset' {
      $idx = [int]$arg
      $ud2 = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
      $sk = Join-Path $ud2 'Skirmish.ini'
      $map = 'maps\alpine assault\alpine assault.map'
      $lines = @(
        'Color = -1',
        'FPS = 30',
        ('Map = {0}' -f $map),
        ('PlayerTemplate = {0}' -f $idx),
        ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=90050140;C=100;SR=0;SC=10000;O=N;S=HLibbay,0,0,TT,{1},-1,-1,-1,1:CM,-1,-1,-1,-1:O:O:O:O:O:O:;' -f $map, $idx),
        'StartingCash = 10000',
        'SuperweaponRestrict = No',
        'UserName = L_00i_00b_00b_00a_00y_00'
      )
      [System.IO.File]::WriteAllLines($sk, $lines, [System.Text.Encoding]::ASCII)
      Log ("  preset Skirmish.ini PlayerTemplate={0}" -f $idx)
    }
    'cap'    { Cap $arg }
    'capstatic' { Cap $arg -Static }
    default  { Log ("  (unknown op '{0}')" -f $op) }
  }
  $alive = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $alive) { Log "GAME DIED during step '$s'"; break }
}
$still = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
Log ("END alive=" + [bool]$still)
