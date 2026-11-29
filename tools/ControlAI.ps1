# ControlAI.ps1 - CONTROL EXPERIMENT: stock faction skirmish AI.
# Launches WITHOUT a mod, drives MainMenu -> SOLO PLAY -> SKIRMISH -> START by
# scaling 800x600 design coords into the live client rect, then screenshots over time.
param(
  [string]$Tag='ctl',
  [int]$HoldSeconds=110,
  [int[]]$ShotAt=@(20,40,60,80,100),
  [string]$ModName=''
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class CT {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "CtrlAI$Tag"
'lease'
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Raise {
  $p=W; if(-not $p){return $null}
  $h=$p.MainWindowHandle
  [CT]::ShowWindow($h,9)|Out-Null
  [CT]::SetWindowPos($h,[CT]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [CT]::BringWindowToTop($h)|Out-Null
  [CT]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 450
  return $h
}
function Shot([string]$n){
  $h=Raise; if(-not $h){return}
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $bmp.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  "shot $n"
}
function ClickDesign([int]$dx,[int]$dy,[int]$wait=2500){
  $h=Raise; if(-not $h){return}
  $rc=New-Object CT+RECT;[CT]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object CT+POINT;[CT]::ClientToScreen($h,[ref]$pt)|Out-Null
  $cw=$rc.R; $ch=$rc.B
  if($cw -le 0 -or $ch -le 0){ "BAD CLIENT"; return }
  $x=$pt.X + [int]([double]$dx/800.0*$cw)
  $y=$pt.Y + [int]([double]$dy/600.0*$ch)
  [CT]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 300
  [CT]::mouse_event(0x0002,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 120
  [CT]::mouse_event(0x0004,0,0,0,[IntPtr]::Zero)
  "click design($dx,$dy) -> screen($x,$y) client=${cw}x${ch}"
  Start-Sleep -Milliseconds $wait
}
$proc=$null
try{
  $a=@('-quickstart','-nologo','-noaudio','-novideo','-win','-noShellAnim')
  if($ModName){ $a += @('-mod',$ModName) }
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  Start-Sleep -Seconds 16
  Shot 'a-menu'
  '--- SOLO PLAY ---';        ClickDesign 644 134 3000; Shot 'b-solo'
  '--- SKIRMISH ---';         ClickDesign 644 294 5000; Shot 'c-skirmish'
  '--- START ---';            ClickDesign 181 531 14000; Shot 'd-loading'
  $t0=Get-Date; $done=@{}
  while(((Get-Date)-$t0).TotalSeconds -lt $HoldSeconds){
    Start-Sleep -Milliseconds 600
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ "EXITED at $([int]((Get-Date)-$t0).TotalSeconds)s"; break }
    $el=[int]((Get-Date)-$t0).TotalSeconds
    foreach($s in $ShotAt){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; Shot ("t{0:000}" -f $s) } }
  }
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Release-GameLease $lease
  "frames: $out"
}
