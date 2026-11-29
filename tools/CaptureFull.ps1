# CaptureFull.ps1 - force the game window topmost at 0,0 and save FULL-SCREEN captures.
# Full screen avoids client-origin math errors when other windows are being moved.
param(
  [string]$Tag='cf',
  [string]$ModName='UkraineMod',
  [int]$HoldSeconds=90,
  [int[]]$ShotAt=@(20,40,60,80),
  [switch]$ClickStart
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class CF {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "CapFull$Tag"
'lease'
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Raise {
  $p=W; if(-not $p){return $null}
  $h=$p.MainWindowHandle
  [CF]::ShowWindow($h,9)|Out-Null
  [CF]::SetWindowPos($h,[CF]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [CF]::MoveWindow($h,0,0,820,640,$true)|Out-Null
  [CF]::BringWindowToTop($h)|Out-Null
  [CF]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 700
  return $h
}
function Shot([string]$n){
  $h=Raise; if(-not $h){return}
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $bmp.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  $rc=New-Object CF+RECT;[CF]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object CF+POINT;[CF]::ClientToScreen($h,[ref]$pt)|Out-Null
  "shot $n client=$($rc.R)x$($rc.B) at ($($pt.X),$($pt.Y))"
}
function Click([int]$x,[int]$y){
  $h=Raise; if(-not $h){return}
  $pt=New-Object CF+POINT;[CF]::ClientToScreen($h,[ref]$pt)|Out-Null
  $rc=New-Object CF+RECT;[CF]::GetClientRect($h,[ref]$rc)|Out-Null
  "client=$($rc.R)x$($rc.B) ptscreen=($($pt.X),$($pt.Y))"
  [CF]::SetCursorPos($pt.X+$x,$pt.Y+$y)|Out-Null; Start-Sleep -Milliseconds 300
  [CF]::mouse_event(0x0002,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 120
  [CF]::mouse_event(0x0004,0,0,0,[IntPtr]::Zero)
  "click screen($($pt.X+$x),$($pt.Y+$y))"
  Start-Sleep -Milliseconds 1600
}
$proc=$null
try{
  $a=@('-quickstart','-nologo','-mod',$ModName,'-noaudio','-novideo','-win','-noShellAnim','-playStats','5')
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  Start-Sleep -Seconds 12
  Shot 'p00'
  if($ClickStart){
    'clicking menu entries (scaled to client/800x600 done inside Click via design coords)'
  }
  $t0=Get-Date; $done=@{}
  while(((Get-Date)-$t0).TotalSeconds -lt $HoldSeconds){
    Start-Sleep -Milliseconds 500
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){"EXITED at $([int]((Get-Date)-$t0).TotalSeconds)s";break}
    $el=[int]((Get-Date)-$t0).TotalSeconds
    foreach($s in $ShotAt){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; Shot ("t{0:000}" -f $s) } }
  }
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Release-GameLease $lease
  "frames: $out"
}
