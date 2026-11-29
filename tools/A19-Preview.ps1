# A19-Preview.ps1 - crop + scale a region of a capture for ONE small preview read.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$X = 0, [int]$Y = 0, [int]$W = 800, [int]$H = 600,
  [double]$Scale = 0.5,
  [string]$Out = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$rect = New-Object System.Drawing.Rectangle($X, $Y, $W, $H)
$ow = [int]([Math]::Min($W, $img.Width - $X) * $Scale); $oh = [int]([Math]::Min($H, $img.Height - $Y) * $Scale)
$small = New-Object System.Drawing.Bitmap($ow, $oh)
$g = [System.Drawing.Graphics]::FromImage($small)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($img, (New-Object System.Drawing.Rectangle(0, 0, $ow, $oh)), $rect, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()
if (-not $Out) { $Out = Join-Path $env:TEMP ((Split-Path $Path -Leaf) + '.prev.png') }
$small.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$small.Dispose()
"saved $Out ($ow x $oh)"
