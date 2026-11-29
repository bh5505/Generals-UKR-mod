# A12f-Legibility2.ps1 - the honest legibility test: colour-aware 12x12 thumbnails.
# A luminance-only thumbnail cannot distinguish two humanoids that differ by accent colour -
# but the player's eye can, and the stencil language relies on exactly that (one accent colour).
# This measures RGB at 12x12 (and separately luminance) so both facts are reported.
param([string]$CellsDir = 'mod\work\ui\render\stencil')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadThumb([string]$path, [int]$w, [int]$h, [int]$t = 12) {
  $b = [IO.File]::ReadAllBytes($path)
  $rgbL = New-Object double[] ($t * $t * 3)
  $lumL = New-Object double[] ($t * $t)
  $sx = $w / [double]$t; $sy = $h / [double]$t
  for ($y = 0; $y -lt $t; $y++) {
    for ($x = 0; $x -lt $t; $x++) {
      $x0 = [int][Math]::Floor($x * $sx); $x1 = [int][Math]::Ceiling(($x+1) * $sx) - 1
      $y0 = [int][Math]::Floor($y * $sy); $y1 = [int][Math]::Ceiling(($y+1) * $sy) - 1
      if ($x1 -lt $x0) { $x1 = $x0 }; if ($y1 -lt $y0) { $y1 = $y0 }
      $rs = 0; $gs = 0; $bs = 0; $n = 0
      for ($yy = $y0; $yy -le $y1; $yy++) {
        # TGA is bottom-up: file row 0 = image bottom
        $fy = $h - 1 - $yy
        for ($xx = $x0; $xx -le $x1; $xx++) {
          $o = 18 + (($fy * $w) + $xx) * 4
          $bs += $b[$o]; $gs += $b[$o + 1]; $rs += $b[$o + 2]; $n++
        }
      }
      $i = $y * $t + $x
      $rgbL[$i*3] = $rs / $n; $rgbL[$i*3+1] = $gs / $n; $rgbL[$i*3+2] = $bs / $n
      $lumL[$i] = 0.299 * ($rs/$n) + 0.587 * ($gs/$n) + 0.114 * ($bs/$n)
    }
  }
  return @{ rgb = $rgbL; lum = $lumL }
}

function Corr([double[]]$a, [double[]]$b) {
  $n = $a.Length; $ma = 0.0; $mb = 0.0
  for ($i = 0; $i -lt $n; $i++) { $ma += $a[$i]; $mb += $b[$i] }
  $ma /= $n; $mb /= $n
  $num = 0.0; $da = 0.0; $db = 0.0
  for ($i = 0; $i -lt $n; $i++) { $va = $a[$i]-$ma; $vb = $b[$i]-$mb; $num += $va*$vb; $da += $va*$va; $db += $vb*$vb }
  $den = [Math]::Sqrt($da*$db); if ($den -lt 1e-9) { return 0.0 }
  return $num/$den
}

