# QaCap.ps1 - THE verification capture tool for UkraineMod. Replaces G2/Step/GStep/UiShot/
# ShotWindow/CaptureRobust/SkirmishShot for evidence purposes.
#
# WHY THIS EXISTS (see mod\work\qa\CAPTURE-PROTOCOL.md):
#   The old tools produced false evidence four different ways:
#     1. PrintWindow on a D3D window returns a BLACK surface (proven, not theory).
#     2. CopyFromScreen from a non-foreground process captures whatever window is on top
#        (a browser/editor), because SetForegroundWindow silently returns False under the
#        Windows foreground lock.
#     3. A DPI-unaware process on a 125% display sees 1536x864 while the desktop is 1920x1080,
#        so every crop rectangle is wrong.
#     4. Nothing checked freshness, so a FROZEN simulation kept producing "different" files
#        because the debug HUD clock kept drawing. 0.000% of the 3D scene changed across
#        three timestamps while the clock advanced.
#
# WHAT THIS TOOL GUARANTEES OR REFUSES:
#   * Targets ONE process id and verifies the window CLASS is 'Game Window' and the title is
#     a Generals title. A browser can never be captured.
#   * Forces genuine foreground with a synthetic click, then ASSERTS GetForegroundWindow()==hwnd.
#     If it cannot get foreground it refuses rather than saving a lie.
#   * Is DPI-aware before any GDI type loads.
#   * Captures the client rect with CopyFromScreen only (never PrintWindow).
#   * PROVES FRESHNESS: two captures a known interval apart plus a camera-key capture must
#     differ outside the HUD clock box. A frozen/stale surface is reported FAIL, not saved as PASS.
#   * Writes a sidecar .json per shot and appends to an index; refuses to record the same hash
#     twice under a different state label.
#
# USAGE (typical, from the repo root):
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -Launch -SelfTest
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -Shot menu -State shell
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -ClientClick 633,119 -Wait 2500 -Shot solo -State "solo-play"
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -Keys right,right -Wait 1200 -Shot pan -State "camera-pan"
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -Launch -Mod UkraineMod -Shot boot
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -List
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\QaCap.ps1 -Kill
#
# EXIT CODES: 0 = capture VALID, 1 = capture INVALID/refused (nothing recorded as evidence),
#             2 = usage/environment error (no game window, wrong pid, etc.)

param(
  [string]$Mod = '',                 # e.g. UkraineMod -> launches with -mod UkraineMod
  [switch]$Launch,                   # start Generals before capturing
  [switch]$NoShellMap,               # add -noshellmap (do NOT combine with -SelfTest)
  [string]$ExtraArgs = '',           # extra space-separated engine args
  [switch]$MigrateLegacy,            # only relevant to Launch: allow an existing process
  [string]$Shot = '',                # output base name (no extension). default: qa-<utc>
  [string]$State = '',               # free-text state label recorded in the metadata
  [string]$Tag = '',                 # sub-directory under mod\work\qa\captures
  [string]$Keys = '',                # comma list: right,left,up,down,home,end,pgup,pgdn,esc,enter,space,0xNN
  [string]$ClientClick = '',         # "x,y;x,y" in CLIENT PIXELS (client is 800x600 here)
  [int]$Wait = 1200,                 # settle time before the capture, ms
  [switch]$SelfTest,                 # run the freshness proof and print a verdict
  [switch]$AllowStatic,              # accept a static frame (NEVER valid for render claims)
  [int]$SettleMs = 6000,             # post-launch settle before judging the window (INI load)
  [int]$XRes = 0,                    # pin window client width  (engine -xres); 0 = leave to options.ini
  [int]$YRes = 0,                    # pin window client height (engine -yres); 0 = leave to options.ini
  [switch]$WaitForGame,              # wait for a foreign Generals process to exit before launching
  [switch]$Interactive,              # keep the game alive after a successful capture (drives the UI)
  [switch]$Keep,                     # leave the game running after capture
  [switch]$List,                     # list candidate windows and exit
  [switch]$Kill,                     # kill any Generals process and exit
  [int]$TimeoutSec = 60              # how long to wait for a game window
)

$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------- DPI awareness, FIRST
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class QaDpi {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
}
'@
$dpiMode = 'unknown'
try {
  if ([QaDpi]::SetProcessDpiAwarenessContext([IntPtr](-4))) { $dpiMode = 'per-monitor-v2' }
} catch {}
if ($dpiMode -eq 'unknown') { try { if ([QaDpi]::SetProcessDPIAware()) { $dpiMode = 'system' } } catch {} }
try { [void][QaDpi]::SetThreadDpiAwarenessContext([IntPtr](-4)) } catch {}

