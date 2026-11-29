param(
  [string]$A = 'C:\Users\libby\Default Project\mod\work\starfix\ukr_cb_logo.orig.tga',
  [string]$B = 'C:\Users\libby\Default Project\mod\work\starfix\out\ukr_cb_logo.orig.tga',
  [string]$Out,
  [int]$Zoom = 3,
  [string]$Label = ''
)
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$ia = ReadTga $A
$ib = ReadTga $B
if ($ia.W -ne $ib.W -or $ia.H -ne $ib.H) { throw "size mismatch" }
$W=$ia.W; $H=$ia.H

$pad = 12
$labelH = 26
$cw = $W*$Zoom
$ch = $H*$Zoom
$outW = $pad*3 + $cw*2
$outH = $pad*2 + $labelH + $ch
$bmp = New-Object System.Drawing.Bitmap $outW, $outH
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,20,20,24))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half

function DrawImg($img, $dx, $dy) {
  $tmp = New-Object System.Drawing.Bitmap $img.W, $img.H
  for ($y=0; $y -lt $img.H; $y++) { for ($x=0; $x -lt $img.W; $x++) {
    $p = $img.Px[$y*$img.W+$x]
    $tmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb((($p -shr 24)-band 0xFF),(($p -shr 16)-band 0xFF),(($p -shr 8)-band 0xFF),($p -band 0xFF)))
  }}
  $g.DrawImage($tmp, $dx, $dy, $img.W*$Zoom, $img.H*$Zoom)
  $tmp.Dispose()
}
DrawImg $ia $pad ($pad+$labelH)
DrawImg $ib ($pad*2+$cw) ($pad+$labelH)

$font = New-Object System.Drawing.Font('Consolas', 11, [System.Drawing.FontStyle]::Bold)
$br = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,230,230,210))
$g.DrawString('BEFORE (shipped)', $font, $br, [float]$pad, [float]6)
$g.DrawString('AFTER (tryzub)', $font, $br, [float]($pad*2+$cw), [float]6)
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
Write-Output ("wrote $Out  {0}x{1}  zoom {2}x" -f $outW,$outH,$Zoom)
Write-Output ("bytes: {0}" -f (Get-Item $Out).Length)
$bmp.Dispose()
