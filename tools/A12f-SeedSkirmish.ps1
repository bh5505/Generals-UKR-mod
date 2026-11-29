# A12f-SeedSkirmish.ps1 - write Skirmish.ini with an EXPLICIT faction for the computer slot.
#
# WHY THIS EXISTS, and why it is different from every earlier seeder in tools\:
#   The Skirmish.ini that the GAME ITSELF wrote (after a human picked "Ukraine - General
#   Zelenskyy" in the slot-2 Army dropdown) is the ground truth for the field layout:
#
#     S=HLibbay,0,0,TT,-1,15,-1,-1,1:CE,-1,16,-1,-1:O:O:...
#                      ^^                 ^^
#                      human template 15   AI template 16 (Zelenskyy)
#
#   Strip the human entry's 4 leading fields (name,0,0,TT) and both entries have the same
#   5-field shape, which lines the template index up at FIELD INDEX 2 of the CE entry.
#   A-12's cycle-005 addendum recorded two earlier guesses, CE,15,... (index 1) and
#   CE,-1,-1,15,... (index 3); both are wrong, which is why both resolved to Random.
#
#   CONFIRMED this session (2026-11-28 11:25): with the human entry written as
#   HLibbay,0,0,TT,15,-1,-1,-1,1 and the AI as CE,-1,4,-1,-1, the game launched a live match and
#   then REWROTE the file itself to ... TT,-1,15,-1,-1,1:CE,-1,4,-1,-1 ..., i.e. the engine moved
#   its own idea of the human template from field 4 to field 5 and PRESERVED the AI's field 2.
#   So the human entry is name,0,0,TT,-1,<tpl>,-1,-1,1 and the AI entry is CE,-1,<tpl>,-1,-1.
#   Read-back is the check that matters: if the AI field comes back as -1, the seed was rejected.
#
# Template indices (declaration order in Data\INI\PlayerTemplate.ini, 0-based):
#   0 Civilian, 1 Observer, 2 America, 3 China, 4 GLA, 5 AmericaSuperweapon,
#   6 AmericaLaser, 7 AmericaAirForce, 8 ChinaTank, 9 ChinaInfantry, 10 ChinaNuke,
#   11 GLAToxin, 12 GLADemolition, 13 GLAStealth, 14 BossGeneral,
#   15 Ukraine, 16 UkraineZelenskyy, 17 UkraineHrom, 18 UkraineMelnyk
param(
  [int]$PlayerTemplate = 15,        # the HUMAN slot's faction
  [int]$AiTemplate = -1,            # the COMPUTER slot's faction; -1 = Random
  [string]$Map = 'maps\alpine assault\alpine assault.map',
  [int]$Cash = 10000,
  [string]$Tag = 'seed'
)
$ErrorActionPreference = 'Stop'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$ini = Join-Path $ud 'Skirmish.ini'
if (Test-Path $ini) { Copy-Item $ini ($ini + '.a12f-bak') -Force }

$human = 'HLibbay,0,0,TT,-1,{0},-1,-1,1' -f $PlayerTemplate
$ai    = 'CE,-1,{0},-1,-1' -f $AiTemplate
$slots = 'S={0}:{1}:O:O:O:O:O:O:;' -f $human, $ai
$lines = @(
  'Color = -1',
  'FPS = 30',
  ('Map = {0}' -f $Map),
  ('PlayerTemplate = {0}' -f $PlayerTemplate),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=173967312;C=100;SR=0;SC={1};O=N;{2}' -f $Map, $Cash, $slots),
  ('StartingCash = {0}' -f $Cash),
  'SuperweaponRestrict = No',
  'UserName = L_00i_00b_00b_00a_00y_00'
)
[System.IO.File]::WriteAllLines($ini, $lines, [System.Text.Encoding]::ASCII)
"wrote {0}" -f $ini
"  human template : {0}" -f $PlayerTemplate
"  AI template    : {0}{1}" -f $AiTemplate, $(if ($AiTemplate -lt 0) { '  (Random)' } else { '' })
Get-Content $ini | Where-Object { $_ -match 'SlotList|PlayerTemplate|Map' } | ForEach-Object { '  ' + $_ }
