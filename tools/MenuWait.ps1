# MenuWait.ps1 - launch, wait for the shell menu to actually be visible, screenshot.
param([string]$Tag='mw',[string]$ModName='UkraineMod',[int]$MaxWait=150)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class MW {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "MenuWait$Tag"
'lease'
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Snap([string]$n){
  $p=W; if(-not $p){return $false}
  $h=$p.MainWindowHandle
  [MW]::ShowWindow($h,9)|Out-Null
  [MW]::SetWindowPos($h,[MW]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [MW]::BringWindowToTop($h)|Out-Null
  [MW]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 700
  $rc=New-Object MW+RECT;[MW]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object MW+POINT;[MW]::ClientToScreen($h,[ref]$pt)|Out-Null
  if($rc.R -le 0 -or $rc.B -le 0){return $false}
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $r=New-Object System.Drawing.Rectangle($pt.X,$pt.Y,$rc.R,$rc.B)
  $c=$bmp.Clone($r,$bmp.PixelFormat);$bmp.Dispose()
  $c.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$c.Dispose()
  return $true
}
function Bright([string]$path){
  $bmp=[System.Drawing.Bitmap]::FromFile($path)
  $sx=[int]($bmp.Width/20); $sy=[int]($bmp.Height/20)
  $sum=0.0; $n=0
  for($x=0;$x -lt $bmp.Width;$x+=$sx){ for($y=0;$y -lt $bmp.Height;$y+=$sy){
    $c=$bmp.GetPixel($x,$y); $sum+=($c.R+$c.G+$c.B)/3.0; $n++ } }
  $bmp.Dispose()
  if($n -eq 0){return 0}
  return [math]::Round($sum/$n,1)
}
$proc=$null
try{
  $a=@('-quickstart','-nologo','-mod',$ModName,'-noaudio','-novideo','-win','-noShellAnim')
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  $t0=Get-Date
  $last=$null
  while(((Get-Date)-$t0).TotalSeconds -lt $MaxWait){
    Start-Sleep -Seconds 5
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){"exited at $([int]((Get-Date)-$t0).TotalSeconds)s";break}
    if(-not (W)){continue}
    $n='w{0:000}' -f [int]((Get-Date)-$t0).TotalSeconds
    if(Snap $n){
      $bp=Join-Path $out ($n+'.png')
      $br=Bright $bp
      "t=$([int]((Get-Date)-$t0).TotalSeconds)s brightness=$br"
      if($br -gt 70){ "MENU LIKELY at $n"; break }
    }
  }
  "frames: $out"
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Release-GameLease $lease
}
