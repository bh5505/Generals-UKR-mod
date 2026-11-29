# A12-DriveSession.ps1 - ONE long-lived PowerShell process that launches, drives and captures.
#
# WHY: every separate QaCap.ps1 / powershell invocation left a window in which the game died
# (no crash file -> it is the exit path, not an INI parse failure; BOOT-BUG.md section 4 pins the
# same class of self-exit). Driving everything from a single process, with the game kept in the
# foreground and captured immediately after each state change, removes that window.
#
# It does NOT invent a capture path: it shells out to tools\QaCap.ps1 for every frame, so the
# captures remain tool-of-record output. This script only replaces the *driver*.
#
# Steps are ':=' separated so commas survive.
#   click:x,y          client-pixel click
#   keys:home          comma key list
#   wait:ms
#   cap:name           QaCap capture (Tag=evidence)
#   capstatic:name     QaCap capture with -AllowStatic (menus are legitimately static here)
#   shot:name          plain screenshot to mod\work\shots\a12 (driving aid, NOT evidence)
param(
  [string]$Steps = '',
  [string]$StepsFile = '',
  [string]$Mod = 'UkraineMod',
  [int]$XRes = 800,
  [int]$YRes = 600,
  [switch]$Vanilla,
  [switch]$Attach,
  [switch]$Interactive,
  [switch]$AnyRes,
  [int]$LeaseLoops = 1200,
  [string]$Log = 'mod\work\qa\a12-drive.log'
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$script:AnyRes = [bool]$AnyRes

# DPI awareness MUST be set before any GDI/user32 measurement, or the client rect is reported
# 25% small (640x480 instead of 800x600 on this 125%-scaled 1920x1080 display) and every
# coordinate computed from it is wrong. This is capture-protocol defect #3.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class A12W {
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
try { [void][A12W]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][A12W]::SetProcessDPIAware() } catch {}
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $Log -Value $line
  Write-Host $line
}

function Get-GameProc {
  return @(Get-Process Generals -ErrorAction SilentlyContinue | Select-Object -First 1)
}

# Exit code is the discriminator between "the engine chose to exit" (0 / small) and
# "somebody else killed us" (-1 / 0xFFFFFFFF from TerminateProcess).
function Report-Death {
  if (-not $script:proc) { return }
  $script:proc.Refresh()
  if (-not $script:proc.HasExited) { return }
  $code = $null
  try { $code = $script:proc.ExitCode } catch { }
  Log ("DEATH pid={0} ExitCode={1}  (0 = engine exited cleanly, -1/0xC0000005 = killed or crashed)" -f $script:gamePid, $code)
  $crash = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'
  Log ("  crashFile=" + (Test-Path $crash))
}

# ---------- launch ----------
if (-not $Attach) {
  $lock = Join-Path $w 'mod\work\.gamelock'
  $fs = $null
  for ($i = 0; $i -lt $LeaseLoops; $i++) {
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
  $b = [System.Text.Encoding]::ASCII.GetBytes("label=A12-Drive pid=$PID at=$(Get-Date -Format o)")
  $fs.Write($b, 0, $b.Length); $fs.Flush()
  Log 'LEASE ACQUIRED'

  $foreign = Get-GameProc
  if ($foreign) { Log ("evicting foreign pid {0}" -f $foreign.Id); $foreign | Stop-Process -Force -ErrorAction SilentlyContinue }
  for ($i = 0; $i -lt 40; $i++) { if ((Get-GameProc).Count -eq 0) { break }; Start-Sleep -Milliseconds 400 }
  Start-Sleep -Milliseconds 1200

  $argv = @('-win', '-noaudio', '-novideo', '-nologo', '-noshellmap', '-xres', "$XRes", '-yres', "$YRes")
  if (-not $Vanilla) { $argv = @('-mod', $Mod) + $argv }

  # Write the resolution BEFORE the launch: -xres/-yres alone were observed to be clamped
  # (640x480 on a 1920x1080 desktop), and a wrong client size silently misroutes every click
  # because the UI is laid out in a fixed 800x600 logical space.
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

  # wait for OUR window
  for ($i = 0; $i -lt 120; $i++) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED during startup'; & powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -List; break }
    if ($p.MainWindowHandle -ne 0) { break }
    $p.Refresh()
  }
  Start-Sleep -Milliseconds 9000
  $p2 = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
  if (-not $p2) { Log 'PROCESS DIED after settle'; exit 1 }
  Log ("WINDOW pid={0} hwnd={1}" -f $p2.Id, $p2.MainWindowHandle)

  # The engine clamps -xres/-yres to the desktop on this install (observed 640x480 and
  # 1400x1050 despite pinning). Write the size we want so the NEXT launch is deterministic,
  # and report the size we actually got so coordinates can be scaled.
  $ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
  $opt = Join-Path $ud 'options.ini'
  if (Test-Path $opt) {
    $txt = Get-Content $opt -Raw
    $new = $txt -replace '(?m)^Resolution\s*=.*$', ("Resolution = {0} {1}" -f $XRes, $YRes)
    if ($new -ne $txt) { Set-Content -Path $opt -Value $new -Encoding ASCII; Log "options.ini pinned to $XRes $YRes for next launch" }
  }
} else {
  $g = Get-GameProc
  if (-not $g) { Log 'FATAL no game to attach to'; exit 2 }
  $script:gamePid = $g.Id
  Log ("attached to pid={0}" -f $g.Id)
}

