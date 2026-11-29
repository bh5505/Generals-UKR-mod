# AD6-picker74.ps1 - the three picker portraits at NATIVE 48 plus 7x nearest-neighbour magnify,
# which is how the picker actually reads. One look, one file.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) { $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}
$t = Join-Path $root 'mod\uk\Art\Textures'
$items = @(
  @{ f = 'ZelenskyPortrait_48.tga'; l = 'Zelenskyy PHOTO' },
  @{ f = 'HromPortrait_48.tga';      l = 'Hrom' },
  @{ f = 'MelnykPortrait_48.tga';    l = 'Melnyk' }
)
$S = 48; $Z = 7; $mag = $S * $Z; $pad = 12; $top = 16
$W = ($mag + $pad) * $items.Count + $pad
$H = $top + $mag + $pad + 24
$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 26, 26, 30))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$f = New-Object System.Drawing.Font('Consolas', 9)
$br = [System.Drawing.Brushes]::White
$x = $pad
foreach ($it in $items) {
  $src = ReadTgaTopDown (Join-Path $t $it.f)
  # native 48 next to the 7x
  $g.DrawImage($src, (New-Object System.Drawing.Rectangle($x, $top, $S, $S)), (New-Object System.Drawing.Rectangle(0,0,$S,$S)), [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawImage($src, (New-Object System.Drawing.Rectangle($x, ($top + $S + 6), $mag, $mag)), (New-Object System.Drawing.Rectangle(0,0,$S,$S)), [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawString($it.l, $f, $br, [single]$x, [single]1)
  $src.Dispose()
  $x += $mag + $pad
}
$g.Dispose()
$out = Join-Path $root 'mod\work\round6\redone\picker48-native-plus-7x.png'
$card.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $out  ${W}x${H}  $((Get-Item $out).Length) B"
$card.Dispose()
