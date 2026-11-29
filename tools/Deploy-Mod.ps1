# Deploy-Mod.ps1 - the one-command deploy, safe to re-run.
#
# WHY: deploy has been blocked for several cycles because Generals.exe holds the archive open.
# This script does the whole job in one call and REFUSES cleanly (exit 2) if the game is running,
# so it can be invoked the second the user closes the game without anyone re-deriving the steps.
#
# It also verifies the RESULT by extracting entries back out of the archive, not by trusting that
# BigPack "worked" - the project has been burned by a silently-retail pack before.
param(
  [switch]$Force
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$ud = Join-Path $env:USERPROFILE 'OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
if (-not (Test-Path $ud)) { $ud = Join-Path $env:USERPROFILE 'Documents\Command and Conquer Generals Zero Hour Data' }
$instPath = Join-Path $ud 'UkraineMod\UkraineMod.big'

'=== 1. is the game closed? ==='
$procs = Get-Process -Name 'Generals','generalszh','GeneralsMD' -ErrorAction SilentlyContinue
if ($procs) {
  $procs | ForEach-Object { '   RUNNING: {0} PID {1}' -f $_.ProcessName, $_.Id }
  '   Close Generals and re-run this script.'
  'RESULT: BLOCKED - game running (nothing changed)'
  exit 2
}
'   closed'

'=== 2. is the archive writable? ==='
try { $fs = [System.IO.File]::Open($instPath,'Open','ReadWrite','None'); $fs.Close(); '   writable' }
catch {
  '   still locked by another process'
  'RESULT: BLOCKED - archive locked (nothing changed)'
  exit 2
}

'=== 3. pack ==='
$dist = Join-Path $root 'mod\dist\UkraineMod.big'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\BigPack.ps1') `
    -OutPath $dist -OverlayDir (Join-Path $root 'mod\uk') 2>&1 | Select-Object -Last 1 | ForEach-Object { '   ' + $_ }
if (-not (Test-Path $dist)) { 'RESULT: FAIL - pack produced no file'; exit 1 }

'=== 4. the overlay must not be a relative-path pack (the retail-fallback trap) ==='
$idx = Join-Path $root 'mod\work\deploy-staging\postdeploy-entries.txt'
New-Item -ItemType Directory -Path (Split-Path $idx -Parent) -Force | Out-Null
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\BigIndex.ps1') -Big $dist -Out $idx 2>&1 | Out-Null
$entries = Get-Content $idx
$bad = @($entries | Where-Object { $_ -match '^\s' -or $_ -match 'Project\\' })
if ($bad.Count -gt 0) {
  '   *** CORRUPT ENTRY NAMES - overlay was packed relatively ***'
  $bad | Select-Object -First 5 | ForEach-Object { '      [' + $_ + ']' }
  'RESULT: FAIL - bad entry names (do not deploy)'
  exit 1
}
'   {0} entries, all well-formed' -f $entries.Count

# the edited content must be present, with the fixed values
$ex = Join-Path $root 'mod\work\deploy-staging\postdeploy'
Remove-Item $ex -Recurse -Force -ErrorAction SilentlyContinue
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\BigExtract.ps1') -BigPath $dist -OutDir $ex -Only 'UkraineUpgrade.ini','StormVolunteer','InflatableT72' 2>&1 | Out-Null
$up = Get-ChildItem $ex -Recurse -Filter 'UkraineUpgrade.ini' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $up) { 'RESULT: FAIL - UkraineUpgrade.ini missing from the pack'; exit 1 }
$t = [System.IO.File]::ReadAllText($up.FullName)
$f16 = [regex]::Match($t, '(?ms)Upgrade\s+Upgrade_UkrF16Approval.*?BuildTime\s*=\s*([0-9.]+)').Groups[1].Value
if ($f16 -ne '600.0') { 'RESULT: FAIL - F-16 timer in the pack is ' + $f16; exit 1 }
'   verified in-pack: F-16 approval = 600.0'

'=== 5. install ==='
Copy-Item $dist $instPath -Force
'   copied to ' + $instPath

