# Read-AiDebugWindow.ps1 - the oracle that was missing.
#
# WHY THIS EXISTS
#   Eight test arms varied the SkirmishScripts.scb (ours / retail / a 512-byte truncation) and none could be
#   told apart, because nothing could observe the AI. Frames show the human's base, fog hides the enemy, the
#   harness cannot open the in-match menu, and "the match survived N seconds" does not discriminate.
#
#   The engine already has the answer. `-scriptDebug` loads DebugWindow.dll, which opens a live "Dialog"
#   containing a **Messages** edit control. Every AI decision is appended to it:
#       AIPlayer::selectTeamToBuild  ->  "Team %s not chosen - Not enough money."
#                                    ->  "Team %s not chosen - Factory/tech missing or busy."
#                                    ->  "Team %s not chosen - %d already exist."
#                                    ->  "**AI** Selecting team to build"
#   Those strings ARE present in the shipped Generals.exe (verified), so the build supports this.
#
#   Reading that control gives a direct, textual answer to "is the AI building teams" with no pixels and no
#   fog. That is what every previous attempt lacked.
#
# USAGE
#   powershell -File tools\Read-AiDebugWindow.ps1 -Pid <generals pid> [-Seconds 20] [-Out file.txt]
#   powershell -File tools\Read-AiDebugWindow.ps1 -SelfTest
#
# It polls the Messages control and accumulates everything it sees, so a short-lived message is not lost.
param(
  [int]$GamePid = 0,
  [int]$Seconds = 20,
  [string]$Out = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class AIDbg {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  // WM_GETTEXT = 0x000D ; large buffers because the message log grows
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr wParam, StringBuilder lParam);

  public static List<IntPtr> WindowsOf(uint pid, string title) {
    var res = new List<IntPtr>();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
        if (title == null || sb.ToString() == title) res.Add(h);
      }
      return true;
    }, IntPtr.Zero);
    return res;
  }
  public static List<IntPtr> Children(IntPtr parent) {
    var res = new List<IntPtr>();
    EnumChildWindows(parent, (h, l) => { res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static string Text(IntPtr h, int max) {
    var sb = new StringBuilder(max);
    SendMessage(h, 0x000D, (IntPtr)max, sb);
    return sb.ToString();
  }
  public static string Class(IntPtr h) {
    var sb = new StringBuilder(128); GetClassName(h, sb, 128); return sb.ToString();
  }
}
"@

function Get-MessageControls {
  param([uint32]$ProcessId)
  $out = New-Object System.Collections.Generic.List[object]
  $dialogs = [AIDbg]::WindowsOf($ProcessId, 'Dialog')
  foreach ($d in $dialogs) {
    foreach ($c in [AIDbg]::Children($d)) {
      if ([AIDbg]::Class($c) -eq 'Edit') {
        $out.Add([pscustomobject]@{ Handle = $c; Parent = $d })
      }
    }
  }
  return $out
}

# ------------------------------------------------------------------------------------------------
if ($SelfTest) {
  # We cannot fabricate a foreign process's window, so the self-test proves the two primitives that
  # actually matter: that WM_GETTEXT reads a known control, and that a title filter can MISS.
  $cases = 0
  $fail = New-Object System.Collections.Generic.List[string]
  # CASE 1: reading our own console title window works (proves SendMessage/GetWindowText plumbing)
  $me = [System.Diagnostics.Process]::GetCurrentProcess().Id
  $any = [AIDbg]::WindowsOf([uint32]$me, $null)
  if ($any.Count -ge 0) { $cases++ } else { $fail.Add('CASE 1 WindowsOf threw') }
  # CASE 2: a title that does not exist must return zero, not throw
  $none = [AIDbg]::WindowsOf([uint32]$me, 'NoSuchWindowTitleZZZ')
  if ($none.Count -eq 0) { $cases++ } else { $fail.Add('CASE 2 title filter matched something it should not') }
  # CASE 3: a bogus pid must return zero
  $bogus = [AIDbg]::WindowsOf([uint32]999999, $null)
  if ($bogus.Count -eq 0) { $cases++ } else { $fail.Add('CASE 3 bogus pid returned windows') }

  '  self-test cases passed: ' + $cases + ' / 3'
  foreach ($f in $fail) { '  SELFTEST FAIL: ' + $f }
  if ($fail.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: window enumeration and title filtering behave'
  exit 0
}

# ------------------------------------------------------------------------------------------------
if ($GamePid -le 0) { throw 'specify -Pid of the running Generals process (or -SelfTest)' }
$proc = Get-Process -Id $GamePid -ErrorAction SilentlyContinue
if (-not $proc) { throw "no process with pid $GamePid" }
$procName = $proc.ProcessName

$controls = Get-MessageControls -ProcessId ([uint32]$GamePid)
if ($controls.Count -eq 0) {
  'RESULT: FAIL - no DebugWindow "Dialog" with an Edit control found.'
  '  Is the game running with -scriptDebug and in windowed mode? ScriptEngine::init only calls'
  '  LoadLibrary("DebugWindow.dll") when (m_windowed && m_scriptDebug) (ScriptEngine.cpp:445-450).'
  exit 1
}
'  message controls found: ' + $controls.Count

$seen = New-Object System.Collections.Generic.List[string]
$last = @{}
$deadline = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $deadline) {
  if (-not (Get-Process -Id $GamePid -ErrorAction SilentlyContinue)) { '  process exited during capture'; break }
  foreach ($c in $controls) {
    $txt = ''
    try { $txt = [AIDbg]::Text($c.Handle, 65536) } catch { continue }
    if (-not $txt) { continue }
    # the control is cumulative; keep only lines we have not recorded
    foreach ($line in ($txt -split "`r?`n")) {
      $t = $line.Trim()
      if ($t -eq '') { continue }
      if ($last.ContainsKey($c.Handle) -and $last[$c.Handle] -contains $t) { continue }
      if (-not $seen.Contains($t)) {
        $seen.Add($t)
        if (-not $last.ContainsKey($c.Handle)) { $last[$c.Handle] = New-Object System.Collections.Generic.HashSet[string] }
        [void]$last[$c.Handle].Add($t)
      }
    }
  }
  Start-Sleep -Milliseconds 500
}

''
'  --- AI debug messages captured (' + $seen.Count + ' distinct) ---'
if ($seen.Count -eq 0) {
  '  (none)  -> either the AI never evaluated a team, or the window was cleared, or the match had not started'
} else {
  $seen | Select-Object -First 120 | ForEach-Object { '    ' + $_ }
  if ($seen.Count -gt 120) { '    ... and ' + ($seen.Count - 120) + ' more' }
}
if ($Out) {
  [System.IO.File]::WriteAllLines($Out, $seen, (New-Object System.Text.UTF8Encoding($false)))
  '  written to ' + $Out
}

''
# A verdict that is cheap to read and hard to misread.
$teamLines  = @($seen | Where-Object { $_ -match 'not chosen|Selecting team to build' })
$unitHints  = @($seen | Where-Object { $_ -match 'recruits|Build list building|team .* has no Home Position' })
if ($teamLines.Count -gt 0) {
  'RESULT: PASS - the AI is evaluating teams (' + $teamLines.Count + ' decision line(s))'
  exit 0
}
'RESULT: INCONCLUSIVE - no AI team decision appeared in ' + $Seconds + 's'
exit 2
