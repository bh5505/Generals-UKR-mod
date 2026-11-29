# RunMatch.ps1 - launch a modded skirmish and capture screenshots over time.
param(
  [int]$Seconds = 120,
  [string]$Tag = 'run',
  [string[]]$ShotAt = @(60,90,120),
  [string]$ModName = 'UkraineMod',
  [switch]$NoShroud = $true
)
$ErrorActionPreference = 'Continue'
$g  = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$out= 'C:\Users\libby\Default Project\mod\work\shots'
New-Item -ItemType Directory -Force $out | Out-Null

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$map = (Get-Content "$ud\Skirmish.ini" | Select-String '^Map = ').Line -replace '^Map = ',''
"map=$map"

$a = @('-quickstart','-mod',$ModName,'-map',$map,'-noaudio','-novideo','-noshellmap','-win')
if ($NoShroud) { $a += '-noshroud' }
"launch: Generals.exe $($a -join ' ')"
$p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($p.Id)"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;using System.Runtime.InteropServices;
public class RW {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
}
'@
function Shot([string]$name) {
  $proc = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $proc) { "no window"; return }
  $h = $proc.MainWindowHandle
  [RW]::ShowWindow($h,9)|Out-Null; [RW]::MoveWindow($h,0,0,835,653,$true)|Out-Null
  [RW]::SetForegroundWindow($h)|Out-Null
  Start-Sleep -Milliseconds 1200
  $pt = New-Object RW+POINT; [RW]::ClientToScreen($h,[ref]$pt)|Out-Null
  $rc = New-Object RW+RECT; [RW]::GetClientRect($h,[ref]$rc)|Out-Null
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

$start = Get-Date
$done = @{}
while (((Get-Date)-$start).TotalSeconds -lt $Seconds) {
  Start-Sleep -Milliseconds 500
  if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { "GAME EXITED after $([int]((Get-Date)-$start).TotalSeconds)s"; break }
  $el = [int]((Get-Date)-$start).TotalSeconds
  foreach ($s in $ShotAt) { if ($el -ge $s -and -not $done.ContainsKey($s)) { $done[$s]=1; "t=$el"; Shot "t$s" } }
}
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
"done"
