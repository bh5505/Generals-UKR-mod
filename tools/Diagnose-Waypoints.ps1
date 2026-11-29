# Diagnose-Waypoints.ps1
# GameLogic::placeNetworkBuildingsForPlayer (L540-549):
#     waypointName.format("Player_%d_Start", startPos+1);
#     Waypoint *waypoint = findNamedWaypoint(waypointName);
#     if (!waypoint) return;            <-- player gets NO starting building
# A player with no objects is defeated on frame 1 (VICTORY_NOUNITS|NOBUILDINGS both set),
# so the opponent instantly "wins".
#
# If the AI's slot has startPos == -1, the name becomes "Player_0_Start", which never exists.
# Compare start-position waypoints: STOCK map vs OUR patched map.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

function Get-StartSpots([string]$map) {
  $b = [System.IO.File]::ReadAllBytes($map)
  $txt = [System.Text.Encoding]::ASCII.GetString($b)
  $spots = [regex]::Matches($txt, 'Player_(\d+)_Start') | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Unique
  $rallies = [regex]::Matches($txt, 'Player_(\d+)_Rally') | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Unique
  return [pscustomobject]@{ Starts=($spots -join ','); Rally=($rallies -join ','); NStarts=$spots.Count }
}

'=== STOCK reference maps ==='
$stockMaps = @(
  'mod\work\maptest\Maps\BarrenBadlands\BarrenBadlands.map'
)
foreach ($m in $stockMaps) {
  if (-not (Test-Path $m)) { '   missing: ' + $m; continue }
  $r = Get-StartSpots $m
  '   {0,-24} starts=[{1}]  rally=[{2}]' -f (Split-Path $m -Leaf), $r.Starts, $r.Rally
}

''
'=== ALL 22 OVERLAY MAPS ==='
$maps = Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter '*.map' -ErrorAction SilentlyContinue
'   count: ' + $maps.Count
$bad = @()
foreach ($m in $maps) {
  $r = Get-StartSpots $m.FullName
  $flag = if ($r.NStarts -lt 2) { '  *** FEWER THAN 2 START SPOTS ***' } else { '' }
  if ($r.NStarts -lt 2) { $bad += $m.Name }
  '   {0,-34} starts=[{1}]{2}' -f $m.Name, $r.Starts, $flag
}
''
'   maps with < 2 start spots: ' + $bad.Count
$bad | ForEach-Object { '      *** ' + $_ }
