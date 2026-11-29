# DriveGame.ps1 - drive the real UI with synthetic mouse/keyboard so a live skirmish can be
# started and inspected WITHOUT a human. Coordinates for MainMenu come from
# Windows\Window\Menus\MainMenu.wnd (800x600 design space) and are scaled to the window.
param(
  [double]$Scale = 1.4,          # window resolution / 800x600 design space
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class M {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
}
'@
New-Item -ItemType Directory -Force $OutDir | Out-Null

function Get-GameWindow {
  $p = Get-Process Generals -ErrorAction SilentlyContinue
  if (-not $p) { return $null }
  return $p | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
}
function Click-Design([double]$dx, [double]$dy, [double]$s) {
  $p = Get-GameWindow
  if (-not $p) { throw 'game not running' }
  $h = $p.MainWindowHandle
  $r = New-Object M+RECT
  [M]::GetWindowRect($h, [ref]$r) | Out-Null
  # client area starts slightly in from the window rect (title bar + borders)
  $originX = $r.L + [int](16 * $s)
  $originY = $r.T + [int](56 * $s)
  $x = $originX + [int]($dx * $s)
  $y = $originY + [int]($dy * $s)
  [M]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 300
  [M]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 250
  [M]::mouse_event([M]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 110
  [M]::mouse_event([M]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  "clicked design ($dx,$dy) -> screen ($x,$y)"
}
function Shot([string]$name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $path = Join-Path $OutDir $name
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $gfx.Dispose(); $bmp.Dispose()
  "shot: $path"
}

$p = Get-GameWindow
if (-not $p) { 'NO GAME RUNNING - launch it first'; exit 1 }
"window: $($p.MainWindowTitle)  hwnd=$($p.MainWindowHandle)"

Shot 'drive-00-start.png'

# Main menu -> Skirmish (button rect 540..748 x 276..312)
Click-Design 644 294 $Scale
Start-Sleep -Seconds 4
Shot 'drive-01-skirmish.png'
