# AD-upscale.ps1 -- nearest 4x upscale of a small PNG for judgement (keeps pixels honest)
param([string]$In, [string]$Out, [int]$Scale = 4)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $In))
$w = $src.Width; $h = $src.Height
$bmp = New-Object System.Drawing.Bitmap(($w * $Scale), ($h * $Scale))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gr.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gr.DrawImage($src, 0, 0, ($w * $Scale), ($h * $Scale))
$gr.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose(); $src.Dispose()
"wrote $Out  ($($w*$Scale)x$($h*$Scale))"
