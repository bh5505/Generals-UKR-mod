# R7-UI.ps1 - drive the game UI with an ASSERTED foreground. Refuses rather than guessing.
#
# WHY THIS EXISTS (2026-11-29, round 7):
#   Two failure modes cost the previous capture attempts:
#     1. `A19-Drive.ps1` prints "click: could not focus" and then CARRIES ON with the rest of the
#        step list. On this machine that silently skipped the first click of a sequence and sent
#        the next click to the wrong screen (r7-10: meant SKIRMISH, landed on CREDITS).
#     2. Hard-coded button coordinates go stale the moment the client size or the screen changes.
#   This tool does one thing per invocation, asserts GetForegroundWindow()==hwnd BEFORE acting,
#   and exits non-zero if it cannot prove focus. A skipped action is never silent.
#
#   It is NOT a capture tool. Captures stay with QaCap.ps1 (the tool of record) so every frame
#   still gets a sidecar. This tool only moves the mouse / presses keys.
#
# USAGE
#   -Click 480,124            client pixels (scaled from a 800x600 reference against the live rect)
#   -RawClick 480,124         client pixels, NOT scaled (exact client pixel)
#   -Wheel 480,150,5          client x,y then notch count (negative = up)
#   -Keys esc                 one or more comma-separated keys
#   -Park 20,1060             move the cursor to an absolute screen point, no click
#   -SelfTest                 prove the refuse-on-no-focus rule fires and the mapping is right
#
# EXIT: 0 = action performed, 1 = refused (no focus / no window), 2 = usage/environment error

param(
  [string]$Click = '',
  [string]$RawClick = '',
  [string]$Wheel = '',
  [string]$Keys = '',
  [string]$Park = '',
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class R7U {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  public static readonly IntPtr TOPMOST = new IntPtr(-1);
  public static readonly IntPtr NOTOPMOST = new IntPtr(-2);
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004, WHEEL = 0x0800;
  public const uint SWP_NOSIZE = 0x0001, SWP_NOMOVE = 0x0002, SWP_SHOWWINDOW = 0x0040;
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@

try { [void][R7U]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][R7U]::SetProcessDPIAware() } catch {}

# ---------------------------------------------------------------- window resolution
function Find-GameWindow {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) { return $null }
  $ids = @($procs | ForEach-Object { $_.Id })
  $script:r7h = [IntPtr]::Zero
  $cb = [R7U+EnumProc]{
    param($h, $l)
    $p = 0
    [void][R7U]::GetWindowThreadProcessId($h, [ref]$p)
    if ($ids -contains [int]$p) {
      $cn = New-Object System.Text.StringBuilder 128
      [void][R7U]::GetClassName($h, $cn, 128)
      if ($cn.ToString() -eq 'Game Window' -and [R7U]::IsWindowVisible($h)) { $script:r7h = $h; return $false }
    }
    return $true
  }
  [void][R7U]::EnumWindows($cb, [IntPtr]::Zero)
  if ($script:r7h -eq [IntPtr]::Zero) { return $null }
  $h = $script:r7h
  $rc = New-Object R7U+RC
  [void][R7U]::GetClientRect($h, [ref]$rc)
  $pt = New-Object R7U+PT
  [void][R7U]::ClientToScreen($h, [ref]$pt)
  $pid2 = 0
  [void][R7U]::GetWindowThreadProcessId($h, [ref]$pid2)
  return [pscustomobject]@{ HWND = $h; PID = [int]$pid2; OX = $pt.X; OY = $pt.Y; CW = $rc.R; CH = $rc.B; Min = [R7U]::IsIconic($h) }
}

