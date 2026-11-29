# ListPortraitCells.ps1 - print portrait key -> cell index -> source -> object.
# The contact sheet and ShowPortraitCell both address cells by GRID INDEX, so having the mapping in
# one place stops "inspect cell 16" from silently meaning a different portrait each rebuild.
param(
  [string]$Fragment = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [int]$CellsPerRow = 8, [int]$PitchX = 124, [int]$PitchY = 100
)
$ErrorActionPreference = 'Stop'
$lines = [System.IO.File]::ReadAllLines($Fragment)
$nm = ''; $obj = ''; $was = ''; $l = 1; $t = 1
'{0,3}  {1,-22} {2,-22} {3}' -f 'idx', 'portrait', 'source', 'object'
for ($j = 0; $j -lt $lines.Count; $j++) {
  if ($lines[$j] -match '^\s*;\s*(\S+)\s+<-\s+was\s+(.+)$') { $obj = $matches[1]; $was = $matches[2].Trim() }
  elseif ($lines[$j] -match '^\s*MappedImage\s+(\S+)') { $nm = $matches[1] }
  elseif ($lines[$j] -match 'Coords\s*=\s*Left:(\d+)\s+Top:(\d+)') { $l = [int]$matches[1]; $t = [int]$matches[2] }
  elseif ($lines[$j] -match '^\s*End\s*$' -and $nm) {
    $col = [int][Math]::Round(($l - 1) / $PitchX)
    $row = [int][Math]::Round(($t - 1) / $PitchY)
    $idx = $row * $CellsPerRow + $col
    '{0,3}  {1,-22} {2,-22} {3}' -f $idx, ($nm -replace 'UkrPortrait_', ''), $was, $obj
    $nm = ''
  }
}
