# A19-Crop.ps1 - crop a rect from a capture and save it (for crop QA and for the pack input).
param(
  [string]$Path,
  [int]$X,
  [int]$Y,
  [int]$W,
  [int]$H,
  [string]$Out
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path))
$bmp = New-Object System.Drawing.Bitmap($img); $img.Dispose()
$x1 = [Math]::Min($bmp.Width - 1, $X + $W - 1); $y1 = [Math]::Min($bmp.Height - 1, $Y + $H - 1)
$W = $x1 - $X + 1; $H = $y1 - $Y + 1
$rect = New-Object System.Drawing.Rectangle($X, $Y, $W, $H)
$crop = $bmp.Clone($rect, $bmp.PixelFormat)
$dir = Split-Path -Parent (Join-Path (Get-Location) $Out)
New-Item -ItemType Directory -Force $dir | Out-Null
$crop.Save((Join-Path (Get-Location) $Out), [System.Drawing.Imaging.ImageFormat]::Png)
$crop.Dispose(); $bmp.Dispose()
Write-Output "saved $Out ($W x $H)"
