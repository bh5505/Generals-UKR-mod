# Diagnose-TeamRegistration.ps1
# THE HYPOTHESIS (narrowed 2026-11-28):
#   Player::hasAnyObjects() does not count objects - it walks m_playerTeamPrototypes
#   (Player.cpp:1785-1795). If the AI player's team never registers in that list, the engine
#   reports "no objects" WHILE THE AI COMMANDS A FULL BASE -> instant defeat -> "you win".
#
#   m_playerTeamPrototypes is filled by TeamPrototype's ctor / setControllingPlayer, both guarded
#   by `if (m_owningPlayer)`. So the question is: for each skirmish side, does a team get created
#   whose OWNER string matches that side's player name?
#
# DECISIVE STATIC TEST: compare the map's baked side/team pairs for
#   (a) a STOCK faction (SkirmishGLA)         - known to work in retail
#   (b) an APPENDED Ukraine faction           - suspected broken
# If the shape is IDENTICAL, the map is innocent and the fault is elsewhere. If it DIFFERS, we
# have found the bug without launching the game.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

foreach ($mapName in @('Tournament Desert','Alpine Assault','Mountain Guns')) {
  $mp = Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter "$mapName.map" -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $mp) { continue }
  '=================================================================='
  $mapName
  '=================================================================='

  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $mp.FullName 2>&1

  # sides: index -> name, faction
  $sides = @{}
  foreach ($line in $o) {
    if ($line -match '^\s*\[(\d+)\]\s+(\S*)\s+faction=(\S+)') {
      $sides[[int]$matches[1]] = [pscustomobject]@{ Name=$matches[2]; Faction=$matches[3] }
    }
  }
  # teams: name -> owner
  $teams = @{}
  foreach ($line in $o) {
    if ($line -match 'team\s+(\S+)\s+owner=(\S*)') { $teams[$matches[1]] = $matches[2] }
  }

  '--- shape comparison: stock vs appended ---'
  $interesting = @('SkirmishGLA','SkirmishAmerica','SkirmishGLADemolitionGeneral','SkirmishUkraine','SkirmishUkraineZelenskyy','SkirmishUkraineHrom','SkirmishUkraineMelnyk','Civ_Gat','Rain')
  foreach ($n in $interesting) {
    $s = $sides.Values | Where-Object { $_.Name -eq $n }
    if (-not $s) { continue }
    $expectTeam = 'team' + $n
    $hasDefault = $teams.ContainsKey($expectTeam)
    $ownerOk = if ($hasDefault) { $teams[$expectTeam] -eq $n } else { $false }
    $tag = if ($n -like '*Ukraine*') { 'APPENDED' } else { 'STOCK   ' }
    '   {0} {1,-32} faction={2,-28} default-team={3,-30} present={4} ownerMatches={5}' -f `
      $tag, $n, $s.Faction, $expectTeam, $hasDefault, $ownerOk
  }
  ''
  # any side with NO team at all is a smoking gun
  $missing = @()
  foreach ($k in $sides.Keys) {
    $n = $sides[$k].Name
    if ([string]::IsNullOrEmpty($n)) { continue }
    if (-not $teams.ContainsKey('team' + $n)) { $missing += $n }
  }
  '   sides with NO default team: ' + $missing.Count + $(if ($missing.Count) { ' -> ' + ($missing -join ', ') } else { '' })
  ''
}
