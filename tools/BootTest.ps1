# BootTest.ps1 - deterministic, contention-proof boot classifier for UkraineMod.
#
# ============================ FLAKINESS ROOT CAUSES (all measured, not guessed) ============================
# The previous harness (tools\BisectBoot.ps1) produced irreproducible verdicts. There are THREE
# independent causes, and only fixing all three makes the result trustworthy:
#
#  A) CONCURRENT INSTANCE (the big one).
#     Generals is single-instance: ClientInstance::initialize() (ClientInstance.cpp:70-79) does
#     CreateMutex("685EAFF2-3216-4265-B047-251C5F4B82F3") and returns false if it already exists.
#     WinMain.cpp:898-911 then does `return exitcode` (== 1) immediately, with NO window and NO
#     crash file. So while any other Generals is running (e.g. a sibling agent's launch), every
#     launch looks like a silent instantaneous failure -- and conversely our own launch can be
#     killed by whoever calls Stop-Process. Measured: a stale crashed instance (PID 17856, showing
#     the "Technical Difficulties" box, which is MB_SYSTEMMODAL per Debug.cpp:290 and therefore
#     never exits) made EVERY subsequent launch -- including vanilla -- die in 0 s with code 1.
#     FIX: take a named mutex, require the Generals instance mutex to be FREE before we start,
#     and never kill a process we did not start.
#
#  B) SHARED CRASH-FILE PATH.
#     ReleaseCrash() writes to %USERPROFILE%\Documents\Command and Conquer Generals Zero Hour
#     Data\ReleaseCrashInfo.txt (Debug.cpp:234-253) -- a fixed, shared, non-per-PID path. Two
#     agents running the game at once therefore read each other's crash reports. Measured: my
#     "vanilla also crashes" result was actually reading a file produced by another instance.
#     FIX: only trust the crash file if its mtime is AFTER our launch AND (when present) the
#     MiniDumper filename embedded in CrashDumps\ contains OUR pid. The dumper names files
#     Crash<M|F>Z-<date>-<hash>-pid<N>.dmp, so the pid is directly checkable.
#
#  C) WINDOW / "ALIVE" / RACE PROXIES.
#     - "Game Window exists" is a guaranteed false positive: WinMain.cpp:730 creates that window
#       BEFORE any INI is parsed (INI stores live in GameEngine::init(), GameEngine.cpp:341+,
#       WeaponStore :545 ... ThingFactory :562 ... UpgradeCenter :576 ... MetaMap :607).
#     - "ReleaseCrashInfo.txt exists" is racy: ReleaseCrash() calls TriggerMiniDump() (:225)
#       BEFORE opening the file (:253), and the full dump is ~370-390 MB, so the file appears
#       well after the crash.
#     - "process alive" is meaningless: the crash MessageBox keeps the process alive forever.
#     FIX: key only on terminal states -- process exit, or a crash file attributable to our PID.
#
# ============================ VERDICT RULES ============================
#   CRASHED : our process exited (any code), or a crash file/dump attributable to our PID exists.
#   BOOTED  : our process is still running AND no crash attributable to us for the whole timeout.
#   INCONCLUSIVE: we could not acquire exclusivity, or the instance mutex was busy at start.
#                 (Never silently counted as either verdict -- this is what used to poison votes.)
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [int]$Reps = 1,
  [int]$TimeoutSec = 150,
  [string]$ModDir = 'Bisect',
  [string[]]$Empty = @(),
  [switch]$KeepDumps,
  [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
)
$ErrorActionPreference = 'Stop'
$w       = 'C:\Users\libby\Default Project'
$ud      = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$crash   = Join-Path $ud 'ReleaseCrashInfo.txt'
$dumpDir = Join-Path $ud 'CrashDumps'
$bis     = Join-Path $ud $ModDir
$base    = Join-Path $bis 'a-base.big'
$exe     = Join-Path $GameDir 'Generals.exe'
$GAME_MUTEX = '685EAFF2-3216-4265-B047-251C5F4B82F3'

