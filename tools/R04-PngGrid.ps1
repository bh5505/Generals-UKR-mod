# R04-PngGrid.ps1 - compose a labelled grid from PNG files (small output by design).
param(
  [string]$Files = '',        # comma-separated paths, order = grid order
  [string]$Labels = '',
  [string]$Out = 'FOR REVIEW\r04-grid.png',
  [int]$Scale = 1,
  [int]$Cols = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$list = @($Files -split ',' | Where-Object { $_ })
$labs = @($Labels -split ',' | Where-Object { $_ })
if ($Cols -le 0) { $Cols = [int][Math]::Min(4, [Math]::Max(1, $list.Count)) }
$imgs = @()
foreach ($f in $list) { $imgs += [System.Drawing.Bitmap]::new($f.Trim()) }
$cw = [int]([Math]::Max(1, ($imgs | ForEach-Object { $_.Width } | Measure-Object -Maximum).Maximum) * $Scale) + 6
$chh = [int]([Math]::Max(1, ($imgs | ForEach-Object { $_.Height } | Measure-Object -Maximum).Maximum) * $Scale) + 20
$rows = [int][Math]::Ceiling($list.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw * $Cols + 8), ($chh * $rows + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 16, 17, 20))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 205, 205, 210))
for ($i = 0; $i -lt $imgs.Count; $i++) {
  $cx = ($i % $Cols) * $cw + 4
  $cy = [int][Math]::Floor($i / $Cols) * $chh + 4
  $lab = if ($i -lt $labs.Count) { $labs[$i] } else { [IO.Path]::GetFileNameWithoutExtension($list[$i].Trim()) }
  $g.DrawString($lab, $font, $brush, $cx, $cy)
  $g.DrawImage($imgs[$i], $cx, $cy + 14, $imgs[$i].Width * $Scale, $imgs[$i].Height * $Scale)
}
$g.Dispose()
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$kb = [int]((Get-Item $Out).Length / 1024)
$bmp.Dispose()
foreach ($im in $imgs) { $im.Dispose() }
Write-Host ('grid -> ' + $Out + ' (' + $kb + ' KB)')
