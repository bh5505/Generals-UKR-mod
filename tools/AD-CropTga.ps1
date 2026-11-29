# AD-CropTga.ps1 - extract one rect from a shipped TGA sheet into a standalone PNG, at 1:1.
# WHY: reviewers need a BEFORE picture, and the old 1024x1024 sheets are far too big to look at
# directly (the 33.6 MB-in-context incident). Crop the exact cell the INI used to point at.
#
# TRAP (bit this exact file on first run): PowerShell variable names are CASE-INSENSITIVE, so a
# loop counter named $x silently overwrote the $X parameter and the crop read the wrong rect while
# reporting success. Every parameter below has a distinct name from every local.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [Parameter(Mandatory=$true)][string]$Out,
  [Parameter(Mandatory=$true)][int]$RectX,
  [Parameter(Mandatory=$true)][int]$RectY,
  [Parameter(Mandatory=$true)][int]$RectW,
  [Parameter(Mandatory=$true)][int]$RectH
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$img = ReadTga $Tga
if (($RectX + $RectW) -gt $img.W -or ($RectY + $RectH) -gt $img.H) {
  throw ("rect out of bounds: sheet {0}x{1}, asked {2},{3} {4}x{5}" -f $img.W, $img.H, $RectX, $RectY, $RectW, $RectH)
}
$bmp = New-Object System.Drawing.Bitmap($RectW, $RectH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rc = New-Object System.Drawing.Rectangle(0, 0, $RectW, $RectH)
$lb = $bmp.LockBits($rc, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$buf = New-Object byte[] ($lb.Stride * $RectH)
for ($iy = 0; $iy -lt $RectH; $iy++) {
  for ($ix = 0; $ix -lt $RectW; $ix++) {
    $v = $img.Px[($RectY + $iy) * $img.W + ($RectX + $ix)]
    $o = $iy * $lb.Stride + $ix * 4
    $buf[$o] = [byte]($v -band 0xFF)
    $buf[$o + 1] = [byte](($v -shr 8) -band 0xFF)
    $buf[$o + 2] = [byte](($v -shr 16) -band 0xFF)
    $buf[$o + 3] = 255
  }
}
[System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $lb.Scan0, $buf.Length)
$bmp.UnlockBits($lb)
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
# report the ACTUAL colour census of what was written, so a wrong-rect crop cannot pass silently
$set = New-Object 'System.Collections.Generic.HashSet[int]'
for ($iy = 0; $iy -lt $RectH; $iy++) {
  for ($ix = 0; $ix -lt $RectW; $ix++) {
    [void]$set.Add(($img.Px[($RectY + $iy) * $img.W + ($RectX + $ix)] -band 0x00FFFFFF))
  }
}
"crop {0} [{1},{2} {3}x{4}] -> {5}   colours={6}" -f (Split-Path $Tga -Leaf), $RectX, $RectY, $RectW, $RectH, (Split-Path $Out -Leaf), $set.Count
