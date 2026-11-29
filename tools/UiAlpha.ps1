# UiAlpha.ps1 - report alpha coverage of a rect in a TGA. Tells us whether a MappedImage
# region is a cut-out (alpha outside shape) or a full opaque rectangle.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [Parameter(Mandatory=$true)][int]$CropLeft,
  [Parameter(Mandatory=$true)][int]$CropTop,
  [Parameter(Mandatory=$true)][int]$CropRight,
  [Parameter(Mandatory=$true)][int]$CropBottom
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Tga
$tot = 0; $zero = 0; $part = 0; $full = 0
for ($y = $CropTop; $y -lt $CropBottom; $y++) {
  for ($x = $CropLeft; $x -lt $CropRight; $x++) {
    $a = ($img.Px[$y * $img.W + $x] -shr 24) -band 0xFF
    $tot++
    if ($a -eq 0) { $zero++ } elseif ($a -lt 250) { $part++ } else { $full++ }
  }
}
$tc = $img.Px[$CropTop * $img.W + $CropLeft]
"rect ${CropLeft},${CropTop} - ${CropRight},${CropBottom}  ($tot px)"
"  alpha=0     : $zero"
"  alpha 1..249: $part"
"  alpha=255   : $full"
"  top-left px : A={0} R={1} G={2} B={3}" -f (($tc -shr 24) -band 0xFF), (($tc -shr 16) -band 0xFF), (($tc -shr 8) -band 0xFF), ($tc -band 0xFF)
