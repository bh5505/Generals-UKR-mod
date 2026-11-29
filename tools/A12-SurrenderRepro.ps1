# A12-SurrenderRepro.ps1 - drive Generals.exe through a match and record EXACTLY what happens when the
# end-of-match path is taken, including the process exit code (which A12-DriveSession.ps1 does not log).
#
# This is a DRIVER, not a verdict machine. It records:
#   - every step, with a screenshot before the fatal action
#   - the moment the process disappears and the exit code
#   - whether any top-level window (error dialog / message box) existed at death
#   - every file the run created or modified in the user data directory
#
# Steps file: one op per line, '#' comments. Ops: click:x,y  keys:a,b  wait:ms  shot:name
param(
  [Parameter(Mandatory=$true)][string]$StepsFile,
  [string]$Mod = 'UkraineMod',
  [int]$XRes = 800,
  [int]$YRes = 600,
  [switch]$Vanilla,
  [string]$Log = 'mod\work\qa\a12-surrender.log'
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
if (Test-Path $Log) { Remove-Item $Log -Force }

Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class SRep {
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
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr p);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  public delegate bool EnumProc(IntPtr h, IntPtr p);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][SRep]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][SRep]::SetProcessDPIAware() } catch {}

$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
$crashInfo = Join-Path $gameDir 'ReleaseCrashInfo.txt'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'

function Log([string]$m) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m)
  Add-Content -Path $Log -Value $line
  Write-Host $line
}
function Get-GameProc { return @(Get-Process Generals -ErrorAction SilentlyContinue | Select-Object -First 1) }

function Get-WindowsOf([int]$procId) {
  $res = @()
  $cb = [SRep+EnumProc]{
    param($h, $p)
    $owner = 0
    [void][SRep]::GetWindowThreadProcessId($h, [ref]$owner)
    if ($owner -eq $procId) {
      $sb = New-Object System.Text.StringBuilder 512
      [void][SRep]::GetWindowText($h, $sb, 512)
      $cn = New-Object System.Text.StringBuilder 256
      [void][SRep]::GetClassName($h, $cn, 256)
      $script:winAcc += [pscustomobject]@{
        Hwnd = $h; Visible = [SRep]::IsWindowVisible($h)
        Class = $cn.ToString(); Title = $sb.ToString()
      }
    }
    return $true
  }
  $script:winAcc = @()
  [void][SRep]::EnumWindows($cb, [IntPtr]::Zero)
  return $script:winAcc
}

function Focus {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  if ($h -eq 0) { return $false }
  [void][SRep]::ShowWindow($h, 9)
  [void][SRep]::BringWindowToTop($h)
  [void][SRep]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 300
  if ([SRep]::GetForegroundWindow() -ne $h) {
    $pt = New-Object SRep+PT
    [void][SRep]::ClientToScreen($h, [ref]$pt)
    [void][SRep]::SetCursorPos(($pt.X + 400), ($pt.Y + 300))
    Start-Sleep -Milliseconds 200
    [SRep]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [SRep]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 600
  }
  return ([SRep]::GetForegroundWindow() -eq $h)
}

function Click([int]$x, [int]$y) {
  if (-not (Focus)) { Log '  click: could not focus'; return }
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  $h = $g.MainWindowHandle
  $pt = New-Object SRep+PT
  [void][SRep]::ClientToScreen($h, [ref]$pt)
  $rc = New-Object SRep+RC
  [void][SRep]::GetClientRect($h, [ref]$rc)
  if ($rc.R -ne 800 -or $rc.B -ne 600) {
    Log ("  click REFUSED: client {0}x{1}, layout fixed at 800x600" -f $rc.R, $rc.B); return
  }
  [void][SRep]::SetCursorPos(($pt.X + $x), ($pt.Y + $y))
  Start-Sleep -Milliseconds 240
  [SRep]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 90
  [SRep]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
  Log ("  click({0},{1}) client={2}x{3}" -f $x, $y, $rc.R, $rc.B)
  Start-Sleep -Milliseconds 1000
}

$Vk = @{ esc=0x1B; enter=0x0D; space=0x20; home=0x24; end=0x23; left=0x25; up=0x26; right=0x27; down=0x28; tab=0x09; pgup=0x21; pgdn=0x22 }
function SendKeys2([string]$spec) {
  if (-not (Focus)) { Log '  keys: could not focus'; return }
  foreach ($k in ($spec -split ',')) {
    $kk = $k.Trim().ToLower()
    if (-not $Vk.ContainsKey($kk)) { continue }
    [SRep]::keybd_event([byte]$Vk[$kk], 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 80
    [SRep]::keybd_event([byte]$Vk[$kk], 0, 2, [IntPtr]::Zero)
    Log ("  key {0}" -f $kk)
    Start-Sleep -Milliseconds 400
  }
}

function Get-FrameSig {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $null }
  $h = $g.MainWindowHandle
  if ($h -eq 0) { return $null }
  $rc = New-Object SRep+RC; [void][SRep]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32 -or $rc.B -lt 32) { return $null }
  $pt = New-Object SRep+PT; [void][SRep]::ClientToScreen($h, [ref]$pt)
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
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

