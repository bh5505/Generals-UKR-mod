# Drive.ps1 - the reliable, focus-independent game driver used for art proof shots.
#
# Three defects in the earlier drivers, all fixed here:
#
#  1. CAPTURE FRAMED WRONG.  PrintWindow(h,dc,0) copies the whole WINDOW, including the title
#     bar, into a bitmap sized from GetClientRect. Result: every capture was shifted up by the
#     title-bar height, so clicks computed from what you saw landed ~56 px too high.
#     -> PrintWindow(..., PW_CLIENTONLY=1) plus a client-sized bitmap. Pixels now ARE client pixels.
#
#  2. INPUT DEPENDED ON FOCUS.  mouse_event/keybd_event go to whatever owns the foreground, and
#     SetForegroundWindow is refused unless the caller already has it. With several agents on this
#     machine the game frequently is not foreground, so the menu silently ignored us.
#     -> PostMessage(WM_LBUTTONDOWN/WM_KEYDOWN ...) directly to the window. Works regardless of z-order.
#
#  3. ONE AGENT'S TEST KILLS ANOTHER'S.  Generals.exe is single-instance and other tools start with
#     "Get-Process Generals | Stop-Process". -> cooperative lease (tools\GameLock.ps1); this script
#     never kills a process it did not start.
#
# Steps are ';' separated, coordinates are CLIENT PIXELS read straight off a capture:
#   click:X,Y      posted left click
#   dclick:X,Y     posted double click
#   key:VK         posted key press (27=ESC, 36=HOME, 13=ENTER)
#   hold:VK,MS     key held down for MS ms (camera pan)
#   wheel:N        N notches at the client centre, negative = zoom out
#   move:X,Y       mouse-move message (some UI needs a hover first)
#   wait:MS
#   shot:NAME.png
#
# Usage:
#   Drive.ps1 -Tag d1 -Launch -Steps "wait:12000;shot:menu.png;click:770,190;wait:3000;shot:s.png"
#   Drive.ps1 -Tag d1 -Attach -Steps "shot:now.png"
param(
  [string]$ModName = 'UkraineMod',
  [string]$Tag = 'drive',
  [string]$Steps = 'shot:a.png',
  [switch]$Launch,
  [switch]$Attach,
  [switch]$KeepRunning,
  [switch]$QuickStart,          # add -quickstart: with -map this starts a match immediately
  [switch]$NoResize,            # never MoveWindow: the game lays its UI out for the size it
                                # created at startup, so a later resize clips every button
  [string]$Map = '',            # map to load (with -QuickStart)
  [int]$BootWaitMs = 12000,
  [int]$LeaseTimeoutSec = 900,
  [int]$XRes = 800,
  [int]$YRes = 600
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class DV {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  public const uint WM_KEYDOWN=0x0100, WM_KEYUP=0x0101, WM_SYSKEYDOWN=0x0104, WM_SYSKEYUP=0x0105;
  public const uint WM_MOUSEMOVE=0x0200, WM_LBUTTONDOWN=0x0201, WM_LBUTTONUP=0x0202;
  public const uint WM_MOUSEWHEEL=0x020A, MK_LBUTTON=0x0001;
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
  $rc = New-Object DV+R
  [DV]::GetClientRect($h, [ref]$rc) | Out-Null
  return @($rc.RR, $rc.B)
}
function MakeLParam([int]$x, [int]$y) {
  # LOWORD = x, HIWORD = y
  return [IntPtr](($y -shl 16) -bor ($x -band 0xFFFF))
}
function Snap([IntPtr]$h, [string]$name) {
  $sz = ClientSize $h
  if ($sz[0] -le 0 -or $sz[1] -le 0) { '  (no client area)'; return }
  $bmp = New-Object System.Drawing.Bitmap($sz[0], $sz[1])
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc()
  # PW_CLIENTONLY (1): client area only, so bitmap pixels == client pixels
  $ok = [DV]::PrintWindow($h, $hdc, 1)
  $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  '  shot {0} ({1}x{2}){3}' -f $name, $sz[0], $sz[1], $(if ($ok) { '' } else { ' [PrintWindow returned false]' })
}
function Focus([IntPtr]$h) {
  [DV]::ShowWindow($h, 9) | Out-Null
  [DV]::BringWindowToTop($h) | Out-Null
  [DV]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 200
}

. (Join-Path $w 'tools\GameLock.ps1')

$lease = $null
if ($Launch) {
  Clear-StaleGameLease | Out-Null
  'waiting for lease...'
  $lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label 'Drive'
  'lease acquired'
  # NB: do NOT pass -xres/-yres (they only exist in RTS_DEBUG builds) and do NOT resize the
  # window. The game renders at options.ini's Resolution (1400x1050 here) which is LARGER than
  # the 1536x864 desktop, so forcing a small window just clips the UI. PrintWindow with
  # PW_CLIENTONLY renders the game's own back buffer, so an oversized window is fine - we read
  # coordinates straight off the capture, which is the full render surface.
  $a = @('-mod', $ModName, '-noaudio', '-novideo', '-nologo', '-noshellmap', '-win')
  if ($QuickStart) { $a += '-quickstart' }
  if ($Map) { $a += @('-map', $Map) }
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
  if (-not $NoResize) {
    # move fully on-screen but keep the game's own resolution: the window is allowed to be larger
    # than the desktop, and PrintWindow still yields the complete render surface.
    [DV]::ShowWindow($h, 9) | Out-Null
    [DV]::MoveWindow($h, -8, -31, ($XRes + 16), ($YRes + 39), $true) | Out-Null
    Start-Sleep -Milliseconds 1500
  }
  Start-Sleep -Milliseconds $BootWaitMs
}

try {
  $h = Get-Handle
  if ($h -eq [IntPtr]::Zero) { 'NO GAME WINDOW'; exit 1 }
  'client: ' + ((ClientSize $h) -join 'x')
  'foreground matches game: ' + ([DV]::GetForegroundWindow() -eq $h)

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
        $x = [int]$xy[0]; $y = [int]$xy[1]
        $lp = MakeLParam $x $y
        [DV]::PostMessage($h, [DV]::WM_MOUSEMOVE, [IntPtr]::Zero, $lp) | Out-Null
        Start-Sleep -Milliseconds 120
        [DV]::PostMessage($h, [DV]::WM_LBUTTONDOWN, [IntPtr][int][DV]::MK_LBUTTON, $lp) | Out-Null
        Start-Sleep -Milliseconds 120
        [DV]::PostMessage($h, [DV]::WM_LBUTTONUP, [IntPtr]::Zero, $lp) | Out-Null
        '  click ({0},{1})' -f $x, $y
        Start-Sleep -Milliseconds 1300
      }
      'dclick' {
        $xy = $arg -split ','
        $x = [int]$xy[0]; $y = [int]$xy[1]
        $lp = MakeLParam $x $y
        [DV]::PostMessage($h, [DV]::WM_MOUSEMOVE, [IntPtr]::Zero, $lp) | Out-Null
        Start-Sleep -Milliseconds 120
        for ($i = 0; $i -lt 2; $i++) {
          [DV]::PostMessage($h, [DV]::WM_LBUTTONDOWN, [IntPtr][int][DV]::MK_LBUTTON, $lp) | Out-Null
          Start-Sleep -Milliseconds 70
          [DV]::PostMessage($h, [DV]::WM_LBUTTONUP, [IntPtr]::Zero, $lp) | Out-Null
          Start-Sleep -Milliseconds 90
        }
        '  dclick ({0},{1})' -f $x, $y
        Start-Sleep -Milliseconds 1300
      }
      'move' {
        $xy = $arg -split ','
        [DV]::PostMessage($h, [DV]::WM_MOUSEMOVE, [IntPtr]::Zero, (MakeLParam ([int]$xy[0]) ([int]$xy[1]))) | Out-Null
        '  move ' + $arg
      }
      'key' {
        $vk = [int]$arg
        $scan = 0
        [DV]::PostMessage($h, [DV]::WM_KEYDOWN, [IntPtr]$vk, [IntPtr](1 -bor ($scan -shl 16))) | Out-Null
        Start-Sleep -Milliseconds 90
        [DV]::PostMessage($h, [DV]::WM_KEYUP, [IntPtr]$vk, [IntPtr](1 -bor ($scan -shl 16) -bor 0xC0000000)) | Out-Null
        '  key VK ' + $vk
        Start-Sleep -Milliseconds 900
      }
      'hold' {
        $pp = $arg -split ','
        $vk = [int]$pp[0]; $ms = if ($pp.Count -gt 1) { [int]$pp[1] } else { 900 }
        [DV]::PostMessage($h, [DV]::WM_KEYDOWN, [IntPtr]$vk, [IntPtr]1) | Out-Null
        $t = (Get-Date).AddMilliseconds($ms)
        while ((Get-Date) -lt $t) {
          Start-Sleep -Milliseconds 120
          [DV]::PostMessage($h, [DV]::WM_KEYDOWN, [IntPtr]$vk, [IntPtr]1) | Out-Null
        }
        [DV]::PostMessage($h, [DV]::WM_KEYUP, [IntPtr]$vk, [IntPtr]0xC0000001) | Out-Null
        '  hold VK {0} {1}ms' -f $vk, $ms
        Start-Sleep -Milliseconds 400
      }
      'wheel' {
        $n = [int]$arg
        $sz = ClientSize $h
        $pt = New-Object DV+R
        [DV]::GetWindowRect($h, [ref]$pt) | Out-Null
        # WM_MOUSEWHEEL carries SCREEN coords in lParam
        $cx = $pt.L + [int]($sz[0] / 2); $cy = $pt.T + [int]($sz[1] / 2)
        for ($i = 0; $i -lt [Math]::Abs($n); $i++) {
          $delta = if ($n -lt 0) { -120 } else { 120 }
          # wParam hiword = delta, loword = key state
          $wp = [IntPtr](([int64]($delta -band 0xFFFF) -shl 16) -bor 0)
          [DV]::PostMessage($h, [DV]::WM_MOUSEWHEEL, $wp, (MakeLParam $cx $cy)) | Out-Null
          Start-Sleep -Milliseconds 280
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
  if ($Launch) {
    if (-not $KeepRunning) { Release-GameLease $lease; 'game stopped, lease released' }
    else {
      if ($lease -and $lease.Stream) { try { $lease.Stream.Dispose() } catch {} }
      $lk = 'C:\Users\libby\Default Project\mod\work\.gamelock'
      if (Test-Path $lk) { Remove-Item $lk -Force -ErrorAction SilentlyContinue }
      'game left running, lease released'
    }
  }
}
