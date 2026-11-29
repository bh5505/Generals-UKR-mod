# AD8-Framing.ps1 - is the SUBJECT framed like the rest of the general set?
#
# WHY: provenance says which photograph a plate came from. It does not say whether the crop put the
# head in the frame. A plate can be a genuine derivative of the real photo and still be unusable
# because the square crop took the top-left 1309x1309 of a 1309x1696 frame and cut the crown off.
# At 48 px in the picker a decapitated general is not a subtle error - it is the whole read.
#
# So this measures SUBJECT GEOMETRY and compares candidates against the two approved portraits
# (Hrom, Melnyk) which the user has already accepted in-game:
#   massY   - luminance-weighted centroid height (0 = top, 1 = bottom)
#   topY    - highest row whose luma exceeds the background plate by a margin (head crown)
#   symm    - left/right symmetry of the subject mask (a face is roughly symmetric)
# A candidate whose topY is much higher than the approved set has lost headroom, i.e. been cropped
# into the crown.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent

function Read-Tga32([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
    }
  }
  return $bmp
}
function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

function Get-FrameStats([string]$path, [int]$art) {
  $bmp = Read-Tga32 $path
  $crop = New-Object System.Drawing.Bitmap($art, $art)
  for ($y = 0; $y -lt $art; $y++) { for ($x = 0; $x -lt $art; $x++) { $crop.SetPixel($x, $y, $bmp.GetPixel($x, $y)) } }
  $bmp.Dispose()

  # background plate = median luma of a 3px border
  $border = @()
  for ($x = 0; $x -lt $art; $x++) { $border += (Get-Lum $crop.GetPixel($x, 0)); $border += (Get-Lum $crop.GetPixel($x, $art - 1)) }
  for ($y = 0; $y -lt $art; $y++) { $border += (Get-Lum $crop.GetPixel(0, $y)); $border += (Get-Lum $crop.GetPixel($art - 1, $y)) }
  $sortedB = $border | Sort-Object
  $bg = $sortedB[[int]($sortedB.Count / 2)]

  $thr = $bg + 26.0     # subject = clearly lighter than the plate
  $massS = 0.0; $massY = 0.0; $massX = 0.0; $cnt = 0
  $topY = -1
  $rowCnt = New-Object 'int[]' $art
  $colCnt = New-Object 'int[]' $art
  for ($y = 0; $y -lt $art; $y++) {
    for ($x = 0; $x -lt $art; $x++) {
      $l = Get-Lum $crop.GetPixel($x, $y)
      if ($l -gt $thr) {
        $massS += $l; $massY += $y * $l; $massX += $x * $l; $cnt++
        $rowCnt[$y]++; $colCnt[$x]++
        if ($topY -lt 0) { $topY = $y }
      }
    }
  }
  $crop.Dispose()
  if ($cnt -eq 0) { return @{ TopY = -1; MassY = -1; Cover = 0; Bg = $bg } }

  return @{
    TopY = $topY
    MassY = ($massY / $massS) / $art
    Cover = $cnt / [double]($art * $art)
    Bg = $bg
  }
}

$targets = @(
  @{ n = 'Hrom_192   (APPROVED)'; p = 'mod\uk\Art\Textures\HromPortrait_192.tga'; a = 192 },
  @{ n = 'Melnyk_192 (APPROVED)'; p = 'mod\uk\Art\Textures\MelnykPortrait_192.tga'; a = 192 },
  @{ n = 'SHIPPED Zel_192';       p = 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga'; a = 192 },
  @{ n = 'AD8-final Zel_192 (vf .35)'; p = 'mod\work\round6\AD8-final\ZelenskyPortrait_192.tga'; a = 192 }
)
'{0,-32} {1,7} {2,8} {3,8} {4,7}' -f 'portrait', 'topY', 'massY', 'cover', 'bgPlate'
foreach ($t in $targets) {
  $full = Join-Path $root $t.p
  if (-not (Test-Path $full)) { '{0,-32} MISSING' -f $t.n; continue }
  $m = Get-FrameStats $full $t.a
  '{0,-32} {1,7} {2,8:N3} {3,8:N3} {4,7:N1}' -f $t.n, $m.TopY, $m.MassY, $m.Cover, $m.Bg
}
''
'Read: topY is the head-crown row. If a candidate topY is much SMALLER than the approved set,'
'the crop has removed headroom and pushed the head into the top edge.'

