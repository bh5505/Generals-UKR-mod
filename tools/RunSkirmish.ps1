# RunSkirmish.ps1 - launch and drive MainMenu -> SOLO PLAY -> SKIRMISH -> START using
# absolute screen coordinates calibrated from a real capture (see notes).
# screen = (13 + 1.25*designX, 35.5 + 1.25*designY)  [MUST be re-checked if res changes]
param(
  [string]$Tag='rs',
  [string]$ModName='UkraineMod',
  [int]$HoldSeconds=120,
  [int[]]$ShotAt=@(30,60,90,120),
  [switch]$NoStart
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class RS {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "RunSkirmish$Tag"
'lease'
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Raise {
  $p=W; if(-not $p){return $false}
  $h=$p.MainWindowHandle
  [RS]::ShowWindow($h,9)|Out-Null
  [RS]::SetWindowPos($h,[RS]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [RS]::BringWindowToTop($h)|Out-Null
  [RS]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 500
  return $true
}
function Shot([string]$n){
  Raise|Out-Null
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $bmp.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  "shot $n"
}
function D2S([int]$dx,[int]$dy){ return @([int](13+1.25*$dx), [int](35.5+1.25*$dy)) }
function ClickDesign([int]$dx,[int]$dy,[int]$wait=2200){
  Raise|Out-Null
  $s=D2S $dx $dy
  [RS]::SetCursorPos($s[0],$s[1])|Out-Null; Start-Sleep -Milliseconds 320
  [RS]::mouse_event(0x0002,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 130
  [RS]::mouse_event(0x0004,0,0,0,[IntPtr]::Zero)
  "click design($dx,$dy) -> screen($($s[0]),$($s[1]))"
  Start-Sleep -Milliseconds $wait
}
$proc=$null
try{
  $a=@('-quickstart','-nologo','-mod',$ModName,'-noaudio','-novideo','-win','-noShellAnim','-playStats','5')
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  Start-Sleep -Seconds 14
  Shot 'a-menu'

  '--- SOLO PLAY (design 644,134) ---'
  ClickDesign 644 134 3000
  Shot 'b-solo'

  '--- SKIRMISH (design 644,294) ---'
  ClickDesign 644 294 5000
  Shot 'c-skirmish'

  if($NoStart){ 'stopping before START'; return }

  '--- START (design 181,531) ---'
  ClickDesign 181 531 12000
  Shot 'd-loading'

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
