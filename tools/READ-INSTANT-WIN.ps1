# READ-INSTANT-WIN.ps1 - run this after reproducing the instant win, once.
#
# Why this exists: the instant win means the AI opponent spawned with ZERO objects. Static analysis
# ruled out ~15 candidate causes (see mod\work\INSTANT-WIN-FINDINGS.md). The remaining difference
# between "works" and "instant win" is runtime state, and the game keeps a log of exactly that.
#
# The retail build ships WITHOUT DebugLogFile (DEBUG_LOG compiles to nothing unless
# RELEASE_DEBUG_LOGGING is defined), so this script works from what IS available:
#   - which maps are corrupt / mismatched in the installed archive
#   - the crash file, if one was written
#   - the map's own side/team/waypoint census, decoded with the project's proven reader
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\READ-INSTANT-WIN.ps1 -Map "Alpine Assault"
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\READ-INSTANT-WIN.ps1          # all maps
param(
  [string]$Map
)

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$ud = Join-Path $env:USERPROFILE 'OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
if (-not (Test-Path $ud)) { $ud = Join-Path $env:USERPROFILE 'Documents\Command and Conquer Generals Zero Hour Data' }

'=== 1. crash file (if the game wrote one) ==='
$crash = Join-Path $ud 'ReleaseCrashInfo.txt'
if (Test-Path $crash) {
  $age = (Get-Date) - (Get-Item $crash).LastWriteTime
  '   LastWriteTime: ' + (Get-Item $crash).LastWriteTime
  '   age: {0:N1} hours' -f $age.TotalHours
  if ($age.TotalHours -lt 2) {
    '   *** WRITTEN RECENTLY - this is from the run we care about ***'
    Get-Content $crash | Select-Object -First 25 | ForEach-Object { '      ' + $_ }
  } else {
    '   (stale, not from a recent run)'
  }
} else { '   no crash file (the instant win is not a crash - expected)' }

''
'=== 2. is the installed archive identical to the built one? ==='
$dist = Join-Path $root 'mod\dist\UkraineMod.big'
$inst = Join-Path $ud 'UkraineMod\UkraineMod.big'
if ((Test-Path $dist) -and (Test-Path $inst)) {
  $d = (Get-Item $dist).Length; $i = (Get-Item $inst).Length
  '   dist:      {0:N0} bytes  {1}' -f $d, (Get-Item $dist).LastWriteTime
  '   installed: {0:N0} bytes  {1}' -f $i, (Get-Item $inst).LastWriteTime
  if ($d -eq $i) { '   MATCH - the game is running the current build' }
  else { '   *** MISMATCH - the game is running a DIFFERENT build than the tree ***' }
} else { '   *** one of the archives is missing ***' }

''
'=== 3. map census (sides / teams / start waypoints) ==='
$mapDir = Join-Path $root 'mod\uk\Maps'
$targets = if ($Map) {
  Get-ChildItem $mapDir -Recurse -Filter "$Map.map" -ErrorAction SilentlyContinue
} else {
  Get-ChildItem $mapDir -Recurse -Filter '*.map' -ErrorAction SilentlyContinue
}

if (-not $targets) { '   map not found: ' + $Map; exit 1 }

foreach ($m in $targets) {
  '--- ' + $m.BaseName + ' ---'
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $m.FullName 2>&1
  $sideLine = ($o | Select-String 'SidesList ver').Line
  if ($sideLine) { '   ' + $sideLine.Trim() }

  $facs = @(); foreach ($line in $o) { if ($line -match 'faction=(Faction\S+)') { $facs += $matches[1] } }
  $ukr = @($facs | Where-Object { $_ -like '*Ukraine*' })
  '   ukraine sides baked: ' + $ukr.Count + '  (' + ($ukr -join ', ') + ')'

  $b = [System.IO.File]::ReadAllBytes($m.FullName)
  $txt = [System.Text.Encoding]::ASCII.GetString($b)
  $spots = [regex]::Matches($txt, 'Player_(\d+)_Start') | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Unique
  '   start waypoints: ' + $spots.Count + '  (' + ($spots -join ',') + ')'

  if ($spots.Count -lt 2) {
    '   *** FEWER THAN 2 START SPOTS - an AI given startPos -1 gets NO BASE and is defeated'
    '       on frame 1, which reads as an instant win. THIS IS THE BUG ON THIS MAP. ***'
  }
  ''
}

'=== 4. what to report back ==='
'   1. the map name you played'
'   2. whether section 2 said MATCH or MISMATCH'
'   3. section 3 "start waypoints" for that map'
'   4. whether it happens on EVERY map or only some'
''
'   If it happens on UNIVERSAL maps (BarrenBadlands, Tournament Desert, Alpine Assault):'
'      it is not map data - it is the faction template, and we look there next.'
'   If it happens on ONE map:'
'      section 3 will show the bad map and the fix is that map''s sides list.'
