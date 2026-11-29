# FullMatch.ps1 - launch to shell, click Skirmish -> Start, then screenshot over time.
param(
  [string]$Tag = 'run',
  [int]$MatchSeconds = 120,
  [string[]]$ShotAt = @(55,85,115),
  [string]$ModName = 'UkraineMod',
  [double]$Scale = 1.4
)
$ErrorActionPreference = 'Continue'
$g  = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out= 'C:\Users\libby\Default Project\mod\work\shots'
New-Item -ItemType Directory -Force $out | Out-Null

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$a = @('-mod',$ModName,'-noaudio','-novideo','-win','-noshellmap')
"launch: Generals.exe $($a -join ' ')"
$p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($p.Id)"
Start-Sleep -Seconds 14

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class FM {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public const uint LD=0x0002, LU=0x0004, KD=0, KU=2;
}
'@
function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Park {
  $p = W; if (-not $p) { return $null }
  $h = $p.MainWindowHandle
  [FM]::ShowWindow($h,9)|Out-Null
  [FM]::MoveWindow($h,0,0,835,653,$true)|Out-Null
  [FM]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 1200
  return $h
}
function ClickD([double]$dx,[double]$dy) {
  $h = Park; if (-not $h) { 'no window'; return }
  $pt = New-Object FM+POINT; [FM]::ClientToScreen($h,[ref]$pt)|Out-Null
  $rc = New-Object FM+RECT; [FM]::GetClientRect($h,[ref]$rc)|Out-Null
  $sx = $rc.R/800.0; $sy = $rc.B/600.0
  $x = $pt.X + [int]($dx*$sx); $y = $pt.Y + [int]($dy*$sy)
  [FM]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 260
  [FM]::mouse_event([FM]::LD,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 120
  [FM]::mouse_event([FM]::LU,0,0,0,[IntPtr]::Zero)
  "click design($dx,$dy) -> ($x,$y)"
  Start-Sleep -Milliseconds 1500
}
function Key([int]$vk) {
  $h = Park; if (-not $h) { return }
  [FM]::keybd_event([byte]$vk,0,[FM]::KD,[IntPtr]::Zero); Start-Sleep -Milliseconds 90
  [FM]::keybd_event([byte]$vk,0,[FM]::KU,[IntPtr]::Zero); Start-Sleep -Milliseconds 700
}
function Shot([string]$name) {
  $h = Park; if (-not $h) { 'no window'; return }
  $pt = New-Object FM+POINT; [FM]::ClientToScreen($h,[ref]$pt)|Out-Null
  $rc = New-Object FM+RECT; [FM]::GetClientRect($h,[ref]$rc)|Out-Null
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size); $gfx.Dispose()
  $rect = New-Object System.Drawing.Rectangle($pt.X,$pt.Y,$rc.R,$rc.B)
  $crop = $bmp.Clone($rect,$bmp.PixelFormat); $bmp.Dispose()
  $path = Join-Path $out "$Tag-$name.png"
  $crop.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $crop.Dispose()
  "shot $path"
}

'--- skip intros ---'
for ($i=0; $i -lt 4; $i++) { Key 0x1B }
Start-Sleep -Seconds 2
Shot 'a-shell'
'--- Skirmish ---'
ClickD 644 294
Start-Sleep -Seconds 5
Shot 'b-skirmish'
'--- Start ---'
ClickD 181 531
Start-Sleep -Seconds 10
Shot 'c-loading'

$start = Get-Date
$done = @{}
while (((Get-Date)-$start).TotalSeconds -lt $MatchSeconds) {
  Start-Sleep -Milliseconds 500
  if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { "GAME EXITED at $([int]((Get-Date)-$start).TotalSeconds)s"; break }
  $el=[int]((Get-Date)-$start).TotalSeconds
  foreach($s in $ShotAt){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; "t=$el"; Shot "t$s" } }
}
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
"done"
