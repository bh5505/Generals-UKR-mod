# DriveMatch.ps1 - DPI-AWARE skirmish driver.
# Makes THIS powershell process per-monitor-DPI-aware FIRST, so:
#   * Screen.Bounds == physical pixels (1920x1080), not the 1536x864 virtualised size
#   * GetClientRect returns the TRUE client size of the game window
#   * CopyFromScreen captures real pixels
# Then it drives MainMenu -> SOLO PLAY -> SKIRMISH -> START using 800x600 design coords
# scaled into the real client rect, and screenshots over time.
param(
  [string]$Tag='dm',
  [string]$ModName='',
  [int]$HoldSeconds=100,
  [string]$ShotAt='20,40,60,80',
  [switch]$StopAtSkirmish,
  [switch]$NoStart
)
$ErrorActionPreference='Continue'

# ---- DPI awareness MUST be the first thing we do ----
Add-Type @'
using System;using System.Runtime.InteropServices;
public class DpiFix {
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
  [DllImport("shcore.dll")] public static extern int SetProcessDpiAwareness(int v);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  public static void Apply(){
    try { if(SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch {}
    try { if(SetProcessDpiAwareness(2)==0) return; } catch {}
    try { SetProcessDPIAware(); } catch {}
  }
}
'@
[DpiFix]::Apply()

Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class DM {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int cx,int cy,uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public static readonly IntPtr TOPMOST=new IntPtr(-1);
}
'@

$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out=Join-Path $w ('mod\work\shots\'+$Tag); New-Item -ItemType Directory -Force $out|Out-Null

. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "DriveMatch$Tag"
'lease'
"screen bounds = $([System.Windows.Forms.Screen]::PrimaryScreen.Bounds)"

function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Raise {
  $p=W; if(-not $p){return $null}
  $h=$p.MainWindowHandle
  [DM]::ShowWindow($h,9)|Out-Null
  [DM]::SetWindowPos($h,[DM]::TOPMOST,0,0,0,0,0x0001 -bor 0x0002)|Out-Null
  [DM]::BringWindowToTop($h)|Out-Null
  [DM]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 400
  return $h
}
function Shot([string]$n){
  $h=Raise; if(-not $h){ "no window"; return }
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gx=[System.Drawing.Graphics]::FromImage($bmp);$gx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size);$gx.Dispose()
  $bmp.Save((Join-Path $out ($n+'.png')),[System.Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  $rc=New-Object DM+RECT;[DM]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object DM+POINT;[DM]::ClientToScreen($h,[ref]$pt)|Out-Null
  "shot $n  client=$($rc.R)x$($rc.B) at ($($pt.X),$($pt.Y))"
}
function ClickDesign([int]$dx,[int]$dy,[int]$wait=2500){
  $h=Raise; if(-not $h){ "no window"; return }
  $rc=New-Object DM+RECT;[DM]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt=New-Object DM+POINT;[DM]::ClientToScreen($h,[ref]$pt)|Out-Null
  $cw=$rc.R; $ch=$rc.B
  if($cw -le 0 -or $ch -le 0){ "BAD CLIENT ${cw}x${ch}"; return }
  $x=$pt.X + [int]([double]$dx/800.0*$cw)
  $y=$pt.Y + [int]([double]$dy/600.0*$ch)
  [DM]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 280
  [DM]::mouse_event(0x0002,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 110
  [DM]::mouse_event(0x0004,0,0,0,[IntPtr]::Zero)
  "click design($dx,$dy) -> screen($x,$y)  client=${cw}x${ch}"
  Start-Sleep -Milliseconds $wait
}

$proc=$null
try{
  $a=@('-quickstart','-nologo','-noaudio','-novideo','-win','-noShellAnim')
  if($ModName){ $a += @('-mod',$ModName) }
  "args: $($a -join ' ')"
  # Other agents call Release-GameLease, which force-kills EVERY Generals process. If we die
  # at any point before the match starts, redo the whole launch+navigate sequence.
  $inMatch=$false
  for($round=1; $round -le 5 -and -not $inMatch; $round++){
    "===== round $round ====="
    Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 4
    $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
    "pid=$($proc.Id)"
    $up=$false
    for($s=0;$s -lt 20;$s+=2){
      Start-Sleep -Seconds 2
      if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ break }
      if(W){ $up=$true; break }
    }
    if(-not $up){ "never got a window; retrying"; continue }
    Start-Sleep -Seconds 3
    Shot 'a-menu'
    '--- SOLO PLAY ---';  ClickDesign 644 134 3000
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ "died on SOLO PLAY"; continue }
    '--- SKIRMISH ---';   ClickDesign 644 294 5000
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ "died on SKIRMISH"; continue }
    Shot 'c-skirmish'
    if($NoStart -or $StopAtSkirmish){ 'stopping before START'; return }
    '--- START ---';      ClickDesign 181 531 14000
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ "died on START"; continue }
    if(-not (W)){ "no window after START"; continue }
    $inMatch=$true
    "== IN MATCH (round $round) =="
  }
  if(-not $inMatch){ "COULD NOT REACH MATCH after 5 rounds"; return }
  Shot 'd-loading'
  $shotList = @($ShotAt -split ',' | Where-Object { $_ -match '^\s*\d+\s*$' } | ForEach-Object { [int]$_.Trim() })
  $t0=Get-Date; $done=@{}
  while(((Get-Date)-$t0).TotalSeconds -lt $HoldSeconds){
    Start-Sleep -Milliseconds 600
    if(-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)){ "EXITED at $([int]((Get-Date)-$t0).TotalSeconds)s"; break }
    $el=[int]((Get-Date)-$t0).TotalSeconds
    foreach($s in $shotList){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; Shot ("t{0:000}" -f $s) } }
  }
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Release-GameLease $lease
  "frames: $out"
}
