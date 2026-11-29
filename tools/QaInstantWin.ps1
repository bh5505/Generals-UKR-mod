# QaInstantWin.ps1 - ONE-SHOT in-game test of the instant-win fix. Self-contained.
#
# WHY A SINGLE SCRIPT: this machine has 5+ agents; separate "wait for lease" then "launch" steps
# lose the lease in between (measured twice tonight: A19-Drive reported 'FATAL no lease' seconds
# after a manual lock clear). Acquire, launch, drive and classify inside ONE process so there is
# no window for another agent to take the game.
#
# WHAT IT MEASURES (all numeric - it never reads an image into a model context):
#   * after PLAY GAME, samples the client every ~2.2 s for the requested duration
#   * records, per sample: blackFrac, meanLum, colours, command-bar darkness (A12f-IsMatch logic)
#   * classifies each sample MATCH / loading / lobby / score
# The discriminating question for the instant-win bug:
#   does a LIVE 3D MATCH persist, or does the game land on the SCORE SCREEN within the first
#   seconds (= frame-1 defeat = the bug is still there)?
#
# A score screen is detected by its distinctive signature: a dark frame with the cyan
# "Tactical Analysis" panel and NO world colours - measured earlier as blackFrac ~68 %,
# meanLum ~25, commandBarDark ~90 %.
param(
  [int]$HumanTemplate = 15,
  [int]$AiTemplate = 17,
  [string]$Map = 'maps\twilight flame\twilight flame.map',
  [int]$SampleMs = 2200,
  [int]$DurationSec = 70,
  [int]$LeaseTimeoutSec = 900,
  [int]$XRes = 800,
  [int]$YRes = 600,
  # Shadow working directory: contains the 18 retail .big PLUS our Data\Scripts\SkirmishScripts.scb.
  # Passed as -setCwd so the engine's LOCAL-DISK-FIRST lookup (FileSystem.cpp:228 -> :250) reads OUR
  # .scb instead of the loose retail copy in Program Files. Must be a path with NO SPACES, because
  # Start-Process -ArgumentList <array> joins with spaces and does not quote.
  [string]$SetCwd = '',
  # Camera pan: at this many seconds into sampling, arrow-pan the camera away from the start
  # position (towards the AI base) and keep sampling. 0 = off. Answers "did the AI build/field
  # anything", which a fixed camera cannot: fog of war hides the opponent's base.
  [int]$PanAtSec = 0,
  [int]$PanSteps = 40,
  # Press ESC at this many seconds (opens the in-match game menu) and grab a frame. 0 = off.
  [int]$EscAtSec = 0,
  [switch]$SelfTest,
  [switch]$CheckShadow
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public class QIW {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,int d,IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RC r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref PT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X,Y; }
}
'@
try { [void][QIW]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch {}

$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$lock = Join-Path $w 'mod\work\.gamelock'

function Log([string]$m) { $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m); Add-Content -Path $script:LogPath -Value $line; Write-Host $line }
$script:LogPath = Join-Path $w 'mod\work\qa\qa-instantwin.log'
# DO NOT truncate the previous log here. This line used to be `Remove-Item $script:LogPath`,
# which ran BEFORE the -SelfTest branch further down - so invoking -SelfTest destroyed the
# evidence from the previous run, and more than one person lost a run's transcript to it.
# A self-test must never be able to delete the thing it is supposed to be validating against.
# Instead, rotate: keep the previous transcript beside the new one.
if (Test-Path $script:LogPath) {
  $prev = Join-Path $w 'mod\work\qa\qa-instantwin-PREVIOUS.log'
  Copy-Item $script:LogPath $prev -Force
  Remove-Item $script:LogPath -Force
  Write-Host ('[previous transcript preserved as {0}]' -f $prev)
}
Log ("=== QaInstantWin  human={0} ai={1} map={2}" -f $HumanTemplate, $AiTemplate, $Map)

