# A19-ConstructionDump.ps1 - dump the construction ConditionState blocks of the big buildings.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$c = [System.IO.File]::ReadAllLines((Join-Path $proj 'mod\uk\Data\INI\Object\UkraineFaction.ini'))
foreach ($obj in @('Ukr_GLAArmsDealer', 'Ukr_GLAStingerSite', 'Ukr_GLABlackMarket', 'Ukr_Airfield', 'Ukr_PatriotBattery', 'Ukr_HimarsBattery')) {
  $start = -1
  for ($i = 0; $i -lt $c.Count; $i++) { if ($c[$i] -match ('^Object ' + $obj + '\s*$')) { $start = $i; break } }
  if ($start -lt 0) { Write-Host ('== ' + $obj + ': NOT FOUND'); continue }
  $end = $start
  while ($end -lt $c.Count -and $c[$end] -notmatch '^End\s*$') { $end++ }
  Write-Host ('== ' + $obj + ' (lines ' + $start + '-' + $end + ') construction states:')
  for ($i = $start; $i -lt $end; $i++) {
    if ($c[$i] -match 'ACTIVELY_BEING_CONSTRUCTED') {
      $k = $i
      while ($k -lt $end -and $c[$k] -notmatch '^\s*End\s*$') { Write-Host ('  ' + ($c[$k] -replace '\s+', ' ')); $k++ }
      Write-Host '  End'
    }
  }
}
