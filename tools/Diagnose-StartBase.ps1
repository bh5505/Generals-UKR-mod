# Diagnose-StartBase.ps1 - the instant-win root cause hunt.
# Engine (GameLogic.cpp:562 placeObjectAtPosition): if the StartingBuilding template cannot be
# found or newObject() returns null, the player spawns with ZERO objects. VictoryConditions then
# sees a single alliance alive and declares victory on frame 1.
# So: does each Ukraine StartingBuilding / StartingUnit resolve to a real, loadable Object?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'

# --- 1. every object name defined in the faction tree ---
$defined = @{}
$objFile = @{}
foreach ($f in (Get-ChildItem $objDir -Filter 'Ukr-*.ini')) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^Object\s+(\S+)')) {
    $defined[$m.Groups[1].Value] = $true
    $objFile[$m.Groups[1].Value] = $f.Name
  }
}
'=== objects defined in the Ukraine tree: ' + $defined.Count

# --- 2. the PlayerTemplate start declarations ---
$pt = Join-Path $root 'mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini'
$lines = [System.IO.File]::ReadAllLines($pt)
$cur = $null
$rows = @()
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') { $cur = $matches[1]; continue }
  if ($cur -and $lines[$i] -match '^\s*(StartingBuilding|StartingUnit\d+)\s*=\s*(\S+)') {
    $rows += [pscustomobject]@{ Template=$cur; Field=$matches[1]; Target=$matches[2] }
  }
  if ($cur -and $lines[$i] -match '^\s*End\s*$') { $cur = $null }
}
''
'=== does every StartingBuilding / StartingUnit resolve to a defined Object? ==='
$bad = 0
foreach ($r in $rows) {
  if ($defined.ContainsKey($r.Target)) {
    '   OK   {0,-28} {1,-16} -> {2}' -f $r.Template, $r.Field, $r.Target
  } else {
    '   FAIL {0,-28} {1,-16} -> {2}   *** NOT DEFINED ***' -f $r.Template, $r.Field, $r.Target
    $bad++
  }
}
''
'   unresolved: ' + $bad

# --- 3. is the starting building's CommandSet / geometry intact (an object that fails to load
#        its model or commandset can be dropped by the ThingFactory)? ---
''
'=== starting building sanity ==='
foreach ($n in @('Ukr_GLACommandCenter','Ukr_Zel_UkraineCommandCenter','Ukr_Hrom_UkraineCommandCenter','Ukr_Melnik_UkraineCommandCenter')) {
  if (-not $defined.ContainsKey($n)) { '   {0,-34} NOT DEFINED' -f $n; continue }
  $t = [System.IO.File]::ReadAllText((Join-Path $objDir $objFile[$n]))
  $draw = [regex]::Match($t, '(?m)^\s*Draw\s*=\s*(\S+)').Groups[1].Value
  $cs   = [regex]::Match($t, '(?m)^\s*CommandSet\s*=\s*(\S+)').Groups[1].Value
  $geom = [regex]::Match($t, '(?m)^\s*Geometry\s*=\s*(\S+)').Groups[1].Value
  $armor= [regex]::Match($t, '(?m)^\s*Armor\s*=\s*(\S+)').Groups[1].Value
  '   {0,-34} draw={1,-18} geom={2,-14} armor={3,-10} cmdset={4}' -f $n, $draw, $geom, $armor, $cs
}
