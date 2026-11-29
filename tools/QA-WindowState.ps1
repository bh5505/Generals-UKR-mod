# QA-WindowState.ps1 - is the game window ALIVE and PUMPING MESSAGES, or hung?
#
# WHY THIS EXISTS (2026-11-29):
#   A Generals window can appear, report class 'Game Window' and client 800x600, and be completely
#   hung: Responding=False, one core saturated, no message pump. QaCap.ps1 then blocks inside
#   Set-GameForeground (SendMessage/SetWindowPos against a thread that is not pumping) and the
#   only diagnosis available is "could not bring to foreground" - which does not tell you whether
#   the MOD failed to load, the harness passed a bad flag, or the engine is spinning.
#
#   This tool answers one question and nothing else: is this window answering window messages?
#   It never launches, never captures, never clicks, never kills.
#
# METHOD (chosen so it cannot hang the way QaCap does):
#   SendMessageTimeout with SMTO_ABORTIFHUNG and a 1500 ms budget, three times. A pumping window
#   answers WM_NULL in microseconds. A hung one times out. SendMessageTimeout does not block past
#   its timeout, which is exactly why the plain SendMessage in QaCap is the wrong primitive here.
#
# SELF-TEST
#   -SelfTest takes a live or dead pid and requires the tool to return a definite answer (never
#   TIMEOUT-SILENT). If no game is running it spawns a throwaway notepad? No - this project must
#   not touch unrelated apps. Instead it tests the *converse*: it runs the probe against the
#   CURRENT process (powershell itself), which is unambiguously pumping, and requires ALIVE.
#   A probe that cannot say ALIVE on a known-good window is not a probe.
#
# Pure ASCII. PowerShell 5.1. No GDI, no DPI concern.

param(
  [int]$Pid_ = 0,
  [int]$Samples = 3,
  [int]$TimeoutMs = 1500,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

# CAPTURE-PROTOCOL 1.3: a DPI-unaware process on this 125% display measures 640x480 for an
# 800x600 window. This tool reported exactly that contradiction against QaCap until it was fixed
# here - two tools disagreeing about the client size is how every hard-coded coordinate in this
# project silently becomes wrong. DPI awareness must be set BEFORE any GDI/user32 metric is read.
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class QaStateDpi {
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
}
'@
$script:dpiMode = 'unknown'
try { if ([QaStateDpi]::SetProcessDpiAwarenessContext([IntPtr](-4))) { $script:dpiMode = 'per-monitor-v2' } } catch { }
if ($script:dpiMode -eq 'unknown') { try { if ([QaStateDpi]::SetProcessDPIAware()) { $script:dpiMode = 'system' } } catch { } }
try { [void][QaStateDpi]::SetThreadDpiAwarenessContext([IntPtr](-4)) } catch { }

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class QaState {
  [DllImport("user32.dll", SetLastError=true)]
  public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam,
      uint fuFlags, uint uTimeout, out IntPtr lpdwResult);
  [DllImport("user32.dll")] public static extern bool IsHungAppWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  public const uint WM_NULL = 0x0000;
  public const uint SMTO_ABORTIFHUNG = 0x0002;
}
'@

# Enumerate visible top-level windows with a title and a real client area. Used by -SelfTest to find
# a KNOWN-PUMPING window to prove the ALIVE branch, without spawning or touching any application.
function Get-CandidateWindows {
  $script:cands = @()
  $cb = [QaState+EnumProc]{
    param($h, $l)
    if ([QaState]::IsWindowVisible($h)) {
      $ttl = New-Object System.Text.StringBuilder 256
      [void][QaState]::GetWindowText($h, $ttl, 256)
      $rc = New-Object QaState+RC
      [void][QaState]::GetClientRect($h, [ref]$rc)
      if ($ttl.Length -gt 0 -and $rc.R -gt 40 -and $rc.B -gt 40) {
        $owner = 0
        [void][QaState]::GetWindowThreadProcessId($h, [ref]$owner)
        # Exclude windows belonging to an unresponsive process. On 2026-11-29 the hung Generals had a
        # second, healthy 788x588 window, so case1 kept "proving" ALIVE on the very process that was
        # HUNG and printing "(Not Responding)" next to it. That is true but useless as a control.
        $healthy = $true
        try { $pr = Get-Process -Id $owner -ErrorAction Stop; $healthy = [bool]$pr.Responding } catch { }
        # "Responding" alone is not enough: a hung process can still own a second, healthy window.
        # Windows itself appends "(Not Responding)" to the title of the failing one, so filter that
        # too, or the control case keeps pointing at the process under investigation.
        if ($healthy -and ($ttl.ToString() -notmatch 'Not Responding')) {
          $script:cands += [pscustomobject]@{ H = $h; Title = $ttl.ToString(); Pid = $owner; W = $rc.R; Hgt = $rc.B }
        }
      }
    }
    return $true
  }
  [void][QaState]::EnumWindows($cb, [IntPtr]::Zero)
  return $script:cands
}


