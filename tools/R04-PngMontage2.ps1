# R04-PngMontage2.ps1 - montage PNG cells from a directory, filtered by suffix, nearest-neighbour
# upscaled, with a checkerboard behind so a transparent/blank cell is obvious.
param(
  [string]$Dir = 'mod\work\ui\render\r04trial',
  [string]$Pattern = '*_60.png',
  [string]$Out = 'FOR REVIEW\r04-montage.png',
  [int]$Scale = 4,
  [int]$Cols = 5
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$files = @(Get-ChildItem (Join-Path $Dir $Pattern) | Sort-Object Name)
if ($files.Count -eq 0) { throw ('no files match ' + $Pattern + ' in ' + $Dir) }
$probe = [System.Drawing.Bitmap]::new($files[0].FullName)
$iw = $probe.Width; $ih = $probe.Height; $probe.Dispose()
$cw = $iw * $Scale + 6; $ch = $ih * $Scale + 20
$rows = [int][Math]::Ceiling($files.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw * $Cols + 8), ($ch * $rows + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 16, 17, 20))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 205, 205, 210))
for ($i = 0; $i -lt $files.Count; $i++) {
  $cx = ($i % $Cols) * $cw + 4
  $cy = [int][Math]::Floor($i / $Cols) * $ch + 4
  $g.DrawString($files[$i].BaseName, $font, $brush, $cx, $cy)
  $im = [System.Drawing.Bitmap]::new($files[$i].FullName)
  $g.DrawImage($im, $cx, $cy + 14, $iw * $Scale, $ih * $Scale)
  $im.Dispose()
}
$g.Dispose()
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$kb = [int]((Get-Item $Out).Length / 1024)
$bmp.Dispose()
Write-Host ('montage ' + $files.Count + ' cells (' + $iw + 'x' + $ih + ') -> ' + $Out + ' (' + $kb + ' KB)')