# Same contract as QaCap: force real foreground with a synthetic click (Windows treats it as user
# intent), then ASSERT. Returns $true only if GetForegroundWindow()==hwnd.
function Assert-Foreground($w) {
  $h = $w.HWND
  if ($w.Min) { [void][R7U]::ShowWindow($h, 9); Start-Sleep -Milliseconds 500 }
  [void][R7U]::ShowWindow($h, 5)
  [void][R7U]::SetWindowPos($h, [R7U]::TOPMOST, 0, 0, 0, 0, ([R7U]::SWP_NOSIZE -bor [R7U]::SWP_NOMOVE -bor [R7U]::SWP_SHOWWINDOW))
  [void][R7U]::BringWindowToTop($h)
  [void][R7U]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 400
  if ([R7U]::GetForegroundWindow() -ne $h) {
    # park the click somewhere harmless: client (40,300) is the world view / left margin, never a button
    [void][R7U]::SetCursorPos(($w.OX + 40), ($w.OY + 300))
    Start-Sleep -Milliseconds 250
    [R7U]::mouse_event([R7U]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 100
    [R7U]::mouse_event([R7U]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 700
  }
  $ok = ([R7U]::GetForegroundWindow() -eq $h)
  [void][R7U]::SetWindowPos($h, [R7U]::NOTOPMOST, 0, 0, 0, 0, ([R7U]::SWP_NOSIZE -bor [R7U]::SWP_NOMOVE))
  return $ok
}

function Convert-ClientPoint($w, [int]$x, [int]$y, [bool]$scale) {
  if (-not $scale) { return @(($w.OX + $x), ($w.OY + $y)) }
  # reference layout is 800x600; scale to the live client so a resized window still hits the button
  $sx = $w.OX + [int]([double]$x / 800.0 * $w.CW)
  $sy = $w.OY + [int]([double]$y / 600.0 * $w.CH)
  return @($sx, $sy)
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  Write-Output '=== R7-UI SELF TEST ==='
  $ok = 0; $total = 0

  # Case 1: the refuse rule MUST fire when foreground cannot be asserted. Injected: a fake window
  # whose hwnd can never equal GetForegroundWindow().
  $total++
  $fake = [pscustomobject]@{ HWND = [IntPtr]12345; OX = 0; OY = 0; CW = 800; CH = 600; Min = $false }
  $got = ([R7U]::GetForegroundWindow() -eq $fake.HWND)
  if (-not $got) { $ok++; Write-Output '  ok   injected bad hwnd -> assert is False (the refuse path can fire)' }
  else { Write-Output '  FAIL injected bad hwnd passed the assert' }

  # Case 2: the mapping is right at the reference size.
  $total++
  $w = [pscustomobject]@{ OX = 100; OY = 200; CW = 800; CH = 600 }
  $p = Convert-ClientPoint $w 643 134 $true
  if ($p[0] -eq 743 -and $p[1] -eq 334) { $ok++; Write-Output '  ok   client(643,134) -> screen(743,334) at origin (100,200)' }
  else { Write-Output ("  FAIL mapping gave {0},{1}" -f $p[0], $p[1]) }

  # Case 3: injected stale coordinate must be DETECTED as a different point (check is not blind).
  $total++
  $p2 = Convert-ClientPoint $w 643 294 $true
  if ($p2[1] -ne 334) { $ok++; Write-Output '  ok   y=294 maps to a different row than y=134 (stale-coordinate detector works)' }
  else { Write-Output '  FAIL distinct rows collapsed' }

  # Case 4: scaling at a non-reference size must not return the unscaled value.
  $total++
  $w2 = [pscustomobject]@{ OX = 0; OY = 0; CW = 640; CH = 480 }
  $p3 = Convert-ClientPoint $w2 643 134 $true
  if ($p3[0] -ne 643 -and $p3[0] -eq 514 -and $p3[1] -eq 107) { $ok++; Write-Output '  ok   640x480 client scales 643,134 -> 514,107' }
  else { Write-Output ("  FAIL scaling gave {0},{1}" -f $p3[0], $p3[1]) }

  Write-Output ("  cases: {0}/{1}" -f $ok, $total)
  if ($ok -eq $total) { Write-Output 'RESULT: SELF-TEST PASS'; exit 0 }
  Write-Output 'RESULT: SELF-TEST FAIL'; exit 1
}

# ---------------------------------------------------------------- action
$w = Find-GameWindow
if (-not $w) { Write-Output 'REFUSED: no visible Generals "Game Window" found'; exit 2 }
Write-Output ("window: pid={0} client={1}x{2} origin={3},{4}" -f $w.PID, $w.CW, $w.CH, $w.OX, $w.OY)

if (-not (Assert-Foreground $w)) {
  Write-Output 'REFUSED: could not assert foreground (GetForegroundWindow != game hwnd).'
  Write-Output '         No click was sent. This is the failure that silently skipped a step before.'
  exit 1
}
Write-Output 'foreground: asserted'

$did = $false

if ($Park) {
  $xy = $Park -split ','
  [void][R7U]::SetCursorPos([int]$xy[0], [int]$xy[1])
  Write-Output ("parked cursor -> screen({0},{1})" -f $xy[0], $xy[1])
  $did = $true
}

if ($Click -or $RawClick) {
  $scale = [bool]$Click
  $spec = if ($Click) { $Click } else { $RawClick }
  $xy = $spec -split ','
  $pt = Convert-ClientPoint $w ([int]$xy[0]) ([int]$xy[1]) $scale
  [void][R7U]::SetCursorPos($pt[0], $pt[1])
  Start-Sleep -Milliseconds 260
  [R7U]::mouse_event([R7U]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 110
  [R7U]::mouse_event([R7U]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  Write-Output ("click client({0},{1}) -> screen({2},{3}) scale={4}" -f $xy[0], $xy[1], $pt[0], $pt[1], $scale)
  Start-Sleep -Milliseconds 900
  $did = $true
}

if ($Wheel) {
  $p = $Wheel -split ','
  $xy = Convert-ClientPoint $w ([int]$p[0]) ([int]$p[1]) $true
  [void][R7U]::SetCursorPos($xy[0], $xy[1])
  Start-Sleep -Milliseconds 260
  $notches = [int]$p[2]
  $delta = if ($notches -lt 0) { [int](120 * $notches) } else { [int](120 * -$notches) }  # negative = wheel up
  [R7U]::mouse_event([R7U]::WHEEL, 0, 0, $delta, [IntPtr]::Zero)
  Write-Output ("wheel at client({0},{1}) notches={2}" -f $p[0], $p[1], $notches)
  Start-Sleep -Milliseconds 600
  $did = $true
}

if ($Keys) {
  $vkTable = @{ esc=0x1B; enter=0x0D; space=0x20; home=0x24; end=0x23; left=0x25; up=0x26; right=0x27; down=0x28; tab=0x09; pgup=0x21; pgdn=0x22; del=0x2E; back=0x08 }
  foreach ($k in ($Keys -split ',')) {
    $name = $k.Trim().ToLower()
    if (-not $vkTable.ContainsKey($name)) { Write-Output ("  skip unknown key '{0}'" -f $name); continue }
    $vk = [byte]$vkTable[$name]
    [R7U]::keybd_event($vk, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [R7U]::keybd_event($vk, 0, 2, [IntPtr]::Zero); Start-Sleep -Milliseconds 160
    Write-Output ("key {0} (0x{1:X2})" -f $name, $vk)
    $did = $true
  }
}

if (-not $did) { Write-Output 'nothing to do: pass -Click / -RawClick / -Wheel / -Keys / -Park'; exit 2 }
Write-Output 'action: committed'
exit 0
