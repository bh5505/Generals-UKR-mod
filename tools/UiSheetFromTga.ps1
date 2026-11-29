# UiSheetFromTga.ps1 - render the packed cameo sheet at Nx with cell indices, so the
# built sheet can be audited independently of manifest ordering.
param(
  [string]$Tga = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\preview\ukr_cameo_sheet.png',
  [int]$Scale = 3,
  [int]$Cols = 8,
  [int]$Rows = 6
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Tga
$cellW = 60; $cellH = 48; $pitchX = 62; $pitchY = 50
$W = $Cols * ($cellW + 2) + 2
$H = $Rows * ($cellH + 2) + 2
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($W * $Scale), [int]($H * $Scale))
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 26, 26, 30))
for ($r = 0; $r -lt $Rows; $r++) {
  for ($c = 0; $c -lt $Cols; $c++) {
    $sx = 1 + $c * $pitchX
    $sy = 1 + $r * $pitchY
    $ox = ($c * ($cellW + 2) + 2) * $Scale
    $oy = ($r * ($cellH + 2) + 2) * $Scale
    for ($y = 0; $y -lt $cellH; $y++) {
      for ($x = 0; $x -lt $cellW; $x++) {
        $px = $sx + $x; $py = $sy + $y
        if ($px -ge $img.W -or $py -ge $img.H) { continue }
        $cc = $img.Px[$py * $img.W + $px]
        if ((($cc -shr 24) -band 0xFF) -eq 0) { continue }
        $col = [System.Drawing.Color]::FromArgb(255, (($cc -shr 16) -band 0xFF), (($cc -shr 8) -band 0xFF), ($cc -band 0xFF))
        $br = New-Object System.Drawing.SolidBrush -ArgumentList $col
        $g.FillRectangle($br, ($ox + $x * $Scale), ($oy + $y * $Scale), $Scale, $Scale)
        $br.Dispose()
      }
    }
  }
}
$g.Dispose()
New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out"
