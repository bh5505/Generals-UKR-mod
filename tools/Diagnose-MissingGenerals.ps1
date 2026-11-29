# Diagnose-MissingGenerals.ps1
# REGRESSION FOUND: the patched maps dropped SkirmishGLAToxinGeneral and
# SkirmishGLAStealthGeneral to make room for the 4 Ukraine sides under the 16-side cap.
# That breaks GLA (the user requires GLA to keep working) AND means a player choosing a
# GLA general on a patched map has no matching skirmish side.
#
# Engine fact this exposes: SidesList::addSide() silently DROPS any side past MAX_PLAYER_COUNT
# (16). So being AT the cap is dangerous - the engine itself appends skirmish sides at runtime
# (GameLogic.cpp:1498, 1535).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

$stockFactions = @(
  'FactionAmerica','FactionChina','FactionGLA',
  'FactionAmericaAirForceGeneral','FactionAmericaLaserGeneral','FactionAmericaSuperWeaponGeneral',
  'FactionChinaTankGeneral','FactionChinaNukeGeneral','FactionChinaInfantryGeneral',
  'FactionGLADemolitionGeneral','FactionGLAToxinGeneral','FactionGLAStealthGeneral'
)

$maps = Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter '*.map' -ErrorAction SilentlyContinue
'=== per map: which stock general factions are MISSING from the baked sides? ==='
$report = @()
foreach ($m in $maps) {
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $m.FullName 2>&1
  $facs = @()
  foreach ($line in $o) { if ($line -match 'faction=(\S+)') { $facs += $matches[1] } }
  $missing = @($stockFactions | Where-Object { $facs -notcontains $_ })
  $nSides = $facs.Count
  $ukr = @($facs | Where-Object { $_ -like 'FactionUkraine*' }).Count
  $report += [pscustomobject]@{ Map=$m.BaseName; Sides=$nSides; Ukr=$ukr; Missing=($missing -join ',') }
  '   {0,-30} sides={1,2} ukr={2}  missing={3}' -f $m.BaseName, $nSides, $ukr, $(if ($missing.Count -eq 0) { 'none' } else { $missing -join ',' })
}
''
'=== summary ==='
'   maps missing GLAToxinGeneral:    ' + (@($report | Where-Object { $_.Missing -match 'GLAToxin' }).Count)
'   maps missing GLAStealthGeneral:  ' + (@($report | Where-Object { $_.Missing -match 'GLAStealth' }).Count)
'   maps at the 16-side cap:         ' + (@($report | Where-Object { $_.Sides -ge 16 }).Count)
'   maps carrying all 4 Ukraine:     ' + (@($report | Where-Object { $_.Ukr -eq 4 }).Count)
$report | Export-Csv (Join-Path $root 'mod\work\art\map-sides-audit.csv') -NoTypeInformation