# distinct drawing -> canonical cell (60x48), from the registry
$canon = @{
  'CommandPost'='UkrPortrait_CmdCenter'; 'Saper'='UkrPortrait_Saper'; 'Strilets'='UkrPortrait_Strilets'
  'Hranatometnyk'='UkrPortrait_Hranatometnyk'; 'Pidryvnyk'='UkrPortrait_Pidryvnyk'; 'Diversant'='UkrPortrait_Diversant'
  'TrophyTeam'='UkrPortrait_TrophyTeam'; 'Volunteer'='UkrPortrait_Volunteer'; 'Mobilisation'='UkrPortrait_Mobilisation'
  'Vesna'='UkrPortrait_Vesna'; 'IglaPost'='UkrPortrait_IglaPost'; 'HimarsBattery'='UkrPortrait_Himars'
  'Barracks'='UkrPortrait_Barracks'; 'ArmourPlant'='UkrPortrait_ArmourPlant'; 'AidDepot'='UkrPortrait_AidDepot'
  'VolunteerCentre'='UkrPortrait_VolunteerCentre'; 'OfficersHouse'='UkrPortrait_OfficersHouse'
  'TunnelNetwork'='UkrPortrait_Pidpillia'; 'ControlledMine'='UkrPortrait_ControlledMine'
  'Airfield'='UkrPortrait_Airfield'; 'PatriotBattery'='UkrPortrait_Patriot'; 'Shtab'='UkrPortrait_Shtab'
  'T72'='UkrPortrait_T72'; 'TrophyTank'='UkrPortrait_TrophyTank'; 'Technical'='UkrPortrait_Pickup'
  'Shilka'='UkrPortrait_Shilka'; 'DemolitionTruck'='UkrPortrait_DemolitionTruck'
  'HimarsMobile'='UkrPortrait_HimarsMobile'; 'Abrams'='UkrPortrait_Abrams'; 'T64'='UkrPortrait_T64'
  'MiG'='UkrPortrait_MiG'; 'FPV'='UkrPortrait_FPV'; 'Bober'='UkrPortrait_Bober'
  'ReconDrone'='UkrPortrait_ReconDrone'; 'Liutyi'='UkrPortrait_Liutyi'; 'RebuildSite'='UkrPortrait_RebuildSite'
  'SciRepair'='ukr_sci_repair'; 'SciTerritorial'='ukr_sci_territorial'; 'SciSalvage'='ukr_sci_salvage'
  'SciMotorPool'='ukr_sci_motorpool'; 'SciRelay'='ukr_sci_relay'; 'SciFibre'='ukr_sci_fibre'
  'SciArtillery'='ukr_sci_artillery'; 'SciSPG'='ukr_sci_spg'; 'SciAmmo'='ukr_sci_ammo'
  'SciArmour'='ukr_sci_armour'; 'SciEW'='ukr_sci_ew'; 'SciCounterBattery'='ukr_sci_counterbattery'
  'SciRepair1'='ukr_sci_repair1'; 'SciRepair2'='ukr_sci_repair2'; 'SciRepair3'='ukr_sci_repair3'
  'SciDeep2'='ukr_sci_deep2'; 'SciMobilise'='ukr_sci_mobilise'
  'UpgAP'='ukr_upg_ap'; 'UpgArmour'='ukr_upg_armour'; 'UpgCoats'='ukr_upg2_coats'
  'UpgRoofCages'='ukr_upg2_roofcages'; 'UpgNetPaint'='ukr_upg2_netpaint'; 'UpgVehicleCages'='ukr_upg2_vehiclecages'
  'ActRepair'='ukr_act_repair'; 'BattleDrone'='UkrSABattleDrone'
  'RadarUpgrade'='UkrSARadarUpgrade'; 'ScoutDrone'='UkrSAScout'; 'Gunship'='UkrSASpGunship'
  'BlackLotus'='UkrSNBLKLotus2'; 'InfernoCannon'='UkrSNInferno'; 'APShells'='UkrSSAPShells'
  'CompositeArmor'='UkrSSCompositeArmor'; 'EMP'='UkrSSEMP'; 'Ambush'='UkrSSGLAAmbush'
  'HideBomb'='UkrSSHideBomb'; 'JunkRepair'='UkrSSJunkRepair'; 'MigArmor'='UkrSSMigArmor'
  'RadarVanScan'='UkrSSRadarVanScan'; 'RepairIcon'='UkrSSRepair'; 'ScudStorm'='UkrSSScudStorm'
  'SpySat'='UkrSSSpySat'; 'GPS01'='UkrSUGPS01'; 'JarmenKell'='UkrSUJermanKell1'
}
$cells = @()
foreach ($k in $canon.Keys) {
  $p60 = Join-Path $CellsDir ($canon[$k] + '_60.tga')
  $p69 = Join-Path $CellsDir ($canon[$k] + '_69.tga')
  if (Test-Path $p69) { $cells += [pscustomobject]@{ n = $k; t = (ReadThumb $p69 69 48) } }
  elseif (Test-Path $p60) { $cells += [pscustomobject]@{ n = $k; t = (ReadThumb $p60 60 48) } }
}
Write-Host ('distinct drawings: ' + $cells.Count)

$maxRgb = 0.0; $maxRgbPair = ''; $maxLum = 0.0; $maxLumPair = ''
$overRgb = 0; $overLum = 0
$rows = @()
for ($i = 0; $i -lt $cells.Count; $i++) {
  for ($j = $i + 1; $j -lt $cells.Count; $j++) {
    $cr = Corr $cells[$i].t.rgb $cells[$j].t.rgb
    $cl = Corr $cells[$i].t.lum $cells[$j].t.lum
    $rows += [pscustomobject]@{ a = $cells[$i].n; b = $cells[$j].n; rgb = [Math]::Round($cr, 3); lum = [Math]::Round($cl, 3) }
    if ($cr -gt $maxRgb) { $maxRgb = $cr; $maxRgbPair = $cells[$i].n + ' vs ' + $cells[$j].n }
    if ($cl -gt $maxLum) { $maxLum = $cl; $maxLumPair = $cells[$i].n + ' vs ' + $cells[$j].n }
    if ($cr -ge 0.9) { $overRgb++ }
    if ($cl -ge 0.9) { $overLum++ }
  }
}
Write-Host ''
Write-Host '=== 12x12 thumbnail legibility, ' + $cells.Count + ' distinct drawings, ' + $rows.Count + ' pairs ==='
Write-Host ('  COLOUR-aware max correlation : ' + [Math]::Round($maxRgb,3) + '  (' + $maxRgbPair + ')   pairs>=0.9: ' + $overRgb)
Write-Host ('  luminance-only max correlation: ' + [Math]::Round($maxLum,3) + '  (' + $maxLumPair + ')   pairs>=0.9: ' + $overLum)
Write-Host ''
Write-Host 'top 6 by colour:'
$rows | Sort-Object rgb -Descending | Select-Object -First 6 | ForEach-Object { Write-Host ('   rgb=' + $_.rgb + '  lum=' + $_.lum + '  ' + $_.a + ' vs ' + $_.b) }
$rows | Export-Csv 'mod\work\ui\stencil-legibility-matrix.csv' -NoTypeInformation
Write-Host ''
Write-Host 'matrix -> mod\work\ui\stencil-legibility-matrix.csv'
