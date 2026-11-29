# Diagnose-InstantWin.ps1 - a Ukraine-vs-Ukraine match ends instantly with "you win".
# Engine fact (VictoryConditions::hasSinglePlayerBeenDefeated): a player is defeated the moment
# they own ZERO objects carrying KINDOF MP_COUNT_FOR_VICTORY, or zero objects at all.
# So the AI Ukraine player must be spawning with nothing. Look at its PlayerTemplate.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

'=== 1. Ukraine PlayerTemplate blocks (mod overlay) ==='
$ptFiles = @()
$ptFiles += Get-ChildItem (Join-Path $root 'mod\uk\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue |
  Where-Object { $_.Name -match 'PlayerTemplate' }
foreach ($f in $ptFiles) { '   file: ' + $f.FullName.Replace($root + '\','') }

foreach ($f in $ptFiles) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $start = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') {
      $cur = $matches[1]; $start = $i; continue
    }
    if ($cur -and $lines[$i] -match '^\s*End\s*$') {
      if ($cur -match 'Ukraine|Ukr') {
        '--- ' + $cur + ' ---'
        for ($j = $start; $j -le $i; $j++) { '   ' + $lines[$j] }
      }
      $cur = $null
    }
  }
}

''
'=== 2. does the base faction PlayerTemplate have a valid AI + starting units? ==='
$retailPt = Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI') -Recurse -Filter 'PlayerTemplate.ini' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($retailPt) {
  $lines = [System.IO.File]::ReadAllLines($retailPt.FullName)
  $cur = $null; $start = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') { $cur = $matches[1]; $start = $i; continue }
    if ($cur -and $lines[$i] -match '^\s*End\s*$') {
      if ($cur -eq 'FactionGLA') {
        '--- RETAIL FactionGLA (reference) ---'
        for ($j = $start; $j -le $i; $j++) { '   ' + $lines[$j] }
      }
      $cur = $null
    }
  }
}
