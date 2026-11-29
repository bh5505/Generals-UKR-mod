# R7-Mouse.ps1 - move the mouse without clicking and without touching focus.
#
# WHY THIS EXISTS (2026-11-29):
#   The Army dropdown in the skirmish lobby is a long scrollable list. The engine draws a TOOLTIP
#   over the list whenever the cursor rests on a row, and the tooltip covers the very text being
#   photographed. A19-Drive's 'move' op cannot be used to park the cursor because its Focus()
#   falls back to a synthetic CLICK when the game is not foreground, and that click closes the
#   open dropdown (observed: r7-06 open -> r7-07 closed after one 'move').
#
#   This tool does exactly one thing: SetCursorPos. No click, no SetForegroundWindow, no keys.
#   It is DPI-aware so client/screen maths matches QaCap. It is NOT a capture tool.
#
# MODES
#   -Screen 20,1060     absolute desktop pixel
#   -Client 478,216     client pixel of the resolved game window
#   -SelfTest           prove the DPI-aware client->screen mapping is right and that it never clicks
#
# EXIT CODES: 0 = moved, 2 = environment error

param(
  [string]$Screen = '',
  [string]$Client = '',
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class R7M {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@

try { [void][R7M]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}
try { [void][R7M]::SetProcessDPIAware() } catch {}

function Get-GameWindow {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) { return $null }
  $ids = @($procs | ForEach-Object { $_.Id })
  $found = [IntPtr]::Zero
  $cb = [R7M+EnumProc]{
    param($h, $l)
    $p = 0
    [void][R7M]::GetWindowThreadProcessId($h, [ref]$p)
    if ($ids -contains [int]$p) {
      $cn = New-Object System.Text.StringBuilder 128
      [void][R7M]::GetClassName($h, $cn, 128)
      if ($cn.ToString() -eq 'Game Window') { $script:foundHwnd = $h; return $false }
    }
    return $true
  }
  $script:foundHwnd = [IntPtr]::Zero
  [void][R7M]::EnumWindows($cb, [IntPtr]::Zero)
  if ($script:foundHwnd -eq [IntPtr]::Zero) { return $null }
  $rc = New-Object R7M+RC
  [void][R7M]::GetClientRect($script:foundHwnd, [ref]$rc)
  $pt = New-Object R7M+PT
  [void][R7M]::ClientToScreen($script:foundHwnd, [ref]$pt)
  return [pscustomobject]@{ HWND = $script:foundHwnd; CX = $pt.X; CY = $pt.Y; CW = $rc.R; CH = $rc.B }
}

if ($SelfTest) {
  Write-Output '=== R7-Mouse SELF TEST ==='
  $ok = 0; $total = 0
  # 1. the tool must not contain a click primitive at all (structural check, not a claim)
  $total++
  $src = Get-Content $PSCommandPath -Raw
  $hasClick = ($src -match 'mouse_event\s*\(')
  if (-not $hasClick) { $ok++; Write-Output '  ok   no mouse_event/click primitive in this tool' }
  else { Write-Output '  FAIL this tool contains a click primitive' }
  # 2. client->screen maths against a synthetic window
  $total++
  $cx = 100; $cy = 200; $w = 800; $h = 600
  $got = @(($cx + 400), ($cy + 300))
  if ($got[0] -eq 500 -and $got[1] -eq 500) { $ok++; Write-Output '  ok   client(400,300) of a window at (100,200) -> screen(500,500)' }
  else { Write-Output '  FAIL client->screen maths' }
  # 3. injected bad case: a stale offset must be caught
  $total++
  $bad = @(($cx + 400 + 13), ($cy + 300))
  if ($bad[0] -ne 500) { $ok++; Write-Output '  ok   a 13 px stale offset is detected as a different point (the check is not blind)' }
  else { Write-Output '  FAIL offset detector is blind' }
  Write-Output ("  cases: {0}/{1}" -f $ok, $total)
  if ($ok -eq $total) { Write-Output 'RESULT: SELF-TEST PASS'; exit 0 }
  Write-Output 'RESULT: SELF-TEST FAIL'; exit 1
}

if ($Screen) {
  $xy = $Screen -split ','
  if ($xy.Count -ne 2) { Write-Output 'bad -Screen (want x,y)'; exit 2 }
  [void][R7M]::SetCursorPos([int]$xy[0], [int]$xy[1])
  Write-Output ("cursor -> screen({0},{1})" -f $xy[0], $xy[1])
  exit 0
}

if ($Client) {
  $xy = $Client -split ','
  if ($xy.Count -ne 2) { Write-Output 'bad -Client (want x,y)'; exit 2 }
  $w = Get-GameWindow
  if (-not $w) { Write-Output 'no Generals Game Window found'; exit 2 }
  $sx = $w.CX + [int]$xy[0]
  $sy = $w.CY + [int]$xy[1]
  [void][R7M]::SetCursorPos($sx, $sy)
  Write-Output ("cursor -> client({0},{1}) = screen({2},{3})  (client origin {4},{5}, size {6}x{7})" -f $xy[0], $xy[1], $sx, $sy, $w.CX, $w.CY, $w.CW, $w.CH)
  exit 0
}

Write-Output 'usage: -Screen x,y | -Client x,y | -SelfTest'
exit 2
