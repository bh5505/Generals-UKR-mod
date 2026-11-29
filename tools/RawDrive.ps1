# RawDrive.ps1 - hold the game lease, launch the mod, then execute a scripted list of RAW CLIENT
# PIXEL clicks / key presses, snapshotting after each. Raw pixel coordinates remove all guessing
# about the UI design space: you read a position off a capture and feed it back.
#
# Steps (separated by ';'):
#   click:X,Y      left click at client pixel X,Y
#   dclick:X,Y     left double click
#   key:VK         press a virtual key (decimal, e.g. 27 = ESC, 36 = HOME)
#   hold:VK,MS     hold a key for MS milliseconds
#   wheel:N        N wheel notches at the client centre (negative = zoom out)
#   wait:MS        sleep
#   shot:NAME.png  capture via PrintWindow
#
# Usage:
#   RawDrive.ps1 -Tag r1 -Launch -Steps "wait:9000;shot:a.png;click:790,277;wait:3000;shot:b.png"
#   RawDrive.ps1 -Tag r1 -Attach -Steps "shot:c.png"      # drugi run against the SAME game
param(
  [string]$ModName = 'UkraineMod',
  [string]$Tag = 'raw',
  [string]$Steps = 'shot:a.png',
  [switch]$Launch,
  [switch]$Attach,
  [switch]$KeepRunning,
  [int]$LeaseTimeoutSec = 900,
  [int]$BootWaitMs = 9000
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class RD {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X,Y; }
  public const uint LEFTDOWN=0x0002, LEFTUP=0x0004;
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

function Get-Handle {
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($q) { return $q.MainWindowHandle }
  return [IntPtr]::Zero
}

function ClientSize([IntPtr]$h) {
  $rc = New-Object RD+R
  [RD]::GetClientRect($h, [ref]$rc) | Out-Null
  return @($rc.RR, $rc.B)
}

function Snap([IntPtr]$h, [string]$name) {
  $sz = ClientSize $h
  if ($sz[0] -le 0) { return }
  $bmp = New-Object System.Drawing.Bitmap($sz[0], $sz[1])
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc(); [RD]::PrintWindow($h, $hdc, 0) | Out-Null; $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  '  shot ' + $name + ' (' + $sz[0] + 'x' + $sz[1] + ')'
}

function Front([IntPtr]$h) {
  [RD]::ShowWindow($h, 9) | Out-Null
  [RD]::BringWindowToTop($h) | Out-Null
  [RD]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 300
}

. (Join-Path $w 'tools\GameLock.ps1')

$lease = $null
if ($Launch) {
  Clear-StaleGameLease | Out-Null
  'waiting for lease...'
  $lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label 'RawDrive'
  'lease acquired'
  # -win keeps it a window so PrintWindow works and the lease holder can park it.
  # -xres/-yres pin the render resolution: without them the game may render larger than the
  # window and the menu gets clipped (seen as buttons cut off at the right edge).
  $a = @('-mod', $ModName, '-noaudio', '-novideo', '-nologo', '-noshellmap', '-win', '-xres', '800', '-yres', '600')
  'launching: ' + ($a -join ' ')
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  $dl = (Get-Date).AddSeconds(45)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 500
    if ((Get-Handle) -ne [IntPtr]::Zero) { break }
  }
  $h = Get-Handle
  if ($h -eq [IntPtr]::Zero) { 'NO WINDOW'; if ($lease) { Release-GameLease $lease }; exit 2 }
  [RD]::ShowWindow($h, 9) | Out-Null
  [RD]::MoveWindow($h, -8, -31, 835, 692, $true) | Out-Null
  Start-Sleep -Milliseconds 1500
  Start-Sleep -Milliseconds $BootWaitMs
} elseif (-not $Attach) {
  # default: short lease, assume a game is already up
  'no -Launch/-Attach given; assuming a running game'
}

