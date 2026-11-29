# AD-GridMontage.ps1 - montage arbitrary images at a fixed thumbnail width, labelled.
param(
  [string]$Dir = 'mod\work\round7\cropped',
  [string]$Pattern = '*.png',
  [string]$OutFile = 'mod\work\round7\cropped-grid.png',
  [int]$ThumbW = 260,
  [int]$Cols = 3
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$full = Join-Path $root $Dir
$files = @(Get-ChildItem $full -Filter $Pattern | Sort-Object Name)
if ($files.Count -eq 0) { throw "no files" }
$rowsN = [int][Math]::Ceiling($files.Count / [double]$Cols)
$pad = 6; $labH = 12
$thumbH = 0
$imgs = New-Object 'System.Collections.Generic.List[object]'
foreach ($f in $files) {
  $b = New-Object System.Drawing.Bitmap($f.FullName)
  $h = [int][Math]::Round($ThumbW * $b.Height / [double]$b.Width)
  $imgs.Add([pscustomobject]@{ Name = $f.BaseName; Bmp = $b; H = $h })
  if ($h -gt $thumbH) { $thumbH = $h }
}
$W = $Cols * ($ThumbW + $pad) + $pad
$H = $rowsN * ($thumbH + $labH + $pad) + $pad
$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$font = New-Object System.Drawing.Font('Consolas', 8)
$br = [System.Drawing.Brushes]::White
for ($i = 0; $i -lt $imgs.Count; $i++) {
  $col = $i % $Cols; $row = [int][Math]::Floor($i / $Cols)
  $x = $pad + $col * ($ThumbW + $pad)
  $y = $pad + $row * ($thumbH + $labH + $pad)
  $dst = New-Object System.Drawing.Rectangle($x, $y, $ThumbW, $imgs[$i].H)
  $src = New-Object System.Drawing.Rectangle(0, 0, $imgs[$i].Bmp.Width, $imgs[$i].Bmp.Height)
  $g.DrawImage($imgs[$i].Bmp, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
  # draw an edge-gutter marker so a truncated subject is obvious
  $g.DrawString($imgs[$i].Name, $font, $br, [single]$x, [single]($y + $imgs[$i].H + 1))
  $imgs[$i].Bmp.Dispose()
}
$g.Dispose()
$card.Save((Join-Path $root $OutFile), [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $OutFile  ${W}x${H}  ({0} images)" -f $imgs.Count
$card.Dispose()
