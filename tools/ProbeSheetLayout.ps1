# ProbeSheetLayout.ps1 - where does each cell's national rule actually sit on the written sheet?
#
# WHY: after the sheet was written, an in-cell probe found the blue/yellow rule at row 5 of the cell
# instead of row 92. ReadTga/WriteTga32 agree on row order (CheckTgaRowOrder PASS), so either the
# packing loop wrote each cell at the wrong vertical offset, or the pitch/rect maths disagree with
# what the builder intended. This finds the blue row in ABSOLUTE sheet coordinates, per cell column,
# which distinguishes "every cell shifted" from "one cell wrong".
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$PitchX = 124, [int]$PitchY = 100, [int]$CellW = 120, [int]$CellH = 96, [int]$CellsPerRow = 8
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet

# For each grid cell, find the absolute row with the most faction-blue pixels.
for ($row = 0; $row -lt 10; $row++) {
  $out = @()
  for ($col = 0; $col -lt $CellsPerRow; $col++) {
    $l = 1 + $col * $PitchX
    $t = 1 + $row * $PitchY
    if ($l + $CellW -gt $img.W -or $t + $CellH -gt $img.H) { continue }
    $bestY = -1; $bestN = 0
    for ($y = 0; $y -lt $CellH; $y++) {
      $n = 0
      for ($x = 0; $x -lt $CellW; $x++) {
        $c = $img.Px[($t + $y) * $img.W + ($l + $x)]
        $cr = ($c -shr 16) -band 0xFF; $cg = ($c -shr 8) -band 0xFF; $cb = $c -band 0xFF
        if ($cb -gt ($cr + 40) -and $cb -gt 120) { $n++ }
      }
      if ($n -gt $bestN) { $bestN = $n; $bestY = $y }
    }
    if ($bestN -gt 20) { $out += ("r$col=$bestY") } else { $out += ("r$col=--") }
  }
  'grid row {0,2} (cell top y={1,3}) : {2}' -f $row, (1 + $row * $PitchY), ($out -join ' ')
}
''
'Expected in-cell row for the blue half of the 4 px rule: 92 (rows 92,93 blue; 94,95 yellow).'
