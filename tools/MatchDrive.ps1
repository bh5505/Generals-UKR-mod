# MatchDrive.ps1 - lease-aware, UI-driven skirmish run with screenshots.
# Parks the client to exactly 800x600 so the project's design-space coordinates
# (Skirmish 644,294 / Start 181,531) hit 1:1.
param(
  [string]$Tag = 'md',
  [string]$ModName = 'UkraineMod',
  [int]$HoldSeconds = 120,
  [int[]]$ShotAt = @(30,60,90,120),
  [switch]$SkipStart
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class MD {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk,byte sc,uint fl,IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public const uint LD=0x0002, LU=0x0004, KD=0, KU=2;
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease | Out-Null
$lease = Wait-GameLease -TimeoutSec 900 -Label "MatchDrive$Tag"
'lease acquired'

function W { Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Park {
  $p = W; if (-not $p) { return 0 }
  $h = $p.MainWindowHandle
  # Do NOT resize: the D3D surface is created at options.ini Resolution (1280x960).
  # Forcing a different client size desyncs mouse mapping from the rendered UI.
  [MD]::ShowWindow($h,9)|Out-Null
  [MD]::BringWindowToTop($h)|Out-Null
  [MD]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 900
  return $h
}
function ClientGeom($h){
  $rc = New-Object MD+RECT; [MD]::GetClientRect($h,[ref]$rc)|Out-Null
  $pt = New-Object MD+POINT; [MD]::ClientToScreen($h,[ref]$pt)|Out-Null
  return @{ X=$pt.X; Y=$pt.Y; W=$rc.R; H=$rc.B }
}
function ClickD([double]$dx,[double]$dy) {
  $h = Park; if (-not $h) { 'no window'; return }
  $cg = ClientGeom $h
  $sx = $cg.W/800.0; $sy = $cg.H/600.0
  $x = $cg.X + [int]($dx*$sx); $y = $cg.Y + [int]($dy*$sy)
  [MD]::SetCursorPos($x,$y)|Out-Null; Start-Sleep -Milliseconds 320
  [MD]::mouse_event([MD]::LD,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 130
  [MD]::mouse_event([MD]::LU,0,0,0,[IntPtr]::Zero)
  "click($dx,$dy) -> ($x,$y) client=$($cg.W)x$($cg.H)"
  Start-Sleep -Milliseconds 1800
}
function Key([int]$vk) {
  $h = Park; if (-not $h) { return }
  [MD]::keybd_event([byte]$vk,0,[MD]::KD,[IntPtr]::Zero); Start-Sleep -Milliseconds 90
  [MD]::keybd_event([byte]$vk,0,[MD]::KU,[IntPtr]::Zero); Start-Sleep -Milliseconds 800
}
function Shot([string]$name) {
  $h = Park; if (-not $h) { 'no window'; return }
  $cg = ClientGeom $h
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width,$b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X,$b.Y,0,0,$bmp.Size); $gfx.Dispose()
  $rect = New-Object System.Drawing.Rectangle($cg.X,$cg.Y,$cg.W,$cg.H)
  $crop = $bmp.Clone($rect,$bmp.PixelFormat); $bmp.Dispose()
  $path = Join-Path $out "$name.png"
  $crop.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $crop.Dispose()
  "shot $name"
}

try {
  $a = @('-quickstart','-mod',$ModName,'-noaudio','-novideo','-win')
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  $dl=(Get-Date).AddSeconds(40)
  while ((Get-Date) -lt $dl) { Start-Sleep -Milliseconds 500; if ((W) -or -not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)) { break } }
  if (-not (W)) { 'no window after launch'; return }

  '--- intros ---'
  for ($i=0;$i -lt 14;$i++){ Key 0x1B }
  Start-Sleep -Seconds 3
  Shot 'a-mainmenu'

  '--- skirmish ---'
  ClickD 644 294
  Start-Sleep -Seconds 4
  Shot 'b-skirmish'

  if (-not $SkipStart) {
    '--- start ---'
    ClickD 181 531
    Start-Sleep -Seconds 8
    Shot 'c-loading'
  }

  $t0 = Get-Date
  $done = @{}
  while (((Get-Date)-$t0).TotalSeconds -lt $HoldSeconds) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)) { "GAME EXITED at $([int]((Get-Date)-$t0).TotalSeconds)s"; break }
    $el=[int]((Get-Date)-$t0).TotalSeconds
    foreach($s in $ShotAt){ if($el -ge $s -and -not $done.ContainsKey($s)){ $done[$s]=1; Shot ("t$s") } }
  }
  'done'
}
finally {
  Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.Id -eq $proc.Id } | Stop-Process -Force -ErrorAction SilentlyContinue
  Release-GameLease $lease
  "frames in $out"
}
