# R04-ContactSheet.ps1 - build ONE contact sheet from the _preview.png cells (each is the real
# delivered 60x48 pixels upscaled 4x), labelled, with a header line. Small by construction.
param(
  [string]$CellDir = 'mod\work\ui\render\r04cells',
  [string]$Out = 'FOR REVIEW\r04-cameos-contact.png',
  [int]$Cols = 4,
  [string]$Title = 'R04 - duplicate-group cameos, rendered from the mod''s own models at native 60x48'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$files = @(Get-ChildItem (Join-Path $CellDir '*_preview.png') | Sort-Object Name)
if ($files.Count -eq 0) { throw 'no preview pngs' }
$p0 = [System.Drawing.Bitmap]::new($files[0].FullName)
$cw = $p0.Width + 8; $chh = $p0.Height + 22; $p0.Dispose()
$rows = [int][Math]::Ceiling($files.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw * $Cols + 16), ($chh * $rows + 34)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 12, 13, 16))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 10
$tf = New-Object System.Drawing.Font -ArgumentList 'Consolas', 12
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 210, 212, 200))
$hd = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 205, 80))
$g.DrawString($Title, $tf, $hd, 8, 8)
for ($i = 0; $i -lt $files.Count; $i++) {
  $cx = ($i % $Cols) * $cw + 8
  $cy = [int][Math]::Floor($i / $Cols) * $chh + 32
  $nm = $files[$i].BaseName -replace '_preview$', ''
  $g.DrawString($nm, $font, $br, $cx, $cy)
  $im = [System.Drawing.Bitmap]::new($files[$i].FullName)
  $g.DrawImage($im, $cx, $cy + 16)
  $im.Dispose()
}
$g.Dispose()
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$kb = [int]((Get-Item $Out).Length / 1024)
$bmp.Dispose()
Write-Host ('contact sheet ' + $files.Count + ' cells -> ' + $Out + ' (' + $kb + ' KB)')
