# AD7-read.ps1 - CORRECT cell reader. Distinct names from any montage geometry.
#
# TRAP THAT BIT HERE: PowerShell variable names are case-insensitive. A montage script used
# $W/$H for the montage size and $w/$h for the sheet size - the same two variables. By the
# time the cell reader ran, the sheet height 512 had become 209 and $h*$w  became the montage
# stride, so every cell read as horizontal streaks. The install was correct all along; the
# READER lied. Names below are deliberately unique: sheetW/sheetH, cellL/cellT.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheetFile = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$bakFile   = Join-Path $root 'mod\work\round6\sci\out\ukr_ui_sci60.BEFORE-CONTRACT-SCI.tga'

$rawBytes = [System.IO.File]::ReadAllBytes($sheetFile)
$sheetW = [int]$rawBytes[12] -bor ([int]$rawBytes[13] -shl 8)
$sheetH = [int]$rawBytes[14] -bor ([int]$rawBytes[15] -shl 8)
$pixelOff = 18

function GetCellBitmap([int]$cellL, [int]$cellT, [int]$cellW, [int]$cellH) {
  $out = New-Object System.Drawing.Bitmap($cellW, $cellH)
  for ($yy = 0; $yy -lt $cellH; $yy++) {
    $rowIdx = $cellT + $yy
    $srcIdx = $pixelOff + (($rowIdx * $sheetW) + $cellL) * 4
    for ($xx = 0; $xx -lt $cellW; $xx++) {
      $pp = $srcIdx + $xx * 4
      # TGA 32bpp is BGRA in file order
      $out.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb(255, $rawBytes[$pp+2], $rawBytes[$pp+1], $rawBytes[$pp]))
    }
  }
  return $out
}

function GetCornerLum([System.Drawing.Bitmap]$bmp) {
  $bw = $bmp.Width; $bh = $bmp.Height; $p = 6
  $xs = @(0, ($bw-$p), 0, ($bw-$p))
  $ys = @(0, 0, ($bh-$p), ($bh-$p))
  $tot = 0.0
  for ($q = 0; $q -lt 4; $q++) {
    $s = 0.0; $n = 0
    for ($yy = $ys[$q]; $yy -lt ($ys[$q]+$p); $yy++) {
      for ($xx = $xs[$q]; $xx -lt ($xs[$q]+$p); $xx++) {
        $pix = $bmp.GetPixel($xx, $yy)
        $s += 0.2126*$pix.R + 0.7152*$pix.G + 0.0722*$pix.B; $n++
      }
    }
    $tot += $s / $n
  }
  return $tot / 4.0
}

$cellSpecs = @(
  @{ Name='ukr_sci_fpv';            L=311; T=151 },
  @{ Name='ukr_sci_salvage';        L=311; T=101 },
  @{ Name='ukr_sci_fibre';          L=63;  T=151 },
  @{ Name='ukr_sci_ammo';           L=373; T=101 },
  @{ Name='ukr_sci_armour';         L=435; T=101 },
  @{ Name='ukr_sci_counterbattery'; L=1;   T=151 },
  @{ Name='ukr_sci_repair2';        L=435; T=51  },
  @{ Name='ukr_upg_mig';            L=125; T=151 },
  @{ Name='ukr_unit_recon';         L=249; T=151 }
)

'=== INSTALLED CELLS, read correctly ==='
'{0,-26} {1,8} {2,8}' -f 'cell','cornerL','fill%'
$bitmaps = @()
$corners = @()
foreach ($spec in $cellSpecs) {
  $bm = GetCellBitmap $spec.L $spec.T 60 48
  $bitmaps += ,$bm
  $cl = GetCornerLum $bm
  $corners += $cl
  # fill = fraction of pixels above the cell's own 25th-percentile luminance
  $vals = @()
  for ($yy = 0; $yy -lt 48; $yy++) { for ($xx = 0; $xx -lt 60; $xx++) {
    $pix = $bm.GetPixel($xx,$yy); $vals += (0.2126*$pix.R + 0.7152*$pix.G + 0.0722*$pix.B) } }
  $sorted = $vals | Sort-Object
  $q25 = $sorted[[int]($sorted.Count * 0.25)]
  $above = ($vals | Where-Object { $_ -gt ($q25 + 8) }).Count
  '{0,-26} {1,8:N1} {2,7:N1}%' -f $spec.Name, $cl, (100.0*$above/$vals.Count)
}
''
$meanCorner = ($corners | Measure-Object -Average).Average
'   corner mean across the nine: {0:N1}   (vehicle cameos measured 0.6..17.1, mean 7.9)' -f $meanCorner
''

# ---- montage, 1:1 and 4x ----
$font = New-Object System.Drawing.Font('Consolas',7)
$brush = [System.Drawing.Brushes]::Gainsboro
$gap = 8; $labH = 11; $cols = 3; $rows = 3

$mW1 = $cols*(60+$gap)+$gap; $mH1 = $rows*(48+$labH+$gap)+$gap
$canvas1 = New-Object System.Drawing.Bitmap($mW1, $mH1)
$g1 = [System.Drawing.Graphics]::FromImage($canvas1)
$g1.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$g1.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
for ($k = 0; $k -lt 9; $k++) {
  $cx = $gap + ($k % $cols)*(60+$gap)
  $cy = $gap + [int][Math]::Floor($k/$cols)*(48+$labH+$gap)
  $srcRect = New-Object System.Drawing.Rectangle(0,0,60,48)
  $dstRect = New-Object System.Drawing.Rectangle($cx, ($cy+$labH), 60, 48)
  $g1.DrawImage($bitmaps[$k], $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g1.DrawRectangle([System.Drawing.Pens]::DimGray, ($cx-1), ($cy+$labH-1), 61, 49)
  $g1.DrawString($cellSpecs[$k].Name.Replace('ukr_',''), $font, $brush, $cx, ($cy+1))
}
$g1.Dispose()
$out1 = Join-Path $root 'mod\work\round6\MON8-SCI-INSTALLED-60x48.png'
$canvas1.Save($out1, [System.Drawing.Imaging.ImageFormat]::Png); $canvas1.Dispose()
"wrote $out1  1:1"

$S = 4
$mW2 = $cols*(60*$S+$gap)+$gap; $mH2 = $rows*(48*$S+$labH+$gap)+$gap
$canvas2 = New-Object System.Drawing.Bitmap($mW2, $mH2)
$g2 = [System.Drawing.Graphics]::FromImage($canvas2)
$g2.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
for ($k = 0; $k -lt 9; $k++) {
  $cx = $gap + ($k % $cols)*(60*$S+$gap)
  $cy = $gap + [int][Math]::Floor($k/$cols)*(48*$S+$labH+$gap)
  $srcRect = New-Object System.Drawing.Rectangle(0,0,60,48)
  $dstRect = New-Object System.Drawing.Rectangle($cx, ($cy+$labH), (60*$S), (48*$S))
  $g2.DrawImage($bitmaps[$k], $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g2.DrawRectangle([System.Drawing.Pens]::DimGray, ($cx-1), ($cy+$labH-1), (60*$S+1), (48*$S+1))
  $g2.DrawString($cellSpecs[$k].Name.Replace('ukr_',''), $font, $brush, $cx, ($cy+1))
}
$g2.Dispose()
$out2 = Join-Path $root 'mod\work\round6\MON9-SCI-INSTALLED-x4.png'
$canvas2.Save($out2, [System.Drawing.Imaging.ImageFormat]::Png); $canvas2.Dispose()
"wrote $out2  4x"

foreach ($bm in $bitmaps) { $bm.Dispose() }
