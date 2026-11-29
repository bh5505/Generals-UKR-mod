# CaptureRobust.ps1 - get an in-game screenshot despite other agents killing Generals.
#
# Context: several art agents share this machine. tools\MatchTest.ps1 and friends begin with
#   Get-Process Generals | Stop-Process -Force
# so any long run can be killed at random. This script therefore:
#   * takes the cooperative lease (tools\GameLock.ps1) for agents that honour it,
#   * captures at a FAST cadence from the first second (so a kill still leaves usable frames),
#   * relaunches automatically if the process dies before it produced -Want frames,
#   * keeps every frame in mod\work\shots\<Tag>\ numbered by attempt.
# It also holds Home to centre the camera on the player's own base, and can send extra pan keys.
#
# Usage:
#   CaptureRobust.ps1 -Tag ccx -Attempts 4 -Want 12 -Pans "home"
#   CaptureRobust.ps1 -Tag ccx -Attempts 4 -Want 12 -Pans "home,left" -Map "Maps\...\x.map"
param(
  [string]$ModName = 'UkraineMod',
  [string]$Map = '',
  [string]$Tag = 'cap',
  [int]$Attempts = 3,
  [int]$Want = 10,                 # stop once this many frames exist
  [double]$EverySec = 1.0,
  [int]$AttemptMaxSec = 70,
  [string]$Pans = 'home',
  [int]$PanAtSec = 6,
  [switch]$NoMap,
  [int]$LeaseTimeoutSec = 900
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class CR {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  // 'int' not 'uint' for the wheel delta: a wheel notch is +-120 and negative means zoom out.
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  public const uint LEFTDOWN=0x0002, LEFTUP=0x0004;
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

$vk = @{ 'home'=0x24; 'left'=0x25; 'up'=0x26; 'right'=0x27; 'down'=0x28
         'pgup'=0x21; 'pgdn'=0x22; 'end'=0x23 }

function Snap([IntPtr]$h, [string]$path) {
  $rc = New-Object CR+R
  [CR]::GetClientRect($h, [ref]$rc) | Out-Null
  $cw = $rc.RR; $ch = $rc.B
  if ($cw -le 0 -or $ch -le 0) { return $false }
  $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc()
  [CR]::PrintWindow($h, $hdc, 0) | Out-Null
  $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  return $true
}

. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease | Out-Null

$total = 0
for ($att = 1; $att -le $Attempts; $att++) {
  if ($total -ge $Want) { break }
  '--- attempt {0}/{1} (frames so far {2}) ---' -f $att, $Attempts, $total
  'waiting for lease...'
  $lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label ("CaptureRobust$att")
  'lease acquired'
  $t0 = Get-Date
  try {
    $a = @('-quickstart', '-mod', $ModName, '-noaudio', '-novideo', '-noshellmap')
    if (-not $NoMap -and $Map) { $a += @('-map', $Map) }
    $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
    "pid=$($proc.Id)"

    $hwnd = 0
    $dl = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $dl) {
      Start-Sleep -Milliseconds 400
      $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
      if ($q) { $hwnd = $q.MainWindowHandle; break }
    }
    if ($hwnd -eq 0) { 'no window this attempt'; continue }
    [CR]::ShowWindow($hwnd, 9) | Out-Null
    [CR]::MoveWindow($hwnd, -8, -31, 835, 692, $true) | Out-Null
    Start-Sleep -Milliseconds 1200

    $panList = @(); if ($Pans) { $panList = $Pans -split ',' }
    $frame = 0
    $pannedOnce = $false
    while (((Get-Date) - $t0).TotalSeconds -lt $AttemptMaxSec) {
      $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
      if (-not $q) { break }
      $h2 = $q.MainWindowHandle
      [CR]::ShowWindow($h2, 9) | Out-Null
      [CR]::BringWindowToTop($h2) | Out-Null
      [CR]::SetForegroundWindow($h2) | Out-Null

      # send the pan sequence once, early, then leave the camera alone
      if (-not $pannedOnce -and ((Get-Date) - $t0).TotalSeconds -gt $PanAtSec) {
        # zoom out first (4 wheel clicks on the client centre) so a whole base fits
        $rc0 = New-Object CR+R
        [CR]::GetClientRect($h2, [ref]$rc0) | Out-Null
        $cx = $rc0.RR / 2; $cy = $rc0.B / 2
        [CR]::SetCursorPos([int]$cx, [int]$cy) | Out-Null
        Start-Sleep -Milliseconds 200
        for ($z = 0; $z -lt 4; $z++) {
          # MOUSEEVENTF_WHEEL = 0x0800; -120 = one notch towards the user = zoom out in Generals
          [CR]::mouse_event(0x0800, 0, 0, -120, [IntPtr]::Zero)
          Start-Sleep -Milliseconds 220
        }
        Start-Sleep -Milliseconds 400
        foreach ($k in $panList) {
          $kk = $k.Trim().ToLower()
          if ($vk.ContainsKey($kk)) {
            [CR]::keybd_event([byte]$vk[$kk], 0, 0, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 80
            [CR]::keybd_event([byte]$vk[$kk], 0, 2, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 450
          }
        }
        $pannedOnce = $true
        'pans sent'
      }

      $name = 'a{0}-{1:00}.png' -f $att, $frame
      if (Snap $h2 (Join-Path $out $name)) {
        '  t={0}s {1}' -f [int]((Get-Date)-$t0).TotalSeconds, $name
        $frame++; $total++
      }
      if ($total -ge $Want) { break }
      Start-Sleep -Milliseconds ([int]($EverySec * 1000))
    }
    'attempt {0}: {1} frames, ended at t={2}s' -f $att, $frame, [int]((Get-Date)-$t0).TotalSeconds
  }
  finally {
    Release-GameLease $lease
  }
}
'total frames: ' + $total + '  in ' + $out
