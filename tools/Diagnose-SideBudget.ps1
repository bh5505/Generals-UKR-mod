# Diagnose-SideBudget.ps1
# THE HARD CONSTRAINT. SidesList::m_sides[MAX_PLAYER_COUNT] = 16, and addSide() SILENTLY DROPS
# anything past 16 (SidesList.cpp:607-609: "too many players" then `if (m_numSides < MAX)`).
#
# Stock ZH map budget:  1 blank + 1 PlyrCivilian + 12 factions          = 14
# Adding 4 Ukraine factions:                                   14 + 4  = 18  > 16
#
# So appending all four is IMPOSSIBLE. The patcher silently dropped two stock sides
# (Toxin + Stealth) to fit - which breaks GLA, a hard requirement.
# This script computes the exact budget and shows what is reclaimable.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

$stock = @(
  '<blank>','PlyrCivilian','FactionAmerica','FactionChina','FactionGLA',
  'FactionAmericaAirForceGeneral','FactionAmericaLaserGeneral','FactionAmericaSuperWeaponGeneral',
  'FactionChinaTankGeneral','FactionChinaNukeGeneral','FactionChinaInfantryGeneral',
  'FactionGLADemolitionGeneral','FactionGLAToxinGeneral','FactionGLAStealthGeneral'
)
$ukr = @('FactionUkraine','FactionUkraineZelenskyy','FactionUkraineHrom','FactionUkraineMelnik')

'=== BUDGET ==='
'   MAX_PLAYER_COUNT (SidesList array):        16'
'   stock map sides:                           ' + $stock.Count
'   Ukraine sides needed:                      ' + $ukr.Count
'   required total:                            ' + ($stock.Count + $ukr.Count)
'   over by:                                   ' + (($stock.Count + $ukr.Count) - 16)
''
'=== WHAT THE ENGINE ADDS AT RUNTIME (does not need a baked side) ==='
'   - ReplayObserver: GameLogic.cpp "Always add in an observer Player"'
'   - one side per occupied game slot: GameLogic.cpp:1498/1535'
'   - a player whose faction has no baked skirmish side is forceHuman (Player.cpp:817)'
'     -> a HUMAN picking GLA Toxin/Stealth still works; only AI-driven GLA generals need the side'
''
'=== reclaimable baked sides ==='
'   <blank>        : the observer placeholder; the engine adds ReplayObserver itself'
'   PlyrCivilian   : NOT reclaimable (prepareForMP keeps FactionCivilian by name)'
''
'=== conclusion ==='
'   Even reclaiming <blank>, 13 stock + 4 Ukraine = 17 > 16.'
'   At least ONE stock faction side cannot be baked. This is an engine limit, not a bug.'
'   The BUG is that the patcher did this SILENTLY and picked the last two by luck.'
''
'=== current damage (verified earlier) ==='
$audit = Join-Path $root 'mod\work\art\map-sides-audit.csv'
if (Test-Path $audit) {
  $rows = Import-Csv $audit
  '   maps audited:                    ' + $rows.Count
  '   maps missing GLAToxinGeneral:    ' + (@($rows | Where-Object { $_.Missing -match 'GLAToxin' }).Count)
  '   maps missing GLAStealthGeneral:  ' + (@($rows | Where-Object { $_.Missing -match 'GLAStealth' }).Count)
  '   maps with only 3 Ukraine sides:  ' + (@($rows | Where-Object { [int]$_.Ukr -lt 4 }).Count)
  @($rows | Where-Object { [int]$_.Ukr -lt 4 }) | ForEach-Object { '      *** ' + $_.Map + ' has only ' + $_.Ukr + ' Ukraine sides' }
}