# ---------------- shadow working directory check ----------------
# The engine opens "data\Scripts\SkirmishScripts.scb" by a RELATIVE path, local disk first
# (FileSystem.cpp:228) and only falls back to an archive at :250. The retail install keeps a stock
# copy loose at <install>\Data\Scripts\, so without -setCwd (or an elevated delete) our patched
# .scb is NEVER read and the AI data is unreachable no matter how correct it is.
# This function is the gate that says whether a -setCwd directory can actually work.
function Test-ShadowDir([string]$dir) {
  $f = New-Object System.Collections.ArrayList
  if (-not $dir) { [void]$f.Add('no -SetCwd given: the engine will read the RETAIL loose .scb'); return ,$f }
  if (-not (Test-Path $dir)) { [void]$f.Add("shadow dir does not exist: $dir"); return ,$f }
  if ($dir -match '\s') { [void]$f.Add("shadow path contains a space - Start-Process will not quote it: $dir") }
  $bigs = @(Get-ChildItem $dir -Filter '*.big' -ErrorAction SilentlyContinue)
  if ($bigs.Count -eq 0) {
    # MEASURED 2026-11-29: a shadow with ZERO .big and only our .scb DOES boot and play
    # (33 s live match), so the engine is not limited to CWD for archives. This is therefore
    # ADVISORY, not a failure - an earlier revision wrongly refused it. InstallPath is still
    # absent from the registry, so WHERE the archives came from is unexplained; do not claim it.
    [void]$f.Add("WARN(shadow dir has 0 .big - archives resolve from the original install root, proven to boot but unexplained)")
  }
  $scb = Join-Path $dir 'Data\Scripts\SkirmishScripts.scb'
  if (-not (Test-Path $scb)) {
    [void]$f.Add("shadow dir has no Data\Scripts\SkirmishScripts.scb")
  } else {
    $bytes = [IO.File]::ReadAllBytes($scb)
    $txt = [Text.Encoding]::ASCII.GetString($bytes)
    foreach ($sentinel in @('Ukr AI Build Condition','SkirmishUkraineZelenskyy')) {
      if ($txt.IndexOf($sentinel) -lt 0) { [void]$f.Add("shadow .scb is missing sentinel '$sentinel' - it is not our patched file") }
    }
  }
  return ,$f
}

