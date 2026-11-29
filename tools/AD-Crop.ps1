# AD-Crop.ps1 - crop a rectangle out of a TGA and write a PNG at 1x (or -Zoom).
# Deliberately small: callers pass a region, never "the whole sheet".
# NOTE: PS 5.1 variable names are CASE-INSENSITIVE. Params are $CropX/$CropY/$CropW/$CropH
# so they cannot collide with the $x/$y loop counters. The first version used $X/$Y and the
# loops silently overwrote the crop origin, producing a distorted readout.
# Pure ASCII, read-only against the source texture.
param(
  [string]$Tex = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [int]$CropX = 0,
  [int]$CropY = 0,
  [int]$CropW = 512,
  [int]$CropH = 200,
  [int]$Zoom = 1,
  [string]$Out = 'FOR REVIEW\ad-crop.png',
  [switch]$Grid
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Drawing
$p = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $root $Tex }
$b = [IO.File]::ReadAllBytes($p)
$sw = [int]$b[12] + 256*[int]$b[13]
$sh = [int]$b[14] + 256*[int]$b[15]
$d = [int]($b[16]/8)
$top = [bool]($b[17] -band 0x20)
$off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }
$cw = $CropW; $chh = $CropH
if ($CropX + $cw -gt $sw) { $cw = $sw - $CropX }
if ($CropY + $chh -gt $sh) { $chh = $sh - $CropY }
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw*$Zoom), ($chh*$Zoom)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Black)
for ($yy = 0; $yy -lt $chh; $yy++) {
  $srcRow = $CropY + $yy
  $syy = if ($top) { $srcRow } else { $sh - 1 - $srcRow }
  for ($xx = 0; $xx -lt $cw; $xx++) {
    $o = $off + (($syy*$sw) + ($CropX + $xx)) * $d
    $col = [System.Drawing.Color]::FromArgb(255, $b[$o+2], $b[$o+1], $b[$o])
    if ($Zoom -eq 1) { $bmp.SetPixel($xx, $yy, $col) }
    else {
      for ($zy = 0; $zy -lt $Zoom; $zy++) {
        for ($zx = 0; $zx -lt $Zoom; $zx++) { $bmp.SetPixel($xx*$Zoom+$zx, $yy*$Zoom+$zy, $col) }
      }
    }
  }
}
if ($Grid) {
  $pen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(90,255,0,0)), 1
  for ($gx = 0; $gx -lt $cw; $gx += 60) { $g.DrawLine($pen, ($gx*$Zoom), 0, ($gx*$Zoom), ($chh*$Zoom)) }
  for ($gy = 0; $gy -lt $chh; $gy += 48) { $g.DrawLine($pen, 0, ($gy*$Zoom), ($cw*$Zoom), ($gy*$Zoom)) }
  $pen.Dispose()
}
$g.Dispose()
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if ($od -and -not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$bmp.Save($outFull, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $outFull).Length
$bmp.Dispose()
'{0} crop {1},{2} {3}x{4} zoom {5} -> {6} ({7} KB)' -f (Split-Path $p -Leaf), $CropX,$CropY,$cw,$chh,$Zoom,$Out,[int]($sz/1024)
