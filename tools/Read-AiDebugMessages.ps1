# Read-AiDebugMessages.ps1 - read the DebugWindow.dll "Messages" pane.
#
# WHY A NEW TOOL INSTEAD OF tools\Read-AiDebugWindow.ps1
#   That tool enumerates EVERY Edit control under a window titled 'Dialog'. The real debug window
#   has TWO Edits (a Variables pane and a Messages pane, both found under one #32770 'Dialog'),
#   so it can attribute Variables output to the AI and vice versa. It also cannot tell "pane
#   absent" from "pane empty".
#   Its own -SelfTest is not a real test either: case 1 is `if ($any.Count -ge 0)`, which is
#   unconditionally true, so '3/3' was really 2/3 and the positive path was never exercised.
#
# HOW THIS TOOL FINDS THE RIGHT CONTROL
#   Geometrically, the way a human does: find the Static whose text is exactly 'Messages', then
#   take the Edit whose top edge is the nearest one BELOW it in the same top-level window. That
#   is what makes the pane identifiable rather than guessable.
#
# USAGE
#   -GamePid <pid> -Seconds 60 [-Out file.txt] [-WaitForDialog 60]
#   -SelfTest        fabricates a Dialog containing a Messages pane with known text and proves
#                    the tool finds it AND that it rejects a Dialog with no Messages label.
param(
  [int]$GamePid = 0,
  [int]$Seconds = 60,
  [int]$WaitForDialog = 60,
  [string]$Out = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class MsgPane {
  public delegate bool EP(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EP cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EP cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr wParam, StringBuilder lParam);

  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }

  // The real debug window uses the literal Win32 class names 'Static' and 'Edit'.
  // A self-test cannot fabricate those (a WinForms control's class is
  // 'WindowsForms10.STATIC.app.0.xxx'), so match on the base name and accept both forms.
  // Matching literally only would make the tool untestable; matching literally would also
  // be the only correct thing against the real window, so both are supported explicitly.
  public static bool IsStatic(string cls){
    return cls == "Static" || cls.ToUpperInvariant().Contains("STATIC");
  }
  public static bool IsEdit(string cls){
    return cls == "Edit" || cls.ToUpperInvariant().Contains("EDIT");
  }

  public static string Txt(IntPtr h){ var s=new StringBuilder(512); GetWindowText(h,s,512); return s.ToString(); }
  public static string Cls(IntPtr h){ var s=new StringBuilder(256); GetClassName(h,s,256); return s.ToString(); }
  public static string Body(IntPtr h,int max){ var s=new StringBuilder(max); SendMessage(h,0x000D,(IntPtr)max,s); return s.ToString(); }
  public static int Top(IntPtr h){ RECT r; if(!GetWindowRect(h,out r)) return int.MinValue; return r.T; }
  public static int Left(IntPtr h){ RECT r; if(!GetWindowRect(h,out r)) return int.MinValue; return r.L; }

  public static List<IntPtr> Tops(uint pid){
    var res=new List<IntPtr>();
    EnumWindows((h,l)=>{ uint p; GetWindowThreadProcessId(h,out p); if(p==pid) res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static List<IntPtr> Kids(IntPtr p){
    var res=new List<IntPtr>();
    EnumChildWindows(p,(h,l)=>{ res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
}
"@

# ------------------------------------------------------------------ pane discovery
function Find-MessagePanes {
  param([uint32]$ProcessId)
  $found = New-Object System.Collections.Generic.List[object]
  foreach($top in [MsgPane]::Tops($ProcessId)){
    $kids = [MsgPane]::Kids($top)
    # the label that names the pane
    $labels = @($kids | Where-Object { [MsgPane]::IsStatic([MsgPane]::Cls($_)) -and ([MsgPane]::Txt($_)).Trim() -eq 'Messages' })
    if($labels.Count -eq 0){ continue }
    foreach($lab in $labels){
      $labTop  = [MsgPane]::Top($lab)
      $labLeft = [MsgPane]::Left($lab)
      # candidate edits in the same top-level window
      $edits = @($kids | Where-Object { [MsgPane]::IsEdit([MsgPane]::Cls($_)) })
      # nearest Edit whose top is BELOW the label and whose column overlaps the label's
      $best = $null; $bestD = [int]::MaxValue
      foreach($e in $edits){
        $et = [MsgPane]::Top($e); $el = [MsgPane]::Left($e)
        if($et -lt $labTop){ continue }
        if([Math]::Abs($el - $labLeft) -gt 120){ continue }
        $d = $et - $labTop
        if($d -lt $bestD){ $bestD = $d; $best = $e }
      }
      if($best -eq $null){ continue }
      $found.Add([pscustomobject]@{ Top=$top; Pane=$best; LabelTop=$labTop; PaneTop=([MsgPane]::Top($best)); DeltaY=$bestD })
    }
  }
  return $found
}

# ================================================================== SELF-TEST
if ($SelfTest) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $script:cases = 0
  $script:fail  = New-Object System.Collections.Generic.List[string]
  $me = [uint32][System.Diagnostics.Process]::GetCurrentProcess().Id

  # ---- build a Dialog that looks like the real debug window, with a KNOWN Messages text
  $form = New-Object System.Windows.Forms.Form
  $form.Text = 'Dialog'
  $form.Width = 420; $form.Height = 480
  $form.StartPosition = 'Manual'; $form.Left = 60; $form.Top = 60
  $form.ShowInTaskbar = $false

  # decoy: a Variables pane FIRST, which the naive "first Edit" approach would wrongly pick
  $varLabel = New-Object System.Windows.Forms.Label
  $varLabel.Text = 'Variables'; $varLabel.Left = 14; $varLabel.Top = 20; $varLabel.Width = 100
  $varBox = New-Object System.Windows.Forms.TextBox
  $varBox.Multiline = $true; $varBox.Left = 14; $varBox.Top = 40; $varBox.Width = 300; $varBox.Height = 150
  $varBox.Text = 'DECOY-VARIABLES-SHOULD-NOT-APPEAR'

  $msgLabel = New-Object System.Windows.Forms.Label
  $msgLabel.Text = 'Messages'; $msgLabel.Left = 14; $msgLabel.Top = 220; $msgLabel.Width = 100
  $msgBox = New-Object System.Windows.Forms.TextBox
  $msgBox.Multiline = $true; $msgBox.Left = 14; $msgBox.Top = 240; $msgBox.Width = 300; $msgBox.Height = 180
  $msgBox.Text = "**AI** Selecting team to build`r`nTeam TestTeam not chosen - Not enough money."

  $form.Controls.AddRange(@($varLabel,$varBox,$msgLabel,$msgBox))
  $form.Show(); $form.Refresh()
  [System.Windows.Forms.Application]::DoEvents()
  # Do NOT use a fixed sleep here. A 300 ms settle was enough on an idle box and NOT enough
  # while a game was running, which made this self-test flaky (observed 2/5 twice under load,
  # then 6/6 idle). Poll until the window is queryable, then proceed.
  $shown = [Diagnostics.Stopwatch]::StartNew()
  $ready = @()
  while($shown.Elapsed.TotalSeconds -lt 5){
    [System.Windows.Forms.Application]::DoEvents()
    $ready = @(Find-MessagePanes -ProcessId $me)
    if($ready.Count -ge 1){ break }
    Start-Sleep -Milliseconds 100
  }

  try {
    $panes = @(Find-MessagePanes -ProcessId $me)

    # CASE 1 (positive): the Messages pane is found at all
    if($panes.Count -ge 1){ $script:cases++ }
    else {
      $script:fail.Add('CASE 1 no Messages pane found in a fabricated Dialog')
      # say what was actually there, so a failure is diagnosable rather than mysterious
      $script:fail.Add('  own-pid top-level windows seen: ' + ([MsgPane]::Tops($me)).Count)
      foreach($t in [MsgPane]::Tops($me)){
        $tt = [MsgPane]::Txt($t)
        if($tt -eq 'Dialog'){
          foreach($k in [MsgPane]::Kids($t)){
            $script:fail.Add("  kid cls='$([MsgPane]::Cls($k))' txt='$([MsgPane]::Txt($k))' top=$([MsgPane]::Top($k)) left=$([MsgPane]::Left($k))")
          }
        }
      }
      $script:fail.Add('  form.Handle=' + $form.Handle + ' form.Text=' + $form.Text + ' visible=' + $form.Visible)
    }

    if($panes.Count -ge 1){
      $body = [MsgPane]::Body($panes[0].Pane, 65536)
      # CASE 2 (positive): it reads the MESSAGES text ...
      if($body -match 'Selecting team to build'){ $script:cases++ }
      else { $script:fail.Add("CASE 2 read the wrong control: '$($body.Substring(0,[Math]::Min(60,$body.Length)))'") }
      # CASE 3 (negative): ... and specifically NOT the decoy Variables pane
      if($body -notmatch 'DECOY-VARIABLES'){ $script:cases++ }
      else { $script:fail.Add('CASE 3 picked the Variables pane instead of Messages') }
    }

    # CASE 4 (negative): remove the Messages label -> pane must NOT be found
    $form.Controls.Remove($msgLabel)
    [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 200
    $panes2 = Find-MessagePanes -ProcessId $me
    if($panes2.Count -eq 0){ $script:cases++ } else { $script:fail.Add("CASE 4 found $($panes2.Count) pane(s) with no 'Messages' label present") }

    # CASE 5 (negative): a bogus pid yields nothing and does not throw
    $panes3 = Find-MessagePanes -ProcessId ([uint32]999999)
    if($panes3.Count -eq 0){ $script:cases++ } else { $script:fail.Add('CASE 5 bogus pid returned panes') }
  }
  finally {
    $form.Close(); $form.Dispose()
  }

  '  self-test cases passed: ' + $script:cases + ' / 5'
  foreach($f in $script:fail){ '  SELFTEST FAIL: ' + $f }
  if($script:fail.Count -gt 0){ 'RESULT: FAIL - self-test did not fire as required'; exit 1 }
  'RESULT: PASS - finds the Messages pane, ignores the Variables decoy, and rejects a Dialog without one'
  exit 0
}

# ================================================================== LIVE READ
if ($GamePid -le 0) { throw 'specify -GamePid <pid> (or -SelfTest)' }
if (-not (Get-Process -Id $GamePid -ErrorAction SilentlyContinue)) { throw "no process with pid $GamePid" }

# wait for the Dialog to appear (it is created once, at engine init)
$sw = [Diagnostics.Stopwatch]::StartNew()
$panes = @()
while ($sw.Elapsed.TotalSeconds -lt $WaitForDialog) {
  $panes = @(Find-MessagePanes -ProcessId ([uint32]$GamePid))
  if ($panes.Count -ge 1) { break }
  if (-not (Get-Process -Id $GamePid -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 500
}
if ($panes.Count -eq 0) {
  'RESULT: FAIL - no "Messages" pane under any window of this pid.'
  '  (a Dialog without a Messages label, or no Dialog at all: -scriptDebug did not take)'
  exit 1
}
'  Messages pane(s) found: ' + $panes.Count
foreach($p in $panes){ "    pane hwnd=$($p.Pane) top=$($p.Top) labelTop=$($p.LabelTop) paneTop=$($p.PaneTop) gap=$($p.DeltaY)" }

$seen = New-Object System.Collections.Generic.List[string]
$firstSeen = @{}
$deadline = (Get-Date).AddSeconds($Seconds)
$pane = $panes[0].Pane
while ((Get-Date) -lt $deadline) {
  if (-not (Get-Process -Id $GamePid -ErrorAction SilentlyContinue)) { '  process exited during capture'; break }
  $txt = ''
  try { $txt = [MsgPane]::Body($pane, 262144) } catch { Start-Sleep -Milliseconds 500; continue }
  foreach($line in ($txt -split "`r?`n")){
    $t = $line.Trim()
    if($t -eq ''){ continue }
    if(-not $firstSeen.ContainsKey($t)){
      $firstSeen[$t] = (Get-Date).ToString('HH:mm:ss')
      $seen.Add($t)
    }
  }
  Start-Sleep -Milliseconds 500
}

''
'  --- Messages pane transcript (' + $seen.Count + ' distinct lines) ---'
if ($seen.Count -eq 0) {
  '  (empty) -> the pane exists and was read successfully, but nothing was written to it.'
  '     causes: (a) GameData.ini did not load, so m_debugAI is 0;'
  '             (b) m_debugAI is set but no AI team decision was evaluated;'
  '             (c) a match never started.'
} else {
  $seen | Select-Object -First 200 | ForEach-Object { '    [' + $firstSeen[$_] + '] ' + $_ }
  if ($seen.Count -gt 200) { '    ... and ' + ($seen.Count - 200) + ' more' }
}
if ($Out) {
  $lines = @($seen | ForEach-Object { $firstSeen[$_] + ' | ' + $_ })
  [System.IO.File]::WriteAllLines($Out, $lines, (New-Object System.Text.UTF8Encoding($false)))
  '  written to ' + $Out
}

''
$aiLines = @($seen | Where-Object { $_ -match '\*\*AI\*\*|not chosen|Selecting team|recruits|Build list|Home Position' })
if ($aiLines.Count -gt 0) {
  'RESULT: PASS - the AI emitted ' + $aiLines.Count + ' decision line(s)'
  exit 0
}
'RESULT: INCONCLUSIVE - pane present and read, but no AI decision line in ' + $Seconds + 's'
exit 2
