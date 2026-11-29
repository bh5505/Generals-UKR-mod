# DriveGame2.ps1 - skip intros, reach the shell, open Skirmish, capture each step.
param([double]$Scale = 1.4, [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots')
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class M2 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004, KEYDOWN = 0, KEYUP = 2;
}
'@
New-Item -ItemType Directory -Force $OutDir | Out-Null
function W { (Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1) }
function Focus { $p = W; if ($p) { [M2]::SetForegroundWindow($p.MainWindowHandle) | Out-Null; Start-Sleep -Milliseconds 250 } }
function Key([int]$vk) {
  Focus
  [M2]::keybd_event([byte]$vk, 0, [M2]::KEYDOWN, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 90
  [M2]::keybd_event([byte]$vk, 0, [M2]::KEYUP, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 150
}
function ClickD([double]$dx, [double]$dy, [double]$s) {
  $p = W; if (-not $p) { throw 'no game' }
  $r = New-Object M2+RECT
  [M2]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
  $x = $r.L + [int](16 * $s) + [int]($dx * $s)
  $y = $r.T + [int](56 * $s) + [int]($dy * $s)
  Focus
  [M2]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 250
  [M2]::mouse_event([M2]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 110
  [M2]::mouse_event([M2]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  "click ($dx,$dy) -> ($x,$y)"
}
function Shot([string]$n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $bmp.Save((Join-Path $OutDir $n), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose(); "shot $n"
}

'--- skipping intro(s) with ESC ---'
for ($i = 0; $i -lt 4; $i++) { Key 0x1B; Start-Sleep -Milliseconds 900 }
Start-Sleep -Seconds 2
Shot 's1-after-esc.png'

'--- click main menu centre to be safe, then Skirmish ---'
ClickD 400 300 $Scale
Start-Sleep -Seconds 2
ClickD 644 294 $Scale
Start-Sleep -Seconds 6
Shot 's2-skirmish.png'
