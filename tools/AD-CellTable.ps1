# AD-CellTable.ps1 - exact Coords + subject comment for every duplicated/blank visible cell.
# Produces the batch manifest so no cell is pasted at the wrong rectangle.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$targets = @(
  # the 9-cell sci block
  'ukr_sci_fpv', 'ukr_sci_salvage', 'ukr_sci_fibre', 'ukr_sci_ammo', 'ukr_sci_armour',
  'ukr_sci_counterbattery', 'ukr_sci_repair2', 'ukr_upg_mig', 'ukr_unit_recon',
  # infantry portraits
  'UkrPortrait_Saper', 'UkrPortrait_Strilets', 'UkrPortrait_Diversant', 'UkrPortrait_TrophyTeam',
  # infantry cameos
  'UkrSUHijacker', 'UkrSURebel', 'UkrSUSaboteur', 'UkrSUWorker',
  # drones
  'UkrSABattleDrone', 'UkrSAScout', 'UkrSASpGunship', 'UkrSUGPS01',
  # artillery
  'UkrSAArtillery', 'UkrSUScudLauncher', 'UkrSUScudStorm',
  # drone portraits
  'UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi',
  # the rest
  'UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite',
  'UkrPortrait_Himars', 'UkrPortrait_HimarsMobile',
  'UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation',
  'ukr_sci_repair', 'ukr_act_repair',
  'UkrSUHeadquarters', 'UkrSUPalace',
  'UkrPortrait_ArmourPlant', 'UkrPortrait_VolunteerCentre', 'UkrSSScudStorm'
)

$lines = [System.IO.File]::ReadAllLines($ini)
$cur = $null; $tex = ''; $coords = ''; $comment = ''
$seen = @{}
'{0,-30} {1,-24} {2,-34} {3}' -f 'MappedImage', 'Texture', 'Coords', 'comment above block'

for ($i = 0; $i -lt $lines.Count; $i++) {
  $ln = $lines[$i]
  $t = $ln -replace '\s*;.*$', ''
  if ($t -match '^\s*MappedImage\s+(\S+)\s*$') {
    $cur = $matches[1]; $tex = ''; $coords = ''
    # walk backwards for a comment line
    $comment = ''
    for ($b = $i - 1; $b -ge 0 -and $b -ge ($i - 3); $b--) {
      if ($lines[$b] -match '^\s*;\s*(.+)$') { $comment = $matches[1]; break }
    }
    continue
  }
  if (-not $cur) { continue }
  if ($t -match '^\s*Texture\s*=\s*(\S+)') { $tex = $matches[1]; continue }
  if ($t -match '^\s*Coords\s*=\s*(.+)$') { $coords = $matches[1].Trim(); continue }
  if ($t -match '^\s*End\s*$') {
    if ($targets -contains $cur) {
      '{0,-30} {1,-24} {2,-34} {3}' -f $cur, $tex, $coords, $comment
      $seen[$cur] = 1
    }
    $cur = $null
  }
}
''
$missing = @()
foreach ($t in $targets) { if (-not $seen.ContainsKey($t)) { $missing += $t } }
if ($missing.Count -gt 0) { 'NOT FOUND: ' + ($missing -join ', ') } else { "all $($targets.Count) target cells located" }
