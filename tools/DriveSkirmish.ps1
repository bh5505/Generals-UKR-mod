# DriveSkirmish.ps1 - stepwise UI driver: each step screenshots so progress is inspectable.
param(
  [ValidateSet('skirmish','faction','fdrop','start','shot')]
  [string]$Step = 'shot',
  [double]$Scale = 1.4,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class D3 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
}
'@
New-Item -ItemType Directory -Force $OutDir | Out-Null

function G { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }

function ClientOrigin {
  $p = G; if (-not $p) { return $null }
  $pt = New-Object D3+POINT
  $pt.X = 0; $pt.Y = 0
  [D3]::ClientToScreen($p.MainWindowHandle, [ref]$pt) | Out-Null
  return @{ X = $pt.X; Y = $pt.Y; W = $p.MainWindowHandle }
}
function ClickD([double]$dx, [double]$dy) {
  $p = G; if (-not $p) { throw 'no game process' }
  $o = ClientOrigin
  $x = $o.X + [int]($dx * $Scale)
  $y = $o.Y + [int]($dy * $Scale)
  [D3]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
  Start-Sleep -Milliseconds 300
  [D3]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 220
  [D3]::mouse_event([D3]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 120
  [D3]::mouse_event([D3]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  "  click design($dx,$dy) -> screen($x,$y)"
}
function Shot([string]$n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $path = Join-Path $OutDir $n
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $gfx.Dispose(); $bmp.Dispose()
  "  shot: $path"
}

$p = G
if (-not $p) { 'NO GAME PROCESS'; exit 1 }
$o = ClientOrigin
"process=$($p.Id) clientOrigin=($($o.X),$($o.Y)) scale=$Scale"

switch ($Step) {
  'skirmish' { ClickD 644 294; Start-Sleep -Seconds 5; Shot 'k1-skirmish.png' }
  'faction'  { ClickD 387 124; Start-Sleep -Seconds 2; Shot 'k2-faction-drop.png' }
  'fdrop'    { Shot 'k3-drop-now.png' }
  'start'    { ClickD 181 531; Start-Sleep -Seconds 6; Shot 'k4-starting.png' }
  'shot'     { Shot 'k5-now.png' }
}
