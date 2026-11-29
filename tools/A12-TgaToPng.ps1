# A12-TgaToPng.ps1 - convert a 32-bit TGA to PNG so a SINGLE small image can be inspected.
# Crop first, convert second, so the PNG handed to an agent stays small.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [string]$Out = '',
  [int]$X0 = 0, [int]$Y0 = 0, [int]$X1 = 0, [int]$Y1 = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$b = [System.IO.File]::ReadAllBytes($Tga)
$w = [int]$b[12] + ([int]$b[13] -shl 8)
$h = [int]$b[14] + ([int]$b[15] -shl 8)
$bpp = [int]$b[16]; $desc = [int]$b[17]
$originTop = [bool]($desc -band 0x20)
$off = 18; if ($b[1] -ne 0) { $off += 256 * 4 }
$div = [int]($bpp / 8)
if ($X1 -le $X0) { $X0 = 0; $X1 = $w }
if ($Y1 -le $Y0) { $Y0 = 0; $Y1 = $h }
$cw = $X1 - $X0; $ch = $Y1 - $Y0
$bmp = New-Object System.Drawing.Bitmap($cw, $ch)
for ($y = 0; $y -lt $ch; $y++) {
  $sy = $Y0 + $y
  $fy = if ($originTop) { $sy } else { $h - 1 - $sy }
  for ($x = 0; $x -lt $cw; $x++) {
    $o = $off + ($fy * $w + ($X0 + $x)) * $div
    $bb = [int]$b[$o]; $gg = [int]$b[$o + 1]; $rr = [int]$b[$o + 2]
    $aa = if ($div -eq 4) { [int]$b[$o + 3] } else { 255 }
    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($aa, $rr, $gg, $bb))
  }
}
if (-not $Out) { $Out = Join-Path 'C:\Users\libby\Default Project\mod\work\qa\scaled' ((Split-Path $Tga -Leaf) -replace '\.tga$', '.png') }
New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"png -> $Out  ($([Math]::Round((Get-Item $Out).Length/1KB,0)) KB)"