if ($CheckShadow -or $SelfTest) {
  $all = Test-ShadowDir $SetCwd
  $fails = @($all | Where-Object { $_ -notlike 'WARN(*' })
  $warns = @($all | Where-Object { $_ -like 'WARN(*' })
  Log ("SHADOW CHECK  dir='{0}'  failures={1} warnings={2}" -f $SetCwd, $fails.Count, $warns.Count)
  foreach ($x in $fails) { Log ("  FAIL  " + $x) }
  foreach ($x in $warns) { Log ("  warn  " + $x) }
  if ($fails.Count -eq 0) { Log '  PASS  shadow dir usable: patched .scb present and sentinel-matched' }

  if ($SelfTest) {
    # A check that has never failed is not a check. Inject three broken cases and prove each fires.
    $root = Join-Path $env:TEMP ('qiw-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $bad = New-Object System.Collections.ArrayList
    try {
      $d1 = Join-Path $root 'noarchives'                      # archives missing
      New-Item -ItemType Directory -Force -Path (Join-Path $d1 'Data\Scripts') | Out-Null
      Copy-Item (Join-Path $SetCwd 'Data\Scripts\SkirmishScripts.scb') (Join-Path $d1 'Data\Scripts\SkirmishScripts.scb') -Force -ErrorAction SilentlyContinue
      $r1 = Test-ShadowDir $d1
      # d1 has the patched .scb but no archives -> must produce a WARN, which is NOT a failure, so
      # inject a genuinely broken case instead: wrong .scb content AND no archives is caught by the
      # sentinel test below (d2). For d1 assert the WARN specifically fires and is not counted fatal.
      if (@($r1 | Where-Object { $_ -like 'WARN(*' }).Count -eq 0) { [void]$bad.Add('noarchives: advisory WARN did NOT fire') } else { Log ("  selftest noarchives -> fired (advisory): " + $r1[0]) }
      if (@($r1 | Where-Object { $_ -notlike 'WARN(*' }).Count -gt 0) { [void]$bad.Add('noarchives: advisory was wrongly treated as a hard failure') }

      $d2 = Join-Path $root 'retailscb'                        # .big present, retail/stub .scb
      New-Item -ItemType Directory -Force -Path (Join-Path $d2 'Data\Scripts') | Out-Null
      if ((Test-Path $SetCwd) -and (Get-ChildItem $SetCwd -Filter '*.big' | Select-Object -First 1)) {
        Copy-Item (Get-ChildItem $SetCwd -Filter '*.big' | Select-Object -First 1).FullName $d2 -Force
      }
      [IO.File]::WriteAllText((Join-Path $d2 'Data\Scripts\SkirmishScripts.scb'), 'not our file')
      $r2 = Test-ShadowDir $d2
      if (@($r2 | Where-Object { $_ -notlike 'WARN(*' -and $_ -like '*sentinel*' }).Count -eq 0) { [void]$bad.Add('retailscb: check did NOT fire') } else { Log ("  selftest retailscb -> fired: " + (@($r2 | Where-Object { $_ -like '*sentinel*' })[0])) }

      $r3 = Test-ShadowDir ''                                  # no -SetCwd at all
      if (@($r3 | Where-Object { $_ -like 'no -SetCwd*' }).Count -eq 0) { [void]$bad.Add('noflag: check did NOT fire') } else { Log ("  selftest noflag -> fired: " + $r3[0]) }
    } finally { Remove-Item $root -Recurse -Force -ErrorAction SilentlyContinue }
    if ($bad.Count -eq 0) {
      Log 'RESULT: SELFTEST PASS - all three injected broken cases were caught'
    } else {
      Log ('RESULT: SELFTEST FAIL - ' + ($bad -join '; '))
      if (-not $CheckShadow) { exit 1 }
    }
    if (-not $CheckShadow) {
      if ($fails.Count -gt 0) { exit 1 } else { exit 0 }
    }
  }
  if ($fails.Count -gt 0) { Log 'RESULT: SHADOW INVALID - refusing to run'; exit 1 }
  if ($CheckShadow -and -not $SelfTest) { Log 'RESULT: SHADOW OK - check-only, not launching'; exit 0 }
  if ($SelfTest -and -not $CheckShadow) { exit 0 }
}

# ---------------- classify one frame numerically (A12f-IsMatch logic) ----------------
function Classify([System.Drawing.Bitmap]$b) {
  $black = 0; $n = 0; $lumSum = 0.0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = 0; $y -lt $b.Height; $y += 3) {
    for ($x = 0; $x -lt $b.Width; $x += 3) {
      $q = $b.GetPixel($x, $y)
      [void]$set.Add($q.ToArgb())
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      $lumSum += $l
      if ($l -lt 20) { $black++ }
      $n++
    }
  }
  $bd = 0; $bn = 0
  for ($y = [int]($b.Height * 0.90); $y -lt [int]($b.Height * 0.98); $y += 3) {
    for ($x = [int]($b.Width * 0.30); $x -lt [int]($b.Width * 0.75); $x += 5) {
      $q = $b.GetPixel($x, $y)
      if ((0.299*$q.R + 0.587*$q.G + 0.114*$q.B) -lt 100) { $bd++ }
      $bn++
    }
  }
  $bf = 100.0 * $black / $n
  $ml = $lumSum / $n
  $bar = if ($bn) { 100.0 * $bd / $bn } else { 0 }
  # The bottom strip of a MATCH holds the command bar (buttons + minimap): measured bar-dark ~89 %
  # with a RICH world above it. A full-screen text panel (credits / score) also reads dark overall,
  # so the discriminator that matters is the WORLD region: a live match keeps thousands of
  # distinct colours and a mid luminance there, a text panel does not.
  $wr = 0; $wn = 0; $wl = 0.0
  $wset = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = [int]($b.Height * 0.05); $y -lt [int]($b.Height * 0.80); $y += 3) {
    for ($x = [int]($b.Width * 0.05); $x -lt [int]($b.Width * 0.95); $x += 3) {
      $q = $b.GetPixel($x, $y)
      [void]$wset.Add($q.ToArgb())
      $wl += 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
      $wn++
    }
  }
  $worldCols = $wset.Count
  $worldLum = if ($wn) { $wl / $wn } else { 0 }
  # Measured calibration. NOTE the two MATCH classes: Twilight Flame lights the terrain to
  # ~88 worldLum but Rocky Rampage only to ~56 - so worldLum alone cannot be the test.
  #   live match TF     : all-black 4.4 % , allLum 77.5, worldLum 87.6-88.0, worldCols 15.1-15.7k
  #   live match RR     : all-black 4.6 % , allLum 51.3, worldLum 56.0     , worldCols 10.0k
  #   CREDITS panel     : all-black 60.7 % , allLum 26.7
  #   score screen      : all-black 68.3 % , allLum 24.7
  #   skirmish lobby    : all-black 37.8-44.5 %, allLum 40.8-44.7, worldCols 5.9-7.3k (flat panels)
  # A match is therefore: no big flat panel (blackFrac < 12) AND a live 3D field, which is
  # exactly A12f-IsMatch's definition (blackFrac<12 and allLum 40..100) plus richness.
  $verdict =
    if ($ml -gt 150) { 'LOADING(white)' }
    elseif ($bf -lt 12 -and $ml -ge 40 -and $ml -le 100 -and $worldCols -gt 8500) { 'MATCH' }
    elseif ($bf -gt 35) { 'PANEL(credits/score/lobby)' }
    elseif ($bf -lt 20) { 'transition/loading' }
    else { 'PANEL(credits/score/lobby)' }
  return [pscustomobject]@{ Verdict=$verdict; BlackFrac=[Math]::Round($bf,2); MeanLum=[Math]::Round($ml,1); Colours=$set.Count; Bar=[Math]::Round($bar,1); WorldCols=$worldCols; WorldLum=[Math]::Round($worldLum,1) }
}

