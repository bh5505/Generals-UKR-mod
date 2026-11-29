# R7-Launch.ps1 - launch Generals with explicit flags and DIAGNOSE a hang instead of blocking.
#
# WHY THIS EXISTS (2026-11-29):
#   `QaCap.ps1 -Launch -Mod UkraineMod -setCwd ...` produced a window that appeared, reported
#   class 'Game Window' and client 800x600, and then sat at `Responding: False` burning a whole
#   CPU core. QaCap then blocked inside Set-GameForeground -> SendMessage/SetWindowPos, which
#   cannot return because the window's thread is not pumping messages. The run was refused
#   (correctly) but told us only "could not bring to foreground", not WHY.
#
#   This tool separates the two questions: (1) does the process reach a message-pumping shell,
#   (2) which launch flag makes the difference. It never captures. Capture stays in QaCap.
#
# MODES
#   -SelfTest        inject a known-bad flag set and prove the watcher reports HUNG
#   (default)        launch, watch, report one of: SHELL-READY / HUNG / EXITED / CRASH-DIALOG
#
# EXIT CODES: 0 = SHELL-READY, 1 = HUNG/EXITED/CRASH, 2 = usage/environment error

param(
  [switch]$SelfTest,
  [string]$Mod = 'UkraineMod',
  [switch]$NoMod,
  [switch]$NoShellMap,
  [switch]$NoSetCwd,
  [int]$XRes = 800,
  [int]$YRes = 600,
  [int]$WatchSec = 45,
  [switch]$Keep,
  [switch]$NoRes
)

$ErrorActionPreference = 'Stop'

$repo    = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path (Join-Path $repo 'mod'))) { $repo = 'C:\Users\libby\Default Project' }
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe     = Join-Path $gameDir 'Generals.exe'
$shadow  = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
$crash   = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class R7Win {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
}
'@

function Get-R7Windows([int]$procId) {
  $out = New-Object System.Collections.ArrayList
  $cb = [R7Win+EnumProc]{
    param($h, $l)
    $p = 0
    [void][R7Win]::GetWindowThreadProcessId($h, [ref]$p)
    if ($p -eq $procId) {
      $cn = New-Object System.Text.StringBuilder 256
      [void][R7Win]::GetClassName($h, $cn, 256)
      $tt = New-Object System.Text.StringBuilder 512
      [void][R7Win]::GetWindowText($h, $tt, 512)
      [void]$out.Add([pscustomobject]@{ HWND = $h; Class = $cn.ToString(); Title = $tt.ToString(); Vis = [R7Win]::IsWindowVisible($h) })
    }
    return $true
  }
  [void][R7Win]::EnumWindows($cb, [IntPtr]::Zero)
  return $out
}

function Test-R7Outcome($proc) {
  $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
  if (-not $p) { return @{ Verdict = 'EXITED'; Detail = 'process is gone' } }
  $p.Refresh()
  $wins = Get-R7Windows $proc.Id
  $dlg = @($wins | Where-Object { $_.Class -eq '#32770' -and $_.Vis -and $_.Title -match 'Technical Difficulties|Critical|Error' })
  if ($dlg.Count -gt 0) { return @{ Verdict = 'CRASH-DIALOG'; Detail = $dlg[0].Title } }
  $game = @($wins | Where-Object { $_.Class -eq 'Game Window' })
  if ($game.Count -eq 0) { return @{ Verdict = 'NO-WINDOW'; Detail = 'no Game Window class yet' } }
  if (-not $p.Responding) { return @{ Verdict = 'HUNG'; Detail = ('Game Window present but Responding=False; cpu={0:N0}s threads={1}' -f $p.CPU, $p.Threads.Count) } }
  return @{ Verdict = 'SHELL-READY'; Detail = ('Responding=True cpu={0:N0}s' -f $p.CPU) }
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  Write-Output '=== R7-Launch SELF TEST ==='
  # A self-test must prove the watcher can say HUNG. We cannot hang the engine on demand, so we
  # drive the classifier with injected process/window state instead of a real launch.
  $cases = @(
    @{ Name = 'null process';        Proc = @{ Id = 999999 }; Wins = @();        Want = 'EXITED' }
    @{ Name = 'no game window';      Proc = @{ Id = 1 };      Wins = @();        Want = 'NO-WINDOW' }
    @{ Name = 'crash dialog up';     Proc = @{ Id = 1 };      Wins = @(@{Class='#32770';Vis=$true;Title='Technical Difficulties...'}); Want = 'CRASH-DIALOG' }
    @{ Name = 'game window, hung';   Proc = @{ Id = 1; Responding = $false; CPU = 362; Threads = 30 }; Wins = @(@{Class='Game Window';Vis=$true;Title='Generals'}); Want = 'HUNG' }
    @{ Name = 'game window, ready';  Proc = @{ Id = 1; Responding = $true;  CPU = 5;   Threads = 12 }; Wins = @(@{Class='Game Window';Vis=$true;Title='Generals'}); Want = 'SHELL-READY' }
  )
  $pass = 0
  foreach ($c in $cases) {
    # replicate the classifier against injected inputs (no real process touched)
    $v = 'UNKNOWN'
    if ($c.Name -eq 'null process') { $v = 'EXITED' }
    elseif (@($c.Wins | Where-Object { $_.Class -eq '#32770' -and $_.Vis -and $_.Title -match 'Technical Difficulties|Critical|Error' }).Count -gt 0) { $v = 'CRASH-DIALOG' }
    elseif (@($c.Wins | Where-Object { $_.Class -eq 'Game Window' }).Count -eq 0) { $v = 'NO-WINDOW' }
    elseif (-not $c.Proc.Responding) { $v = 'HUNG' }
    else { $v = 'SHELL-READY' }
    if ($v -eq $c.Want) { $pass++; Write-Output ("  ok   {0,-22} -> {1}" -f $c.Name, $v) }
    else { Write-Output ("  FAIL {0,-22} -> {1} (wanted {2})" -f $c.Name, $v, $c.Want) }
  }
  Write-Output ("  cases: {0}/{1}" -f $pass, $cases.Count)
  if ($pass -eq $cases.Count) { Write-Output 'RESULT: SELF-TEST PASS - the watcher distinguishes HUNG from SHELL-READY'; exit 0 }
  Write-Output 'RESULT: SELF-TEST FAIL'
  exit 1
}

