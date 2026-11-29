# UiCrop.ps1 - crop a rectangle out of a base UI TGA and save a PNG preview,
# scaled up by an integer factor with nearest-neighbour so pixels stay readable.
# Usage: UiCrop.ps1 -Tga <path> -CropLeft 1 -CropTop 51 -CropRight 61 -CropBottom 99 -Out x.png [-Scale 4]
# NOTE: parameter names deliberately avoid $L/$T/$R/$B - PowerShell is case-insensitive, so $R
# would shadow the image hashtable $r and produce a confusing "Hashtable has no op_Subtraction".
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [Parameter(Mandatory=$true)][int]$CropLeft,
  [Parameter(Mandatory=$true)][int]$CropTop,
  [Parameter(Mandatory=$true)][int]$CropRight,
  [Parameter(Mandatory=$true)][int]$CropBottom,
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$Scale = 1
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$cw = $CropRight - $CropLeft
$ch = $CropBottom - $CropTop
if ($cw -le 0 -or $ch -le 0) { throw "bad rect" }
$img = ReadTga $Tga
if ($CropLeft -lt 0 -or $CropTop -lt 0 -or $CropRight -gt $img.W -or $CropBottom -gt $img.H) { throw "rect out of bounds (image is $($img.W)x$($img.H))" }

$ow = $cw * $Scale
$oh = $ch * $Scale
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$ow, [int]$oh)
for ($y = 0; $y -lt $ch; $y++) {
  for ($x = 0; $x -lt $cw; $x++) {
    $c = $img.Px[($CropTop + $y) * $img.W + ($CropLeft + $x)]
    $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
    for ($sy = 0; $sy -lt $Scale; $sy++) {
      for ($sx = 0; $sx -lt $Scale; $sx++) {
        $bmp.SetPixel($x * $Scale + $sx, $y * $Scale + $sy, $col)
      }
    }
  }
}
$dir = Split-Path $Out -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"$Out  ${cw}x${ch} x$Scale from $([System.IO.Path]::GetFileName($Tga)) at $CropLeft,$CropTop"
