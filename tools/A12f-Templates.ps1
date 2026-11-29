# A12f-Templates2.ps1 - list the retail PlayerTemplate names in load order, plus the mod's four.
$f = 'mod\work\qa\a12f-ini\Data\INI\PlayerTemplate.ini'
$i = 0
Write-Host '=== retail PlayerTemplate.ini, in file order ==='
foreach ($line in [IO.File]::ReadLines($f)) {
  if ($line -match '^\s*PlayerTemplate\s+(\S+)') { Write-Host ('  [{0,2}] {1}' -f $i, $Matches[1]); $i++ }
}
Write-Host '=== mod UkrainePlayerTemplate.ini ==='
$i2 = 0
foreach ($line in [IO.File]::ReadLines('mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini')) {
  if ($line -match '^\s*PlayerTemplate\s+(\S+)') { Write-Host ('  [{0,2}] {1}' -f $i2, $Matches[1]); $i2++ }
}
Write-Host ''
Write-Host 'NOTE: engine id = retail index; mod templates append after the retail list.'
Write-Host ('retail count = ' + $i + ', mod count = ' + $i2 + ', so mod ids start at ' + $i)