# ---------- helpers (A12W, DPI awareness and assemblies are set at the top of the file) ----------

$Vk = @{ esc=0x1B; enter=0x0D; space=0x20; home=0x24; end=0x23; left=0x25; up=0x26; right=0x27; down=0x28; tab=0x09; pgup=0x21; pgdn=0x22 }

function Focus {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  if ($h -eq 0) { return $false }
  [void][A12W]::ShowWindow($h, 9)
  [void][A12W]::BringWindowToTop($h)
  [void][A12W]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 350
  if ([A12W]::GetForegroundWindow() -ne $h) {
    # synthetic click inside the client: treated as user intent, defeats the foreground lock
    $pt = New-Object A12W+PT
    [void][A12W]::ClientToScreen($h, [ref]$pt)
    $rcF = New-Object A12W+RC
    [void][A12W]::GetClientRect($h, [ref]$rcF)
    $scF = $rcF.R / 800.0
    if ($scF -lt 1.0) { $scF = 1.0 }
    [void][A12W]::SetCursorPos(($pt.X + [int](400 * $scF)), ($pt.Y + [int](300 * $scF)))
    Start-Sleep -Milliseconds 250
    [A12W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
    [A12W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 700
  }
  return ([A12W]::GetForegroundWindow() -eq $h)
}

function Get-UIScale {
  # client width / 800 design width; the engine scales BOTH UI and mouse handling by this
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return 1.0 }
  $rc = New-Object A12W+RC
  [void][A12W]::GetClientRect($g.MainWindowHandle, [ref]$rc)
  if ($rc.R -lt 400) { return 1.0 }
  return ($rc.R / 800.0)
}

function Click([int]$x, [int]$y) {
  if (-not (Focus)) { Log '  click: could not focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A12W+PT
  [void][A12W]::ClientToScreen($h, [ref]$pt)
  # Steps files are written in 800x600 design space. At 800x600 the click is raw; at other
  # 4:3 clients the engine scales UI AND input by clientW/800 (verified at 1280x960,
  # 2026-11-27: menu buttons land on design*1.6). -AnyRes lifts the 800x600-only guard.
  $rc = New-Object A12W+RC
  [void][A12W]::GetClientRect($h, [ref]$rc)
  $cw = $rc.R; $ch = $rc.B
  $sc = 1.0
  if ($cw -ne 800 -or $ch -ne 600) {
    if (-not $script:AnyRes) {
      Log ("  click REFUSED: client is {0}x{1}, layout is fixed 800x600 (a click here would be wrong)" -f $cw, $ch)
      return
    }
    $sc = $cw / 800.0
  }
  $sx = $pt.X + [int]([Math]::Round($x * $sc)); $sy = $pt.Y + [int]([Math]::Round($y * $sc))
  [void][A12W]::SetCursorPos($sx, $sy)
  Start-Sleep -Milliseconds 220
  # nudge the cursor 2px and back: some in-match handlers only re-evaluate the cursor on a
  # fresh WM_MOUSEMOVE after the placement ghost re-snaps
  [void][A12W]::SetCursorPos($sx + 2, $sy); Start-Sleep -Milliseconds 90
  [void][A12W]::SetCursorPos($sx, $sy); Start-Sleep -Milliseconds 260
  [A12W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 160
  [A12W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
  Log ("  click({0},{1}) -> screen({2},{3}) client={4}x{5} sc={6}" -f $x, $y, $sx, $sy, $cw, $ch, [Math]::Round($sc, 2))
  Start-Sleep -Milliseconds 1100
}

function SendKeys2([string]$spec) {  if (-not (Focus)) { return }
  foreach ($k in ($spec -split ',')) {
    $kk = $k.Trim().ToLower()
    if (-not $Vk.ContainsKey($kk)) { continue }
    [A12W]::keybd_event([byte]$Vk[$kk], 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 80
    [A12W]::keybd_event([byte]$Vk[$kk], 0, 2, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 400
  }
}

function Wheel([int]$delta) {
  if (-not (Focus)) { Log '  wheel: no focus'; return }
  # MOUSEEVENTF_WHEEL = 0x0800; positive delta = scroll up (away from user)
  [A12W]::mouse_event(0x0800, 0, 0, $delta, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 450
}

function Drag([string]$arg) {
  # arg = "x1,y1,x2,y2" in 800x600 design space
  $v = $arg -split ','
  if ($v.Count -ne 4) { Log '  drag: bad args'; return }
  if (-not (Focus)) { Log '  drag: no focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object A12W+PT
  [void][A12W]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object A12W+RC
  [void][A12W]::GetClientRect($h, [ref]$rc)
  $cw = $rc.R; $ch = $rc.B
  if ($cw -le 0) { $cw = 800 }; if ($ch -le 0) { $ch = 600 }
  $sx1 = $pt.X + [int]([double]$v[0] / 800.0 * $cw); $sy1 = $pt.Y + [int]([double]$v[1] / 600.0 * $ch)
  $sx2 = $pt.X + [int]([double]$v[2] / 800.0 * $cw); $sy2 = $pt.Y + [int]([double]$v[3] / 600.0 * $ch)
  [void][A12W]::SetCursorPos($sx1, $sy1)
  Start-Sleep -Milliseconds 250
  [A12W]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero)   # left down
  Start-Sleep -Milliseconds 200
  # move in steps so the UI sees a drag, not a teleport
  $steps = 12
  for ($i = 1; $i -le $steps; $i++) {
    $mx = [int]($sx1 + ($sx2 - $sx1) * $i / $steps)
    $my = [int]($sy1 + ($sy2 - $sy1) * $i / $steps)
    [void][A12W]::SetCursorPos($mx, $my)
    Start-Sleep -Milliseconds 45
  }
  Start-Sleep -Milliseconds 200
  [A12W]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)   # left up
  Log ("  drag ({0},{1})->({2},{3})" -f $v[0], $v[1], $v[2], $v[3])
  Start-Sleep -Milliseconds 900
}

function Get-FrameSig {
  # Cheap in-process fingerprint of the client, used to prove a click actually changed the screen.
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $null }
  $h = $g.MainWindowHandle
  $rc = New-Object A12W+RC; [void][A12W]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32 -or $rc.B -lt 32) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  # 24x18 luminance grid + distinct-colour sample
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
  # With -noshellmap the shell backdrop is near-black, so a low colour count does NOT mean
  # "still loading" (measured: 123 colours for a fully drawn menu, 3159 once QaCap's own DPI
  # rect is used). What distinguishes "drawn" from "still loading" is BRIGHT pixels existing at
  # all in the right-hand button column, which is what we are about to click.
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  $rc = New-Object A12W+RC; [void][A12W]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32) { return $false }
  $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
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

function Compare-Sig($a, $b) {  if ($null -eq $a -or $null -eq $b) { return 100.0 }
  $d = 0
  for ($i = 0; $i -lt $a.Grid.Length; $i++) {
    if ([Math]::Abs($a.Grid[$i] - $b.Grid[$i]) -gt 8) { $d++ }
  }
  return [Math]::Round(100.0 * $d / $a.Grid.Length, 1)
}

function Nav([int]$x, [int]$y) {
  # Click, then PROVE the screen changed. Blind timing is what sent SKIRMISH to CREDITS.
  for ($att = 1; $att -le 3; $att++) {
    $before = Get-FrameSig
    if (-not $before) { Log '  nav: no frame'; return }
    if (-not (Test-MenuReady $before)) {
      Log ("  nav: menu not drawn yet (colours={0}), waiting for the button column" -f $before.Colours)
      Start-Sleep -Milliseconds 1500
      continue
    }
    Click $x $y
    Start-Sleep -Milliseconds 1500
    $after = Get-FrameSig
    $delta = Compare-Sig $before $after
    Log ("  nav({0},{1}) attempt {2}: screen delta {3}%" -f $x, $y, $att, $delta)
    # A real menu transition is 70-100%. Anything under 20% is a hover/tooltip, i.e. the click
    # did NOT register - accepting that is how SKIRMISH ended up clicking CREDITS.
    if ($delta -gt 20.0) { return }
    if ($att -lt 3) { Start-Sleep -Milliseconds 1000 }
  }
  Log ("  nav({0},{1}): screen never changed - click did NOT register" -f $x, $y)
}

function PlainShot([string]$name) {
  if (-not (Focus)) { Log '  shot: no focus'; return }
  $dir = Join-Path $w 'mod\work\shots\a12'
  New-Item -ItemType Directory -Force $dir | Out-Null
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $rc = New-Object A12W+RC; [void][A12W]::GetClientRect($h, [ref]$rc)
  $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $out = Join-Path $dir ($name + '.png')
  $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Log ("  shot: {0} ({1}x{2})" -f $out, $rc.R, $rc.B)
}

# ---------- run steps ----------
if ($StepsFile) {
  if (-not (Test-Path $StepsFile)) { Log "FATAL no steps file $StepsFile"; exit 2 }
  $all = (Get-Content $StepsFile) -join "`n"
  $Steps = $all
}
# Steps are ONE PER LINE in a steps file (safest: commas and colons inside args survive).
# On the command line, ';' separates steps.
if ($StepsFile) { $stepList = @($Steps -split "`n") } else { $stepList = @($Steps -split ';') }
foreach ($raw in $stepList) {
  $s = $raw.Trim()
  if (-not $s) { continue }
  if ($s.StartsWith('#')) { continue }
  $i = $s.IndexOf(':')
  if ($i -lt 0) { continue }
  $op = $s.Substring(0, $i).Trim().ToLower()
  $arg = $s.Substring($i + 1).Trim()
  switch ($op) {
    'click' {
      $xy = $arg -split ','
      if ($xy.Count -eq 2) { Click ([int]$xy[0]) ([int]$xy[1]) }
    }
    'nav' {
      $xy = $arg -split ','
      if ($xy.Count -eq 2) { Nav ([int]$xy[0]) ([int]$xy[1]) }
    }
    'sig' {
      $s = Get-FrameSig
      if ($s) { Log ("  sig colours={0}" -f $s.Colours) } else { Log '  sig: none' }
    }
    'waitmatch' {
      # poll the client until the in-match control bar is up (grid 1300..3200 bright cells,
      # minimap present). Calibrated on known frames (A19-StateMetric.ps1). Timeout ms in arg.
      $dl = (Get-Date).AddMilliseconds([int]$arg)
      $ready = $false
      $script:wmHits = 0
      while ((Get-Date) -lt $dl) {
        $alive = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
        if (-not $alive) { Log '  waitmatch: game died'; break }
        $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
        $h = $g.MainWindowHandle
        $rc = New-Object A12W+RC; [void][A12W]::GetClientRect($h, [ref]$rc)
        if ($rc.R -ge 700 -and $rc.B -ge 500) {
          $sc = $rc.R / 800.0
          $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
          $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
          $gx = [System.Drawing.Graphics]::FromImage($bmp)
          $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
          $gx.Dispose()
          $grid = 0; $mini = 0; $n = 0
          for ($y = 490; $y -lt 595; $y += 2) { for ($x = 200; $x -lt 610; $x += 2) { $c = $bmp.GetPixel([int]($x * $sc), [int]($y * $sc)); if ((0.299*$c.R + 0.587*$c.G + 0.114*$c.B) -gt 55) { $grid++ } ; $n++ } }
          for ($y = 430; $y -lt 600; $y += 3) { for ($x = 5; $x -lt 185; $x += 3) { $c = $bmp.GetPixel([int]($x * $sc), [int]($y * $sc)); if ((0.299*$c.R + 0.587*$c.G + 0.114*$c.B) -gt 55) { $mini++ } } }
          $bmp.Dispose()
          if ($grid -ge 1300 -and $grid -le 3200 -and $mini -ge 250) {
            # require the signature on THREE consecutive polls ~2s apart (a transient
            # lobby/load frame passes through this band once; the real bar persists)
            $script:wmHits = $(if ($null -eq $script:wmHits) { 1 } else { $script:wmHits + 1 })
            if ($script:wmHits -ge 3) { $ready = $true; Log ('  waitmatch: READY grid={0} mini={1} (poll {2})' -f $grid, $mini, $script:wmHits); break }
          } else {
            $script:wmHits = 0
          }
        }
        Start-Sleep -Milliseconds 1400
      }
      if (-not $ready) { Log '  waitmatch: TIMED OUT (continuing anyway - verify the next shot)' }
    }
    'keys'   { SendKeys2 $arg }
    'ctrl'    {
      # hold Ctrl and press the digit (assign control group)
      if (-not (Focus)) { Log '  ctrl: no focus'; break }
      [A12W]::keybd_event(0x11, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
      [A12W]::keybd_event([byte][char]$arg, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
      [A12W]::keybd_event([byte][char]$arg, 0, 2, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
      [A12W]::keybd_event(0x11, 0, 2, [IntPtr]::Zero)
      Log ('  ctrl+' + $arg)
      Start-Sleep -Milliseconds 500
    }
    'group'   {
      # double-tap the group digit: select the group and centre the camera on it
      if (-not (Focus)) { Log '  group: no focus'; break }
      [A12W]::keybd_event([byte][char]$arg, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 70
      [A12W]::keybd_event([byte][char]$arg, 0, 2, [IntPtr]::Zero); Start-Sleep -Milliseconds 180
      [A12W]::keybd_event([byte][char]$arg, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 70
      [A12W]::keybd_event([byte][char]$arg, 0, 2, [IntPtr]::Zero)
      Log ('  group ' + $arg + ' double-tap (select + centre)')
      Start-Sleep -Milliseconds 1200
    }
    'wheel'  { Wheel ([int]$arg) }
    'move'   {
      # park the cursor at a design-space point WITHOUT clicking (for deterministic zoom)
      if (-not (Focus)) { Log '  move: no focus'; break }
      $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      $h = $g.MainWindowHandle
      $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
      $sc = Get-UIScale
      $xy = $arg -split ','
      [void][A12W]::SetCursorPos($pt.X + [int]([Math]::Round([int]$xy[0] * $sc)), $pt.Y + [int]([Math]::Round([int]$xy[1] * $sc)))
      Log ("  move({0},{1}) sc={2}" -f $xy[0], $xy[1], [Math]::Round($sc, 2))
      Start-Sleep -Milliseconds 300
    }
    'sinput' {
      # atomic SendInput click at a design point - fallback for the flaky mouse_event path
      if (-not (Focus)) { Log '  sinput: no focus'; break }
      if (-not ('A19SI.Native' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace A19SI {
  [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Explicit)] public struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public ulong pad; }
  [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public INPUTUNION u; }
  public static class Native {
    [DllImport("user32.dll", SetLastError=true)] public static extern uint SendInput(uint n, INPUT[] inputs, int size);
    public const uint MOVE_ABSOLUTE = 0x8000; public const uint VIRTUALDESK = 0x4000;
    public const uint LEFTDOWN = 0x0002; public const uint LEFTUP = 0x0004;
    public static INPUT MoveEvent(int x, int y) {
      INPUT i = new INPUT(); i.type = 0;
      i.u.mi.dx = x * 65535 / 1919; i.u.mi.dy = y * 65535 / 1079; i.u.mi.dwFlags = MOVE_ABSOLUTE | VIRTUALDESK;
      return i;
    }
    public static INPUT ButtonEvent(uint flags) { INPUT i = new INPUT(); i.type = 0; i.u.mi.dwFlags = flags; return i; }
  }
}
'@
      }
      $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      $h = $g.MainWindowHandle
      $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
      $sc = Get-UIScale
      $xy = $arg -split ','
      $sx = $pt.X + [int]([Math]::Round([int]$xy[0] * $sc)); $sy = $pt.Y + [int]([Math]::Round([int]$xy[1] * $sc))
      $sz = [System.Runtime.InteropServices.Marshal]::SizeOf([type]'A19SI.INPUT')
      $arr = New-Object 'A19SI.INPUT[]' 2
      $arr[0] = [A19SI.Native]::MoveEvent($sx, $sy)
      $arr[1] = [A19SI.Native]::ButtonEvent([A19SI.Native]::LEFTDOWN)
      [void][A19SI.Native]::SendInput(2, $arr, $sz)
      Start-Sleep -Milliseconds 160
      $arr2 = New-Object 'A19SI.INPUT[]' 1
      $arr2[0] = [A19SI.Native]::ButtonEvent([A19SI.Native]::LEFTUP)
      [void][A19SI.Native]::SendInput(1, $arr2, $sz)
      Log ("  sinput({0},{1}) -> screen({2},{3})" -f $xy[0], $xy[1], $sx, $sy)
      Start-Sleep -Milliseconds 900
    }
    'rclick' {
      # right-click at a design point (move/attack order; also cancels placement mode)
      if (-not (Focus)) { Log '  rclick: no focus'; break }
      $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      $h = $g.MainWindowHandle
      $pt = New-Object A12W+PT; [void][A12W]::ClientToScreen($h, [ref]$pt)
      $sc = Get-UIScale
      $xy = $arg -split ','
      [void][A12W]::SetCursorPos($pt.X + [int]([Math]::Round([int]$xy[0] * $sc)), $pt.Y + [int]([Math]::Round([int]$xy[1] * $sc)))
      Start-Sleep -Milliseconds 260
      [A12W]::mouse_event(8, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
      [A12W]::mouse_event(16, 0, 0, 0, [IntPtr]::Zero)
      Log ("  rclick({0},{1}) sc={2}" -f $xy[0], $xy[1], [Math]::Round($sc, 2))
      Start-Sleep -Milliseconds 900
    }
    'drag'   { Drag $arg }
    'preset' {
      # rewrite Skirmish.ini so slot 1 uses the given PlayerTemplate index (15..18 = our four).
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
    'size'   {
      $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      if ($g) {
        $rc = New-Object A12W+RC
        [void][A12W]::GetClientRect($g.MainWindowHandle, [ref]$rc)
        Log ("  client size = {0}x{1}" -f $rc.R, $rc.B)
      }
    }
    'wait'   { Start-Sleep -Milliseconds ([int]$arg) }
    'shot'   { PlainShot $arg }
    'cap' {
      Log ("  cap: {0}" -f $arg)
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap.ps1') -Shot $arg -Tag evidence -State $arg -Interactive 2>&1 | ForEach-Object { Log ("    " + $_) }
    }
    'capstatic' {
      Log ("  capstatic: {0}" -f $arg)
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\QaCap.ps1') -Shot $arg -Tag evidence -State $arg -Interactive -AllowStatic 2>&1 | ForEach-Object { Log ("    " + $_) }
    }
    default { Log ("  (unknown op '{0}')" -f $op) }
  }
  $alive = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $alive) { Report-Death; Log "GAME DIED during step '$s'"; break }
}

$still = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
Log ("END alive=" + [bool]$still)
