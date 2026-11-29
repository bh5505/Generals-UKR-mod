Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$work = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\work'
$out  = 'C:\Users\libby\Default Project\mod\artwork\emblems'
New-Item -ItemType Directory -Force -Path $out | Out-Null

$cropY = [System.Drawing.Image]::FromFile((Join-Path $work 'trident_crop_Y.png'))
$cropB = [System.Drawing.Image]::FromFile((Join-Path $work 'trident_crop_B.png'))
$cw = $cropY.Width; $ch = $cropY.Height
Write-Host ("crops: {0}x{1} (blue {2}x{3})" -f $cw, $ch, $cropB.Width, $cropB.Height)
$aspect = [double]$cw / [double]$ch
$centerCropY = [Math]::Round(690.0 / $ch, 4)  # fraction of crop height that maps to disc center

function Set-HQ([System.Drawing.Graphics]$g) {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBilinear
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
}

function New-Canvas([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    return $bmp
}

function Save-Down([System.Drawing.Bitmap]$big, [int]$N, [string]$path) {
    $small = New-Object System.Drawing.Bitmap $N, $N, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($small)
    Set-HQ $g
    $dest = New-Object System.Drawing.Rectangle 0, 0, $N, $N
    $srcRect = New-Object System.Drawing.Rectangle 0, 0, $big.Width, $big.Height
    $g.DrawImage($big, $dest, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $small.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $small.Dispose()
    Write-Host ("  saved {0}" -f (Split-Path $path -Leaf))
}

function Render-Trident([System.Drawing.Image]$crop, [int]$N, [double]$scale, [string]$path) {
    $S = 4 * $N
    $big = New-Canvas $S
    $g = [System.Drawing.Graphics]::FromImage($big)
    Set-HQ $g
    $th = [single]($scale * $S)
    $tw = [single]($th * $aspect)
    $dx = [single](($S - $tw) / 2.0)
    $dy = [single](($S - $th) / 2.0)
    $dest = New-Object System.Drawing.RectangleF $dx, $dy, $tw, $th
    $srcRect = New-Object System.Drawing.Rectangle 0, 0, $cw, $ch
    $g.DrawImage($crop, $dest, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    Save-Down $big $N $path
    $big.Dispose()
}

function Render-Roundel([int]$N, [string]$path) {
    $S = 4 * $N
    $big = New-Canvas $S
    $g = [System.Drawing.Graphics]::FromImage($big)
    Set-HQ $g
    $blue = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 0x00, 0x57, 0xB7))
    $dd = [single](0.96 * $S)
    $odx = [single](($S - $dd) / 2.0)
    $g.FillEllipse($blue, $odx, $odx, $dd, $dd)
    $blue.Dispose()
    # trident: 60% of disc diameter, offset so crop y=700 lands on disc center
    $th = [single](0.60 * $dd)
    $tw = [single]($th * $aspect)
    $tdy = [single]($S / 2.0 - $centerCropY * $th)
    $tdx = [single](($S - $tw) / 2.0)
    $dest = New-Object System.Drawing.RectangleF $tdx, $tdy, $tw, $th
    $srcRect = New-Object System.Drawing.Rectangle 0, 0, $cw, $ch
    $g.DrawImage($cropY, $dest, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    Save-Down $big $N $path
    $big.Dispose()
}

$tridentScale = 0.80
Write-Host '== tridents =='
Render-Trident $cropY 256 $tridentScale (Join-Path $out 'tryzub_yellow_256.png')
Render-Trident $cropY 128 $tridentScale (Join-Path $out 'tryzub_yellow_128.png')
Render-Trident $cropY  64 $tridentScale (Join-Path $out 'tryzub_yellow_64.png')
Render-Trident $cropB 256 $tridentScale (Join-Path $out 'tryzub_blue_256.png')
Render-Trident $cropB 128 $tridentScale (Join-Path $out 'tryzub_blue_128.png')
Render-Trident $cropB  64 $tridentScale (Join-Path $out 'tryzub_blue_64.png')

Write-Host '== roundels =='
Render-Roundel 256 (Join-Path $out 'roundel_256.png')
Render-Roundel 128 (Join-Path $out 'roundel_128.png')
Render-Roundel  64 (Join-Path $out 'roundel_64.png')

Write-Host '== stencils =='
Render-Trident $cropY 128 $tridentScale (Join-Path $out 'stencil_128.png')
Render-Trident $cropY  64 $tridentScale (Join-Path $out 'stencil_64.png')

$cropY.Dispose()
$cropB.Dispose()
Write-Host 'stage B complete'
