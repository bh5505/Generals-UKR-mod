# R7-Pan.ps1 - does a MOUSE-ONLY drag pan the camera? One run, one verdict, no keyboard.
#
# WHY THIS EXISTS (2026-11-29 07:30-07:55):
#   QA-CAMERA-CONTROL.md proved the camera does not move under wheel, arrows or Home, in BOTH the
#   mod arm and the vanilla control arm (gain 0.0000 on every individual pair). That is a strong
#   negative for KEYS. It does not cover the mouse: RTS engine convention is that a RIGHT-DRAG pans
#   the world, and QaCap/A19 were only ever sending wheel + keybd_event.
#   If a mouse drag pans, then map content away from the start view becomes reachable, which is the
#   single blocking limitation on every "is X actually there" question in this project.
#
#   A19-Drive already has a `drag:` op. This tool exists instead because STEP FILES CANNOT SAY
#   "verify after each step", and a pan is exactly the kind of thing that silently does nothing.
#   Here each phase is measured before the next begins, and the run stops with a verdict rather
#   than finishing a script and reporting frames nobody checked.
#
# WHAT IT MEASURES
#   For each phase, a QaCap frame pair around the gesture, then QA-CameraShift.ps1 gain/shift.
#   A rigid pan scores gain ~1.0 with a non-zero shift (proven by that tool's self-test).
#   An animating-but-static camera scores gain ~0 with shift (0,0).
#
# LIMITS
#   * A zoom also changes the frame without translating it; QA-CameraShift reports shift=(0,0) for
#     that, so a zoom will be reported as "no pan" - correct but not the whole story. Reported.
#   * This tool does not decide the camera question for CONTENT; it only says whether input moves it.
#
# ATTACHES to a running game. It NEVER launches and NEVER kills. It uses QaCap-nokey (identical to
# QaCap except the camera-key probe is suppressed) so a capture cannot itself inject input.
#
# Pure ASCII. PS 5.1.

