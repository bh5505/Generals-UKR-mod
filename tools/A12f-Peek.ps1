# A12f-Peek.ps1 - plain driving-aid screenshot of the CURRENT game window (NOT evidence).
# Writes to mod\work\shots\a19\ so QaCap's evidence index stays clean of non-evidence frames.
param([string]$Name = 'peek')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class A12fW {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref PT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] public static extern int GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][A12fW]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][A12fW]::SetProcessDPIAware() } catch {}

$g = Get-Process Generals -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $g) { Write-Host 'NO GAME PROCESS'; exit 2 }
$h = $g.MainWindowHandle
if ($h -eq 0) { Write-Host 'no main window handle'; exit 2 }
[void][A12fW]::ShowWindow($h, 9); [void][A12fW]::BringWindowToTop($h); [void][A12fW]::SetForegroundWindow($h)
Start-Sleep -Milliseconds 600
$rc = New-Object A12fW+RC; [void][A12fW]::GetClientRect($h, [ref]$rc)
$pt = New-Object A12fW+PT; [void][A12fW]::ClientToScreen($h, [ref]$pt)
$bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
$gx = [System.Drawing.Graphics]::FromImage($bmp)
$gx.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
$gx.Dispose()
$dir = 'C:\Users\libby\Default Project\mod\work\shots\a19'
New-Item -ItemType Directory -Force $dir | Out-Null
$out = Join-Path $dir ($Name + '.png')
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ("peek: {0}  client {1}x{2}  pid {3}  responding={4}" -f $out, $rc.R, $rc.B, $g.Id, $g.Responding)

# also list every top-level window this pid owns - a modal error dialog shows up here
$wins = New-Object System.Collections.Generic.List[string]
$cb = [A12fW+EnumProc]{
  param($wh, $lp)
  $p = 0; [void][A12fW]::GetWindowThreadProcessId($wh, [ref]$p)
  if ($p -eq $g.Id -and [A12fW]::IsWindowVisible($wh)) {
    $cn = New-Object System.Text.StringBuilder 256; [void][A12fW]::GetClassName($wh, $cn, 256)
    $tt = New-Object System.Text.StringBuilder 256; [void][A12fW]::GetWindowText($wh, $tt, 256)
    $wins.Add(("hwnd={0} class='{1}' title='{2}'" -f $wh, $cn.ToString(), $tt.ToString()))
  }
  return $true
}
[void][A12fW]::EnumWindows($cb, [IntPtr]::Zero)
Write-Host '--- windows of this pid ---'
$wins | ForEach-Object { '  ' + $_ }
