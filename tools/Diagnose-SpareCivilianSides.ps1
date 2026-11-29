# Diagnose-SpareCivilianSides.ps1
# Mountain Guns carries an extra civilian side 'Civ_Gat'; Rocky Rampage carries 'Rain'.
# Each burns one of the 16 slots, which is why FactionUkraineZelenskyy could not be appended.
# Before repurposing a side we must prove it is safe to take:
#   - it must have no build list (the patcher's own replace mode throws otherwise)
#   - nothing in the map may own a team belonging to it
#   - nothing may reference it by name in allies/enemies strings
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

foreach ($mapName in @('Mountain Guns','Rocky Rampage')) {
  $mp = (Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter "$mapName.map" | Select-Object -First 1)
  if (-not $mp) { '   map not found: ' + $mapName; continue }
  '=== ' + $mapName + ' ==='

  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $mp.FullName 2>&1

  # sides + their build-list counts, and teams + owners, straight from the dump text
  $spare = @()
  foreach ($line in $o) {
    if ($line -match '^\s*\[(\d+)\]\s+(\S*)\s+faction=(\S+)\s+isHuman=(\S+)\s+buildlist=(\d+)') {
      $idx=[int]$matches[1]; $nm=$matches[2]; $fac=$matches[3]; $bl=[int]$matches[5]
      if ($fac -eq 'FactionCivilian' -and $nm -ne 'PlyrCivilian') {
        $spare += [pscustomobject]@{ Index=$idx; Name=$nm; Faction=$fac; BuildList=$bl }
      }
    }
  }
  '--- spare civilian sides ---'
  if ($spare.Count -eq 0) { '   none found' }
  foreach ($s in $spare) {
    '   [{0,2}] {1,-14} faction={2} buildlist={3}' -f $s.Index, $s.Name, $s.Faction, $s.BuildList
  }

  # teams owned by the spare sides
  '--- teams owned by them ---'
  foreach ($s in $spare) {
    $t = @($o | Where-Object { $_ -match ('owner=' + [regex]::Escape($s.Name) + '\s*$') })
    '   {0}: {1} team(s)' -f $s.Name, $t.Count
    $t | ForEach-Object { '      ' + $_.Trim() }
  }

  # any object on the map owned by those teams? cheap check: scan the raw file for team names
  $b = [System.IO.File]::ReadAllBytes($mp.FullName)
  $txt = [System.Text.Encoding]::ASCII.GetString($b)
  '--- raw occurrences of each spare side name in the map file ---'
  foreach ($s in $spare) {
    $n = ([regex]::Matches($txt, [regex]::Escape($s.Name))).Count
    '   {0,-14} {1} occurrence(s)' -f $s.Name, $n
  }
  ''
}
