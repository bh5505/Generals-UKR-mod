# ApplyCombatPackage.ps1 - apply the combat package: weapons + object rebuilds.
#
# The Technical shipped as a 31-line stub with no Body, no Geometry and no Locomotor - a buildable
# unit that could not exist in the world. The package contains a complete 157-line replacement.
param(
  [string]$Ini    = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$PkgDir = 'C:\Users\libby\Default Project\mod\work\gameplay\combat',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

$objFrag = Get-Content (Join-Path $PkgDir '02-objects.ini')

# ---- extract complete top-level Object blocks from the fragment ----
$blocks = @{}
$cur = $null; $buf = @()
foreach ($x in $objFrag) {
  if ($x -match '^Object\s+(\S+)\s*$') {
    if ($cur) { $blocks[$cur] = $buf }
    $cur = $matches[1]; $buf = @($x); continue
  }
  if ($cur) {
    $buf += $x
    if ($x -match '^End\s*$') { $blocks[$cur] = $buf; $cur = $null; $buf = @() }
  }
}
"complete Object blocks in package: $($blocks.Count)"
$blocks.Keys | Sort-Object | ForEach-Object { '   ' + $_ + '  (' + $blocks[$_].Count + ' lines)' }

# ---- replace each block in the live INI wholesale ----
$l = [System.IO.File]::ReadAllLines($Ini)
$outLines = New-Object System.Collections.Generic.List[string]
$replaced = 0
$i = 0
while ($i -lt $l.Count) {
  if ($l[$i] -match '^Object\s+(\S+)\s*$' -and $blocks.ContainsKey($matches[1])) {
    $name = $matches[1]
    # skip to this object's terminating End
    $j = $i
    while ($j -lt $l.Count -and $l[$j] -notmatch '^End\s*$') { $j++ }
    foreach ($nl in $blocks[$name]) { $outLines.Add($nl) }
    $replaced++
    $i = $j + 1
    continue
  }
  $outLines.Add($l[$i])
  $i++
}
"objects replaced: $replaced"

if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-combat') -Force
  [System.IO.File]::WriteAllLines($Ini, $outLines)
  'APPLIED'
} else { 'DRY RUN' }