try {
  $h = Get-Handle
  if ($h -eq [IntPtr]::Zero) { 'NO GAME WINDOW'; exit 1 }

  foreach ($step in ($Steps -split ';')) {
    $step = $step.Trim()
    if (-not $step) { continue }
    $kv = $step -split ':', 2
    $verb = $kv[0].Trim().ToLower()
    $arg = if ($kv.Count -gt 1) { $kv[1].Trim() } else { '' }
    $h = Get-Handle
    if ($h -eq [IntPtr]::Zero) { 'WINDOW GONE - stopping'; break }
    switch ($verb) {
      'click' {
        $xy = $arg -split ','
        $pt = New-Object RD+P
        [RD]::ClientToScreen($h, [ref]$pt) | Out-Null
        $x = $pt.X + [int]$xy[0]; $y = $pt.Y + [int]$xy[1]
        Front $h
        [RD]::SetCursorPos($x, $y) | Out-Null
        Start-Sleep -Milliseconds 320
        [RD]::mouse_event([RD]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 130
        [RD]::mouse_event([RD]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
        '  click client(' + $xy[0] + ',' + $xy[1] + ') -> screen(' + $x + ',' + $y + ')'
        Start-Sleep -Milliseconds 1200
      }
      'dclick' {
        $xy = $arg -split ','
        $pt = New-Object RD+P
        [RD]::ClientToScreen($h, [ref]$pt) | Out-Null
        Front $h
        [RD]::SetCursorPos(($pt.X + [int]$xy[0]), ($pt.Y + [int]$xy[1])) | Out-Null
        Start-Sleep -Milliseconds 300
        for ($d = 0; $d -lt 2; $d++) {
          [RD]::mouse_event([RD]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
          Start-Sleep -Milliseconds 70
          [RD]::mouse_event([RD]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
          Start-Sleep -Milliseconds 90
        }
        '  dclick client(' + $xy[0] + ',' + $xy[1] + ')'
        Start-Sleep -Milliseconds 1200
      }
      'key' {
        $vk = [int]$arg
        Front $h
        [RD]::keybd_event([byte]$vk, 0, 0, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 90
        [RD]::keybd_event([byte]$vk, 0, 2, [IntPtr]::Zero)
        '  key VK ' + $vk
        Start-Sleep -Milliseconds 800
      }
      'hold' {
        $pp = $arg -split ','
        $vk = [int]$pp[0]; $ms = 900
        if ($pp.Count -gt 1) { $ms = [int]$pp[1] }
        Front $h
        [RD]::keybd_event([byte]$vk, 0, 0, [IntPtr]::Zero)
        Start-Sleep -Milliseconds $ms
        [RD]::keybd_event([byte]$vk, 0, 2, [IntPtr]::Zero)
        '  hold VK ' + $vk + ' for ' + $ms + 'ms'
        Start-Sleep -Milliseconds 400
      }
      'wheel' {
        $n = [int]$arg
        $sz = ClientSize $h
        $pt = New-Object RD+P
        [RD]::ClientToScreen($h, [ref]$pt) | Out-Null
        Front $h
        [RD]::SetCursorPos(($pt.X + [int]($sz[0]/2)), ($pt.Y + [int]($sz[1]/2))) | Out-Null
        Start-Sleep -Milliseconds 250
        for ($i = 0; $i -lt [Math]::Abs($n); $i++) {
          $d = if ($n -lt 0) { -120 } else { 120 }
          [RD]::mouse_event(0x0800, 0, 0, $d, [IntPtr]::Zero)
          Start-Sleep -Milliseconds 260
        }
        '  wheel ' + $n
      }
      'wait' { Start-Sleep -Milliseconds ([int]$arg); '  wait ' + $arg }
      'shot' { Snap $h $arg }
      default { '  ? unknown step ' + $step }
    }
  }
}
finally {
  if ($Launch -and -not $KeepRunning) {
    Release-GameLease $lease
    'game stopped, lease released'
  } elseif ($Launch) {
    if ($lease) { try { $lease.Stream.Dispose() } catch {} }
    if (Test-Path 'C:\Users\libby\Default Project\mod\work\.gamelock') { Remove-Item 'C:\Users\libby\Default Project\mod\work\.gamelock' -Force -ErrorAction SilentlyContinue }
    'game left running, lease released'
  }
}