# Probe one window handle. Returns ALIVE / HUNG / GONE.
function Test-Pump {
  param([IntPtr]$H, [int]$Timeout)
  if ($H -eq [IntPtr]::Zero) { return 'GONE' }
  if (-not [QaState]::IsWindow($H)) { return 'GONE' }
  $r = [IntPtr]::Zero
  $res = [QaState]::SendMessageTimeout($H, [QaState]::WM_NULL, [IntPtr]::Zero, [IntPtr]::Zero,
            [QaState]::SMTO_ABORTIFHUNG, [uint32]$Timeout, [ref]$r)
  if ($res -ne [IntPtr]::Zero) { return 'ALIVE' }

  # 2026-11-29, found against a REAL hang (pid 28608, Responding=False, 341 s CPU, 3/3 samples):
  # SendMessageTimeout came back 0 with LastError = 203 (ERROR_ENVVAR_NOT_FOUND), NOT 1460
  # (ERROR_TIMEOUT), so the old test here — which only accepted 1460 — reported NOANSWER and this
  # tool failed to diagnose the very fault it exists for. A zero return with a hung window is not
  # reliably distinguishable by LastError, because the call fails before the wait even starts.
  # IsHungAppWindow is the OS's own answer to exactly this question, so use it instead of guessing
  # from an error code.
  if ([QaState]::IsHungAppWindow($H)) { return 'HUNG' }

  $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
  if ($err -eq 1460) { return 'HUNG' }      # ERROR_TIMEOUT, kept as a second way to reach HUNG
  return ('NOANSWER(err={0})' -f $err)
}

