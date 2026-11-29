# AbsClick.ps1 - click ABSOLUTE screen coordinates and screenshot the full screen.
# Use when window/client geometry is unreliable (other agents move windows).
param(
  [string]$Tag='ac',
  [string[]]$Clicks=@(),          # e.g. "818,203"
  [int]$AfterClickWaitMs=2500,
  [switch]$NoRaise,
  [string]$ModName=''
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class AC {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Raise {
  $p=W; if(-not $p){return}
  $h=$p.MainWindowHandle
  [AC]::ShowWindow($h,9)|Out-Null
  [AC]::SetWindowPos($h,[AC]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [AC]::BringWindowToTop($h)|Out-Null
  [AC]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 600
}
function Shot([string]$n){
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $bmp.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  "shot $n"
}
if(-not $NoRaise){ Raise }
$i=0
foreach($c in $Clicks){
  $i++
  if($c -notmatch '^\s*(-?\d+)\s*,\s*(-?\d+)\s*$'){ continue }
  $x=[int]$matches[1]; $y=[int]$matches[2]
  Raise
  [AC]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 350
  [AC]::mouse_event(0x0002,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 130
  [AC]::mouse_event(0x0004,0,0,0,[IntPtr]::Zero)
  "clicked ($x,$y)"
  Start-Sleep -Milliseconds $AfterClickWaitMs
  Shot ("c{0:00}" -f $i)
}
