# UiZoom.ps1 - zoom a named list of built cameos straight out of the packed sheet at Nx.
param(
  [string]$BuiltTga = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv',
  [string]$Names = 'SUWorker,SURebel,SURPG,SUScorpion,SUTechnical,SAStealth',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\crop\zoom.png',
  [int]$CellsPerRow = 8,
  [int]$Scale = 8,
  [int]$Cols = 3
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$order = @()
$meta = @{}
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  $meta[$p[0]] = @{ W = [int]$p[8]; H = [int]$p[9] }
  $order += $p[0]
}
$want = $Names -split ','
$built = ReadTga $BuiltTga
$cw = 60; $chh = 48
$rowsN = [int][Math]::Ceiling($want.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cw*$Scale*$Cols + 12), [int]($chh*$Scale*$rowsN + 12))
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(255,16,16,20))
$k = 0
foreach ($n in $want) {
  $i = [Array]::IndexOf($order, $n)
  if ($i -lt 0) { "MISSING $n"; continue }
  $bx = 1 + ($i % $CellsPerRow) * 62
  $by = 1 + [int][Math]::Floor($i / $CellsPerRow) * 50
  $ox = (($k % $Cols) * $cw + 4) * $Scale
  $oy = ([int][Math]::Floor($k / $Cols) * $chh + 4) * $Scale
  for ($y = 0; $y -lt $chh; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $c = $built.Px[($by+$y) * $built.W + ($bx+$x)]
      if ((($c -shr 24) -band 0xFF) -eq 0) { continue }
      $pb = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
      $gfx.FillRectangle($pb, ($ox + $x*$Scale), ($oy + $y*$Scale), $Scale, $Scale)
      $pb.Dispose()
    }
  }
  $k++
}
$gfx.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out  -> " + ($want -join ', ')
