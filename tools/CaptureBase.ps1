# CaptureBase.ps1 - the definitive in-game proof shot for a Ukraine structure.
#
# Why this exists: every earlier failure mode is solved here.
#  * single-instance mutex      -> takes an exclusive lease (tools\GameLock.ps1)
#  * focus theft at capture     -> uses PrintWindow (captures the window even if not foreground)
#  * "GAME EXITED" during boot  -> polls for the window instead of sleeping a fixed time
#  * match ends early           -> captures on a fixed cadence from the moment the match starts
#  * camera not on the CC       -> sends Home / arrow keys to centre on the base, then pans
#
# Usage:
#   CaptureBase.ps1 -Tag ccx -Frames 8 -EverySec 2 -Pans "home"
#   CaptureBase.ps1 -Tag ccx -Frames 12 -EverySec 2 -Pans "home,left,left,up,up,right"
param(
  [string]$ModName = 'UkraineMod',
  [string]$Map = '',
  [string]$Tag = 'cap',
  [int]$Frames = 6,
  [int]$EverySec = 2,
  [string]$Pans = 'home',
  [int]$MaxWaitSec = 45,
  [int]$LeaseTimeoutSec = 900,
  [switch]$NoMap
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class CB {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  public const uint LEFTDOWN=0x0002, LEFTUP=0x0004;
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease | Out-Null
'waiting for the game lease...'
$lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label 'CaptureBase'
'lease acquired'

$t0 = Get-Date
try {
  $a = @('-quickstart', '-mod', $ModName, '-noaudio', '-novideo', '-noshellmap')
  if (-not $NoMap -and $Map) { $a += @('-map', $Map) }
  'launching: ' + ($a -join ' ')
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"

  # poll for a real window
  $hwnd = 0
  $dl = (Get-Date).AddSeconds($MaxWaitSec)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 500
    $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if ($q) { $hwnd = $q.MainWindowHandle; break }
  }
  if ($hwnd -eq 0) { 'NO WINDOW'; exit 2 }
  'window up at t=' + [int]((Get-Date)-$t0).TotalSeconds + 's'

  # park the window so the client rect is stable
  [CB]::ShowWindow($hwnd, 9) | Out-Null
  [CB]::MoveWindow($hwnd, -8, -31, 835, 692, $true) | Out-Null
  Start-Sleep -Milliseconds 1500

  $vk = @{ 'home'=0x24; 'left'=0x25; 'up'=0x26; 'right'=0x27; 'down'=0x28 }
  $panList = @()
  if ($Pans) { $panList = $Pans -split ',' }

  for ($i = 0; $i -lt $Frames; $i++) {
    $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if (-not $q) { 'PROCESS GONE at t=' + [int]((Get-Date)-$t0).TotalSeconds + 's'; break }
    $h = $q.MainWindowHandle
    [CB]::ShowWindow($h, 9) | Out-Null
    [CB]::BringWindowToTop($h) | Out-Null
    [CB]::SetForegroundWindow($h) | Out-Null
    Start-Sleep -Milliseconds 400

    # apply the next pan key, if any remain
    if ($i -lt $panList.Count -and $panList[$i]) {
      $k = $panList[$i].Trim().ToLower()
      if ($vk.ContainsKey($k)) {
        [CB]::keybd_event([byte]$vk[$k], 0, 0, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 90
        [CB]::keybd_event([byte]$vk[$k], 0, 2, [IntPtr]::Zero)
        'pan ' + $k
        Start-Sleep -Milliseconds 800
      }
    }

    $rc = New-Object CB+R
    [CB]::GetClientRect($h, [ref]$rc) | Out-Null
    $cw = $rc.RR; $ch = $rc.B
    if ($cw -le 0 -or $ch -le 0) { Start-Sleep -Seconds $EverySec; continue }
    $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $gfx.GetHdc(); [CB]::PrintWindow($h, $hdc, 0) | Out-Null; $gfx.ReleaseHdc($hdc); $gfx.Dispose()
    $name = '{0}-{1:00}.png' -f $Tag, $i
    $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    't={0}s {1}' -f [int]((Get-Date)-$t0).TotalSeconds, $name
    if ($i -lt $Frames - 1) { Start-Sleep -Seconds $EverySec }
  }
}
finally {
  Release-GameLease $lease
  'lease released, game stopped'
}