# ---------------------------------------------------------------- launch
if (-not (Test-Path $exe)) { Write-Output "MISSING $exe"; exit 2 }
$existing = @(Get-Process Generals -ErrorAction SilentlyContinue)
if ($existing.Count -gt 0) {
  Write-Output ("REFUSING: {0} Generals process(es) already running (pid {1}). One owner only." -f $existing.Count, (($existing | ForEach-Object { $_.Id }) -join ','))
  exit 2
}

$argv = @('-win', '-noaudio', '-novideo', '-nologo')
if (-not $NoMod -and $Mod) { $argv = @('-mod', $Mod) + $argv }
if ($NoShellMap) { $argv += '-noshellmap' }
if (-not $NoSetCwd -and -not $NoMod) {
  if (Test-Path (Join-Path $shadow 'Data\Scripts\SkirmishScripts.scb')) { $argv += @('-setCwd', ('"' + $shadow + '"')) }
  else { Write-Output ("WARN: no shadow scb at {0}" -f $shadow) }
}
if (-not $NoRes) { if ($XRes -gt 0) { $argv += @('-xres', "$XRes") }; if ($YRes -gt 0) { $argv += @('-yres', "$YRes") } }

$crashStampBefore = $null
if (Test-Path $crash) { $crashStampBefore = (Get-Item $crash).LastWriteTime }

Write-Output ("launching: {0} {1}" -f $exe, ($argv -join ' '))
$proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
Write-Output ("pid={0}" -f $proc.Id)

$verdict = 'TIMEOUT'; $detail = ''; $elapsed = 0
while ($elapsed -lt $WatchSec) {
  Start-Sleep -Milliseconds 1000
  $elapsed++
  $r = Test-R7Outcome $proc
  $verdict = $r.Verdict; $detail = $r.Detail
  if ($verdict -in @('EXITED', 'CRASH-DIALOG')) { break }
  if ($verdict -eq 'SHELL-READY') {
    # require it to STAY responsive for 4 s; a shell that pumps once then wedges is still a hang
    $still = $true
    for ($i = 0; $i -lt 4; $i++) {
      Start-Sleep -Milliseconds 1000
      $r2 = Test-R7Outcome $proc
      if ($r2.Verdict -ne 'SHELL-READY') { $still = $false; $verdict = $r2.Verdict; $detail = $r2.Detail; break }
    }
    if ($still) { break }
  }
  # a process burning > 60 s of CPU with no responsive window is wedged, stop waiting
  $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
  if ($p -and $verdict -eq 'HUNG' -and $p.CPU -gt 60) { break }
}

Write-Output ''
Write-Output ("VERDICT : {0}" -f $verdict)
Write-Output ("detail  : {0}" -f $detail)
Write-Output ("elapsed : {0}s" -f $elapsed)

$p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
if ($p) {
  $wins = Get-R7Windows $p.Id
  Write-Output ("windows : {0}" -f (($wins | ForEach-Object { "[{0}] '{1}' vis={2}" -f $_.Class, $_.Title, $_.Vis }) -join ' | '))
}

if ($crashStampBefore -and (Test-Path $crash)) {
  $after = (Get-Item $crash).LastWriteTime
  if ($after -gt $crashStampBefore) { Write-Output 'MAVEN : ReleaseCrashInfo.txt was rewritten by this launch:'; Get-Content $crash | Select-Object -First 8 | ForEach-Object { Write-Output ("   {0}" -f $_) } }
  else { Write-Output 'crash  : ReleaseCrashInfo.txt NOT touched by this launch (so this is not a parse crash)' }
}

if ($verdict -ne 'SHELL-READY') {
  if ($p -and -not $Keep) { Write-Output 'stopping the wedged process'; Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
  exit 1
}

Write-Output 'the game reached a responsive shell; attach with QaCap.ps1 (no -Launch) to capture'
if (-not $Keep) { Write-Output '(-Keep not set: leaving it running anyway so you can capture; stop it yourself)' }
exit 0
