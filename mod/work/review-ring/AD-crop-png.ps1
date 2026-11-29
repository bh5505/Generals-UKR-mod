# AD-crop-png.ps1 -- crop + nearest upscale a PNG (screen captures)
param([string]$In, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$Out, [int]$Scale = 1)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $In))
$bmp = New-Object System.Drawing.Bitmap(($W * $Scale), ($H * $Scale))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gr.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gr.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, ($W * $Scale), ($H * $Scale))), (New-Object System.Drawing.Rectangle($X, $Y, $W, $H)), [System.Drawing.GraphicsUnit]::Pixel)
$gr.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose(); $src.Dispose()
"wrote $Out  ($($W*$Scale)x$($H*$Scale)) from ${W}x${H} at ($X,$Y)"
