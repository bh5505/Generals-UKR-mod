# R7-Grab.ps1 - DIAGNOSTIC screenshot only. NOT EVIDENCE. Never cite its output.
#
# WHY: to read a long scrollable dropdown I need many frames a few hundred ms apart. QaCap.ps1 is
# the tool of record but every call costs a launch-free attach + 3 captures + sidecar + index, and
# it refuses static 2D menus. Reading a LIST is not a claim; it is measurement. So this tool grabs
# the client rect with CopyFromScreen, writes under mod\work\qa\scratch\, and stamps the JSON-ish
# name "DIAGNOSTIC". Anything quoted in a report must come from QaCap.ps1, never from here.
#
# It is DPI-aware and asserts the window is a Generals 'Game Window', so it cannot photograph a
# browser. It does NOT assert foreground and does NOT prove freshness - by design.

param([string]$Out = 'grab')

$ErrorActionPreference = 'Stop'

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class R7G {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][R7G]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][R7G]::SetProcessDPIAware() } catch {}
Add-Type -AssemblyName System.Drawing

$procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
if ($procs.Count -eq 0) { Write-Output 'no Generals process'; exit 2 }
$ids = @($procs | ForEach-Object { $_.Id })
$script:h = [IntPtr]::Zero
$cb = [R7G+EnumProc]{
  param($h, $l)
  $p = 0
  [void][R7G]::GetWindowThreadProcessId($h, [ref]$p)
  if ($ids -contains [int]$p) {
    $cn = New-Object System.Text.StringBuilder 128
    [void][R7G]::GetClassName($h, $cn, 128)
    if ($cn.ToString() -eq 'Game Window' -and [R7G]::IsWindowVisible($h)) { $script:h = $h; return $false }
  }
  return $true
}
[void][R7G]::EnumWindows($cb, [IntPtr]::Zero)
if ($script:h -eq [IntPtr]::Zero) { Write-Output 'no visible Generals Game Window'; exit 2 }

$rc = New-Object R7G+RC
[void][R7G]::GetClientRect($script:h, [ref]$rc)
$pt = New-Object R7G+PT
[void][R7G]::ClientToScreen($script:h, [ref]$pt)
$x = $pt.X; $y = $pt.Y; $w = $rc.R; $hgt = $rc.B

$dir = Join-Path $PSScriptRoot '..\mod\work\qa\scratch'
New-Item -ItemType Directory -Force $dir | Out-Null
$path = Join-Path $dir (($Out -replace '[^A-Za-z0-9._-]', '_') + '.DIAGNOSTIC.png')

$bmp = New-Object System.Drawing.Bitmap $w, $hgt
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size $w, $hgt))
$bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
Write-Output ("DIAGNOSTIC (not evidence): {0}  client={1}x{2} at {3},{4}" -f $path, $w, $hgt, $x, $y)
exit 0
