# DumpAbs.ps1 - raw row dump by ABSOLUTE sheet row, to find cell boundaries. Diagnosis only.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$From = 92, [int]$To = 116, [int]$X = 0
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet
"sheet $($img.W)x$($img.H)  column x=$X"
for ($y = $From; $y -le $To; $y++) {
  $c = $img.Px[$y * $img.W + $X]
  'abs {0,4} : R{1,3} G{2,3} B{3,3} A{4,3}' -f $y, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF), (($c -shr 24) -band 0xFF)
}
