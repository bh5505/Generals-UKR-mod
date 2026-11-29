# Diagnose-SideOwnership.ps1 - a unit/building object whose Side= does not match the owning
# PlayerTemplate's Side cannot be created for that player. If the Ukraine starting building has
# Side=GLA while the player is Side=Ukraine, the AI spawns with NOTHING and is defeated at frame 1
# -> instant "you win". This checks every Ukraine object's Side against its faction.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

$objDir = Join-Path $root 'mod\uk\Data\INI\Object'
$rows = @()
foreach ($f in (Get-ChildItem $objDir -Filter 'Ukr-*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $name = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^Object\s+(\S+)') { $name = $matches[1]; continue }
    if ($name -and $lines[$i] -match '^\s*Side\s*=\s*(\S+)') {
      $rows += [pscustomobject]@{ Object=$name; Side=$matches[1]; File=$f.Name }
      $name = $null
    }
  }
}
'=== Side= value distribution across all Ukraine objects ==='
$rows | Group-Object Side | Sort-Object Count -Descending | ForEach-Object {
  '   Side={0,-20} {1,3} objects' -f $_.Name, $_.Count
}

''
'=== the four starting buildings and four starting workers (must match their faction Side) ==='
$want = @('Ukr_GLACommandCenter','Ukr_Zel_UkraineCommandCenter','Ukr_Hrom_UkraineCommandCenter','Ukr_Melnik_UkraineCommandCenter',
          'Ukr_GLAInfantryWorker','Ukr_Zel_GLAInfantryWorker','Ukr_Hrom_GLAInfantryWorker','Ukr_Melnik_GLAInfantryWorker')
foreach ($w in $want) {
  $r = $rows | Where-Object { $_.Object -eq $w } | Select-Object -First 1
  if ($r) { '   {0,-34} Side={1,-20} ({2})' -f $r.Object, $r.Side, $r.File }
  else { '   {0,-34} *** OBJECT NOT FOUND ***' -f $w }
}

''
'=== objects with NO Side= line at all (they inherit GLA from the parent -> wrong for Ukraine) ==='
$allObj = @()
foreach ($f in (Get-ChildItem $objDir -Filter 'Ukr-*.ini')) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  $m = [regex]::Match($t, '(?m)^Object\s+(\S+)')
  if (-not $m.Success) { continue }
  if ($t -notmatch '(?m)^\s*Side\s*=') { $allObj += $m.Groups[1].Value }
}
'   count: ' + $allObj.Count
$allObj | ForEach-Object { '      ' + $_ }