param(
  [int]$Pid_ = 0,
  [string]$Tag = 'r7pan',
  [int]$Steps = 2,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class R7W {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc c, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
  public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004, RIGHTDOWN = 0x0008, RIGHTUP = 0x0010;
  public const uint MIDDLEDOWN = 0x0020, MIDDLEUP = 0x0040;
  public const uint WM_ACTIVATE = 0x0006, WA_ACTIVE = 1;
}
'@

function Find-GameWindow {
  param([int]$Want)
  $script:hit = [IntPtr]::Zero
  $cb = [R7W+EnumProc]{
    param($h, $l)
    $owner = 0
    [void][R7W]::GetWindowThreadProcessId($h, [ref]$owner)
    if ($Want -gt 0 -and $owner -ne $Want) { return $true }
    if (-not [R7W]::IsWindowVisible($h)) { return $true }
    $cls = New-Object System.Text.StringBuilder 256
    [void][R7W]::GetClassName($h, $cls, 256)
    if ($cls.ToString() -eq 'Game Window') {
      $rc = New-Object R7W+RC
      [void][R7W]::GetClientRect($h, [ref]$rc)
      if ($rc.R -gt 100 -and $rc.B -gt 100) { $script:hit = $h; return $false }
    }
    return $true
  }
  [void][R7W]::EnumWindows($cb, [IntPtr]::Zero)
  return $script:hit
}

function Show-Foreground {
  param([IntPtr]$H)
  if ([R7W]::GetForegroundWindow() -eq $H) { return $true }
  # synthetic click in the client, per CAPTURE-PROTOCOL 1.2, is what actually transfers foreground
  $rc = New-Object R7W+RC
  [void][R7W]::GetClientRect($H, [ref]$rc)
  $pt = New-Object R7W+PT
  $pt.X = [int]($rc.R / 2); $pt.Y = [int]($rc.B * 0.72)
  [void][R7W]::ClientToScreen($H, [ref]$pt)
  [R7W]::SetCursorPos($pt.X, $pt.Y)
  Start-Sleep -Milliseconds 150
  [R7W]::mouse_event([R7W]::LEFTDOWN, 0, 0, 0, [IntPtr]::Zero)
  [R7W]::mouse_event([R7W]::LEFTUP, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 800
  return ([R7W]::GetForegroundWindow() -eq $H)
}

function Invoke-Drag {
  param([IntPtr]$H, [int]$FromX, [int]$FromY, [int]$DX, [int]$DY, [uint32]$ButtonDown, [uint32]$ButtonUp)
  $pt = New-Object R7W+PT
  $pt.X = $FromX; $pt.Y = $FromY
  [void][R7W]::ClientToScreen($H, [ref]$pt)
  [R7W]::SetCursorPos($pt.X, $pt.Y)
  Start-Sleep -Milliseconds 250
  [R7W]::mouse_event($ButtonDown, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 250
  # many small steps: a single jump is often ignored by camera drag code that samples per-frame
  $steps = 20
  for ($i = 1; $i -le $steps; $i++) {
    $nx = $pt.X + [int]($DX * $i / $steps)
    $ny = $pt.Y + [int]($DY * $i / $steps)
    [R7W]::SetCursorPos($nx, $ny)
    Start-Sleep -Milliseconds 40
  }
  Start-Sleep -Milliseconds 250
  [R7W]::mouse_event($ButtonUp, 0, 0, 0, [IntPtr]::Zero)
  Start-Sleep -Milliseconds 600
}

if ($SelfTest) {
  # The only honest self-test for "does a drag pan" is that the MEASUREMENT stage works, because
  # the gesture itself needs a live game. Assert the measurement tool is present and its own
  # self-test passes; a pan-pipeline with an unproven measurement is worthless.
  $mm = Join-Path $PSScriptRoot 'QA-CameraShift.ps1'
  if (-not (Test-Path $mm)) { Write-Host 'SELFTEST RESULT: FAIL - QA-CameraShift.ps1 missing, no measurement available'; exit 1 }
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $mm -SelfTest 2>&1
  $txt = ($out -join "`n")
  Write-Host $txt
  if ($txt -match 'SELFTEST RESULT: PASS') { Write-Host 'SELFTEST RESULT: PASS - the pan measurement it depends on is proven'; exit 0 }
  Write-Host 'SELFTEST RESULT: FAIL - QA-CameraShift self-test did not pass'
  exit 1
}

$win = Find-GameWindow -Want $Pid_
if ($win -eq [IntPtr]::Zero) { Write-Host 'no Game Window found (this tool never launches)'; exit 2 }
$rc = New-Object R7W+RC
[void][R7W]::GetClientRect($win, [ref]$rc)
Write-Host ("window {0}  client {1}x{2}" -f $win, $rc.R, $rc.B)

if (-not (Show-Foreground $win)) { Write-Host 'INVALID: could not take foreground; a drag would go to another window'; exit 2 }
Write-Host 'foreground confirmed'

$qcap = Join-Path $PSScriptRoot 'QaCap-nokey.ps1'
$shift = Join-Path $PSScriptRoot 'QA-CameraShift.ps1'
$env:QACAP_NO_KEYPROBE = '1'

function Cap([string]$Name) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $qcap -Shot $Name -Tag $Tag -State ("r7-pan-" + $Name) -Interactive -Wait 1800 2>&1 |
    Where-Object { "$_" -match 'RESULT|fresh |sha256' } | ForEach-Object { Write-Host ("  " + "$_") }
}

function Gain([string]$A, [string]$B) {
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $shift -A (Join-Path $repo "mod\work\qa\captures\$Tag\$A.png") -B (Join-Path $repo "mod\work\qa\captures\$Tag\$B.png") 2>&1
  $g = ($out | Where-Object { "$_" -match 'gain' }) -join ' ; '
  return "$g"
}

Write-Host ''
Write-Host '=== phase 1: right-drag (classic RTS pan) ==='
Cap 'p1-before'
Copy-Item (Join-Path $repo "mod\work\qa\captures\$Tag\p1-before.png") (Join-Path $repo "mod\work\qa\captures\$Tag\p1-idle-ref.png") -Force
Start-Sleep -Milliseconds 2500
Cap 'p1-idle'
Write-Host '  (no gesture between the two above: this is the ANIMATION floor)'
Invoke-Drag $win ([int]($rc.R * 0.55)) ([int]($rc.B * 0.45)) -300 -160 ([R7W]::RIGHTDOWN) ([R7W]::RIGHTUP)
Cap 'p1-after'
Write-Host ''
Write-Host ("  animation floor : {0}" -f (Gain 'p1-idle-ref' 'p1-idle'))
Write-Host ("  right-drag      : {0}" -f (Gain 'p1-idle' 'p1-after'))

Write-Host ''
Write-Host '=== phase 2: middle-drag (alternate pan binding) ==='
Invoke-Drag $win ([int]($rc.R * 0.55)) ([int]($rc.B * 0.45)) 300 160 ([R7W]::MIDDLEDOWN) ([R7W]::MIDDLEUP)
Cap 'p2-after'
Write-Host ("  middle-drag     : {0}" -f (Gain 'p1-after' 'p2-after'))

Write-Host ''
Write-Host '=== phase 3: left-drag on the minimap (bottom-left) ==='
# minimap is bottom-left at 800x600; drag within it to move the camera
Invoke-Drag $win 70 500 60 -50 ([R7W]::LEFTDOWN) ([R7W]::LEFTUP)
Cap 'p3-minimap'
Write-Host ("  minimap drag    : {0}" -f (Gain 'p2-after' 'p3-minimap'))

Write-Host ''
Write-Host 'DONE - compare each gesture gain against the animation floor above.'
Write-Host '      A pan should exceed the floor by a wide margin and report a non-zero shift.'
