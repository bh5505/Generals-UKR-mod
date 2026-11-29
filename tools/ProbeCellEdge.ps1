# ProbeCellEdge.ps1 - what is painted on the left edge column of a portrait cell? Diagnosis only.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$L = 621, [int]$T = 101, [int]$W = 120, [int]$H = 96, [int]$X = 4
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet
"col x=$X of cell at ($L,$T)"
for ($y = 0; $y -lt $H; $y += 2) {
  $c = $img.Px[($T + $y) * $img.W + ($L + $X)]
  'row {0,3} : R{1,3} G{2,3} B{3,3}' -f $y, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)
}
