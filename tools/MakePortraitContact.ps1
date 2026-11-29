# MakePortraitContact.ps1 - one downscaled contact sheet of the portrait page, for human review.
#
# Never read a full-resolution sheet into context. This emits a single ~900 px wide PNG with each
# 120x96 cell labelled by index, so an inspector sees the whole set at once at a size that cannot
# blow up a request.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\preview\ukr_portraits_contact.png',
  [int]$CellW = 120, [int]$CellH = 96, [int]$PitchX = 124, [int]$PitchY = 100,
  [int]$Cols = 6, [int]$ScaleW = 900
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$src = ReadTga $Sheet
$cells = @()
for ($y = 1; $y + $CellH -le $src.H; $y += $PitchY) {
  for ($x = 1; $x + $CellW -le $src.W; $x += $PitchX) {
    # skip fully transparent cells
    $ink = 0
    for ($yy = 0; $yy -lt $CellH; $yy += 6) { for ($xx = 0; $xx -lt $CellW; $xx += 6) {
      $c = $src.Px[($y + $yy) * $src.W + ($x + $xx)]
      if (((($c -shr 16) -band 0xFF) + (($c -shr 8) -band 0xFF) + ($c -band 0xFF)) -gt 24) { $ink++ }
    } }
    if ($ink -lt 4) { continue }
    $cells += @{ X = $x; Y = $y }
  }
}
"cells found: $($cells.Count)"

$rows = [int][Math]::Ceiling($cells.Count / [double]$Cols)
$gap = 4
$labelH = 12
$cellScale = [Math]::Floor(($ScaleW - ($Cols + 1) * $gap) / [double]$Cols) 
$dw = $cellScale
$dh = [int][Math]::Round($cellScale * $CellH / [double]$CellW)
$bmpW = $Cols * ($dw + $gap) + $gap
$bmpH = $rows * ($dh + $labelH + $gap) + $gap
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$bmpW, [int]$bmpH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$font = New-Object System.Drawing.Font -ArgumentList @('Consolas', 7)
$brush = [System.Drawing.Brushes]::White

for ($i = 0; $i -lt $cells.Count; $i++) {
  $c = $cells[$i]
  $col = $i % $Cols; $row = [int][Math]::Floor($i / $Cols)
  $ox = $gap + $col * ($dw + $gap)
  $oy = $gap + $row * ($dh + $labelH + $gap)
  for ($yy = 0; $yy -lt $dh; $yy++) {
    $sy = [int]($c.Y + ($yy * $CellH / [double]$dh))
    for ($xx = 0; $xx -lt $dw; $xx++) {
      $sx = [int]($c.X + ($xx * $CellW / [double]$dw))
      $p = $src.Px[$sy * $src.W + $sx]
      $bmp.SetPixel($ox + $xx, $oy + $yy, [System.Drawing.Color]::FromArgb(
        (($p -shr 24) -band 0xFF), (($p -shr 16) -band 0xFF), (($p -shr 8) -band 0xFF), ($p -band 0xFF)))
    }
  }
  $g.DrawString("#$i", $font, $brush, [single]$ox, [single]($oy + $dh + 1))
}
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"wrote $Out  ${bmpW}x${bmpH}"