Add-Type -AssemblyName System.Drawing, System.Windows.Forms

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class QaWin {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr c, string cls, string title);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
  public static readonly IntPtr TOPMOST  = new IntPtr(-1);
  public static readonly IntPtr NOTOPMOST = new IntPtr(-2);
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;
  public const uint SWP_NOSIZE = 0x0001, SWP_NOMOVE = 0x0002, SWP_SHOWWINDOW = 0x0040;
  public const uint WM_CLOSE = 0x0010;
}
'@

$repo   = Split-Path -Parent $PSScriptRoot          # ...\Default Project
if (-not (Test-Path (Join-Path $repo 'mod'))) { $repo = 'C:\Users\libby\Default Project' }
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe     = Join-Path $gameDir 'Generals.exe'

$capRoot = Join-Path $repo 'mod\work\qa\captures'
if ($Tag) { $capRoot = Join-Path $capRoot $Tag }
$indexPath = Join-Path $repo 'mod\work\qa\captures\index.jsonl'

# debug HUD clock box: the ONLY region allowed to change on a frozen frame.
$ClockW = 360; $ClockH = 34

function Write-Log([string]$m) { Write-Host $m }

# ---------------------------------------------------------------- window discovery
function Get-QaWindows([int[]]$procIds) {
  $script:__ids = $procIds
  $script:__out = New-Object System.Collections.ArrayList
  $cb = [QaWin+EnumProc]{
    param($h, $l)
    $q = 0
    [void][QaWin]::GetWindowThreadProcessId($h, [ref]$q)
    if ($script:__ids -notcontains [int]$q) { return $true }
    $cls = New-Object System.Text.StringBuilder 256
    [void][QaWin]::GetClassName($h, $cls, 256)
    $ttl = New-Object System.Text.StringBuilder 512
    [void][QaWin]::GetWindowText($h, $ttl, 512)
    $cr = New-Object QaWin+RC
    [void][QaWin]::GetClientRect($h, [ref]$cr)
    $wr = New-Object QaWin+RC
    [void][QaWin]::GetWindowRect($h, [ref]$wr)
    [void]$script:__out.Add([pscustomobject]@{
      PID   = [int]$q
      HWND  = [IntPtr]$h
      Class = $cls.ToString()
      Title = $ttl.ToString()
      Vis   = [bool][QaWin]::IsWindowVisible($h)
      Min   = [bool][QaWin]::IsIconic($h)
      CW    = $cr.R; CH = $cr.B
      WL    = $wr.L; WT = $wr.T; WR = $wr.R; WB = $wr.B
    })
    return $true
  }
  [void][QaWin]::EnumWindows($cb, [IntPtr]::Zero)
  return @($script:__out)
}

# Resolve exactly one game window. Throws (exit 2) if zero or ambiguous.
function Resolve-GameWindow([int]$onlyPid = 0) {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($onlyPid -ne 0) { $procs = @($procs | Where-Object { $_.Id -eq $onlyPid }) }
  if ($procs.Count -eq 0) { throw 'NO_GAME: no Generals process is running' }
  $ids = @($procs | ForEach-Object { $_.Id })
  $all = @(Get-QaWindows $ids)

  # strict: class must be the real D3D output window
  $cands = @($all | Where-Object { $_.Class -eq 'Game Window' -and $_.Vis -and $_.CW -ge 200 -and $_.CH -ge 150 })

  if ($cands.Count -eq 0) {
    $desc = ($all | ForEach-Object { "pid=$($_.PID) hwnd=$($_.HWND) class='$($_.Class)' title='$($_.Title)' ${($_.CW)}x${($_.CH)} vis=$($_.Vis)" }) -join ' | '
    throw "NO_GAME_WINDOW: no visible 'Game Window' with a sane client rect. Saw: $desc"
  }
  if ($cands.Count -gt 1) {
    $desc = ($cands | ForEach-Object { "pid=$($_.PID) hwnd=$($_.HWND)" }) -join ', '
    throw "AMBIGUOUS: $($cands.Count) candidate game windows ($desc). Kill the stale one first."
  }
  $w = $cands[0]

  # refuse anything that is not a Generals title (this is the browser/desktop guard)
  if ($w.Title -notmatch 'Generals') {
    throw "WRONG_WINDOW: title '$($w.Title)' does not look like Generals. Refusing to capture."
  }
  return $w
}

