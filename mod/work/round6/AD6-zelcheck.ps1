# AD6-zelcheck.ps1 - native-size before/after strip for one visual inspection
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
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }

# native 192 art, 4 panels: generated(pre) | new photo | Hrom | Melnyk
$panels = @(
  @{ b = (LoadAny (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga')); l = 'BEFORE gen' },
  @{ b = (LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga'));            l = 'AFTER photo' },
  @{ b = (LoadAny (Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga'));                l = 'Hrom' },
  @{ b = (LoadAny (Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_192.tga'));              l = 'Melnyk' }
)
$S = 192; $pad = 6; $top = 14
$W = ($S + $pad) * $panels.Count + $pad
$H = $S + $top + $pad
$out = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($out)
$g.Clear([System.Drawing.Color]::FromArgb(255, 30, 30, 34))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 9)
$br = [System.Drawing.Brushes]::White
$x = $pad
foreach ($p in $panels) {
  $g.DrawString($p.l, $font, $br, [single]$x, [single]1)
  $g.DrawImage($p.b, (New-Object System.Drawing.Rectangle($x, $top, $S, $S)), (New-Object System.Drawing.Rectangle(0, 0, $S, $S)), [System.Drawing.GraphicsUnit]::Pixel)
  $p.b.Dispose()
  $x += $S + $pad
}
$g.Dispose()
$outPath = Join-Path $root 'mod\work\round6\redone\zel-beforeafter-native.png'
$out.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $outPath  ${W}x${H}  $((Get-Item $outPath).Length) B"
$out.Dispose()
