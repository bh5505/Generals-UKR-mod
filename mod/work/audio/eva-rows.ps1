# eva-rows.ps1 -- exact per-event, per-side row census. Reports every row whose
# Sounds value is blank / NoSound / not an EvaUkr_ clip.
param([string]$Eva = "C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini")
$c = Get-Content $Eva
$ev = $null; $side = $null; $snd = $null; $prio = ''
$rows = @()
$flush = {
  if ($script:ev -and $script:side) {
    $script:rows += [pscustomobject]@{ Event=$script:ev; Side=$script:side; Sounds=$script:snd; Prio=$script:prio }
  }
  $script:side = $null; $script:snd = $null
}
foreach ($raw in $c) {
  $l = $raw.TrimEnd()
  if ($l -match '^\s*;') { continue }
  if ($l -match '^\s*EvaEvent\s+(\S+)') { & $flush; $ev = $Matches[1]; $prio = ''; continue }
  if ($l -match '^\s*Priority\s*=\s*(\S+)') { $prio = $Matches[1]; continue }
  if ($l -match '^\s*Side\s*=\s*(\S+)') { & $flush; $side = $Matches[1]; continue }
  if ($l -match '^\s*Sounds\s*=\s*(.*)$') { $snd = ($Matches[1] -replace ';.*$','').Trim(); continue }
  if ($l -match '^End\s*$') { & $flush }
}
& $flush

$ukr = @($rows | Where-Object { $_.Side -match '^Ukraine' })
"TOTAL ROWS: $($rows.Count)   UKRAINE ROWS: $($ukr.Count)"
""
"### Ukraine rows that will be SILENT ###"
$silent = @($ukr | Where-Object { $_.Sounds -eq '' -or $_.Sounds -eq 'NoSound' -or $_.Sounds -eq 'NoSoundComplete' })
"count: $($silent.Count)"
$silent | Sort-Object Event, Side | ForEach-Object { "  {0,-46} {1,-22} = {2}" -f $_.Event, $_.Side, $(if ($_.Sounds -eq '') { '<BLANK>' } else { $_.Sounds }) }
""
"### Events with silent Ukraine rows, grouped (does EVERY Ukraine side go silent?) ###"
$silent | Group-Object Event | ForEach-Object {
  $sides = @($_.Group | ForEach-Object { $_.Side }) | Sort-Object
  "  {0,-46} {1} of 4 sides silent" -f $_.Name, $sides.Count
}
""
"### Events where SOME Ukraine sides are voiced and others silent ###"
$byEv = $ukr | Group-Object Event
foreach ($g in $byEv) {
  $s = @($g.Group | Where-Object { $_.Sounds -match 'EvaUkr' }).Count
  $n = @($g.Group | Where-Object { $_.Sounds -eq '' -or $_.Sounds -match '^NoSound' }).Count
  if ($s -gt 0 -and $n -gt 0) { "  PARTIAL: {0,-46} voiced={1} silent={2}" -f $g.Name, $s, $n }
}
""
"### Ukraine rows present per side ###"
$ukr | Group-Object Side | Sort-Object Name | ForEach-Object { "  {0,-22} rows={1}" -f $_.Name, $_.Count }
