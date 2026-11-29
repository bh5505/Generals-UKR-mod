# ART-TgaToPng.ps1 - TGA -> PNG for inspection. Handles desc 0x08 (bottom-up) and 0x20 (top-down).
# Optionally crops (in image/top-down coordinates) and integer-upscales with nearest neighbour.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$CropX = -1, [int]$CropY = -1, [int]$CropW = 0, [int]$CropH = 0,
  [int]$Scale = 1,
  [switch]$Checkerboard
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8))
$H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$bpp = [int]$b[16]; $desc = [int]$b[17]; $off = 18 + [int]$b[0]
$originTop = [bool]($desc -band 0x20)
if ($bpp -ne 32 -and $bpp -ne 24) { throw "bpp $bpp unsupported" }
$st = if ($bpp -eq 32) { 4 } else { 3 }

if ($CropX -lt 0) { $CropX = 0 }
if ($CropY -lt 0) { $CropY = 0 }
if ($CropW -le 0) { $CropW = $W - $CropX }
if ($CropH -le 0) { $CropH = $H - $CropY }
if ($Scale -lt 1) { $Scale = 1 }

$ow = $CropW * $Scale; $oh = $CropH * $Scale
$bmp = New-Object System.Drawing.Bitmap $ow, $oh, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rect = New-Object System.Drawing.Rectangle 0,0,$ow,$oh
$data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$buf = New-Object 'byte[]' ($ow*$oh*4)
for ($oy=0; $oy -lt $oh; $oy++) {
  $iy = $CropY + [int][Math]::Floor($oy / $Scale)
  if ($iy -ge $H) { $iy = $H-1 }
  $row = if ($originTop) { $iy } else { $H - 1 - $iy }
  for ($ox=0; $ox -lt $ow; $ox++) {
    $ix = $CropX + [int][Math]::Floor($ox / $Scale)
    if ($ix -ge $W) { $ix = $W-1 }
    $so = $off + ($row * $W + $ix) * $st
    $do = ($oy * $ow + $ox) * 4
    $sr = [int]$b[$so+2]; $sg = [int]$b[$so+1]; $sb = [int]$b[$so]; $sa = if ($st -eq 4) { [int]$b[$so+3] } else { 255 }
    if ($Checkerboard -and $sa -lt 255) {
      $ck = if ((([int]($ix/8) + [int]($iy/8)) % 2) -eq 0) { 90 } else { 140 }
      $f = $sa/255.0
      $sr = [int][Math]::Round($sr*$f + $ck*(1-$f))
      $sg = [int][Math]::Round($sg*$f + $ck*(1-$f))
      $sb = [int][Math]::Round($sb*$f + $ck*(1-$f))
      $sa = 255
    }
    $buf[$do]   = [byte]$sb
    $buf[$do+1] = [byte]$sg
    $buf[$do+2] = [byte]$sr
    $buf[$do+3] = [byte]$sa
  }
}
[System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $buf.Length)
$bmp.UnlockBits($data)
$dir = Split-Path $Out -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("{0} -> {1}  ({2}x{3} scale={4} crop={5},{6} {7}x{8})" -f (Split-Path $File -Leaf), $Out, $ow, $oh, $Scale, $CropX, $CropY, $CropW, $CropH)