function Compare-Sig($a, $b) {
  if ($null -eq $a -or $null -eq $b) { return 100.0 }
  $d = 0
  for ($i = 0; $i -lt $a.Grid.Length; $i++) {
    if ([Math]::Abs($a.Grid[$i] - $b.Grid[$i]) -gt 8) { $d++ }
  }
  return [Math]::Round(100.0 * $d / $a.Grid.Length, 1)
}

function Test-MenuReady($sig) {
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { return $false }
  $h = $g.MainWindowHandle
  $rc = New-Object SRep+RC; [void][SRep]::GetClientRect($h, [ref]$rc)
  if ($rc.R -lt 32) { return $false }
  $pt = New-Object SRep+PT; [void][SRep]::ClientToScreen($h, [ref]$pt)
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

# Click, then PROVE the screen changed. Blind timing is what sent SKIRMISH to CREDITS once.
function Nav([int]$x, [int]$y) {
  for ($att = 1; $att -le 4; $att++) {
    $before = Get-FrameSig
    if (-not $before) { Log '  nav: no frame'; return }
    if (-not (Test-MenuReady $before)) {
      Log ("  nav: UI not drawn yet (colours={0}), waiting" -f $before.Colours)
      Start-Sleep -Milliseconds 1500
      continue
    }
    Click $x $y
    Start-Sleep -Milliseconds 1600
    $after = Get-FrameSig
    $delta = Compare-Sig $before $after
    Log ("  nav({0},{1}) attempt {2}: delta {3}%" -f $x, $y, $att, $delta)
    if ($delta -gt 1.0) { return }
    Start-Sleep -Milliseconds 1200
  }
  Log ("  nav({0},{1}): screen never changed - click did NOT register" -f $x, $y)
}

function PlainShot([string]$name) {
  if (-not (Focus)) { Log '  shot: no focus' }
  $dir = Join-Path $w 'mod\work\shots\a12'
  New-Item -ItemType Directory -Force $dir | Out-Null
  $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
  if (-not $g) { Log '  shot: process gone'; return }
  $h = $g.MainWindowHandle
  $rc = New-Object SRep+RC; [void][SRep]::GetClientRect($h, [ref]$rc)
  $pt = New-Object SRep+PT; [void][SRep]::ClientToScreen($h, [ref]$pt)
  if ($rc.R -le 0 -or $rc.B -le 0) { Log '  shot: bad rect'; return }
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $gx = [System.Drawing.Graphics]::FromImage($bmp)
  $gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $gx.Dispose()
  $out = Join-Path $dir ($name + '.png')
  $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Log ("  shot {0} ({1}x{2})" -f (Split-Path $out -Leaf), $rc.R, $rc.B)
}

# ---------------- snapshot the user data directory ----------------
function Snap-Ud {
  if (-not (Test-Path $ud)) { return @() }
  return @(Get-ChildItem $ud -Recurse -File -ErrorAction SilentlyContinue |
    ForEach-Object { [pscustomobject]@{ Path = $_.FullName; Len = $_.Length; Ticks = $_.LastWriteTimeUtc.Ticks } })
}
$before = Snap-Ud
Log ("userData files before: {0}" -f $before.Count)
$crashBefore = (Test-Path $crashInfo)
if ($crashBefore) { Log ("ReleaseCrashInfo.txt ALREADY present, {0} bytes" -f (Get-Item $crashInfo).Length) }

# ---------------- lease + launch ----------------
$lock = Join-Path $w 'mod\work\.gamelock'
$fs = $null
for ($i = 0; $i -lt 240; $i++) {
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
$b = [System.Text.Encoding]::ASCII.GetBytes("label=A12-Surrender pid=$PID at=$(Get-Date -Format o)")
$fs.Write($b, 0, $b.Length); $fs.Flush()
Log 'LEASE ACQUIRED'

$foreign = Get-GameProc
if ($foreign) { Log ("evicting foreign pid {0}" -f $foreign.Id); $foreign | Stop-Process -Force -ErrorAction SilentlyContinue }
for ($i = 0; $i -lt 40; $i++) { if ((Get-GameProc).Count -eq 0) { break }; Start-Sleep -Milliseconds 400 }
Start-Sleep -Milliseconds 1200

$argv = @('-win', '-noaudio', '-novideo', '-nologo', '-noshellmap', '-xres', "$XRes", '-yres', "$YRes")
if (-not $Vanilla) { $argv = @('-mod', $Mod) + $argv }

$opt = Join-Path $ud 'options.ini'
if (Test-Path $opt) {
  $txt = Get-Content $opt -Raw
  $new = $txt -replace '(?m)^Resolution\s*=.*$', ("Resolution = {0} {1}" -f $XRes, $YRes)
  if ($new -ne $txt) { Set-Content -Path $opt -Value $new -Encoding ASCII; Log "options.ini Resolution preset to $XRes $YRes" }
}

$p = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$script:gamePid = $p.Id
Log ("launched pid={0} args={1}" -f $p.Id, ($argv -join ' '))

for ($i = 0; $i -lt 120; $i++) {
  Start-Sleep -Milliseconds 500
  if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED during startup'; break }
  $p.Refresh()
  if ($p.MainWindowHandle -ne 0) { break }
}
Start-Sleep -Milliseconds 9000
if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED after settle'; exit 1 }
Log ("WINDOW hwnd={0}" -f $p.MainWindowHandle)

# ---------------- run steps ----------------
$steps = @(Get-Content $StepsFile)
$fatalStep = $null
foreach ($raw in $steps) {
  $s = $raw.Trim()
  if (-not $s -or $s.StartsWith('#')) { continue }
  $i = $s.IndexOf(':')
  if ($i -lt 0) { continue }
  $op = $s.Substring(0, $i).Trim().ToLower()
  $arg = $s.Substring($i + 1).Trim()

  $aliveBefore = [bool](Get-Process -Id $p.Id -ErrorAction SilentlyContinue)
  if (-not $aliveBefore) { Log ("PROCESS ALREADY GONE before step '{0}'" -f $s); $fatalStep = "(before) $s"; break }

  switch ($op) {
    'click' { $xy = $arg -split ','; if ($xy.Count -eq 2) { Log ("STEP {0}" -f $s); Click ([int]$xy[0]) ([int]$xy[1]) } }
    'nav'   { $xy = $arg -split ','; if ($xy.Count -eq 2) { Log ("STEP {0}" -f $s); Nav ([int]$xy[0]) ([int]$xy[1]) } }
    'keys'  { Log ("STEP {0}" -f $s); SendKeys2 $arg }
    'wait'  { Log ("STEP {0}" -f $s); Start-Sleep -Milliseconds ([int]$arg) }
    'size'  {
      $rc = New-Object SRep+RC
      [void][SRep]::GetClientRect($p.MainWindowHandle, [ref]$rc)
      Log ("  client size = {0}x{1}" -f $rc.R, $rc.B)
    }
    'shot'  { Log ("STEP {0}" -f $s); PlainShot $arg }
    default { Log ("  (unknown op '{0}')" -f $op) }
  }

  if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) {
    Log ("*** PROCESS DISAPPEARED DURING STEP '{0}' ***" -f $s)
    $fatalStep = $s
    break
  }
}

# ---------------- observe the death ----------------
$still = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
if ($still) {
  Log 'STILL ALIVE at end of steps (no crash reproduced by this step list)'
  # give it a moment in case the exit is on a timer
  for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)) { Log 'died within 10s of the last step'; $fatalStep = '(after last step)'; break }
  }
}

