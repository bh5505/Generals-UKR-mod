# G2.ps1 - driver using real screen capture (reliable for D3D) with the game window parked
# fully on-screen at 0,0. Clicks are in 800x600 UI design space.
param(
  [switch]$Park,
  [string]$Keys = '',
  [string]$ClientClick = '',
  [int]$Wait = 1500,
  [string]$Shot = '',
  [int]$WinW = 835, [int]$WinH = 653,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class G8 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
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
  [G8]::ShowWindow($h, 9) | Out-Null
  [G8]::MoveWindow($h, 0, 0, $WinW, $WinH, $true) | Out-Null
  Start-Sleep -Milliseconds 1400
}
[G8]::BringWindowToTop($h) | Out-Null
[G8]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 500

$pt = New-Object G8+P
[G8]::ClientToScreen($h, [ref]$pt) | Out-Null
$rc = New-Object G8+R
[G8]::GetClientRect($h, [ref]$rc) | Out-Null
$cw = $rc.RR; $ch = $rc.B
$sx = $cw / 800.0; $sy = $ch / 600.0
"client ${cw}x${ch} at ($($pt.X),$($pt.Y)) sx=$([math]::Round($sx,3)) sy=$([math]::Round($sy,3))"

$vkNames = @{ 'esc'=0x1B; 'enter'=0x0D; 'space'=0x20; 'down'=0x28; 'up'=0x26; 'left'=0x25; 'right'=0x27; 'tab'=0x09 }
foreach ($k in ($(if ($Keys) { $Keys -split ',' } else { @() }))) {
  $kk = $k.Trim().ToLower()
  $vk = if ($vkNames.ContainsKey($kk)) { $vkNames[$kk] } elseif ($kk -match '^0x') { [Convert]::ToInt32($kk,16) } else { [int]$kk }
  [G8]::keybd_event([byte]$vk, 0, [G8]::KEYDOWN, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
  [G8]::keybd_event([byte]$vk, 0, [G8]::KEYUP, [IntPtr]::Zero)
  "key 0x{0:X2}" -f $vk; Start-Sleep -Milliseconds 800
}

foreach ($pair in ($(if ($ClientClick) { $ClientClick -split ';' } else { @() }))) {
  if ($pair -notmatch '^\s*(\d+)\s*,\s*(\d+)\s*$') { continue }
  $dx = [int]$matches[1]; $dy = [int]$matches[2]
  $x = $pt.X + [int]($dx * $sx); $y = $pt.Y + [int]($dy * $sy)
  [G8]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 300
  [G8]::mouse_event([G8]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 130
  [G8]::mouse_event([G8]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  "click design($dx,$dy) -> ($x,$y)"; Start-Sleep -Milliseconds 1600
}

Start-Sleep -Milliseconds $Wait
if ($Shot) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $gfx.Dispose()
  # crop to the game window region
  $rect = New-Object System.Drawing.Rectangle($pt.X, $pt.Y, $cw, $ch)
  $crop = $bmp.Clone($rect, $bmp.PixelFormat)
  $bmp.Dispose()
  $path = Join-Path $OutDir $Shot
  $crop.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $crop.Dispose()
  "shot $path ($cw x $ch)"
}