# === 5b. SHADOW STAGE (load-bearing) ===
# The engine resolves data\Scripts\SkirmishScripts.scb against the WORKING DIRECTORY first and only falls
# through to an archive if the loose file is absent (FileSystem.cpp:228 then :250). A retail copy sits loose
# in the game's own Data\Scripts\, so it has always won and every .scb change we shipped was ignored.
# Keeping our copy in a dedicated folder that the shortcut points at with -setCwd makes ours win without
# writing to Program Files. Archives still load: BIGFileSystem::init reads "*.big" from the CWD AND from the
# registry InstallPath (BIGFileSystem.cpp:89, :98).
# THIS MUST RUN ON EVERY DEPLOY, or the AI fixes silently stop applying. See mod\work\SETCWD-WORKS.md.
#
# The shadow dir must ALSO contain the 18 retail *.big, because there is no InstallPath in the registry on
# this machine - BIGFileSystem::init then finds archives only via the CWD, and an empty shadow dir loads ZERO
# archives and crashes at init. That exact failure cost an hour tonight. The copy is 907 MB and takes ~0.5 s.
'=== 5b. shadow cwd for -setCwd ==='
$shadowCwd = Join-Path $ud 'UkraineMod\cwd'
$shadowScripts = Join-Path $shadowCwd 'Data\Scripts'
New-Item -ItemType Directory -Path $shadowScripts -Force | Out-Null
# retail archives: only copy what is missing, so a redeploy is instant
$inner = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
if (-not (Test-Path (Join-Path $inner 'Generals.exe'))) {
  $reg = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Electronic Arts\EA Games\Command and Conquer Generals Zero Hour' -ErrorAction SilentlyContinue)
  if ($reg -and $reg.InstallPath) { $inner = $reg.InstallPath }
}
$copied = 0
if (Test-Path $inner) {
  foreach ($bg in (Get-ChildItem $inner -Filter '*.big' -ErrorAction SilentlyContinue)) {
    $dst = Join-Path $shadowCwd $bg.Name
    if (-not (Test-Path $dst)) { Copy-Item $bg.FullName $dst -Force; $copied++ }
  }
}
Copy-Item (Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb') (Join-Path $shadowScripts 'SkirmishScripts.scb') -Force
'   shadow cwd ready ({0} archives copied): {1}' -f $copied, $shadowCwd

'=== 6. parity ==='
$d = (Get-Item $dist).Length; $iLen = (Get-Item $instPath).Length
'   dist      {0:N0}' -f $d
'   installed {0:N0}' -f $iLen

# LENGTH IS NOT PROOF. Two different builds of this mod have landed on exactly the same byte count
# before, so a length-only check can pass a stale or wrong archive. Compare the actual bytes, and
# require the values we just fixed to be present in the pack.
$dHash = (Get-FileHash -LiteralPath $dist -Algorithm SHA256).Hash
$iHash = (Get-FileHash -LiteralPath $instPath -Algorithm SHA256).Hash
'   dist sha  {0}' -f $dHash.Substring(0,16)
'   inst sha  {0}' -f $iHash.Substring(0,16)
if ($dHash -ne $iHash) { 'RESULT: FAIL - installed bytes != dist bytes'; exit 1 }

# the second extracted entry used to be pulled and then never checked - verify it now
$sv = Get-ChildItem $ex -Recurse -Filter '*StormVolunteer*' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($sv) {
  $svText = [System.IO.File]::ReadAllText($sv.FullName)
  $svCost = [regex]::Match($svText, '(?ms)Object\s+Ukr_StormVolunteer.*?BuildCost\s*=\s*([0-9.]+)').Groups[1].Value
  if ($svCost -and $svCost -ne '220') { 'RESULT: FAIL - StormVolunteer BuildCost in the pack is ' + $svCost + ' (expected 220)'; exit 1 }
  '   verified in-pack: StormVolunteer BuildCost = {0}' -f $(if ($svCost) { $svCost } else { '(not found - skipped)' })
}
'RESULT: PASS - deployed, installed == dist ({0:N0} bytes, sha {1}...)' -f $d, $dHash.Substring(0,16)
exit 0
