# Diagnose-RandomSlotObserver.ps1
# THE MECHANISM (verified in source):
#
#   GameLogic::populateRandomSideAndColor (GameLogic.cpp:706-737) picks a RANDOM slot's template
#   from every PlayerTemplate that has a non-empty StartingBuilding and is not a locked challenge
#   general. It does NOT exclude templates whose Side has no skirmish side baked on the map.
#
#   Later, Player::initFromDict checks whether a skirmish side exists for that Side
#   (Player.cpp:805-818). If NOT, it sets forceHuman -> the player becomes a HUMAN.
#
#   And VictoryConditions::cachePlayerPtrs (VictoryConditions.cpp:368) SKIPS any player whose
#   template is the civilian/observer template. With only one player cached,
#   multipleAlliancesExist() returns false on frame 1 -> markAllianceVictorious -> INSTANT WIN.
#
# So: does any PlayerTemplate with a starting building have a Side that is NOT among the map's
# baked skirmish sides? Those are the templates a RANDOM pick can land on to break the match.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

# ---- 1. every PlayerTemplate: name, Side, StartingBuilding, PlayableSide, OldFaction ----
$templates = @()
$ptFiles = @()
$ptFiles += Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\PlayerTemplate') -Filter '*.ini' -ErrorAction SilentlyContinue
$ptFiles += Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue |
            Where-Object { (Get-Content $_.FullName -TotalCount 40 -ErrorAction SilentlyContinue) -match 'PlayerTemplate' }

foreach ($f in $ptFiles) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $rec = @{}
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') {
      $cur = $matches[1]; $rec = @{ Name=$cur; File=$f.Name }
      continue
    }
    if ($cur -and $lines[$i] -match '^\s*(\w+)\s*=\s*(.+?)\s*$') {
      $k = $matches[1]; $v = $matches[2]
      if ($rec.ContainsKey($k)) { $rec[$k] = $rec[$k] + ' ' + $v } else { $rec[$k] = $v }
    }
    if ($cur -and $lines[$i] -match '^\s*End\s*$') { $templates += [pscustomobject]$rec; $cur = $null }
  }
}
$templates = @($templates | Sort-Object Name -Unique)
'=== PlayerTemplates found: ' + $templates.Count

# ---- 2. which of them are RANDOM-eligible (have a starting building) ----
$eligible = @($templates | Where-Object { $_.PSObject.Properties.Name -contains 'StartingBuilding' -and $_.StartingBuilding })
'    RANDOM-eligible (have a StartingBuilding): ' + $eligible.Count

# ---- 3. the map's baked skirmish Sides ----
$mapPath = Join-Path $root 'mod\uk\Maps\Tournament Desert\Tournament Desert.map'
$o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $mapPath 2>&1
$sideFactions = @()
foreach ($line in $o) { if ($line -match 'faction=(Faction\S+)') { $sideFactions += $matches[1] } }
$sideFactions = @($sideFactions | Sort-Object -Unique)
'    map baked factions: ' + $sideFactions.Count
''

# ---- 4. the dangerous set: eligible, but Side has no baked skirmish side ----
'=== TEMPLATES A RANDOM PICK CAN LAND ON THAT HAVE NO SKIRMISH SIDE ==='
$danger = @()
foreach ($t in $eligible) {
  $side = if ($t.PSObject.Properties.Name -contains 'Side') { $t.Side } else { '(none)' }
  if ($sideFactions -notcontains $t.Name) {
    $danger += $t
    '   {0,-34} Side={1,-28} starting={2,-30} playable={3}' -f $t.Name, $side, $t.StartingBuilding, $(if ($t.PSObject.Properties.Name -contains 'PlayableSide') { $t.PlayableSide } else { '?' })
  }
}
if ($danger.Count -eq 0) { '   none - every eligible template has a baked skirmish side' }
''
'   count: ' + $danger.Count
''
'=== for comparison: the stock-generals-only danger set (Side values used by stock) ==='
$stockSides = @('America','China','GLA','AmericaAirForceGeneral','AmericaLaserGeneral','AmericaSuperWeaponGeneral','ChinaTankGeneral','ChinaNukeGeneral','ChinaInfantryGeneral','GLADemolitionGeneral','GLAToxinGeneral','GLAStealthGeneral')
foreach ($t in $eligible) {
  $side = if ($t.PSObject.Properties.Name -contains 'Side') { $t.Side } else { '(none)' }
  if ($sideFactions -notcontains $t.Name) {
    '   NO SKIRMISH SIDE BAKED: {0}  (Side={1}, starting={2})' -f $t.Name, $side, $t.StartingBuilding
  }
}
