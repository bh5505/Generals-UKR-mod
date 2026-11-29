# R6-MontageFinal.ps1 - the deliverable montage: raster best output vs generated, native size.
# Columns: raster 120x96 | generated 120x96 | raster 60x48 | generated 60x48. No upscaling.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing

$bestDir = Join-Path $baseDir 'best2'
$genDir  = Join-Path $baseDir 'gen'
$montDir = Join-Path $baseDir 'montage'
New-Item -ItemType Directory -Force -Path $montDir | Out-Null

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')

$c1w=120; $c1h=96; $c2w=60; $c2h=48
$gap = 14; $labelW = 92
$canvasW = $labelW + $c1w + $gap + $c1w + $gap + $c2w + $gap + $c2w + 16
$canvasH = 52 + $order.Count * ($c1h + 26) + 16
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $canvasW, $canvasH
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(26,28,24))
$gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gfx.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$gfx.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

$fnt = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 11, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$brRaster = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(140,200,255))
$brGen    = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(130,235,150))
$brText   = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(234,234,224))

$gfx.DrawString('RASTERIZER vs GENERATED  -  native size, no upscaling', $fnt, $brText, 8, 8)
$x1 = $labelW
$x2 = $x1 + $c1w + $gap
$x3 = $x2 + $c1w + $gap
$x4 = $x3 + $c2w + $gap
$gfx.DrawString('RASTER 120', $fnt, $brRaster, $x1, 30)
$gfx.DrawString('GENERATED 120', $fnt, $brGen, $x2, 30)
$gfx.DrawString('R 60', $fnt, $brRaster, $x3, 30)
$gfx.DrawString('GEN 60', $fnt, $brGen, $x4, 30)

$curY = 52
foreach ($name in $order) {
  $gfx.DrawString($name, $fnt, $brText, 8, ($curY + 38))

  $p120 = Join-Path $bestDir ($name + '_120.png')
  if (Test-Path $p120) { $im=[System.Drawing.Bitmap]::FromFile($p120); $gfx.DrawImageUnscaled($im,$x1,$curY); $im.Dispose() }
  $p60  = Join-Path $bestDir ($name + '_60.png')
  if (Test-Path $p60)  { $im=[System.Drawing.Bitmap]::FromFile($p60);  $gfx.DrawImageUnscaled($im,$x3,($curY+24)); $im.Dispose() }

  $gp = Join-Path $genDir $genMap[$name]
  if (Test-Path $gp) {
    $src = [System.Drawing.Bitmap]::FromFile($gp)
    $aspect = 1.25
    if (($src.Width/[double]$src.Height) -gt $aspect) { $cw=[int]($src.Height*$aspect); $ch=$src.Height }
    else { $cw=$src.Width; $ch=[int]($src.Width/$aspect) }
    $sx=[int](($src.Width-$cw)/2); $sy=[int](($src.Height-$ch)/2)
    foreach ($pair in @(@($c1w,$c1h,$x2,$curY), @($c2w,$c2h,$x4,($curY+24)))) {
      $dw=$pair[0]; $dh=$pair[1]; $dx=$pair[2]; $dy=$pair[3]
      $dst = New-Object System.Drawing.Bitmap -ArgumentList $dw,$dh
      $dg = [System.Drawing.Graphics]::FromImage($dst)
      $dg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $dg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
      $srcR = New-Object System.Drawing.Rectangle -ArgumentList $sx,$sy,$cw,$ch
      $dstR = New-Object System.Drawing.Rectangle -ArgumentList 0,0,$dw,$dh
      $dg.DrawImage($src,$dstR,$srcR,[System.Drawing.GraphicsUnit]::Pixel)
      $gfx.DrawImageUnscaled($dst,$dx,$dy)
      $dg.Dispose(); $dst.Dispose()
    }
    $src.Dispose()
  }
  $curY += ($c1h + 26)
}
$gfx.Dispose()
$out = Join-Path $montDir 'R6-FINAL-native.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$it = Get-Item $out
Write-Host ('montage {0}x{1}  {2} B  -> {3}' -f $bmp.Width,$bmp.Height,$it.Length,$out)
$bmp.Dispose()
