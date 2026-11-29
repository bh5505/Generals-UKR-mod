# DumpCellRows.ps1 - raw row dump for one rect on the portrait sheet. Diagnosis only.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$L = 1, [int]$T = 101, [int]$W = 120, [int]$H = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet
"sheet $($img.W)x$($img.H)"
for ($y = $H - 8; $y -lt $H; $y++) {
  $c = $img.Px[($T + $y) * $img.W + ($L + 0)]
  $c2 = $img.Px[($T + $y) * $img.W + ($L + 60)]
  'inrow {0,3} (abs {1,3}) : x0 R{2,3} G{3,3} B{4,3} A{5,3}   x60 R{6,3} G{7,3} B{8,3} A{9,3}' -f `
    $y, ($T + $y), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF), (($c -shr 24) -band 0xFF),
    (($c2 -shr 16) -band 0xFF), (($c2 -shr 8) -band 0xFF), ($c2 -band 0xFF), (($c2 -shr 24) -band 0xFF)
}
''
'also the first 6 rows of the same rect:'
for ($y = 0; $y -lt 6; $y++) {
  $c = $img.Px[($T + $y) * $img.W + ($L + 0)]
  'inrow {0,3} (abs {1,3}) : R{2,3} G{3,3} B{4,3} A{5,3}' -f $y, ($T + $y), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF), (($c -shr 24) -band 0xFF)
}