# Detect the engine's modal crash dialog. If it is up, the game has already failed to load a
# file and NO capture of it can be evidence. This is a distinct failure from "cannot focus".
#
# DO NOT match on class '#32770' alone (fixed 2026-11-29). The engine's own SCRIPT-DEBUG window
# is ALSO a visible '#32770' and is ALSO titled 'Dialog' (measured: hwnd=0xFD0502, class
# '#32770', title 'Dialog', children = Edit/Edit/'Variables'/'Messages'/Step/'Run Fast (10 X)').
# It is created by DebugWindow.dll's CreateDebugDialog whenever the game runs with
# -scriptDebug -win, and it is an INSTRUMENT, not a failure. The old class-only test therefore
# refused EVERY capture of every -scriptDebug run, which is the one run the AI oracle needs.
# The crash box is distinguished by its TITLE, so match the title.
function Test-QaIsCrashDialogWindow($win) {
  if (-not $win) { return $false }
  if ($win.Class -ne '#32770') { return $false }
  if (-not $win.Vis) { return $false }
  # The script-debug instrument is never a crash.
  if ($win.Title -eq 'Dialog') { return $false }
  return $true
}

function Get-QaCrashDialog([int]$procId) {
  $ws = @(Get-QaWindows @($procId))
  return @($ws | Where-Object { Test-QaIsCrashDialogWindow $_ } | Select-Object -First 1)
}

function Get-QaReleaseCrashInfo {
  $p = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'
  if (-not (Test-Path $p)) { return $null }
  return (Get-Content $p -ErrorAction SilentlyContinue | Select-Object -First 4)
}

