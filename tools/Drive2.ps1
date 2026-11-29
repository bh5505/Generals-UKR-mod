# Drive2.ps1 - game driver with REAL input (SendInput) and forced foreground.
#
# Why this script exists - three findings that invalidate the earlier drivers:
#
#  1. Every "in match" screenshot so far was the SHELLMAP.  Zero Hour's main menu is drawn over
#     a live battle scene, so a capture showing tanks fighting is not proof of a match. A real
#     match always shows the command bar along the bottom.
#  2. -quickstart does NOT start a match.  parseQuickStart() only sets playIntro/playSizzle and
#     animateWindows to false; -map only records a map name. A skirmish is started from the UI.
#  3. The game reads input through DirectInput, so PostMessage(WM_KEYDOWN/WM_LBUTTONDOWN) is
#     ignored. It also needs to be the FOREGROUND window, and plain SetForegroundWindow is
#     refused for a background process - hence AttachThreadInput + SetForegroundWindow here.
#
# Steps (';' separated), coordinates are CLIENT pixels read off a capture from this same setup:
#   click:X,Y  dclick:X,Y  key:VK  hold:VK,MS  wheel:N  move:X,Y  wait:MS  shot:NAME.png
#
# Usage:
#   Drive2.ps1 -Tag x -Launch -Steps "wait:12000;shot:menu.png"
param(
  [string]$ModName = 'UkraineMod',
  [string]$Tag = 'drv',
  [string]$Steps = 'shot:a.png',
  [switch]$Launch,
  [switch]$KeepRunning,
  [switch]$QuickStart,
  [switch]$ResizeToRender,
  [string]$Map = '',
  [int]$BootWaitMs = 12000,
  [int]$LeaseTimeoutSec = 900,
  [int]$XRes = 1400,
  [int]$YRes = 1050
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing

# DPI AWARENESS - this was the last silent killer.
# On this desktop the game window is DPI-virtualised at 0.8x (125% scaling): GetClientRect and
# ClientToScreen report LOGICAL pixels while SetCursorPos/SendInput work in PHYSICAL pixels, so
# every click landed ~20% off target and the menu ignored us. Declaring this process DPI-aware
# makes both sides speak physical pixels and everything lines up 1:1.
try {
  Add-Type @'
using System;
using System.Runtime.InteropServices;
public class DpiFix {
  [DllImport("shcore.dll")] public static extern int SetProcessDpiAwareness(int v);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
  # 2 = PROCESS_PER_MONITOR_DPI_AWARE
  $rc = [DpiFix]::SetProcessDpiAwareness(2)
  if ($rc -ne 0) { [DpiFix]::SetProcessDPIAware() | Out-Null }
} catch {
  try { [DpiFix]::SetProcessDPIAware() | Out-Null } catch { }
}

Add-Type @'
using System;
using System.Runtime.InteropServices;
public class D2 {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int X,Y; }
  [StructLayout(LayoutKind.Sequential)] public struct INPUT {
    public uint type; public int mi_dx, mi_dy, mi_mouseData, mi_dwFlags, mi_time; public IntPtr mi_extra;
    public int kb_vk, kb_scan, kb_flags, kb_time; public IntPtr kb_extra;
    public int hw_x, hw_y, hw_data, hw_flags, hw_time; public IntPtr hw_extra;
  }
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref P p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  // The legacy mouse_event/keybd_event pair is used instead of SendInput on purpose: SendInput
  // needs an exactly-sized INPUT struct (40 bytes on x64, with a properly aligned union) and
  // silently returns 0 when cb is wrong - which is why earlier clicks produced a HOVER but never a
  // press. mouse_event/keybd_event inject at the same level without that trap.
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int dx, int dy, int data, IntPtr extra);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

function Get-Handle {
  # Ignore the game's own "serious error" message box: it is a small window with a tell-tale
  # client size, and treating it as the game window silently poisons every later capture.
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($q) {
    $rc = New-Object D2+R
    [D2]::GetClientRect($q.MainWindowHandle, [ref]$rc) | Out-Null
    if ($rc.RR -lt 400 -and $rc.B -lt 300) { return [IntPtr]::Zero }
    return $q.MainWindowHandle
  }
  return [IntPtr]::Zero
}
function ClientSize([IntPtr]$h) {
  $rc = New-Object D2+R
  [D2]::GetClientRect($h, [ref]$rc) | Out-Null
  return @($rc.RR, $rc.B)
}
function Snap([IntPtr]$h, [string]$name) {
  $sz = ClientSize $h
  if ($sz[0] -le 0) { return }
  $bmp = New-Object System.Drawing.Bitmap($sz[0], $sz[1])
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $gfx.GetHdc(); $ok = [D2]::PrintWindow($h, $hdc, 1); $gfx.ReleaseHdc($hdc); $gfx.Dispose()
  $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  '  shot {0} ({1}x{2}){3}' -f $name, $sz[0], $sz[1], $(if ($ok) { '' } else { ' [!]' })
}

# Force the game to be the foreground window. AttachThreadInput is what makes SetForegroundWindow
# actually succeed from a background process (the usual restriction is per-foreground-queue).
function Force-Foreground([IntPtr]$h) {
  [D2]::ShowWindow($h, 9) | Out-Null
  for ($try = 0; $try -lt 4; $try++) {
    [D2]::BringWindowToTop($h) | Out-Null
    $fg = [D2]::GetForegroundWindow()
    if ($fg -eq $h) { return $true }
    $fgTid = [D2]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
    $myTid = [D2]::GetCurrentThreadId()
    $tgtTid = [D2]::GetWindowThreadProcessId($h, [IntPtr]::Zero)
    [D2]::AttachThreadInput($myTid, $tgtTid, $true) | Out-Null
    [D2]::AttachThreadInput($myTid, $fgTid, $true) | Out-Null
    [D2]::SetForegroundWindow($h) | Out-Null
    [D2]::SetFocus($h) | Out-Null
    [D2]::AttachThreadInput($myTid, $fgTid, $false) | Out-Null
    [D2]::AttachThreadInput($myTid, $tgtTid, $false) | Out-Null
    Start-Sleep -Milliseconds 250
    if ([D2]::GetForegroundWindow() -eq $h) { return $true }
  }
  return ([D2]::GetForegroundWindow() -eq $h)
}

function NewInput() { return New-Object 'D2+INPUT' }

# MOUSEEVENTF_* flags
$script:ME_LEFTDOWN = 0x0002
$script:ME_LEFTUP   = 0x0004
$script:ME_WHEEL    = 0x0800
$script:KE_KEYUP    = 0x0002

function Send-Mouse([int]$flags, [int]$data = 0) {
  [D2]::mouse_event([uint32]$flags, 0, 0, $data, [IntPtr]::Zero)
}
function Send-Key([int]$vk, [bool]$down) {
  $f = if ($down) { 0 } else { [uint32]$script:KE_KEYUP }
  [D2]::keybd_event([byte]$vk, 0, $f, [IntPtr]::Zero)
}

. (Join-Path $w 'tools\GameLock.ps1')

$lease = $null
if ($Launch) {
  Clear-StaleGameLease | Out-Null
  'waiting for lease...'
  $lease = Wait-GameLease -TimeoutSec $LeaseTimeoutSec -Label 'Drive2'
  'lease acquired'
  # NOTE: no -xres/-yres (debug-only args) and no window resize afterwards (the game lays its UI
  # out once at startup; resizing afterwards clips every button).
  $a = @('-mod', $ModName, '-noaudio', '-novideo', '-nologo', '-noshellmap', '-win')
  if ($QuickStart) { $a += '-quickstart' }
  if ($Map) { $a += @('-map', $Map) }
  'launching: ' + ($a -join ' ')
  # The game is not DPI-aware, so on a 125%-scaled desktop Windows shrinks its window to 0.8x of
  # the requested resolution while the UI keeps laying out for the full size - every menu button
  # ends up off the right edge. HIGHDPIAWARE via __COMPAT_LAYER disables that virtualisation for
  # this process only, so the client rect equals the render surface and design coords map 1:1.
  $env:__COMPAT_LAYER = 'HIGHDPIAWARE'
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  Remove-Item Env:\__COMPAT_LAYER -ErrorAction SilentlyContinue
  "pid=$($proc.Id)"
  $dl = (Get-Date).AddSeconds(45)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 500
    if ((Get-Handle) -ne [IntPtr]::Zero) { break }
  }
  $h = Get-Handle
  if ($h -eq [IntPtr]::Zero) { 'NO WINDOW'; if ($lease) { Release-GameLease $lease }; exit 2 }
  Start-Sleep -Milliseconds 3000
  # DO NOT resize the window. The game creates it at options.ini's Resolution and lays its UI out
  # for exactly that size; resizing afterwards both clips the layout AND can trip a DEBUG_CRASH.
  # PrintWindow(PW_CLIENTONLY) already returns the full render surface whatever the window size.
  $h = Get-Handle
  $cur = ClientSize $h
  'client at startup: ' + ($cur -join 'x')
  # If the game clamped its window below the render resolution, PrintWindow returns an all-black
  # bitmap. Growing the window to the render size fixes that. (An earlier resize attempt appeared
  # to crash the game, but the crash was actually an unrelated INI parse error in the shared
  # overlay - resizing itself is safe.)
  if ($ResizeToRender -and ($cur[0] -lt $XRes -or $cur[1] -lt $YRes)) {
    'resizing window to ' + $XRes + 'x' + $YRes + ' client'
    [D2]::ShowWindow($h, 9) | Out-Null
    [D2]::MoveWindow($h, 0, 0, ($XRes + 16), ($YRes + 39), $true) | Out-Null
    Start-Sleep -Milliseconds 2000
    $h = Get-Handle
    $cur = ClientSize $h
    'client after resize: ' + ($cur -join 'x')
  }
  Start-Sleep -Milliseconds $BootWaitMs
}