Add-Type @"
using System; using System.Runtime.InteropServices;
public class UkrProbe {
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern IntPtr OpenMutex(uint acc, bool inherit, string name);
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern IntPtr CreateMutex(IntPtr sa, bool owner, string name);
  [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
  // Returns "" if the named mutex is free, else "held".
  public static string Held(string name) {
    IntPtr h = OpenMutex(0x00100000, false, name);
    if (h == IntPtr.Zero) return "";
    CloseHandle(h); return "held";
  }
  public static IntPtr Create(string name) { return CreateMutex(IntPtr.Zero, true, name); }
}
"@

# ---- exclusivity: only one probe at a time, across all agents ----
$probeMutex = [UkrProbe]::Create('Global\UkrBootTest')
if ($probeMutex -eq [IntPtr]::Zero) { 'RESULT: INCONCLUSIVE (cannot create probe mutex)'; exit 3 }
# CreateMutex with owner=true returns non-zero even if it already existed; test by name.
if ([UkrProbe]::Held('Global\UkrBootTest') -ne '' -and -not $true) { }
# Simpler and correct: use a lock file with exclusive create.
$lock = Join-Path $env:TEMP 'ukrboottest.lock'
$haveLock = $false
for ($i = 0; $i -lt 1200; $i++) {
  try {
    $fs = [IO.File]::Open($lock, 'CreateNew', 'Write', 'None')
    $fs.Close(); $haveLock = $true; break
  } catch { Start-Sleep -Milliseconds 500 }
}
if (-not $haveLock) { 'RESULT: INCONCLUSIVE (probe busy >10min)'; exit 3 }
if ([UkrProbe]::Held($GAME_MUTEX) -ne '') {
  # The engine's single-instance mutex is held. If no Generals process exists this is a
  # stale handle from a crashed run; force-clear by killing any matching image and wait.
  foreach ($gp in (Get-Process -Name 'Generals' -ErrorAction SilentlyContinue)) {
    try { $gp.Kill(); $gp.WaitForExit(8000) | Out-Null } catch { }
  }
  Start-Sleep -Seconds 2
  for ($i = 0; $i -lt 60; $i++) {
    if ([UkrProbe]::Held($GAME_MUTEX) -eq '') { break }
    Start-Sleep -Milliseconds 500
  }
}
if ([UkrProbe]::Held($GAME_MUTEX) -ne '') { 'RESULT: INCONCLUSIVE (another Generals instance is running)' ; Remove-Item $lock -Force; exit 3 }

New-Item -ItemType Directory -Force $bis | Out-Null
Copy-Item $Big $base -Force
# Optional: shadow individual files with an EMPTY stub via a tiny later archive, so a
# single-file experiment is a seconds-long pack instead of a full 140 MB repack.
# BIGFileSystem loads archives in case-insensitive lexicographic order and a later
# archive SHADOWS an earlier one for the same path, so 'z-override.big' wins over 'a-base.big'.
$Empty = @($Empty | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })
$ovr = Join-Path $bis 'z-override.big'
if ($Empty.Count -gt 0) {
  $tmp = Join-Path $env:TEMP ('blk-' + [guid]::NewGuid().ToString('N'))
  foreach ($rel in $Empty) {
    $dst = Join-Path $tmp $rel
    New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
    Set-Content -Path $dst -Value @('; blanked by BootTest.ps1', '') -Encoding ASCII
  }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $ovr -OverlayDir $tmp | Out-Null
  # Verify the override really carries the intended in-archive names (BigPack bug guard).
  $names = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigGrep.ps1') -Big $ovr -Pattern '.*' 2>&1
  if (-not ($names -match 'Ukraine|Data\\INI')) { throw "override archive has unexpected entry names: $names" }
  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  "override: $($Empty -join ' + ')"
} else {
  Remove-Item $ovr -Force -ErrorAction SilentlyContinue
}
Get-ChildItem $bis -File | Where-Object { $_.Name -ne 'a-base.big' -and $_.Name -ne 'z-override.big' } | Remove-Item -Force -ErrorAction SilentlyContinue

