# DriveToMatch.ps1 - robustly get into a skirmish match, then capture.
# Key fixes: verify foreground before every input; detect main menu by screenshot;
# never resize the window (D3D surface is tied to options.ini Resolution).
param(
  [string]$Tag='dm',
  [string]$ModName='UkraineMod',
  [int]$HoldSeconds=90,
  [int[]]$ShotAt=@(30,60,90),
  [switch]$StopAtMenu
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null

Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class DR {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h,uint c);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,IntPtr pid);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a,uint b,bool f);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public const uint LD=0x0002, LU=0x0004, KD=0, KU=2, GW_OWNER=4;
}
'@
. (Join-Path $w 'tools\GameLock.ps1')

function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }

function FocusGame {
  $p = W; if (-not $p) { return $false }
  $h = $p.MainWindowHandle
  if ([DR]::GetForegroundWindow() -ne $h) {
    $fg = [DR]::GetForegroundWindow()
    $tidSelf = [DR]::GetCurrentThreadId()
    $tidFg = [DR]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
    [DR]::AttachThreadInput($tidSelf, $tidFg, $true) | Out-Null
    [DR]::ShowWindow($h,9) | Out-Null
    [DR]::BringWindowToTop($h) | Out-Null
    [DR]::SetForegroundWindow($h) | Out-Null
    [DR]::AttachThreadInput($tidSelf, $tidFg, $false) | Out-Null
    Start-Sleep -Milliseconds 500
  }
  return ([DR]::GetForegroundWindow() -eq $h)
}

function Geom($h) {
  $rc=New-Object DR+RECT; [DR]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object DR+POINT; [DR]::ClientToScreen($h,[ref]$pt)|Out-Null
  return @{ X=$pt.X; Y=$pt.Y; W=$rc.R; H=$rc.B }
}

function Shot([string]$n) {
  $p=W; if(-not $p){return $false}
  $h=$p.MainWindowHandle
  $cg=Geom $h
  if ($cg.W -le 0) { return $false }
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp); $gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size); $gx.Dispose()
  $r=New-Object System.Drawing.Rectangle($cg.X,$cg.Y,$cg.W,$cg.H)
  $c=$bmp.Clone($r,$bmp.PixelFormat); $bmp.Dispose()
  $c.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png); $c.Dispose()
  "shot $n ($($cg.W)x$($cg.H))"
  return $true
}

function ClickD([double]$dx,[double]$dy) {
  $p=W; if(-not $p){'no window';return}
  $h=$p.MainWindowHandle
  $ok = FocusGame
  $cg=Geom $h
  $sx=$cg.W/800.0; $sy=$cg.H/600.0
  $x=$cg.X+[int]($dx*$sx); $y=$cg.Y+[int]($dy*$sy)
  [DR]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 250
  [DR]::mouse_event([DR]::LD,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 120
  [DR]::mouse_event([DR]::LU,0,0,0,[IntPtr]::Zero)
  "click($dx,$dy) -> ($x,$y) fg=$ok client=$($cg.W)x$($cg.H)"
  Start-Sleep -Milliseconds 1600
}

function Key([int]$vk,[int]$hold=90) {
  FocusGame | Out-Null
  [DR]::keybd_event([byte]$vk,0,[DR]::KD,[IntPtr]::Zero); Start-Sleep -Milliseconds $hold
  [DR]::keybd_event([byte]$vk,0,[DR]::KU,[IntPtr]::Zero); Start-Sleep -Milliseconds 500
}

Clear-StaleGameLease|Out-Null
$lease = Wait-GameLease -TimeoutSec 900 -Label "Drive$Tag"
'lease acquired'
$proc=$null
try{
  $a=@('-quickstart','-mod',$ModName,'-noaudio','-novideo','-win')
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"

  $dl=(Get-Date).AddSeconds(45)
  while((Get-Date) -lt $dl){ Start-Sleep -Milliseconds 500; if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){'process died';break}; if(W){break} }
  if(-not (W)){ 'never got a window'; return }
  'waiting 40s for intro credits to finish'
  Start-Sleep -Seconds 40

  # wait for the menu to be interactive, then focus
  $menuOk=$false
  for($i=0;$i -lt 12;$i++){
    if (FocusGame) { $menuOk=$true; break }
    Key 0x1B 60
    Start-Sleep -Milliseconds 700
  }
  "focused=$menuOk"
  Shot 'a-menu'

  '--- open Skirmish ---'
  ClickD 644 294
  Start-Sleep -Seconds 5
  Shot 'b-skirmish'
  if ($StopAtMenu) { 'stopping at menu'; return }

  '--- Start ---'
  ClickD 181 531
  Start-Sleep -Seconds 12
  Shot 'c-loading'

  $t0=Get-Date; $done=@{}
  while(((Get-Date)-$t0).TotalSeconds -lt $HoldSeconds){
    Start-Sleep -Milliseconds 500
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){"EXITED at $([int]((Get-Date)-$t0).TotalSeconds)s";break}
    $el=[int]((Get-Date)-$t0).TotalSeconds
    foreach($s in $ShotAt){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; FocusGame|Out-Null; Shot ("t$s") } }
  }
  'done'
} finally {
  if ($proc) { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.Id -eq $proc.Id } | Stop-Process -Force -ErrorAction SilentlyContinue }
  Release-GameLease $lease
  "frames: $out"
}
