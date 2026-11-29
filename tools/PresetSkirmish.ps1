# PresetSkirmish.ps1 - write Skirmish.ini so the Skirmish screen opens with:
#   player 0 = our Ukraine faction (template index), 1 AI opponent, Alpine Assault
# The SlotList format mirrors what the game itself saved; only the faction id and the
# AI slot are changed. Original file is backed up once.
param(
  [int]$OurTemplateIndex = 15,     # FactionUkraine (0..14 are the base-game templates)
  [string]$Map = 'maps\alpine assault\alpine assault.map',
  [int]$Cash = 10000
)
$ErrorActionPreference = 'Stop'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$ini = Join-Path $ud 'Skirmish.ini'
$bak = 'C:\Users\libby\Default Project\mod\work\Skirmish.ini.original'
if (-not (Test-Path $bak)) { Copy-Item $ini $bak -Force; "backed up original -> $bak" }

# slot list: player 0 = human, our faction; slot 1 = medium AI, random faction
$tpl = [string]$OurTemplateIndex
$cash = [string]$Cash
$slots = 'S=HLibbay,0,0,TT,' + $tpl + ',-1,-1,-1,1:CM,-1,-1,-1,-1:O:O:O:O:O:O:;'
$lines = @(
  'Color = -1',
  'FPS = 30',
  ('Map = {0}' -f $Map),
  ('PlayerTemplate = {0}' -f $tpl),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=90050140;C=100;SR=0;SC={1};O=N;{2}' -f $Map, $cash, $slots),
  ('StartingCash = {0}' -f $cash),
  'SuperweaponRestrict = No',
  'UserName = L_00i_00b_00b_00a_00y_00'
)
[System.IO.File]::WriteAllLines($ini, $lines)
'wrote Skirmish.ini:'
Get-Content $ini | ForEach-Object { '   ' + $_ }
