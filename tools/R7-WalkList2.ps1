# R7-WalkList2.ps1 - single-process list walker. Reopens the combo, then per step:
#   grab -> click scroll arrow -> repeat. Stitches a labelled strip of the popup interior.
#
# Diagnostic only: frames come from CopyFromScreen under scratch\ and MUST NOT be cited as
# evidence. The purpose is to READ A LIST (measurement), not to prove a render.
param(
  [int]$Steps = 34,
  [int]$ArrowX = 478,
  [int]$ArrowY = 216,
  [int]$ReopenX = 480,
  [int]$ReopenY = 124,
  [int]$CropX = 262,
  [int]$CropY = 116,
  [int]$CropW = 200,
  [int]$CropH = 112,
  [int]$StepDelay = 420,
  [switch]$NoReopen,
  [switch]$Up
)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
Set-Location $root
Add-Type -AssemblyName System.Drawing

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class RW {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  public static readonly IntPtr TOPMOST = new IntPtr(-1);
  public static readonly IntPtr NOTOPMOST = new IntPtr(-2);
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
  public const uint SWP_NOSIZE = 0x0001, SWP_NOMOVE = 0x0002, SWP_SHOWWINDOW = 0x0040;
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][RW]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][RW]::SetProcessDPIAware() } catch {}

function Find-Win {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) { return $null }
  $ids = @($procs | ForEach-Object { $_.Id })
  $script:hw = [IntPtr]::Zero
  $cb = [RW+EnumProc]{
    param($h, $l)
    $p = 0
    [void][RW]::GetWindowThreadProcessId($h, [ref]$p)
    if ($ids -contains [int]$p) {
      $cn = New-Object System.Text.StringBuilder 128
      [void][RW]::GetClassName($h, $cn, 128)
      if ($cn.ToString() -eq 'Game Window' -and [RW]::IsWindowVisible($h)) { $script:hw = $h; return $false }
    }
    return $true
  }
  [void][RW]::EnumWindows($cb, [IntPtr]::Zero)
  if ($script:hw -eq [IntPtr]::Zero) { return $null }
  $rc = New-Object RW+RC; [void][RW]::GetClientRect($script:hw, [ref]$rc)
  $pt = New-Object RW+PT; [void][RW]::ClientToScreen($script:hw, [ref]$pt)
  return [pscustomobject]@{ H = $script:hw; OX = $pt.X; OY = $pt.Y; CW = $rc.R; CH = $rc.B }
}

function Ensure-Focus($w) {
  [void][RW]::ShowWindow($w.H, 5)
  [void][RW]::SetWindowPos($w.H, [RW]::TOPMOST, 0, 0, 0, 0, ([RW]::SWP_NOSIZE -bor [RW]::SWP_NOMOVE -bor [RW]::SWP_SHOWWINDOW))
  [void][RW]::BringWindowToTop($w.H)
  [void][RW]::SetForegroundWindow($w.H)
  Start-Sleep -Milliseconds 350
  if ([RW]::GetForegroundWindow() -ne $w.H) {
    [void][RW]::SetCursorPos(($w.OX + 40), ($w.OY + 300)); Start-Sleep -Milliseconds 220
    [RW]::mouse_event([RW]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [RW]::mouse_event([RW]::LEFTUP, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 650
  }
  $ok = ([RW]::GetForegroundWindow() -eq $w.H)
  [void][RW]::SetWindowPos($w.H, [RW]::NOTOPMOST, 0, 0, 0, 0, ([RW]::SWP_NOSIZE -bor [RW]::SWP_NOMOVE))
  return $ok
}

function Click($w, [int]$cx, [int]$cy) {
  $sx = $w.OX + [int]([double]$cx / 800.0 * $w.CW)
  $sy = $w.OY + [int]([double]$cy / 600.0 * $w.CH)
  [void][RW]::SetCursorPos($sx, $sy); Start-Sleep -Milliseconds 230
  [RW]::mouse_event([RW]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
  [RW]::mouse_event([RW]::LEFTUP, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 650
}

function Grab($w, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap $w.CW, $w.CH
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($w.OX, $w.OY, 0, 0, (New-Object System.Drawing.Size $w.CW, $w.CH))
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}

$scratch = Join-Path $root 'mod\work\qa\scratch'
New-Item -ItemType Directory -Force $scratch | Out-Null
Get-ChildItem $scratch -Filter 'w2-*' -ErrorAction SilentlyContinue | Remove-Item -Force

$w = Find-Win
if (-not $w) { Write-Output 'no visible Generals Game Window'; exit 2 }
if (-not (Ensure-Focus $w)) { Write-Output 'REFUSED: cannot assert foreground'; exit 1 }

if (-not $NoReopen) {
  Click $w $ReopenX $ReopenY
  Start-Sleep -Milliseconds 2000
}

$files = @()
for ($i = 0; $i -lt $Steps; $i++) {
  $p = Join-Path $scratch ('w2-{0:D2}.png' -f $i)
  Grab $w $p
  $files += $p
  if (-not (Ensure-Focus $w)) { Write-Output ("STOP step {0}: lost foreground" -f $i); break }
  Click $w $ArrowX $ArrowY
  Start-Sleep -Milliseconds $StepDelay
}

$stripPath = Join-Path $scratch 'w2-strip.png'
$total = New-Object System.Drawing.Bitmap $CropW, ($CropH * $files.Count)
$g = [System.Drawing.Graphics]::FromImage($total)
$g.Clear([System.Drawing.Color]::Black)
$font = New-Object System.Drawing.Font 'Consolas', 8
for ($i = 0; $i -lt $files.Count; $i++) {
  $b = [System.Drawing.Bitmap]::FromFile($files[$i])
  $rect = New-Object System.Drawing.Rectangle $CropX, $CropY, $CropW, $CropH
  $c = $b.Clone($rect, $b.PixelFormat)
  $g.DrawImage($c, 0, ($i * $CropH))
  $g.DrawString(('{0:D2}' -f $i), $font, [System.Drawing.Brushes]::Yellow, 1, ($i * $CropH) + 1)
  $c.Dispose(); $b.Dispose()
}
$g.Dispose()
$total.Save($stripPath, [System.Drawing.Imaging.ImageFormat]::Png)
$total.Dispose()
Write-Output ("steps={0} strip={1} bytes={2}" -f $files.Count, $stripPath, (Get-Item $stripPath).Length)
exit 0