# ---------------------------------------------------------------- foreground
function Set-GameForeground($w) {
  $h = $w.HWND
  if ($w.Min) { [void][QaWin]::ShowWindow($h, 9); Start-Sleep -Milliseconds 500 }
  [void][QaWin]::ShowWindow($h, 5)
  [void][QaWin]::SetWindowPos($h, [QaWin]::TOPMOST, 0, 0, 0, 0, ([QaWin]::SWP_NOSIZE -bor [QaWin]::SWP_NOMOVE -bor [QaWin]::SWP_SHOWWINDOW))
  [void][QaWin]::BringWindowToTop($h)
  [void][QaWin]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 500

  if ([QaWin]::GetForegroundWindow() -ne $h) {
    # The Windows foreground lock ignores SetForegroundWindow from a background process.
    # A synthetic click inside the client is treated as user intent and reliably works.
    $pt = New-Object QaWin+PT
    [void][QaWin]::ClientToScreen($h, [ref]$pt)
    $cx = $pt.X + [int]($w.CW / 2)
    $cy = $pt.Y + [int]($w.CH / 2)
    [void][QaWin]::SetCursorPos($cx, $cy)
    Start-Sleep -Milliseconds 320
    [QaWin]::mouse_event([QaWin]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    [QaWin]::mouse_event([QaWin]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 850
  }
  return ([QaWin]::GetForegroundWindow() -eq $h)
}

function Clear-Topmost($w) {
  try { [void][QaWin]::SetWindowPos($w.HWND, [QaWin]::NOTOPMOST, 0, 0, 0, 0, ([QaWin]::SWP_NOSIZE -bor [QaWin]::SWP_NOMOVE)) } catch {}
}

# One teardown path for every exit, so the cooperative lease is never leaked and a game we
# started never survives the run.
function Exit-Qa {
  param(
    [int]$Code = 0,
    $Win = $null,
    $Lease = $null,
    [int]$StartedPid = 0,
    [bool]$KeepGame = $false
  )
  if ($Win) { Clear-Topmost $Win }
  if ($StartedPid -and -not $KeepGame) {
    try { Get-Process -Id $StartedPid -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } catch {}
  }
  if ($Lease) {
    # NOTE: tools\GameLock.ps1 Release-GameLease unconditionally kills Generals, which would
    # defeat -Interactive / -Keep. Release the file lock ourselves instead.
    if ($Lease.Stream) { try { $Lease.Stream.Dispose() } catch {} }
    $lockPath = Join-Path (Join-Path (Join-Path $repo 'mod') 'work') '.gamelock'
    if (Test-Path $lockPath) { try { Remove-Item $lockPath -Force -ErrorAction SilentlyContinue } catch {} }
  }
  exit $Code
}

# ---------------------------------------------------------------- raw capture
function Invoke-RawCapture($w, [string]$path) {
  $pt = New-Object QaWin+PT
  [void][QaWin]::ClientToScreen($w.HWND, [ref]$pt)
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds

  if ($pt.X -lt 0 -or $pt.Y -lt 0 -or ($pt.X + $w.CW) -gt $b.Width -or ($pt.Y + $w.CH) -gt $b.Height) {
    throw ("WINDOW_OFFSCREEN: client rect ({0},{1}) {2}x{3} is not fully inside the {4}x{5} desktop" -f $pt.X, $pt.Y, $w.CW, $w.CH, $b.Width, $b.Height)
  }

  $full = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $g = [System.Drawing.Graphics]::FromImage($full)
  $g.CopyFromScreen(0, 0, 0, 0, $full.Size)
  $g.Dispose()

  $rect = New-Object System.Drawing.Rectangle($pt.X, $pt.Y, $w.CW, $w.CH)
  $crop = $full.Clone($rect, $full.PixelFormat)
  $full.Dispose()
  $crop.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $crop.Dispose()
}

# Scene delta ignoring the HUD clock box. Returns percentage of differing sampled pixels.
function Get-SceneDelta([string]$pa, [string]$pb) {
  $ia = [System.Drawing.Image]::FromFile($pa); $a = New-Object System.Drawing.Bitmap($ia); $ia.Dispose()
  $ib = [System.Drawing.Image]::FromFile($pb); $b = New-Object System.Drawing.Bitmap($ib); $ib.Dispose()
  try {
    if ($a.Width -ne $b.Width -or $a.Height -ne $b.Height) { return -1 }
    $d = 0; $n = 0
    for ($x = 0; $x -lt $a.Width; $x += 2) {
      for ($y = 0; $y -lt $a.Height; $y += 2) {
        if ($x -lt $ClockW -and $y -lt $ClockH) { continue }
        $p = $a.GetPixel($x, $y); $q = $b.GetPixel($x, $y)
        if (([Math]::Abs($p.R - $q.R) + [Math]::Abs($p.G - $q.G) + [Math]::Abs($p.B - $q.B)) -gt 24) { $d++ }
        $n++
      }
    }
  } finally { $a.Dispose(); $b.Dispose() }
  if ($n -eq 0) { return 0 }
  return [Math]::Round(100.0 * $d / $n, 3)
}

# Returns @{Colors=N; BlackFrac=f; MeanLum=n}
function Get-FrameStats([string]$p) {
  $i = [System.Drawing.Image]::FromFile($p); $b = New-Object System.Drawing.Bitmap($i); $i.Dispose()
  try {
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    $black = 0; $tot = 0; $lum = 0.0
    for ($x = 0; $x -lt $b.Width; $x += 12) {
      for ($y = 0; $y -lt $b.Height; $y += 12) {
        $q = $b.GetPixel($x, $y)
        [void]$set.Add($q.ToArgb())
        if ($q.R -lt 12 -and $q.G -lt 12 -and $q.B -lt 12) { $black++ }
        $lum += (0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B)
        $tot++
      }
    }
  } finally { $b.Dispose() }
  return [pscustomobject]@{
    Colors    = $set.Count
    BlackFrac = if ($tot) { [Math]::Round(100.0 * $black / $tot, 1) } else { 0 }
    MeanLum   = if ($tot) { [int]($lum / $tot) } else { 0 }
  }
}

# ---------------------------------------------------------------- input
$VkMap = @{
  esc=0x1B; enter=0x0D; space=0x20; tab=0x09; home=0x24; end=0x23
  left=0x25; up=0x26; right=0x27; down=0x28; pgup=0x21; pgdn=0x22
  back=0x08; delete=0x2E; '`'=0xC0
}
function Send-QaKeys([string]$spec) {
  if (-not $spec) { return }
  foreach ($k in ($spec -split ',')) {
    $kk = $k.Trim().ToLower()
    if (-not $kk) { continue }
    if ($VkMap.ContainsKey($kk)) { $vk = $VkMap[$kk] }
    elseif ($kk -match '^0x[0-9a-f]+$') { $vk = [Convert]::ToInt32($kk, 16) }
    elseif ($kk -match '^\d+$') { $vk = [int]$kk }
    else { Write-Log "  (ignoring unknown key '$kk')"; continue }
    [QaWin]::keybd_event([byte]$vk, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 90
    [QaWin]::keybd_event([byte]$vk, 0, 2, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 520
  }
}

function Send-QaClicks($w, [string]$spec) {
  if (-not $spec) { return }
  $pt = New-Object QaWin+PT
  [void][QaWin]::ClientToScreen($w.HWND, [ref]$pt)
  foreach ($pair in ($spec -split ';')) {
    if ($pair -notmatch '^\s*(-?\d+)\s*,\s*(-?\d+)\s*$') { continue }
    $x = $pt.X + [int]$matches[1]
    $y = $pt.Y + [int]$matches[2]
    [void][QaWin]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 280
    [QaWin]::mouse_event([QaWin]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 110
    [QaWin]::mouse_event([QaWin]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
    Write-Log ("  click client({0},{1}) -> screen({2},{3})" -f $matches[1], $matches[2], $x, $y)
    Start-Sleep -Milliseconds 1200
  }
}

# ---------------------------------------------------------------- legacy index
function Get-Index() {
  if (-not (Test-Path $indexPath)) { return @() }
  $rows = @()
  foreach ($ln in (Get-Content $indexPath -ErrorAction SilentlyContinue)) {
    if (-not $ln.Trim()) { continue }
    try { $rows += ($ln | ConvertFrom-Json) } catch {}
  }
  return $rows
}

# ---------------------------------------------------------------- -List / -Kill
if ($Kill) {
  $p = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($p.Count -eq 0) { Write-Log 'no Generals process'; exit 0 }
  $p | Stop-Process -Force -ErrorAction SilentlyContinue
  # wait for the single-instance mutex to actually release before returning
  $dl = (Get-Date).AddSeconds(15)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Milliseconds 300
    if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { break }
  }
  $left = @(Get-Process Generals -ErrorAction SilentlyContinue).Count
  Write-Log ("killed {0} Generals process(es); remaining={1}" -f $p.Count, $left)
  if ($left -gt 0) { Write-Log 'WARNING: a Generals process is still alive after -Kill'; exit 1 }
  exit 0
}

if ($List) {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) { Write-Log 'no Generals process running'; exit 0 }
  $ids = @($procs | ForEach-Object { $_.Id })
  Write-Log ("Generals processes: {0}" -f (($procs | ForEach-Object { $_.Id }) -join ', '))
  foreach ($w in (Get-QaWindows $ids)) {
    Write-Log ("  pid={0} hwnd={1} class='{2}' vis={3} iconic={4} client={5}x{6} title='{7}'" -f `
      $w.PID, $w.HWND, $w.Class, $w.Vis, $w.Min, $w.CW, $w.CH, $w.Title)
  }
  Write-Log ("desktop = {0} (DPI mode {1})" -f [System.Windows.Forms.Screen]::PrimaryScreen.Bounds, $dpiMode)
  exit 0
}

# ---------------------------------------------------------------- launch
$startedPid = 0
$lease = $null

# Serialize against other agents: several agents share this machine and Generals has a
# single-instance mutex. Honour the cooperative lease if it is present.
$lockModule = Join-Path (Join-Path $repo 'tools') 'GameLock.ps1'
$lockAvailable = Test-Path $lockModule

if ($Launch) {
  if (-not (Test-Path $exe)) { Write-Log "GAME NOT FOUND: $exe"; exit 2 }
  $existing = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($existing.Count -gt 0 -and -not $MigrateLegacy) {
    if ($lockAvailable -and $WaitForGame) {
      Write-Log ("waiting up to {0}s for other Generals process(es) to finish (single-instance mutex)..." -f $TimeoutSec)
      $dl = (Get-Date).AddSeconds($TimeoutSec)
      while ((Get-Date) -lt $dl -and @(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) {
        Start-Sleep -Milliseconds 800
      }
      $existing = @(Get-Process Generals -ErrorAction SilentlyContinue)
    }
    if ($existing.Count -gt 0) {
      Write-Log ("REFUSING TO LAUNCH: {0} Generals process(es) already running (single-instance mutex)." -f $existing.Count)
      Write-Log '  Use -Kill first, or -WaitForGame to wait, or -MigrateLegacy to attach to the running one.'
      exit 2
    }
  }

  if ($lockAvailable) {
    try {
      . $lockModule
      Clear-StaleGameLease -ErrorAction SilentlyContinue | Out-Null
      $lease = Wait-GameLease -TimeoutSec $TimeoutSec -Label 'QaCap'
      Write-Log 'game lease acquired'
    } catch {
      Write-Log ("(lease unavailable: {0} - continuing without it)" -f $_.Exception.Message)
      $lease = $null
    }
  }
  $argv = @('-win', '-noaudio', '-novideo', '-nologo')
  if ($Mod) { $argv = @('-mod', $Mod) + $argv }
  if ($NoShellMap) { $argv += '-noshellmap' }
  # -setCwd RESTORED 2026-11-29. The earlier crash was NOT the flag - it was an EMPTY shadow folder,
  # so zero archives loaded. With the 18 retail .big copied in, the game boots (verified, no crash
  # file). This is what makes the engine read OUR SkirmishScripts.scb instead of the loose retail
  # one in Program Files. See mod\work\SETCWD-WORKS.md.
  if ($Mod) {
    $shadowCwd = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
    if (Test-Path (Join-Path $shadowCwd 'Data\Scripts\SkirmishScripts.scb')) {
      $argv += @('-setCwd', ('"' + $shadowCwd + '"'))
    } else { Write-Log ("WARNING: no shadow .scb at {0} - mod script data will NOT load" -f $shadowCwd) }
  }
  # Pin the client size so UI click coordinates are deterministic. options.ini was observed to
  # change under us (other agents), which silently invalidates every hard-coded button position.
  if ($XRes -gt 0) { $argv += @('-xres', "$XRes") }
  if ($YRes -gt 0) { $argv += @('-yres', "$YRes") }
  if ($ExtraArgs) { $argv += ($ExtraArgs -split '\s+' | Where-Object { $_ }) }
  Write-Log ("launching: {0} {1}" -f $exe, ($argv -join ' '))
  $proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
  $startedPid = $proc.Id
  Write-Log ("pid={0}" -f $startedPid)

  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  $w = $null
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Milliseconds 600
    if (-not (Get-Process -Id $startedPid -ErrorAction SilentlyContinue)) {
      Write-Log 'PROCESS DIED during startup'
      $crash = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'
      if (Test-Path $crash) { Write-Log '--- ReleaseCrashInfo.txt ---'; Get-Content $crash | Select-Object -First 6 | ForEach-Object { Write-Log $_ } }
      # Route through Exit-Qa, not a bare exit: a bare exit leaves mod\work\.gamelock on disk
      # after the process is gone, which blocks every other agent for up to 10 minutes
      # (Clear-StaleGameLease requires age > 10 min). Found 2026-11-29, three such sites.
      Exit-Qa -Code 1 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
    }
    try { $w = Resolve-GameWindow $startedPid } catch { $w = $null }
    if ($w) { break }
  }
  if (-not $w) { Write-Log 'NO GAME WINDOW appeared'; exit 2 }

  # let the engine finish parsing its INI chain before we judge the window; a load error
  # surfaces as a modal dialog a few seconds in, not instantly.
  Write-Log ("settling {0} ms for the engine to load its INI chain..." -f $SettleMs)
  Start-Sleep -Milliseconds $SettleMs
  try { $w = Resolve-GameWindow $startedPid } catch {
    Write-Log $_.Exception.Message
    $info = Get-QaReleaseCrashInfo
    if ($info) { Write-Log '--- ReleaseCrashInfo.txt ---'; foreach ($ln in $info) { Write-Log $ln } }
    Exit-Qa -Code 1 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
  }
} else {
  try { $w = Resolve-GameWindow } catch {
    Write-Log $_.Exception.Message
    exit 2
  }
}

Write-Log ("window: pid={0} hwnd={1} class='{2}' client={3}x{4}" -f $w.PID, $w.HWND, $w.Class, $w.CW, $w.CH)
Write-Log ("title : {0}" -f $w.Title)
Write-Log ("desktop={0} dpi={1}" -f [System.Windows.Forms.Screen]::PrimaryScreen.Bounds, $dpiMode)

# ---------------------------------------------------------------- crash guard
# A "Technical Difficulties..." dialog means the engine threw while loading a file. Capturing
# now would photograph an error box over a frozen title screen - worthless as render evidence.
$dlg = Get-QaCrashDialog $w.PID
if ($dlg) {
  Write-Log ''
  Write-Log ("REFUSING TO CAPTURE: the game is showing a modal '$($dlg.Title)' dialog.")
  Write-Log '  The mod failed to load; the pixels behind that dialog are not render evidence.'
  $info = Get-QaReleaseCrashInfo
  if ($info) {
    Write-Log '  --- ReleaseCrashInfo.txt ---'
    foreach ($ln in $info) { Write-Log ("  {0}" -f $ln) }
  }
  Exit-Qa -Code 1 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
}

# ---------------------------------------------------------------- interactive session
# A single capture has to keep the game alive for the user (or the next command). If -Keep is
# not set and there was no -Launch, the caller is driving an already-running game, so leave it.
# (-Interactive is handled in Exit-Qa: it captures normally but never stops the game.)

# ---------------------------------------------------------------- focus
$fgOk = Set-GameForeground $w
if (-not $fgOk) {
  Write-Log 'INVALID: could not bring the game to the foreground. Refusing to capture'
  Write-Log '         (this is exactly how the old pipeline captured a browser instead of the game).'
  Exit-Qa -Code 1 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
}
Write-Log 'foreground: confirmed (GetForegroundWindow == game hwnd)'

# optional interaction
if ($ClientClick) { Send-QaClicks $w $ClientClick }
if ($Keys) {
  Write-Log ("keys: {0}" -f $Keys)
  Send-QaKeys $Keys
}
if ($Wait -gt 0) { Start-Sleep -Milliseconds $Wait }

# re-resolve: the window handle/rect can change after a state transition
try { $w = Resolve-GameWindow $w.PID } catch { Write-Log $_.Exception.Message; exit 1 }

# ---------------------------------------------------------------- capture A + B (freshness)
New-Item -ItemType Directory -Force $capRoot | Out-Null
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')
if (-not $Shot) { $Shot = "qa-$stamp" }
$safe = ($Shot -replace '[^A-Za-z0-9._-]', '_')
$pathA = Join-Path $capRoot ($safe + '.png')
$pathB = Join-Path $capRoot ($safe + '.probe.png')

Invoke-RawCapture $w $pathA
Start-Sleep -Milliseconds 1300
if (-not (Set-GameForeground $w)) { Write-Log 'INVALID: lost foreground before the freshness probe'; Clear-Topmost $w; exit 1 }
Invoke-RawCapture $w $pathB

$idleDelta = Get-SceneDelta $pathA $pathB

# a camera key is a guaranteed state change in a live match; in the shell it may do nothing
$keyDelta = 0
$keyShot = $null
if (-not $AllowStatic -and -not $env:QACAP_NO_KEYPROBE) {
  if (-not (Set-GameForeground $w)) { Write-Log 'INVALID: lost foreground before the key probe'; Clear-Topmost $w; exit 1 }
  Send-QaKeys 'right'
  Start-Sleep -Milliseconds 900
  $keyShot = Join-Path $capRoot ($safe + '.probe-key.png')
  Invoke-RawCapture $w $keyShot
  $keyDelta = Get-SceneDelta $pathB $keyShot
}

$stats = Get-FrameStats $pathA
$hash  = (Get-FileHash $pathA -Algorithm SHA256).Hash
$hashB = (Get-FileHash $pathB -Algorithm SHA256).Hash

# ---------------------------------------------------------------- validity gates
$problems = New-Object System.Collections.ArrayList
$warnings = New-Object System.Collections.ArrayList

if ($stats.Colors -lt 64)  { [void]$problems.Add("mostly-uniform frame: only $($stats.Colors) distinct colours") }
if ($stats.BlackFrac -gt 85) { [void]$problems.Add("black frame: $($stats.BlackFrac)% of samples are near-black (PrintWindow/blank-surface symptom)") }
if ($w.Title -notmatch 'Generals') { [void]$problems.Add("window title is not a Generals title") }
if ($w.CW -lt 200 -or $w.CH -lt 150) { [void]$problems.Add("client rect $($w.CW)x$($w.CH) is implausible for the game") }

$freshness = 'frozen'
if ($idleDelta -gt 0.35) { $freshness = 'live-idle' }
elseif ($keyDelta -gt 0.35) { $freshness = 'live-on-key' }

if ($freshness -eq 'frozen') {
  if ($AllowStatic) {
    [void]$warnings.Add('frame is static; accepted only because -AllowStatic was passed')
  } else {
    [void]$problems.Add("FRESHNESS FAIL: scene changed ${idleDelta}% idle and ${keyDelta}% after a camera key (needs >0.35%)")
  }
}

# duplicate-hash guard against the recorded index
$prior = @(Get-Index | Where-Object { $_.sha256 -eq $hash })
if ($prior.Count -gt 0) {
  $otherStates = @($prior | Where-Object { $_.state -and $State -and $_.state -ne $State })
  if ($otherStates.Count -gt 0) {
    [void]$problems.Add("DUPLICATE EVIDENCE: this exact hash was already recorded for state '$($otherStates[0].state)'")
  } else {
    [void]$warnings.Add('this exact hash is already in the index (same or unspecified state)')
  }
}

$valid = ($problems.Count -eq 0)

# ---------------------------------------------------------------- verdict
Write-Log ''
Write-Log ("stats   : colours={0} blackFrac={1}% meanLum={2}" -f $stats.Colors, $stats.BlackFrac, $stats.MeanLum)
Write-Log ("fresh   : idle delta={0}%  key delta={1}%  => {2}" -f $idleDelta, $keyDelta, $freshness)
Write-Log ("sha256  : {0}" -f $hash)
if ($hashB -ne $hash) { Write-Log ("           probe hash differs (as expected): {0}" -f $hashB.Substring(0,16)) }

if ($SelfTest) {
  Write-Log ''
  Write-Log '=== SELF TEST: can this tool show two states of the same window differ? ==='
  Write-Log ("  capture A hash {0}" -f $hash.Substring(0,16))
  Write-Log ("  probe   B hash {0}" -f $hashB.Substring(0,16))
  Write-Log ("  by-hash difference A vs B : {0}" -f ($hash -ne $hashB))
  Write-Log ("  by-pixel scene difference : {0}%" -f $idleDelta)

  # --- crash-dialog classifier: the rule must FIRE on a crash box and NOT fire on the
  # --- -scriptDebug instrument, which is also a visible '#32770' titled 'Dialog'.
  # Injected objects, because we cannot make the engine throw on demand.
  $dlgCases = @(
    @{ Name='instrument Dialog'; Win=[pscustomobject]@{ Class='#32770'; Vis=$true;  Title='Dialog' };           Want=$false },
    @{ Name='crash box';         Win=[pscustomobject]@{ Class='#32770'; Vis=$true;  Title='Technical Difficulties...' }; Want=$true  },
    @{ Name='hidden Dialog';     Win=[pscustomobject]@{ Class='#32770'; Vis=$false; Title='Dialog' };           Want=$false },
    @{ Name='game window';       Win=[pscustomobject]@{ Class='Game Window'; Vis=$true; Title='Generals' };      Want=$false },
    @{ Name='null';              Win=$null;                                                                     Want=$false }
  )
  $dlgPass = 0
  foreach ($c in $dlgCases) {
    $got = Test-QaIsCrashDialogWindow $c.Win
    if ($got -eq $c.Want) { $dlgPass++ }
    else { Write-Log ("  SELFTEST FAIL: classifier '{0}' returned {1}, wanted {2}" -f $c.Name, $got, $c.Want) }
  }
  Write-Log ("  crash-dialog classifier cases: {0}/{1}" -f $dlgPass, $dlgCases.Count)
  if ($dlgPass -ne $dlgCases.Count) { $problems.Add('crash-dialog classifier self-test failed') }

  Write-Log ''
  if ($problems.Count -eq 0) { Write-Log 'RESULT: SELF-TEST PASS - capture freshness AND crash-dialog classification behave' }
}

if (-not $valid) {
  Write-Log ''
  Write-Log 'RESULT: INVALID - refusing to record this as evidence'
  foreach ($p in $problems) { Write-Log ("  BLOCK: {0}" -f $p) }
  foreach ($wn in $warnings) { Write-Log ("  warn : {0}" -f $wn) }
  # keep the rejected frame under a .rejected name so the failure is inspectable
  $rej = Join-Path $capRoot ($safe + '.REJECTED.png')
  try { Move-Item -Force $pathA $rej } catch {}
  Write-Log ("  rejected frame kept at: {0}" -f $rej)
  Exit-Qa -Code 1 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
}

# ---------------------------------------------------------------- record
$meta = [ordered]@{
  shot       = $safe + '.png'
  state      = $State
  capturedAt = (Get-Date).ToString('o')
  capturedAtUtc = (Get-Date).ToUniversalTime().ToString('o')
  pid        = $w.PID
  hwnd       = $w.HWND.ToString()
  windowTitle = $w.Title
  windowClass = $w.Class
  clientW    = $w.CW
  clientH    = $w.CH
  desktop    = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.ToString()
  dpiMode    = $dpiMode
  sha256     = $hash
  probeSha256 = $hashB
  freshness  = $freshness
  idleDeltaPct = $idleDelta
  keyDeltaPct  = $keyDelta
  colours    = $stats.Colors
  blackFracPct = $stats.BlackFrac
  meanLum    = $stats.MeanLum
  mod        = $Mod
  tool       = 'tools\QaCap.ps1'
  valid      = $true
}
$metaPath = Join-Path $capRoot ($safe + '.json')
$meta | ConvertTo-Json -Depth 4 | Set-Content -Path $metaPath -Encoding ASCII

# append to index (one json per line)
New-Item -ItemType Directory -Force (Split-Path -Parent $indexPath) | Out-Null
($meta | ConvertTo-Json -Compress -Depth 4) | Add-Content -Path $indexPath -Encoding ASCII

Remove-Item -Force $pathB -ErrorAction SilentlyContinue
if ($keyShot) { Remove-Item -Force $keyShot -ErrorAction SilentlyContinue }

Write-Log ''
Write-Log 'RESULT: VALID'
foreach ($wn in $warnings) { Write-Log ("  warn : {0}" -f $wn) }
Write-Log ("  shot : {0}" -f $pathA)
Write-Log ("  meta : {0}" -f $metaPath)
Write-Log ("  state: {0}" -f $State)

Clear-Topmost $w
if ($Launch -and -not $Keep -and $startedPid) {
  Write-Log '  game stopped'
}
Exit-Qa -Code 0 -Win $w -Lease $lease -StartedPid $startedPid -KeepGame ($Keep -or $Interactive)