function Grab([IntPtr]$h) {
  $rc = New-Object QIW+RC; [void][QIW]::GetClientRect($h, [ref]$rc)
  $pt = New-Object QIW+PT; [void][QIW]::ClientToScreen($h, [ref]$pt)
  if ($rc.R -le 0 -or $rc.B -le 0) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($rc.R, $rc.B)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
  $g.Dispose()
  return $bmp
}

if ($SelfTest) {
  # Prove the classifier separates every screen class whose provenance is known on disk.
  # IMPORTANT: the credits frame is included BECAUSE the first version of this classifier
  # labelled it 'SCORE(no-world)' and would have reported a false FIX REFUTED. A check that
  # has never failed is not a check.
  # Reference frames are IMMUTABLE COPIES in mod\work\qa\refs. The first version of this
  # self-test pointed at live drive output, which a later run overwrote - the self-test then
  # failed for the right reason. Never let a reference frame be a mutable path.
  $cases = @(
    @{ F='mod\work\qa\refs\ref-match-bright.png'; Expect='MATCH'; Name='live match, Twilight Flame' },
    @{ F='mod\work\qa\refs\ref-match-dim-rr.png'; Expect='MATCH'; Name='live match, Rocky Rampage (dim map)' },
    @{ F='mod\work\qa\refs\ref-score.png';        Expect='PANEL(credits/score/lobby)'; Name='score screen (Wins incremented)' },
    @{ F='mod\work\qa\refs\ref-lobby.png';        Expect='PANEL(credits/score/lobby)'; Name='skirmish lobby' },
    @{ F='mod\work\qa\refs\ref-credits.png';         Expect='PANEL(credits/score/lobby)'; Name='CREDITS screen (the frame that fooled v1)' }
  )
  $bad = 0
  foreach ($c in $cases) {
    $p = Join-Path $w $c.F
    if (-not (Test-Path $p)) { Log ("SELFTEST MISSING {0}" -f $c.F); $bad++; continue }
    $img = [System.Drawing.Bitmap]::FromFile((Resolve-Path $p).Path)
    $r = Classify $img; $img.Dispose()
    $ok = ($r.Verdict -eq $c.Expect)
    if (-not $ok) { $bad++ }
    Log ("SELFTEST {0} {1,-20} expected={2,-20} got={3,-20} black={4,6:N2}% lum={5,5:N1} worldCols={6,6}" -f `
      $(if ($ok) { 'OK  ' } else { 'FAIL' }), $c.Name, $c.Expect, $r.Verdict, $r.BlackFrac, $r.MeanLum, $r.WorldCols)
  }
  if ($bad -eq 0) { Log 'RESULT: PASS - classifier labels all four known screen classes correctly'; exit 0 }
  Log ("RESULT: FAIL - {0} mislabelled frame(s)" -f $bad); exit 1
}

# ---------------- 1. acquire the lease ----------------
$fs = $null
$deadline = (Get-Date).AddSeconds($LeaseTimeoutSec)
$waited = 0
while ((Get-Date) -lt $deadline) {
  $procs = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($procs.Count -eq 0) {
    try { $fs = [System.IO.File]::Open($lock, 'CreateNew', 'Write', 'None'); break }
    catch { }
  }
  Start-Sleep -Milliseconds 700
  $waited += 0.7
  if ([int]$waited % 10 -eq 0) { Log ("  waiting for the game: generals={0} waited={1:N0}s" -f $procs.Count, $waited) }
}
if (-not $fs) { Log 'RESULT: COULD-NOT-DETERMINE (never got the game lease)'; exit 2 }
$msg = [System.Text.Encoding]::ASCII.GetBytes("label=QaInstantWin pid=$PID at=$(Get-Date -Format o)")
$fs.Write($msg, 0, $msg.Length); $fs.Flush()
Log ("LEASE ACQUIRED after {0:N0}s" -f $waited)

try {
  # ---------------- 2. seed the exact configuration ----------------
  $sk = Join-Path $ud 'Skirmish.ini'
  Copy-Item $sk ($sk + '.qiw-bak') -Force -ErrorAction SilentlyContinue
  $human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $HumanTemplate
  $ai    = 'CE,-1,{0},-1,-1' -f $AiTemplate
  $slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human, $ai
  $lines = @(
    'Color = -1', 'FPS = 30', ('Map = {0}' -f $Map), ('PlayerTemplate = {0}' -f $HumanTemplate),
    ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC=10000;O=N;{1}' -f $Map, $slots),
    'StartingCash = 10000', 'SuperweaponRestrict = No', 'UserName = L_00i_00b_00b_00a_00y_00'
  )
  [System.IO.File]::WriteAllLines($sk, $lines, [System.Text.Encoding]::ASCII)
  Log ("seeded: human={0} ai={1}" -f $HumanTemplate, $AiTemplate)

  $opt = Join-Path $ud 'options.ini'
  if (Test-Path $opt) {
    $txt = Get-Content $opt -Raw
    $new = $txt -replace '(?m)^Resolution\s*=.*$', ("Resolution = {0} {1}" -f $XRes, $YRes)
    if ($new -ne $txt) { Set-Content -Path $opt -Value $new -Encoding ASCII }
  }

  # ---------------- 3. launch ----------------
  # NOTE: Start-Process -ArgumentList <array> joins with SPACES and does NOT quote. The shadow path is
  # "...\Command and Conquer Generals Zero Hour Data\UkraineMod\cwd", so passing it unquoted would arrive
  # -setCwd RESTORED 2026-11-29: the crash was an EMPTY shadow folder (zero archives), not the flag.
  # With the retail .big copied in it boots. This is what makes the engine read OUR SkirmishScripts.scb
  # instead of the loose retail one in Program Files. See mod\work\SETCWD-WORKS.md.
  $shadowCwd = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod\cwd'
  $extraArgs = @()
  if (Test-Path (Join-Path $shadowCwd 'Data\Scripts\SkirmishScripts.scb')) { $extraArgs = @('-setCwd', ('"' + $shadowCwd + '"')) }
  else { Log ("WARNING: no shadow .scb at {0} - mod script data will NOT load" -f $shadowCwd) }
  $argv = @('-mod','UkraineMod') + $extraArgs + @('-win','-noaudio','-novideo','-nologo','-noshellmap','-xres',"$XRes",'-yres',"$YRes")
  Log ("argv: " + ($argv -join ' '))
  $proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
  $script:gamePid = $proc.Id
  Log ("launched pid={0}" -f $proc.Id)
  for ($i = 0; $i -lt 100; $i++) {
    Start-Sleep -Milliseconds 500
    if (-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)) { Log 'PROCESS DIED during startup'; break }
    $proc.Refresh()
    if ($proc.MainWindowHandle -ne 0) { break }
  }
  $p2 = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
  if (-not $p2) { Log 'RESULT: COULD-NOT-DETERMINE (process died before a window appeared)'; exit 2 }
  $hwnd = $p2.MainWindowHandle
  Log ("WINDOW pid={0} hwnd={1}" -f $p2.Id, $hwnd)
  Start-Sleep -Milliseconds 8000

  function Focus {
    $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
    if (-not $g) { return $false }
    $h = $g.MainWindowHandle
    [void][QIW]::ShowWindow($h, 9); [void][QIW]::BringWindowToTop($h); [void][QIW]::SetForegroundWindow($h)
    Start-Sleep -Milliseconds 300
    if ([QIW]::GetForegroundWindow() -ne $h) {
      $pt = New-Object QIW+PT; [void][QIW]::ClientToScreen($h, [ref]$pt)
      [void][QIW]::SetCursorPos(($pt.X + 40), ($pt.Y + 300)); Start-Sleep -Milliseconds 200
      [QIW]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 80
      [QIW]::mouse_event(4,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 600
    }
    return ([QIW]::GetForegroundWindow() -eq $h)
  }
  function Click([int]$x, [int]$y) {
    if (-not (Focus)) {
      # A failed focus means the click lands nowhere. Retry: this exact failure made the next
      # click hit CREDITS on the main menu and produced a false 'score screen' verdict.
      Log '  click: could not focus - retrying'
      Start-Sleep -Milliseconds 900
      if (-not (Focus)) { Log '  click: STILL could not focus - click dropped'; return $false }
    }
    $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
    $h = $g.MainWindowHandle
    $pt = New-Object QIW+PT; [void][QIW]::ClientToScreen($h, [ref]$pt)
    $rc = New-Object QIW+RC; [void][QIW]::GetClientRect($h, [ref]$rc)
    $sx = $pt.X + [int]([double]$x / $XRes * $rc.R)
    $sy = $pt.Y + [int]([double]$y / $YRes * $rc.B)
    [void][QIW]::SetCursorPos($sx, $sy); Start-Sleep -Milliseconds 240
    [QIW]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 90
    [QIW]::mouse_event(4,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 250
    Log ("  click({0},{1}) -> screen({2},{3})" -f $x, $y, $sx, $sy)
    return $true
  }

  # Frame signature: coarse colour histogram distance, enough to tell UI screens apart.
  function Sig([IntPtr]$h) {
    $b = Grab $h
    if (-not $b) { return $null }
    $h2 = New-Object 'int[]' 64
    for ($y = 0; $y -lt $b.Height; $y += 4) {
      for ($x = 0; $x -lt $b.Width; $x += 4) {
        $q = $b.GetPixel($x, $y)
        $bin = (($q.R -shr 6) -shl 4) -bor (($q.G -shr 6) -shl 2) -bor ($q.B -shr 6)
        $h2[$bin]++
      }
    }
    $b.Dispose()
    return ,$h2
  }
  function SigDiff($a, $b) {
    if (-not $a -or -not $b) { return 0 }
    $sa = 0; $sb = 0
    foreach ($v in $a) { $sa += $v }
    foreach ($v in $b) { $sb += $v }
    if ($sa -eq 0 -or $sb -eq 0) { return 0 }
    $d = 0.0
    for ($i = 0; $i -lt 64; $i++) { $d += [Math]::Abs($a[$i] / $sa - $b[$i] / $sb) }
    return [Math]::Round(100.0 * $d / 2, 1)
  }

  # Nav: click, then require the screen to actually change. A real transition is >20 %;
  # a 2-8 % delta is a hover. This is the guard the project's docs demand and my first
  # run lacked - it silently sat on the main menu and then opened CREDITS.
  function Nav([int]$x, [int]$y, [string]$what) {
    for ($att = 1; $att -le 4; $att++) {
      $before = Sig $hwnd
      if (-not (Click $x $y)) { Start-Sleep -Milliseconds 1200; continue }
      Start-Sleep -Milliseconds 2200
      $after = Sig $hwnd
      $delta = SigDiff $before $after
      Log ("  nav[{0}] attempt {1} ({2},{3}): screen delta {4}%" -f $what, $att, $x, $y, $delta)
      if ($delta -gt 20.0) { return $true }
      Start-Sleep -Milliseconds 700
    }
    Log ("  nav[{0}]: screen NEVER changed" -f $what)
    return $false
  }

  # ---------------- 4. drive: SOLO PLAY -> SKIRMISH -> ACCEPT ----------------
  Log 'driver: SOLO PLAY (664,134)'
  if (-not (Nav 664 134 'solo-play')) { Log 'RESULT: COULD-NOT-DETERMINE (never left the main menu)'; exit 2 }
  Log 'driver: SKIRMISH (664,302) - measured on the Solo pane this session'
  if (-not (Nav 664 302 'skirmish')) { Log 'RESULT: COULD-NOT-DETERMINE (never reached the lobby)'; exit 2 }
  Start-Sleep -Milliseconds 3000

  # snapshot the lobby so the map/faction claim is checkable afterwards
  $tag = ("h{0}-a{1}-{2}" -f $HumanTemplate, $AiTemplate, (Get-Date -Format 'HHmmss'))
  $b = Grab $hwnd
  if ($b) { $b.Save((Join-Path $w ("mod\work\qa\qiw-{0}-lobby.png" -f $tag)), [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose() }
  Log ("lobby captured: mod\work\qa\qiw-{0}-lobby.png (AI slot must read a Ukraine general)" -f $tag)

  # PLAY GAME is the bottom-left button of the skirmish OPTIONS screen, measured at (183,531)
  # in this session's frames AND in the concurrent agent's proven run. The earlier (682,253)
  # 'ACCEPT' belongs to the MAP-SELECT dialog, not this screen - clicking it here did nothing
  # and the driver then sat on a static lobby for 80 s.
  Log 'driver: PLAY GAME (183,531)'
  Click 183 531 | Out-Null
  Start-Sleep -Milliseconds 2500

  # ---------------- 5. dense sampling of the first N seconds ----------------
  $samples = New-Object System.Collections.ArrayList
  $t0 = Get-Date
  $idx = 0
  $panned = $false
  $script:escDone = $false
  while (((Get-Date) - $t0).TotalSeconds -lt $DurationSec) {
    $el0 = ((Get-Date) - $t0).TotalSeconds
    if ($EscAtSec -gt 0 -and -not $script:escDone -and $el0 -ge $EscAtSec) {
      $script:escDone = $true
      Log ("ESC: opening in-match game menu at t={0:N1}s (hotkeys may not register in skirmish)" -f $el0)
      $gg2 = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      if ($gg2) {
        [void][QIW]::SetForegroundWindow($gg2.MainWindowHandle)
        Start-Sleep -Milliseconds 250
        [void][QIW]::keybd_event(0x1B, 0, 0, [IntPtr]::Zero)
        [void][QIW]::keybd_event(0x1B, 0, 2, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 1500
        $bbe = Grab $gg2.MainWindowHandle
        if ($bbe) {
          $bbe.Save((Join-Path $w ("mod\work\qa\qiw-{0}-esc.png" -f $tag)), [System.Drawing.Imaging.ImageFormat]::Png)
          $bbe.Dispose()
          Log ("ESC frame saved: mod\work\qa\qiw-{0}-esc.png" -f $tag)
        }
      }
    }
    if ($PanAtSec -gt 0 -and -not $panned -and $el0 -ge $PanAtSec) {
      # Pan the camera towards the opponent. Arrow keys move the camera; a 'nav' here would be
      # wrong (it is a UI click) so this is a plain key send onto the game window.
      $panned = $true
      Log ("PAN: camera away from base, {0} steps, at t={1:N1}s" -f $PanSteps, $el0)
      $gg = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
      if ($gg) {
        [void][QIW]::SetForegroundWindow($gg.MainWindowHandle)
        Start-Sleep -Milliseconds 200
        for ($s = 0; $s -lt $PanSteps; $s++) {
          [void][QIW]::keybd_event(0x27, 0, 0, [IntPtr]::Zero)
          [void][QIW]::keybd_event(0x27, 0, 2, [IntPtr]::Zero)
          Start-Sleep -Milliseconds 90
        }
        Log 'PAN: done'
      }
      $bbp = Grab $gg.MainWindowHandle
      if ($bbp) {
        $bbp.Save((Join-Path $w ("mod\work\qa\qiw-{0}-pan.png" -f $tag)), [System.Drawing.Imaging.ImageFormat]::Png)
        $bbp.Dispose()
        Log ("PAN frame saved: mod\work\qa\qiw-{0}-pan.png" -f $tag)
      }
    }
    $g = Get-Process -Id $script:gamePid -ErrorAction SilentlyContinue
    if (-not $g) { Log ("PROCESS DIED at t={0:N1}s" -f ((Get-Date) - $t0).TotalSeconds); break }
    $bb = Grab $g.MainWindowHandle
    if ($bb) {
      $c = Classify $bb
      $bb.Dispose()
      $el = [Math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
      [void]$samples.Add([pscustomobject]@{ T=$el; Verdict=$c.Verdict; BlackFrac=$c.BlackFrac; MeanLum=$c.MeanLum; Colours=$c.Colours; Bar=$c.Bar })
      Log ("  t={0,5:N1}s  {1,-18} black={2,6:N2}%  lum={3,6:N1}  colours={4,6}  bar={5,5:N1}%" -f $el, $c.Verdict, $c.BlackFrac, $c.MeanLum, $c.Colours, $c.Bar)
      if ($idx -eq 4 -or $idx -eq 12) {
        # keep two driving-aid frames for the audit trail (NOT evidence; QaCap not used here)
        $bb2 = Grab $g.MainWindowHandle
        if ($bb2) { $bb2.Save((Join-Path $w ("mod\work\qa\qiw-{0}-i{1:d2}-t{2:N0}.png" -f $tag, $idx, $el)), [System.Drawing.Imaging.ImageFormat]::Png); $bb2.Dispose() }
      }
      $idx++
    }
    Start-Sleep -Milliseconds $SampleMs
  }

  # ---------------- 6. verdict ----------------
  $match = @($samples | Where-Object { $_.Verdict -eq 'MATCH' })
  # Anything that is NOT the live 3D field, sampled AFTER at least one match frame, is the
  # game having left the match - which for this test means a defeat/victory panel.
  $after = @()
  if ($match.Count -gt 0) {
    $tFirst = $match[0].T
    $after = @($samples | Where-Object { $_.T -gt $tFirst -and $_.Verdict -ne 'MATCH' })
  }
  Log ''
  Log ("SAMPLES: {0} total, {1} MATCH, {2} non-match AFTER the first match frame" -f $samples.Count, $match.Count, $after.Count)
  $span = 0.0; $lastMatchT = 0.0
  if ($match.Count -gt 0) {
    $lastMatchT = $match[$match.Count - 1].T
    $span = $lastMatchT - $match[0].T
    Log ("  MATCH frames t={0}s .. {1}s (span {2:N1}s)" -f $match[0].T, $lastMatchT, $span)
  }
  if ($after.Count -gt 0) { Log ("  left the match at t={0}s" -f $after[0].T) }
  $verdict =
    if ($match.Count -eq 0) { 'COULD-NOT-DETERMINE (never reached a live 3D match)' }
    elseif ($after.Count -gt 0 -and $lastMatchT -lt 20) { 'FIX REFUTED - the match ended at t={0:N1}s with a defeat/victory panel (instant-win signature)' -f $lastMatchT }
    elseif ($after.Count -eq 0 -and $span -ge 30) { 'FIX HELD - the match was still live after {0:N0}s, no early defeat' -f $lastMatchT }
    else { 'INCONCLUSIVE (match lasted {0:N1}s, ended={1})' -f $lastMatchT, ($after.Count -gt 0) }
  Log ("RESULT: " + $verdict)
  Log ("stats: " + (Get-Content (Join-Path $ud 'SkirmishStats.ini') -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Wins|Losses|LastHouse' }) -join ' | ')
}
finally {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 1200
  if ($fs) { try { $fs.Dispose() } catch { } }
  Remove-Item $lock -Force -ErrorAction SilentlyContinue
  Log 'lease released'
}
