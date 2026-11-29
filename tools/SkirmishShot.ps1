# SkirmishShot.ps1 - launch the mod, reach the main menu, start a Ukraine skirmish via the UI
# (using the preset Skirmish.ini), then capture the player's own base.
#
# This is the reliable route for a STRUCTURE screenshot: on a normal skirmish map the camera
# starts centred on the player's Command Center, whereas the AllBuildings test map runs a
# scripted camera you cannot move.
#
# All UI coordinates are in the game's 800x600 design space (same convention as G2.ps1).
# Every stage is screenshotted so a wrong click is obvious instead of silent.
param(
  [string]$ModName = 'UkraineMod',
  [int]$LeaseTimeoutSec = 900,
  [int]$Frames = 8,
  [double]$EverySec = 2.0,
  [string]$Tag = 'sk',
  [switch]$DryRun          # stop after reaching the skirmish screen
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class SK {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X,Y; }
  public const uint LEFTDOWN=0x0002, LEFTUP=0x0004;
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

function Get-H([IntPtr]$fallback) {
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($q) { return $q.MainWindowHandle }
  return $fallback
}

function Snap([IntPtr]$h, [string]$name) {
  $h = Get-H $h
  if ($h -eq [IntPtr]::Zero) { return }
  $rc = New-Object SK+R
  [SK]::GetClientRect($h, [ref]$rc) | Out-Null
  if ($rc.RR -le 0) { return }
  $bmp = New-Object System.Drawing.Bitmap($rc.RR, $rc.B)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc(); [SK]::PrintWindow($h, $hdc, 0) | Out-Null; $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  '  shot ' + $name
}

function PressKey([IntPtr]$h, [int]$vk, [int]$holdMs = 80) {
  $h = Get-H $h
  [SK]::ShowWindow($h, 9) | Out-Null
  [SK]::BringWindowToTop($h) | Out-Null
  [SK]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 250
  [SK]::keybd_event([byte]$vk, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds $holdMs
  [SK]::keybd_event([byte]$vk, 0, 2, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 700
}

function ClickDesign([IntPtr]$h, [int]$dx, [int]$dy) {
  $h = Get-H $h
  [SK]::ShowWindow($h, 9) | Out-Null
  [SK]::BringWindowToTop($h) | Out-Null
  [SK]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 300
  $pt = New-Object SK+P
  [SK]::ClientToScreen($h, [ref]$pt) | Out-Null
  $rc = New-Object SK+R
  [SK]::GetClientRect($h, [ref]$rc) | Out-Null
  $sx = $rc.RR / 800.0; $sy = $rc.B / 600.0
  $x = $pt.X + [int]($dx * $sx); $y = $pt.Y + [int]($dy * $sy)
  [SK]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 300
  [SK]::mouse_event([SK]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 120
  [SK]::mouse_event([SK]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  '  click design({0},{1}) -> ({2},{3})  scale {4:0.###}' -f $dx, $dy, $x, $y, $sx
  Start-Sleep -Milliseconds 1500
}

. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease | Out-Null
'waiting for lease...'
$lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label 'SkirmishShot'
'lease acquired'

try {
  $a = @('-mod', $ModName, '-noaudio', '-novideo', '-nologo', '-noshellmap', '-win')
  'launching: ' + ($a -join ' ')
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"

  $hwnd = [IntPtr]::Zero
  $dl = (Get-Date).AddSeconds(45)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 500
    $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if ($q) { $hwnd = $q.MainWindowHandle; break }
  }
  if ($hwnd -eq [IntPtr]::Zero) { 'NO WINDOW'; exit 2 }
  [SK]::ShowWindow($hwnd, 9) | Out-Null
  [SK]::MoveWindow($hwnd, -8, -31, 835, 692, $true) | Out-Null
  Start-Sleep -Milliseconds 2000

  # skip intros until the main menu appears
  for ($i = 1; $i -le 6; $i++) {
    PressKey $hwnd 0x1B
    Snap $hwnd ('m{0:00}.png' -f $i)
    $hwnd = Get-H $hwnd
    if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { 'process gone during intros'; break }
  }

  # Skirmish button (design space), then the faction panel, then Start
  ClickDesign $hwnd 644 294
  Snap $hwnd 's01-skirmish.png'
  if ($DryRun) { 'dry run: stopping at the skirmish screen'; exit 0 }

  ClickDesign $hwnd 387 124       # faction dropdown
  Snap $hwnd 's02-faction.png'
  ClickDesign $hwnd 181 531       # Start
  Snap $hwnd 's03-starting.png'

  Start-Sleep -Seconds 8
  for ($f = 0; $f -lt $Frames; $f++) {
    if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { 'process gone at frame ' + $f; break }
    $hwnd = Get-H $hwnd
    if ($f -eq 2) { PressKey $hwnd 0x24 }    # HOME: centre on the player's base
    Snap $hwnd ('f{0:00}.png' -f $f)
    Start-Sleep -Milliseconds ([int]($EverySec * 1000))
  }
}
finally {
  Release-GameLease $lease
  'lease released'
}
