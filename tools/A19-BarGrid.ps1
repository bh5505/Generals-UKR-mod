# A19-BarGrid.ps1 - measure the in-match command-button grid from a capture.
# Scans the bottom strip (y>460) for "button plate" pixels: buttons are drawn as
# 60x48 ButtonImages at 1:1 in the ZH control bar, separated by bevels.
# Output: horizontal projection (columns with plate content) and vertical bands, plus
# a coarse ASCII map of the bottom strip so the grid is visible without an image read.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$Top = 440
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height
"file ${W}x${H}  strip y=$Top..$($H-1)"
# luminance grid 80x?: print an ascii luminance map of the strip, cell = 8x8 px
$chars = ' .:-=+*#%@'
for ($y = $Top; $y -lt $H; $y += 8) {
  $row = ''
  for ($x = 0; $x -lt $W; $x += 8) {
    $s = 0.0; $c = 0
    for ($dy = 0; $dy -lt 8 -and ($y+$dy) -lt $H; $dy++) {
      for ($dx = 0; $dx -lt 8 -and ($x+$dx) -lt $W; $dx++) {
        $p = $img.GetPixel($x+$dx, $y+$dy)
        $s += (0.299*$p.R + 0.587*$p.G + 0.114*$p.B)
        $c++
      }
    }
    $l = if ($c) { $s / $c } else { 0 }
    $idx = [Math]::Min(9, [int]($l / 25.6))
    $row += $chars[$idx]
  }
  '{0,3} {1}' -f $y, $row
}
$img.Dispose()
