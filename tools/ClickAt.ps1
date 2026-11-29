# ClickAt.ps1 - click absolute screen coordinates and screenshot.
param(
  [int]$X, [int]$Y,
  [string]$Shot = '',
  [int]$WaitMs = 1500,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class C4 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
}
'@
$p = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if ($p) { [C4]::SetForegroundWindow($p.MainWindowHandle) | Out-Null; Start-Sleep -Milliseconds 250 }
[C4]::SetCursorPos($X, $Y) | Out-Null
Start-Sleep -Milliseconds 250
[C4]::mouse_event([C4]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
Start-Sleep -Milliseconds 120
[C4]::mouse_event([C4]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
"clicked screen ($X,$Y)"
Start-Sleep -Milliseconds $WaitMs
if ($Shot) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $path = Join-Path $OutDir $Shot
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $gfx.Dispose(); $bmp.Dispose()
  "shot: $path"
}
