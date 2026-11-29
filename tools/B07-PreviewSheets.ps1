# B07-PreviewSheets.ps1 - PNG previews of the two packed sheets, plus the one montage
param(
  [string]$MontageOut = 'mod\work\ui\render\B07-FINAL-montage.png'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function SheetToPng([string]$tga, [string]$png, [int]$maxW) {
  $b = [IO.File]::ReadAllBytes($tga)
  $w = [int]$b[12] + 256 * [int]$b[13]; $h = [int]$b[14] + 256 * [int]$b[15]
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      [void]$bmp.SetPixel($x, $iy, [System.Drawing.Color]::FromArgb(255, $b[$o + 2], $b[$o + 1], $b[$o]))
    }
  }
  $scale = [Math]::Min(1.0, $maxW / [double]$w)
  $sw = [int]($w * $scale); $sh = [int]($h * $scale)
  $small = New-Object System.Drawing.Bitmap -ArgumentList $sw, $sh
  $g = [System.Drawing.Graphics]::FromImage($small)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($bmp, 0, 0, $sw, $sh)
  $g.Dispose()
  $small.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
  $small.Dispose(); $bmp.Dispose()
  Write-Host ($png + ' (' + $sw + 'x' + $sh + ')')
}

SheetToPng 'mod\uk\Art\Textures\ukr_ui_portraits.tga' 'mod\work\ui\render\B07-sheet-portraits.png' 900
SheetToPng 'mod\uk\Art\Textures\ukr_ui_cameos.tga' 'mod\work\ui\render\B07-sheet-cameos.png' 900
# one combined montage: portraits above, cameos below
$p1 = 'mod\work\ui\render\B07-sheet-portraits.png'
$p2 = 'mod\work\ui\render\B07-sheet-cameos.png'
$i1 = [System.Drawing.Image]::FromFile($p1)
$i2 = [System.Drawing.Image]::FromFile($p2)
$W = [Math]::Max($i1.Width, $i2.Width) + 8
$H = $i1.Height + $i2.Height + 40
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 12
$col = [System.Drawing.Color]::FromArgb(255, 220, 220, 220)
$brush = New-Object System.Drawing.SolidBrush -ArgumentList $col
$g.DrawString('ukr_ui_portraits.tga - 37 identities at 120x96 (drawn art replaced by model renders)', $font, $brush, 4, 2)
$g.DrawImage($i1, 4, 22, $i1.Width, $i1.Height)
$g.DrawString('ukr_ui_cameos.tga - 13 identity cameos rendered, 32 upgrade/misc cells preserved', $font, $brush, 4, ($i1.Height + 26))
$g.DrawImage($i2, 4, ($i1.Height + 46), $i2.Width, $i2.Height)
$g.Dispose()
$bmp.Save($MontageOut, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$i1.Dispose(); $i2.Dispose()
Write-Host ($MontageOut)