$exited = $false
try { $exited = $p.HasExited } catch { $exited = $true }
$exitCode = $null
if ($exited) {
  try { $exitCode = $p.ExitCode } catch { $exitCode = 'unavailable' }
  Log ("EXIT detected. ExitCode={0}" -f $exitCode)
} else {
  Log 'PROCESS STILL RUNNING - leaving it up'
}

# windows that belonged to the dead process (an error dialog would appear here)
try {
  $ws = Get-WindowsOf $p.Id
  if ($ws.Count -eq 0) { Log 'no top-level windows owned by the process at exit' }
  foreach ($x in $ws) { Log ("  window class='{0}' visible={1} title='{2}'" -f $x.Class, $x.Visible, $x.Title) }
} catch { Log ("window enumeration failed: {0}" -f $_.Exception.Message) }

# ---------------- side effects ----------------
Log ("ReleaseCrashInfo.txt present now: {0}" -f (Test-Path $crashInfo))
if (Test-Path $crashInfo) { Log ("  size {0}, written {1}" -f (Get-Item $crashInfo).Length, (Get-Item $crashInfo).LastWriteTime) }

$after = Snap-Ud
$beforeMap = @{}
foreach ($f in $before) { $beforeMap[$f.Path] = $f }
Log '--- userData changes ---'
$changed = 0
foreach ($f in $after) {
  $old = $beforeMap[$f.Path]
  if (-not $old) { Log ("  NEW      {0}  ({1} bytes)" -f ($f.Path.Replace($ud, '')), $f.Len); $changed++ }
  elseif ($old.Ticks -ne $f.Ticks -or $old.Len -ne $f.Len) { Log ("  MODIFIED {0}  ({1} -> {2} bytes)" -f ($f.Path.Replace($ud, '')), $old.Len, $f.Len); $changed++ }
}
foreach ($f in $before) { if (-not ($after | Where-Object { $_.Path -eq $f.Path })) { Log ("  DELETED  {0}" -f $f.Path.Replace($ud, '')); $changed++ } }
if ($changed -eq 0) { Log '  (none)' }

Log ("SUMMARY fatalStep='{0}' exitCode='{1}' stillAlive={2} crashFile={3}" -f $fatalStep, $exitCode, (-not $exited), (Test-Path $crashInfo))

# never leave the machine with a stray game when the run is done
if (-not $exited) { Get-Process -Id $p.Id -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Log 'killed the leftover process' }
Remove-Item $lock -Force -ErrorAction SilentlyContinue