if ($SelfTest) {
  # Three cases. Case 1 is the one that matters: the probe must be able to say ALIVE, or every
  # "HUNG" verdict it ever emits is worthless. Cases 2 and 3 prove the other branches fire.
  $pass = 0; $total = 0

  # --- case 3 first (cheapest): a bogus handle must be GONE, not ALIVE and not a hang.
  $total++
  $v = Test-Pump ([IntPtr]0x7FFFFFF0) 500
  $ok = ($v -eq 'GONE')
  if ($ok) { $pass++ }
  Write-Host ("[{0}] case3 bogus hwnd          verdict={1}  want=GONE" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $v)

  # --- case 1: find a real, visible, titled window and require ALIVE.
  $cands = @(Get-CandidateWindows)
  Write-Host ("         candidate windows found: {0}" -f $cands.Count)
  if ($cands.Count -eq 0) {
    Write-Host 'SELFTEST RESULT: FAIL - no visible window on this desktop to prove the ALIVE branch'
    Write-Host '                (a probe that has never said ALIVE cannot be trusted to say HUNG)'
    exit 1
  }
  $alive = $null
  foreach ($c in $cands) {
    # Require THREE consecutive ALIVE samples, the same rule the main path uses to declare a window
    # healthy. A single probe on a hung window can occasionally answer (found 2026-11-29: the live
    # hung game was selected as the "known-good" window on one sample). A self-test that can pick a
    # hung window and call it ALIVE proves nothing about the ALIVE branch.
    $ok3 = $true
    for ($i = 0; $i -lt 3; $i++) {
      if ((Test-Pump $c.H 1200) -ne 'ALIVE') { $ok3 = $false; break }
      if ($i -lt 2) { Start-Sleep -Milliseconds 150 }
    }
    if ($ok3) { $alive = $c; break }
  }
  $total++
  if ($alive) {
    $pass++
    Write-Host ("[PASS] case1 known-good window     verdict=ALIVE  want=ALIVE  -> '{0}' ({1}x{2})" -f $alive.Title, $alive.W, $alive.Hgt)
  } else {
    Write-Host '[FAIL] case1 known-good window     verdict=not-ALIVE  want=ALIVE'
  }

  # --- case 2: the converse. A window that DOES NOT pump must read HUNG, and the probe must return
  # promptly rather than blocking. We create our own: a thread that owns a window and then sleeps
  # without pumping. This is the only way to prove the HUNG branch without killing or waiting on the
  # game, and it is fully self-contained.
  $total++
  Add-Type @'
using System;
using System.Text;
using System.Threading;
using System.Runtime.InteropServices;
public class QaHangWin {
  [DllImport("user32.dll", CharSet=CharSet.Auto)]
  public static extern IntPtr CreateWindowEx(uint ex, string cls, string name, uint style,
      int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr param);
  [DllImport("user32.dll")] public static extern bool DestroyWindow(IntPtr h);
  public static IntPtr Hwnd = IntPtr.Zero;
  public static ManualResetEvent Ready = new ManualResetEvent(false);
  public static ManualResetEvent Done  = new ManualResetEvent(false);
  public static string Error = "";
  // The whole thread must be created in C#: a PowerShell scriptblock delegate has no runspace on a
  // raw Win32 thread and silently never runs (PS 5.1), which is why the first version of this
  // self-test reported "could not create the probe window".
  public static void Worker() {
    try {
      // "STATIC" is a system class: creating one needs no registration and it never pumps on its own.
      Hwnd = CreateWindowEx(0, "STATIC", "qa-hang-probe", 0x10000000 /*WS_VISIBLE*/,
          0, 0, 120, 120, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
      if (Hwnd == IntPtr.Zero) { Error = "CreateWindowEx failed err=" + Marshal.GetLastWin32Error(); }
    } catch (Exception e) { Error = e.Message; }
    Ready.Set();
    Done.WaitOne();          // no message loop on this thread -> the window cannot answer
  }
  public static void Spawn() {
    Thread t = new Thread(new ThreadStart(Worker));
    t.IsBackground = true;
    t.Start();
  }
}
'@
  [QaHangWin]::Spawn()
  [void][QaHangWin]::Ready.WaitOne(4000)
  $hw = [QaHangWin]::Hwnd
  if ($hw -eq [IntPtr]::Zero) {
    Write-Host ("[FAIL] case2 non-pumping window    could not create the probe window: {0}" -f [QaHangWin]::Error)
  } else {
    $v = Test-Pump $hw 800
    $ok = ($v -eq 'HUNG')
    if ($ok) { $pass++ }
    Write-Host ("[{0}] case2 non-pumping window    verdict={1}  want=HUNG" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $v)
    [QaHangWin]::Done.Set()
    Start-Sleep -Milliseconds 200
    [void][QaHangWin]::DestroyWindow($hw)  }

  Write-Host ''
  if ($pass -eq $total) {
    Write-Host ("SELFTEST RESULT: PASS - {0}/{1} - ALIVE, HUNG and GONE all proven to fire" -f $pass, $total)
    exit 0
  }
  Write-Host ("SELFTEST RESULT: FAIL - {0}/{1}" -f $pass, $total)
  exit 1
}

$targets = @()
if ($Pid_ -gt 0) {
  $targets = @(Get-Process -Id $Pid_ -ErrorAction SilentlyContinue)
} else {
  $targets = @(Get-Process Generals -ErrorAction SilentlyContinue)
}
if ($targets.Count -eq 0) { Write-Host 'no Generals process (and no -Pid_ given)'; exit 2 }

foreach ($p in $targets) {
  $p.Refresh()
  $h = $p.MainWindowHandle
  $cls = New-Object System.Text.StringBuilder 256
  $ttl = New-Object System.Text.StringBuilder 256
  if ($h -ne [IntPtr]::Zero) {
    [void][QaState]::GetClassName($h, $cls, 256)
    [void][QaState]::GetWindowText($h, $ttl, 256)
  }
  $rc = New-Object QaState+RC
  if ($h -ne [IntPtr]::Zero) { [void][QaState]::GetClientRect($h, [ref]$rc) }

  Write-Host ("pid           : {0}" -f $p.Id)
  Write-Host ("hwnd          : {0}" -f $h)
  Write-Host ("class         : {0}" -f $cls.ToString())
  Write-Host ("title         : {0}" -f $ttl.ToString())
  Write-Host ("client        : {0}x{1}" -f $rc.R, $rc.B)
  Write-Host ("dpi mode      : {0}" -f $script:dpiMode)
  Write-Host ("visible       : {0}" -f [QaState]::IsWindowVisible($h))
  Write-Host ("Responding    : {0}" -f $p.Responding)
  Write-Host ("CPU seconds   : {0:N2}" -f $p.CPU)
  Write-Host ("working set   : {0:N0} MB" -f ($p.WorkingSet64 / 1MB))
  Write-Host ("threads       : {0}" -f $p.Threads.Count)

  $dead = 0
  for ($i = 0; $i -lt $Samples; $i++) {
    $v = Test-Pump $h $TimeoutMs
    Write-Host ("pump sample {0}  : {1}" -f ($i + 1), $v)
    if ($v -ne 'ALIVE') { $dead++ }
    if ($i -lt $Samples - 1) { Start-Sleep -Milliseconds 300 }
  }

  Write-Host ''
  if ($dead -eq 0) {
    Write-Host 'VERDICT: PUMPING - the window answers window messages; a capture is possible'
    exit 0
  }
  if ($dead -eq $Samples) {
    Write-Host 'VERDICT: HUNG - the window never answered. A capture is IMPOSSIBLE: QaCap will block'
    Write-Host '         in Set-GameForeground and report "could not bring to foreground", which'
    Write-Host '         describes the symptom, not this. Do not report a capture failure as a render result.'
    exit 1
  }
  Write-Host 'VERDICT: INTERMITTENT - it answered some samples. Treat as unreliable for capture.'
  exit 1
}
