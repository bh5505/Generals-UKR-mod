# PngToTga.ps1 - convert PNG (any GDI+-readable) to 32-bit bottom-up TGA for the mod pipeline.
# Usage: PngToTga.ps1 -Png <in.png> [-Tga <out.tga>]   (default out = same name .tga)
param(
  [Parameter(Mandatory=$true)][string]$Png,
  [string]$Tga
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
if (-not $Tga) { $Tga = [System.IO.Path]::ChangeExtension($Png, '.tga') }
$bmp = [System.Drawing.Image]::FromFile($Png)
$w = $bmp.Width; $h = $bmp.Height
$rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
$bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$size = $bd.Stride * $h
$arr = New-Object byte[] $size
[System.Runtime.InteropServices.Marshal]::Copy($bd.Scan0, $arr, 0, $size) | Out-Null
$bmp.UnlockBits($bd)
$bmp.Dispose()
$px = New-Object 'int[]' ($w * $h)
for ($y = 0; $y -lt $h; $y++) {
  $row = $y * $bd.Stride
  for ($x = 0; $x -lt $w; $x++) {
    $o = $row + $x * 4
    $pb = [int]$arr[$o]; $pg = [int]$arr[$o + 1]; $pr = [int]$arr[$o + 2]; $pa = [int]$arr[$o + 3]
    $px[$y * $w + $x] = ($pa -shl 24) -bor ($pr -shl 16) -bor ($pg -shl 8) -bor $pb
  }
}
$sz = WriteTga32 $Tga $w $h $px
"converted {0} -> {1}  ({2}x{3}, {4} bytes)" -f (Split-Path $Png -Leaf), (Split-Path $Tga -Leaf), $w, $h, $sz
