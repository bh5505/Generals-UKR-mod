# R6-MontageIdentity.ps1 - the money shot: prove the T-64 and T-72 icons are the same subject,
# and that the rasterizer is what detects it. Native 120x96, no upscaling.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing

$best = Join-Path $baseDir 'best2'
$genD = Join-Path $baseDir 'gen'
$mont = Join-Path $baseDir 'montage'
New-Item -ItemType Directory -Force -Path $mont | Out-Null

$bmp = New-Object System.Drawing.Bitmap -ArgumentList 420, 300
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(24,26,22))
$fntS = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 10, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fntB = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 13, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$brW = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(240,240,232))
$brR = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(140,200,255))
$brG = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(130,235,150))
$brY = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,210,90))

$gfx.DrawString('SAME GEOMETRY, TWO IDENTITIES', $fntB, $brY, 10, 8)
$gfx.DrawString('UKRL1TANK vs UKRL2TANK: identical verts+tris (fingerprint ec5ce6963f0244c5)', $fntS, $brW, 10, 28)

# row 1: raster
$gfx.DrawString('RASTER (shows what is actually on the field)', $fntS, $brR, 10, 50)
$i1 = [System.Drawing.Bitmap]::FromFile((Join-Path $best 'T64_120.png'))
$gfx.DrawImageUnscaled($i1, 10, 68); $i1.Dispose()
$i2 = [System.Drawing.Bitmap]::FromFile((Join-Path $best 'T72_120.png'))
$gfx.DrawImageUnscaled($i2, 150, 68); $i2.Dispose()
$gfx.DrawString('"T-64"', $fntS, $brW, 10, 168)
$gfx.DrawString('"T-72"', $fntS, $brW, 150, 168)
$gfx.DrawString('12x12 corr 0.985', $fntS, $brY, 68, 168)

# row 2: generated
$gfx.DrawString('GENERATED (shows two different real tanks)', $fntS, $brG, 10, 190)
foreach ($pair in @(@('gen-T64.jpg',148), @('gen-T72.jpg',308))) {
  $src = [System.Drawing.Bitmap]::FromFile((Join-Path $genD $pair[0]))
  $aspect = 1.25
  if (($src.Width/[double]$src.Height) -gt $aspect) { $cw=[int]($src.Height*$aspect); $ch=$src.Height }
  else { $cw=$src.Width; $ch=[int]($src.Width/$aspect) }
  $sx=[int](($src.Width-$cw)/2); $sy=[int](($src.Height-$ch)/2)
  $dst = New-Object System.Drawing.Bitmap -ArgumentList 120,96
  $dg = [System.Drawing.Graphics]::FromImage($dst)
  $dg.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $dg.DrawImage($src,(New-Object System.Drawing.Rectangle -ArgumentList 0,0,120,96),(New-Object System.Drawing.Rectangle -ArgumentList $sx,$sy,$cw,$ch),[System.Drawing.GraphicsUnit]::Pixel)
  $gfx.DrawImageUnscaled($dst,$pair[1],208)
  $dg.Dispose(); $dst.Dispose(); $src.Dispose()
}
$gfx.DrawString('12x12 corr 0.294', $fntS, $brG, 68, 286)
$gfx.Dispose()
$out = Join-Path $mont 'R6-IDENTITY-native.png'
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
Write-Host ('{0}  {1} B' -f $out,(Get-Item $out).Length)
$bmp.Dispose()
