# QuickProbe.ps1 - launch with -quickstart -map and screenshot without any clicking.
param([string]$Tag='qp',[string]$Map='Maps\BarrenBadlands\BarrenBadlands.map',[string]$ModName='UkraineMod',[int]$WaitSec=25)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class QP {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int cx,int cy,uint flags);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public static readonly IntPtr TOPMOST = new IntPtr(-1);
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease = Wait-GameLease -TimeoutSec 900 -Label "QuickProbe$Tag"
'lease'
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Park { $p=W; if(-not $p){return 0}; $h=$p.MainWindowHandle
  [QP]::ShowWindow($h,9)|Out-Null
  # SWP_NOSIZE=1 SWP_NOMOVE=1 -> only re-order
  [QP]::SetWindowPos($h,[QP]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [QP]::MoveWindow($h,0,0,805,628,$true)|Out-Null
  [QP]::BringWindowToTop($h)|Out-Null; [QP]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 900; return $h }
function Shot([string]$n){ $h=Park; if(-not $h){'no win';return}
  $rc=New-Object QP+RECT;[QP]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object QP+POINT;[QP]::ClientToScreen($h,[ref]$pt)|Out-Null
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp); $gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size); $gx.Dispose()
  $r=New-Object System.Drawing.Rectangle($pt.X,$pt.Y,$rc.R,$rc.B)
  $c=$bmp.Clone($r,$bmp.PixelFormat); $bmp.Dispose()
  $c.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png); $c.Dispose()
  "shot $n ($($rc.R)x$($rc.B))" }
try{
  $a=@('-quickstart','-mod',$ModName,'-map',$Map,'-noaudio','-novideo','-win')
  "args: $($a -join ' ')"
  $p=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($p.Id)"
  $t0=Get-Date
  while(((Get-Date)-$t0).TotalSeconds -lt $WaitSec){
    Start-Sleep -Milliseconds 500
    if(-not (Get-Process -Id $p.Id -ErrorAction SilentlyContinue)){"exited at $([int]((Get-Date)-$t0).TotalSeconds)s";break}
  }
  Shot 'final'
} finally {
  Get-Process Generals -ErrorAction SilentlyContinue | Where-Object {$_.Id -eq $p.Id} | Stop-Process -Force -ErrorAction SilentlyContinue
  Release-GameLease $lease
}
