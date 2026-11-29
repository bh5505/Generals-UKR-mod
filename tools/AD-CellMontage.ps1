# AD-CellMontage.ps1 - montage a directory of single-cell TGAs at a given scale, labelled.
param(
  [string]$Dir = 'mod\work\ui\render\cells60',
  [string]$Pattern = '*.tga',
  [string]$OutFile = 'mod\work\round6\cells.png',
  [int]$Scale = 3,
  [int]$Cols = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent
$full = Join-Path $root $Dir
$files = @(Get-ChildItem $full -Filter $Pattern | Sort-Object Name)
if ($files.Count -eq 0) { throw "no files in $full matching $Pattern" }

$probe = Read-Tga $files[0].FullName
$cw = $probe.Width; $ch = $probe.Height
$probe.Dispose()

$rowsN = [int][Math]::Ceiling($files.Count / [double]$Cols)
$pad = 6; $labH = 12
$cellW = $cw * $Scale; $cellH = $ch * $Scale
$W = $Cols * ($cellW + $pad) + $pad
$H = $rowsN * ($cellH + $labH + $pad) + $pad
$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 6)
$br = [System.Drawing.Brushes]::White
for ($i = 0; $i -lt $files.Count; $i++) {
  $col = $i % $Cols; $row = [int][Math]::Floor($i / $Cols)
  $x = $pad + $col * ($cellW + $pad)
  $y = $pad + $row * ($cellH + $labH + $pad)
  $bmp = Read-Tga $files[$i].FullName
  $dst = New-Object System.Drawing.Rectangle($x, $y, $cellW, $cellH)
  $src = New-Object System.Drawing.Rectangle(0, 0, $bmp.Width, $bmp.Height)
  $g.DrawImage($bmp, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $nm = $files[$i].BaseName -replace '_60$', '' -replace '^ukr_', ''
  $g.DrawString($nm, $font, $br, [single]$x, [single]($y + $cellH + 1))
  $bmp.Dispose()
}
$g.Dispose()
New-Item -ItemType Directory -Force (Split-Path (Join-Path $root $OutFile) -Parent) | Out-Null
$card.Save((Join-Path $root $OutFile), [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $OutFile  ${W}x${H}  ({0} cells {1}x{2} at {3}x)" -f $files.Count, $cw, $ch, $Scale
$card.Dispose()
