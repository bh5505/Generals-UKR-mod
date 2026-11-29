# PresetUkraineSkirmish.ps1 - write Skirmish.ini so the next Skirmish screen starts a match with
# OUR faction already in slot 1.
#
# Why this exists: Skirmish.ini is shared state in the user's Documents folder and several agents
# rewrite it, so a run can silently start as USA or GLA. This script rewrites it immediately before
# a capture and prints what it wrote.
#
# The faction is addressed by its numeric PlayerTemplate index. Base player templates (which load
# before any overlay) are: -1 Random, 0..14 the 15 base factions, so our four templates are
# 15..18 in declaration order.
param(
  [int]$TemplateIndex = 15,
  [string]$Map = 'maps\alpine assault\alpine assault.map',
  [int]$Cash = 10000
)
$ErrorActionPreference = 'Stop'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$ini = Join-Path $ud 'Skirmish.ini'
$tpl = [string]$TemplateIndex
$lines = @(
  'Color = -1',
  'FPS = 30',
  ('Map = {0}' -f $Map),
  ('PlayerTemplate = {0}' -f $tpl),
  ('SlotList = US=1;M=03{0};MC=DEA9E8E4;MS=275491;SD=90050140;C=100;SR=0;SC={1};O=N;S=HLibbay,0,0,TT,{2},-1,-1,-1,1:CM,-1,-1,-1,-1:O:O:O:O:O:O:;' -f $Map, $Cash, $tpl),
  ('StartingCash = {0}' -f $Cash),
  'SuperweaponRestrict = No',
  'UserName = L_00i_00b_00b_00a_00y_00'
)
[System.IO.File]::WriteAllLines($ini, $lines, [System.Text.Encoding]::ASCII)
"wrote $ini (template $tpl):"
Get-Content $ini | ForEach-Object { '  ' + $_ }
