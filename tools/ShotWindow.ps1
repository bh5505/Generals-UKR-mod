# ShotWindow.ps1 - capture the Generals window directly via PrintWindow (no focus needed,
# works even when the game is behind other windows).
param(
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\shots\win.png',
  [switch]$FullWindow
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class PW {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X,Y; }
}
'@
$p = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $p) { 'NO GAME WINDOW'; exit 1 }
$h = $p.MainWindowHandle
# bring forward, then capture
[PW]::ShowWindow($h, 5) | Out-Null
[PW]::BringWindowToTop($h) | Out-Null
[PW]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 900

$rc = New-Object PW+R
if ($FullWindow) { [PW]::GetWindowRect($h, [ref]$rc) | Out-Null } else { [PW]::GetClientRect($h, [ref]$rc) | Out-Null }
$w = $rc.RR - $rc.L; $hh = $rc.B - $rc.T
if ($w -le 0 -or $hh -le 0) { "bad rect ${w}x${hh}"; exit 1 }

$bmp = New-Object System.Drawing.Bitmap($w, $hh)
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $gfx.GetHdc()
$ok = [PW]::PrintWindow($h, $hdc, 0)
$gfx.ReleaseHdc($hdc)
$gfx.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"PrintWindow=$ok  size=${w}x${hh}  -> $Out"
