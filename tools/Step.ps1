# Step.ps1 - one controllable action against the live game + reliable window capture.
#   -Keys "esc,esc"      send virtual-key sequence (names or hex)
#   -Click "x,y;x,y"     absolute screen clicks (after forcing the game to the foreground)
#   -Wait 1500           settle time before the capture
#   -Shot name.png       capture via PrintWindow (works regardless of z-order)
param(
  [string]$Keys = '',
  [string]$Click = '',
  [int]$Wait = 1500,
  [string]$Shot = '',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class S6 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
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

function Front {
  [S6]::ShowWindow($h, 5) | Out-Null
  [S6]::BringWindowToTop($h) | Out-Null
  [S6]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 500
}
Front

$vkNames = @{ 'esc'=0x1B; 'enter'=0x0D; 'space'=0x20; 'down'=0x28; 'up'=0x26; 'left'=0x25; 'right'=0x27; 'tab'=0x09 }
if ($Keys) {
  foreach ($k in ($Keys -split ',')) {
    $k = $k.Trim().ToLower()
    $vk = if ($vkNames.ContainsKey($k)) { $vkNames[$k] } elseif ($k -match '^0x') { [Convert]::ToInt32($k, 16) } else { [int]$k }
    [S6]::keybd_event([byte]$vk, 0, [S6]::KEYDOWN, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 90
    [S6]::keybd_event([byte]$vk, 0, [S6]::KEYUP, [IntPtr]::Zero)
    "key 0x{0:X2}" -f $vk
    Start-Sleep -Milliseconds 700
  }
}

if ($Click) {
  $orig = New-Object S6+P
  [S6]::ClientToScreen($h, [ref]$orig) | Out-Null
  foreach ($pair in ($Click -split ';')) {
    if ($pair -notmatch '^\s*(-?\d+)\s*,\s*(-?\d+)\s*$') { continue }
    $x = [int]$matches[1]; $y = [int]$matches[2]
    Front
    [S6]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 260
    [S6]::mouse_event([S6]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    [S6]::mouse_event([S6]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
    "click ($x,$y)"
    Start-Sleep -Milliseconds 1400
  }
}

Start-Sleep -Milliseconds $Wait
if ($Shot) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  $rc = New-Object S6+R
  [S6]::GetClientRect($h, [ref]$rc) | Out-Null
  $w = $rc.RR; $hh = $rc.B
  $bmp = New-Object System.Drawing.Bitmap($w, $hh)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc()
  [S6]::PrintWindow($h, $hdc, 0) | Out-Null
  $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $path = Join-Path $OutDir $Shot
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  "shot $path ($w x $hh)"
}
