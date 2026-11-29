# A19-TgaPreview.ps1 - render ONE region of a TGA to a small PNG (scaled), for a single
# bounded visual audit. Draws on a checkerboard so transparency is visible.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [string]$Out = '',
  [int]$X = 0, [int]$Y = 0, [int]$W = 0, [int]$H = 0,
  [double]$Scale = 0.5
)
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing
$img = ReadTga (Join-Path $proj $Tga)
if ($W -le 0) { $W = $img.W }
if ($H -le 0) { $H = $img.H }
$ow = [int][Math]::Floor([Math]::Min($W, $img.W - $X) * $Scale)
$oh = [int][Math]::Floor([Math]::Min($H, $img.H - $Y) * $Scale)
$bmp = New-Object System.Drawing.Bitmap([int]$ow, [int]$oh)
for ($py = 0; $py -lt $oh; $py++) {
  for ($px = 0; $px -lt $ow; $px++) {
    $sx = $X + [int]($px / $Scale); $sy = $Y + [int]($py / $Scale)
    $cc = $img.Px[$sy * $img.W + $sx]
    $a = ($cc -shr 24) -band 0xFF
    $r = ($cc -shr 16) -band 0xFF; $g = ($cc -shr 8) -band 0xFF; $b = $cc -band 0xFF
    # checkerboard: 8px cells light/dark
    $chk = (([int]($px / 8) + [int]($py / 8)) % 2) * 40 + 30
    $fr = [int]($r * ($a / 255.0) + $chk * (1 - $a / 255.0))
    $fg = [int]($g * ($a / 255.0) + $chk * (1 - $a / 255.0))
    $fb = [int]($b * ($a / 255.0) + $chk * (1 - $a / 255.0))
    $bmp.SetPixel($px, $py, [System.Drawing.Color]::FromArgb(255, $fr, $fg, $fb))
  }
}
if (-not $Out) { $Out = Join-Path $w 'mod\work\ui\preview\chrome_preview.png' }
$dir = Split-Path -Parent $Out
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ('saved ' + $Out + ' (' + $ow + 'x' + $oh + ')')

