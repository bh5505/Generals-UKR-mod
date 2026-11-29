# AD-logo-probe.ps1 -- numeric analysis of ukr_cb_logo.tga (no image into context)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$p = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
$img = ReadTga $p
$w = $img.W
$h = $img.H
"FILE $p  W=$w H=$h  px=$($img.Px.Count)"

$px = $img.Px
# global alpha stats
$a0 = 0; $a255 = 0; $asum = 0
foreach ($v in $px) { $a = ($v -shr 24) -band 0xFF; if ($a -eq 0) { $a0++ } elseif ($a -eq 255) { $a255++ }; $asum += $a }
"ALPHA zero=$a0 opaque=$a255 mean=$([math]::Round($asum / $px.Length, 2))"

# coarse 16x8 grid: mean RGB where alpha>16, plus opaque coverage
$gx = 16; $gy = 8
$cw = [int]($w / $gx); $ch = [int]($h / $gy)
"GRID ${gx}x${gy} cell ${cw}x${ch}  (mean RGB | coverage% where a>16)"
$hdr = "     "
for ($i = 0; $i -lt $gx; $i++) { $hdr += ("{0,-16}" -f ("c" + $i)) }
$hdr
for ($ry = 0; $ry -lt $gy; $ry++) {
  $line = ("r{0,-3} " -f $ry)
  for ($cx = 0; $cx -lt $gx; $cx++) {
    $sr = 0; $sg = 0; $sb = 0; $n = 0; $tot = 0
    for ($y = $ry * $ch; $y -lt ($ry * $ch + $ch); $y++) {
      $row = $y * $w
      for ($x = $cx * $cw; $x -lt ($cx * $cw + $cw); $x++) {
        $v = $px[$row + $x]
        $tot++
        $a = ($v -shr 24) -band 0xFF
        if ($a -gt 16) { $sr += ($v -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sb += (($v -shr 16) -band 0xFF); $n++ }
      }
    }
    if ($n -gt 0) {
      $mr = [int]($sr / $n); $mg = [int]($sg / $n); $mb = [int]($sb / $n)
      $cov = [int](100 * $n / $tot)
      $line += ("{0,-16}" -f ("{0},{1},{2} {3}%" -f $mr, $mg, $mb, $cov))
    } else { $line += ("{0,-16}" -f "-") }
  }
  $line
}

# bounding box of alpha>16
$minx = $w; $maxx = -1; $miny = $h; $maxy = -1
for ($y = 0; $y -lt $h; $y++) {
  $row = $y * $w
  for ($x = 0; $x -lt $w; $x++) {
    $a = ($px[$row + $x] -shr 24) -band 0xFF
    if ($a -gt 16) { if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }; if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y } }
  }
}
"BBOX opaque: x=$minx..$maxx ($($maxx - $minx + 1)px)  y=$miny..$maxy ($($maxy - $miny + 1)px)"

