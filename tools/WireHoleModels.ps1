# WireHoleModels.ps1 - give every Ukraine hole a visible pit model.
#
# WHY: every destroyed Ukraine building left a hole that drew nothing. Two layers were all-None:
#   1. Ukr_GLAHoleBase (the shared parent) - 3 states Model = None
#   2. each ObjectReskin's own ModuleTag_01 override - 3 states Model = None again
# The base game's UBHole / UBHole_D / UBHole_E art DOES exist in the archive; my earlier note that it
# was absent was wrong (I had searched an incomplete index). Converted as UKRHOLE / _D / _E.
#
# This rewrites BOTH layers, keyed on the ConditionState immediately above each Model = None.
param(
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$l = [System.IO.File]::ReadAllLines($Ini)

# map of object start -> object name, so we can tell hole objects from others
$objAt = @{}
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -match '^(Object|ObjectReskin)\s+(\S+)') { $objAt[$i] = $matches[2] }
}

$n = 0
$skipped = 0
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -notmatch '^(\s*Model\s*=\s*)None(\s*)$') { continue }
  $pre = $matches[1]; $post = $matches[2]

  # nearest enclosing object header above
  $obj = $null
  for ($j = $i; $j -ge 0; $j--) { if ($objAt.ContainsKey($j)) { $obj = $objAt[$j]; break } }
  if (-not $obj -or $obj -notmatch 'GLAHole') { $skipped++; continue }

  # nearest ConditionState above (within this block)
  $state = ''
  for ($j = $i; $j -ge 0 -and $j -gt ($i - 14); $j--) {
    if ($l[$j] -match 'ConditionState\s*=\s*(.+)$') { $state = $matches[1].Trim(); break }
  }

  $model = 'UKRHOLE'
  if ($state -match 'REALLYDAMAGED|RUBBLE') { $model = 'UKRHOLE_E' }
  elseif ($state -match 'DAMAGED') { $model = 'UKRHOLE_D' }

  $l[$i] = $pre + $model + $post
  $n++
}

"hole Model=None lines rewritten: $n"
"Model=None left alone (non-hole objects): $skipped"

if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-hole-' + (Get-Date).ToString('yyyyMMdd-HHmmss')) -Force
  [System.IO.File]::WriteAllLines($Ini, $l)
  "APPLIED"
} else { 'DRY RUN - re-run with -Apply' }