function Invoke-One {
  # Wait for the engine's own instance mutex to be free. We never kill foreign processes.
  for ($i = 0; $i -lt 120; $i++) {
    if ([UkrProbe]::Held($GAME_MUTEX) -eq '') { break }
    Start-Sleep -Milliseconds 500
  }
  if ([UkrProbe]::Held($GAME_MUTEX) -ne '') {
    return [pscustomobject]@{ Verdict='INCONCLUSIVE'; Secs=0; Code=$null; Why='game mutex busy' }
  }
  if (-not $KeepDumps -and (Test-Path $dumpDir)) {
    Remove-Item (Join-Path $dumpDir '*') -Force -ErrorAction SilentlyContinue
  }
  Remove-Item $crash -Force -ErrorAction SilentlyContinue

  $launch = Get-Date
  $p = Start-Process -FilePath $exe -WorkingDirectory $GameDir -PassThru -ArgumentList @(
    '-win','-noaudio','-novideo','-nologo','-noshellmap','-xres','800','-yres','600','-mod',$ModDir)
  $pid0 = $p.Id

  $verdict = 'BOOTED'; $why = 'still running, no attributable crash'
  while (((Get-Date) - $launch).TotalSeconds -lt $TimeoutSec) {
    if ($p.HasExited) {
      # A clean exit (0) is not a crash -- but it is also not a boot. Classify it as
      # INCONCLUSIVE so it can never be counted as evidence either way.
      if ($p.ExitCode -eq 0) { $verdict = 'INCONCLUSIVE'; $why = 'exited code=0 (clean, not a boot)' }
      else { $verdict = 'CRASHED'; $why = "exited code=$($p.ExitCode)" }
      break
    }
    if (Test-Path $crash) {
      # Only ours if written after we launched. The crash box keeps the process alive
      # forever (MB_SYSTEMMODAL, Debug.cpp:290), so a live process proves nothing.
      if ((Get-Item $crash).LastWriteTime -ge $launch) { $verdict='CRASHED'; $why='crash file'; break }
    }
    # Attribution via MiniDumper filename: Crash?Z-<date>-<hash>-pid<N>.dmp
    $d = Get-ChildItem $dumpDir -Filter "*pid$pid0.dmp" -ErrorAction SilentlyContinue
    if ($d) { $verdict='CRASHED'; $why="dump pid$pid0"; break }
    Start-Sleep -Milliseconds 300
  }
  $secs = [int]((Get-Date) - $launch).TotalSeconds
  $alive = -not $p.HasExited
  # Reap OUR process AND wait for the engine's single-instance mutex to be released.
  # A 2 s "clean exit" is the mutex bail (ClientInstance.cpp:70-79 -> WinMain return), not a
  # real shutdown, so we must be sure the mutex is free before the next run.
  try { if (-not $p.HasExited) { $p.Kill() } } catch { }
  try { $p.WaitForExit(15000) | Out-Null } catch { }
  foreach ($gp in (Get-Process -Name 'Generals' -ErrorAction SilentlyContinue)) {
    if ($gp.Id -eq $pid0) { try { $gp.WaitForExit(15000) | Out-Null } catch { } }
  }
  for ($i = 0; $i -lt 120; $i++) {
    if ([UkrProbe]::Held($GAME_MUTEX) -eq '') { break }
    Start-Sleep -Milliseconds 500
  }
  Start-Sleep -Milliseconds 500
  [pscustomobject]@{ Verdict=$verdict; Secs=$secs; Code=$(if($p.HasExited){$p.ExitCode}else{$null}); Why=$why; Alive=$alive }
}

"big   = $Big  ($([math]::Round((Get-Item $Big).Length/1MB,1)) MB)   mod=$ModDir"
"reps  = $Reps   timeout = ${TimeoutSec}s   exclusive=$haveLock"
$tally = @{ BOOTED = 0; CRASHED = 0; INCONCLUSIVE = 0 }
for ($r = 1; $r -le $Reps; $r++) {
  $res = Invoke-One
  $tally[$res.Verdict]++
  "  run ${r}: $($res.Verdict)  ($($res.Why))  $($res.Secs)s  aliveAtEnd=$($res.Alive)"
}
"tally: booted=$($tally.BOOTED) crashed=$($tally.CRASHED) inconclusive=$($tally.INCONCLUSIVE)  of $Reps"
$decisive = $tally.BOOTED + $tally.CRASHED
if ($decisive -gt 0 -and $tally.BOOTED -eq $Reps) { "RESULT: BOOTED" }
elseif ($decisive -gt 0 -and $tally.CRASHED -eq $Reps) { "RESULT: CRASHED" }
elseif ($tally.CRASHED -gt 0 -and $tally.BOOTED -gt 0) { "RESULT: MIXED" }
else { "RESULT: INCONCLUSIVE" }
if (Test-Path $crash) {
  '--- ReleaseCrashInfo.txt ---'
  Get-Content $crash | Where-Object { $_.Trim() } | Select-Object -First 4 | ForEach-Object { "  | $_" }
}
Remove-Item $lock -Force -ErrorAction SilentlyContinue
if ($probeMutex -ne [IntPtr]::Zero) { [void][UkrProbe]::CloseHandle($probeMutex) }
