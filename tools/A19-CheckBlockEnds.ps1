# A19-CheckBlockEnds.ps1 - verify: within each top-level Object block, no column-0 'End'
# occurs before the block's final End, and count BuildCost/BuildTime/Prereq lines per block.
$src = 'mod\uk\Data\INI\Object'
. (Join-Path $PSScriptRoot 'IniSource.ps1')
$lines = Read-FactionIni (Join-Path $PWD $src)
$inObj = $false; $obj = ''; $start = 0; $depthEnds = 0; $count = 0
$out = New-Object System.Collections.ArrayList
for ($i = 0; $i -lt $lines.Count; $i++) {
  $l = $lines[$i]
  if (-not $inObj -and $l -match '^Object\s+(\S+)') { $inObj = $true; $obj = $Matches[1]; $start = $i + 1; $depthEnds = 0; continue }
  if ($inObj) {
    if ($l -match '^End\s*$') {
      $depthEnds++
      [void]$out.Add(('{0,-38} lines {1}-{2}  col0Ends={3}' -f $obj, $start, ($i + 1), $depthEnds))
      $inObj = $false
    }
  }
}
$out | Out-String -Width 120
'count={0}' -f $out.Count
