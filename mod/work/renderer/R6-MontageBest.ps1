# R6-MontageBest.ps1 - three-way native montage: raster photo-look | raster flat-look | generated.
# All cells shown at native 120x96. No upscaling. Writes only into mod\work\renderer\montage\.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$baseDir = 'C:\Users\libby\Default Project\mod\work\renderer'
$bestDir = Join-Path $baseDir 'best'
$genDir  = Join-Path $baseDir 'gen'
$montDir = Join-Path $baseDir 'montage'
New-Item -ItemType Directory -Force -Path $montDir | Out-Null

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')

$cellW = 120; $cellH = 96; $gapPx = 12; $labelW = 96
$canvasW = $labelW + 3 * $cellW + 3 * $gapPx + 14
$canvasH = 50 + $order.Count * ($cellH + 24) + 14
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $canvasW, $canvasH
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(28,30,26))
$gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gfx.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$gfx.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

$fontS = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 11
$fontS = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 11, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$brRaster = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(150,195,255))
$brFlat   = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,200,110))
$brGen    = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(120,235,150))
$brText   = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(232,232,222))

$gfx.DrawString('NATIVE 120x96  -  no upscaling', $fontS, $brText, 8, 8)
$gfx.DrawString('RASTER photo-look', $fontS, $brRaster, $labelW, 28)
$gfx.DrawString('RASTER flat-look',  $fontS, $brFlat,   ($labelW + $cellW + $gapPx), 28)
$gfx.DrawString('GENERATED',         $fontS, $brGen,    ($labelW + 2 * ($cellW + $gapPx)), 28)

$cursorY = 50
foreach ($name in $order) {
  $gfx.DrawString($name, $fontS, $brText, 8, ($cursorY + 38))

  $looks = @('photo','flat')
  for ($i = 0; $i -lt 2; $i++) {
    $pngPath = Join-Path $bestDir ($name + '_' + $looks[$i] + '_120.png')
    if (Test-Path $pngPath) {
      $img = [System.Drawing.Bitmap]::FromFile($pngPath)
      $destX = $labelW + $i * ($cellW + $gapPx)
      $gfx.DrawImageUnscaled($img, $destX, $cursorY)
      $img.Dispose()
    }
  }

  # generated: aspect-preserving centre crop to 1.25 then resize to 120x96
  $genPath = Join-Path $genDir $genMap[$name]
  if (Test-Path $genPath) {
    $src = [System.Drawing.Bitmap]::FromFile($genPath)
    $srcAspect = $src.Width / [double]$src.Height
    $targetAspect = 1.25
    if ($srcAspect -gt $targetAspect) {
      $cropW = [int]($src.Height * $targetAspect); $cropH = $src.Height
    } else {
      $cropW = $src.Width; $cropH = [int]($src.Width / $targetAspect)
    }
    $cropX = [int](($src.Width - $cropW) / 2); $cropY = [int](($src.Height - $cropH) / 2)
    $dstBmp = New-Object System.Drawing.Bitmap -ArgumentList $cellW, $cellH
    $dgf = [System.Drawing.Graphics]::FromImage($dstBmp)
    $dgf.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $dgf.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $srcRect = New-Object System.Drawing.Rectangle -ArgumentList $cropX, $cropY, $cropW, $cropH
    $dstRect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $cellW, $cellH
    $dgf.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $gfx.DrawImageUnscaled($dstBmp, ($labelW + 2 * ($cellW + $gapPx)), $cursorY)
    $dgf.Dispose(); $dstBmp.Dispose(); $src.Dispose()
  }

  $cursorY += ($cellH + 24)
}

$gfx.Dispose()
$outPath = Join-Path $montDir 'R6-BEST-3WAY-native.png'
$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
$info = Get-Item $outPath
Write-Host ('montage {0}x{1}  {2} B  -> {3}' -f $bmp.Width, $bmp.Height, $info.Length, $outPath)
$bmp.Dispose()
