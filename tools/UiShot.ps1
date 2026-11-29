# UiShot.ps1 - launch Generals with the mod, wait, and capture the screen so the shell /
# in-game state can actually be inspected. Pure Win32 screenshot (no extra deps).
param(
  [int]$WaitSeconds = 22,
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\uishot.png',
  [switch]$KeepRunning
)
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class W {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
}
'@

if (-not $KeepRunning) { Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }

$proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList @('-mod','UkraineMod','-noshellmap') -WorkingDirectory $g -PassThru
"pid=$($proc.Id) waiting $WaitSeconds s for the shell to render..."
Start-Sleep -Seconds $WaitSeconds

$p = Get-Process Generals -ErrorAction SilentlyContinue
if (-not $p) { 'PROCESS DIED before screenshot'; exit 1 }
$h = $p.MainWindowHandle
"hwnd=$h title='$($p.MainWindowTitle)'"
if ($h -ne 0) { [W]::ShowWindow($h, 9) | Out-Null; [W]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Seconds 2 }

$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$gfx.Dispose(); $bmp.Dispose()
"screenshot: $Out  ($($b.Width)x$($b.Height))"
if (-not $KeepRunning) { Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
