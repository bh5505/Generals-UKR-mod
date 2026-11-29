# showtargets.ps1 - print exact Voice/Sound lines (with line numbers) for target objects
$path = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$targets = @(
  'Ukr_GLAInfantryTerrorist','Ukr_Vesna','Ukr_HimarsBattery','Ukr_Shtab',
  'Ukr_GLACommandCenter','Ukr_Zel_UkraineCommandCenter','Ukr_Hrom_UkraineCommandCenter','Ukr_Melnik_UkraineCommandCenter',
  'Ukr_GLABarracks','Ukr_Melnik_GLABarracks','Ukr_GLAArmsDealer','Ukr_Zel_GLAArmsDealer','Ukr_Hrom_GLAArmsDealer',
  'Ukr_GLASupplyStash','Ukr_GLABlackMarket','Ukr_GLAPalace','Ukr_GLAStingerSite','Ukr_GLATunnelNetwork',
  'Ukr_GLAHoleBase','Ukr_Zel_GLAHoleBase','Ukr_Hrom_GLAHoleBase','Ukr_Melnik_GLAHoleBase',
  'Ukr_GLADemoTrap','Ukr_PatriotBattery','Ukr_Airfield','Ukr_GAVehicleHimarsTruck','Ukr_GLAInfantryWorker',
  'Ukr_Zel_GLAInfantryWorker','Ukr_Hrom_GLAInfantryWorker','Ukr_Melnik_GLAInfantryWorker'
)
$lines = Get-Content $path
$obj = ''
for ($i = 0; $i -lt $lines.Count; $i++) {
  $l = $lines[$i]
  if ($l -match '^Object\s+(\S+)') {
    $obj = $Matches[1]
    if ($targets -contains $obj) {
      $capture = $true
      '### ' + $obj
      continue
    }
    $capture = $false
    continue
  }
  if ($capture -and $l -match '^\s*(Voice|Sound)[A-Za-z]*\s*=') {
    ('{0}: {1}' -f ($i + 1), $l)
  }
}
