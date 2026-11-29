# GStep.ps1 - robust game driver: positions the window at a known spot, clicks in CLIENT
# coordinates (scaled from the 800x600 UI design space), captures via PrintWindow.
param(
  [switch]$Park,                 # move window to 0,0 at boot
  [string]$Keys = '',
  [string]$ClientClick = '',     # "x,y;x,y" in 800x600 DESIGN space
  [int]$Wait = 1500,
  [string]$Shot = '',
  [int]$ResW = 800, [int]$ResH = 600,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class G7 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X,Y; }
  public const uint LEFTDOWN=0x0002, LEFTUP=0x0004, KEYDOWN=0, KEYUP=2;
}
'@
$p = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $p) { 'NO GAME WINDOW'; exit 1 }
$h = $p.MainWindowHandle

if ($Park) {
  [G7]::ShowWindow($h, 9) | Out-Null
  # window rect = client + borders; park so the CLIENT starts at 0,0
  [G7]::MoveWindow($h, -8, -31, 819 + 16, 614 + 39, $true) | Out-Null
  Start-Sleep -Milliseconds 900
}
[G7]::BringWindowToTop($h) | Out-Null
[G7]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 400

$pt = New-Object G7+P
[G7]::ClientToScreen($h, [ref]$pt) | Out-Null
$rc = New-Object G7+R
[G7]::GetClientRect($h, [ref]$rc) | Out-Null
$cw = $rc.RR; $ch = $rc.B
$sx = $cw / [double]$ResW; $sy = $ch / [double]$ResH
"client ${cw}x${ch} at ($($pt.X),$($pt.Y))  scaleX=$([math]::Round($sx,3)) scaleY=$([math]::Round($sy,3))"

$vkNames = @{ 'esc'=0x1B; 'enter'=0x0D; 'space'=0x20; 'down'=0x28; 'up'=0x26; 'left'=0x25; 'right'=0x27; 'tab'=0x09 }
foreach ($k in ($(if ($Keys) { $Keys -split ',' } else { @() }))) {
  $kk = $k.Trim().ToLower()
  $vk = if ($vkNames.ContainsKey($kk)) { $vkNames[$kk] } elseif ($kk -match '^0x') { [Convert]::ToInt32($kk,16) } else { [int]$kk }
  [G7]::keybd_event([byte]$vk, 0, [G7]::KEYDOWN, [IntPtr]::Zero); Start-Sleep -Milliseconds 90
  [G7]::keybd_event([byte]$vk, 0, [G7]::KEYUP, [IntPtr]::Zero)
  "key 0x{0:X2}" -f $vk; Start-Sleep -Milliseconds 700
}

foreach ($pair in ($(if ($ClientClick) { $ClientClick -split ';' } else { @() }))) {
  if ($pair -notmatch '^\s*(\d+)\s*,\s*(\d+)\s*$') { continue }
  $dx = [int]$matches[1]; $dy = [int]$matches[2]
  $x = $pt.X + [int]($dx * $sx); $y = $pt.Y + [int]($dy * $sy)
  [G7]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 280
  [G7]::mouse_event([G7]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 120
  [G7]::mouse_event([G7]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  "click design($dx,$dy) -> screen($x,$y)"; Start-Sleep -Milliseconds 1500
}

Start-Sleep -Milliseconds $Wait
if ($Shot) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc(); [G7]::PrintWindow($h, $hdc, 0) | Out-Null; $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $path = Join-Path $OutDir $Shot
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  "shot $path"
}