try {
  $h = Get-Handle
  if ($h -eq [IntPtr]::Zero) { 'NO GAME WINDOW'; exit 1 }
  $got = Force-Foreground $h
  'client: ' + ((ClientSize $h) -join 'x') + '  foreground: ' + $got

  foreach ($step in ($Steps -split ';')) {
    $step = $step.Trim()
    if (-not $step) { continue }
    $kv = $step -split ':', 2
    $verb = $kv[0].Trim().ToLower()
    $arg = if ($kv.Count -gt 1) { $kv[1].Trim() } else { '' }
    $h = Get-Handle
    if ($h -eq [IntPtr]::Zero) { 'WINDOW GONE'; break }
    switch ($verb) {
      'fclick' {
        # click at a FRACTION of the client area: robust to the game picking a different
        # resolution on each launch (it does - it may clamp to the desktop size).
        $xy = $arg -split ','
        $sz = ClientSize $h
        $px = [int]([double]$xy[0] * $sz[0]); $py = [int]([double]$xy[1] * $sz[1])
        Force-Foreground $h | Out-Null
        $pt = New-Object D2+P
        [D2]::ClientToScreen($h, [ref]$pt) | Out-Null
        [D2]::SetCursorPos(($pt.X + $px), ($pt.Y + $py)) | Out-Null
        Start-Sleep -Milliseconds 350
        Send-Mouse 0x0002
        Start-Sleep -Milliseconds 130
        Send-Mouse 0x0004
        '  fclick ({0},{1}) = pixel ({2},{3}) of {4}x{5}' -f $xy[0], $xy[1], $px, $py, $sz[0], $sz[1]
        Start-Sleep -Milliseconds 1500
      }
      'click' {
        $xy = $arg -split ','
        Force-Foreground $h | Out-Null
        $pt = New-Object D2+P
        [D2]::ClientToScreen($h, [ref]$pt) | Out-Null
        [D2]::SetCursorPos(($pt.X + [int]$xy[0]), ($pt.Y + [int]$xy[1])) | Out-Null
        Start-Sleep -Milliseconds 350
        Send-Mouse 0x0002
        Start-Sleep -Milliseconds 130
        Send-Mouse 0x0004
        '  click ({0},{1})' -f $xy[0], $xy[1]
        Start-Sleep -Milliseconds 1400
      }
      'dclick' {
        $xy = $arg -split ','
        Force-Foreground $h | Out-Null
        $pt = New-Object D2+P
        [D2]::ClientToScreen($h, [ref]$pt) | Out-Null
        [D2]::SetCursorPos(($pt.X + [int]$xy[0]), ($pt.Y + [int]$xy[1])) | Out-Null
        Start-Sleep -Milliseconds 350
        for ($i = 0; $i -lt 2; $i++) {
          Send-Mouse 0x0002; Start-Sleep -Milliseconds 70; Send-Mouse 0x0004; Start-Sleep -Milliseconds 90
        }
        '  dclick ({0},{1})' -f $xy[0], $xy[1]
        Start-Sleep -Milliseconds 1400
      }
      'move' {
        $xy = $arg -split ','
        Force-Foreground $h | Out-Null
        $pt = New-Object D2+P
        [D2]::ClientToScreen($h, [ref]$pt) | Out-Null
        [D2]::SetCursorPos(($pt.X + [int]$xy[0]), ($pt.Y + [int]$xy[1])) | Out-Null
        '  move ' + $arg
        Start-Sleep -Milliseconds 500
      }
      'key' {
        Force-Foreground $h | Out-Null
        Send-Key ([int]$arg) $true
        Start-Sleep -Milliseconds 100
        Send-Key ([int]$arg) $false
        '  key VK ' + $arg
        Start-Sleep -Milliseconds 900
      }
      'hold' {
        $pp = $arg -split ','
        $vk = [int]$pp[0]; $ms = if ($pp.Count -gt 1) { [int]$pp[1] } else { 900 }
        Force-Foreground $h | Out-Null
        Send-Key $vk $true
        Start-Sleep -Milliseconds $ms
        Send-Key $vk $false
        '  hold VK {0} {1}ms' -f $vk, $ms
        Start-Sleep -Milliseconds 400
      }
      'wheel' {
        $n = [int]$arg
        Force-Foreground $h | Out-Null
        $sz = ClientSize $h
        $pt = New-Object D2+P
        [D2]::ClientToScreen($h, [ref]$pt) | Out-Null
        [D2]::SetCursorPos(($pt.X + [int]($sz[0]/2)), ($pt.Y + [int]($sz[1]/2))) | Out-Null
        Start-Sleep -Milliseconds 300
        for ($i = 0; $i -lt [Math]::Abs($n); $i++) {
          # MOUSEEVENTF_WHEEL = 0x0800; wheel data is the raw delta (+120 up / -120 down)
          Send-Mouse 0x0800 $(if ($n -lt 0) { -120 } else { 120 })
          Start-Sleep -Milliseconds 300
        }
        '  wheel ' + $n
      }
      'wait' { Start-Sleep -Milliseconds ([int]$arg); '  wait ' + $arg }
      'shot' { Snap $h $arg }
      default { '  ? unknown ' + $step }
    }
  }
}
finally {
  if ($Launch) {
    if (-not $KeepRunning) { Release-GameLease $lease; 'game stopped, lease released' }
    else {
      if ($lease -and $lease.Stream) { try { $lease.Stream.Dispose() } catch {} }
      if (Test-Path 'C:\Users\libby\Default Project\mod\work\.gamelock') { Remove-Item 'C:\Users\libby\Default Project\mod\work\.gamelock' -Force -ErrorAction SilentlyContinue }
      'game left running, lease released'
    }
  }
}
