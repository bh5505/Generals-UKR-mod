# AD-probe2.ps1 -- fine grid on ukr_cb_logo left half + factionpage crest search
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

function Dump([string]$path, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [int]$gx, [int]$gy, [string]$label) {
  $img = ReadTga $path
  $w = $img.W; $px = $img.Px
  "== $label  $path  region x$x0..$x1 y$y0..$y1 grid ${gx}x${gy}"
  $cw = [double]($x1 - $x0) / $gx; $ch = [double]($y1 - $y0) / $gy
  for ($ry = 0; $ry -lt $gy; $ry++) {
    $line = ("r{0,-2} " -f $ry)
    for ($cx = 0; $cx -lt $gx; $cx++) {
      $sx = [int]($x0 + $cx * $cw); $ex = [int]($x0 + ($cx + 1) * $cw)
      $sy = [int]($y0 + $ry * $ch); $ey = [int]($y0 + ($ry + 1) * $ch)
      $sr = 0; $sg = 0; $sb = 0; $n = 0; $mxa = 0
      for ($y = $sy; $y -lt $ey; $y++) { $row = $y * $w
        for ($x = $sx; $x -lt $ex; $x++) { $v = $px[$row + $x]; $a = ($v -shr 24) -band 0xFF; if ($a -gt $mxa) { $mxa = $a }; if ($a -gt 16) { $sr += ($v -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sb += (($v -shr 16) -band 0xFF); $n++ } } }
      if ($n -gt 0) { $line += ("{0,-13}" -f ("{0}/{1}/{2}" -f [int]($sr/$n), [int]($sg/$n), [int]($sb/$n))) } else { $line += ("{0,-13}" -f "--") }
    }
    $line
  }
}

$cb = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
Dump $cb 0 0 144 120 18 15 'cb_logo fine'

""
$fp = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_ui_factionpage.tga'
$img = ReadTga $fp
"factionpage W=$($img.W) H=$($img.H)"
$w = $img.W; $h = $img.H; $px = $img.Px
# 32x32 grid of coverage + mean to locate bright/crest areas
$gx = 32; $gy = 32
$cw = [int]($w / $gx); $ch = [int]($h / $gy)
"factionpage coarse ${gx}x${gy} -> 'R,G,B/alphaMean' , '..' = very dark"
for ($ry = 0; $ry -lt $gy; $ry++) {
  $line = ("r{0,-2} " -f $ry)
  for ($cx = 0; $cx -lt $gx; $cx++) {
    $sr = 0; $sg = 0; $sb = 0; $sa = 0; $n = 0
    for ($y = $ry * $ch; $y -lt ($ry * $ch + $ch); $y++) { $row = $y * $w
      for ($x = $cx * $cw; $x -lt ($cx * $cw + $cw); $x++) { $v = $px[$row + $x]; $a = ($v -shr 24) -band 0xFF; $sr += ($v -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sb += (($v -shr 16) -band 0xFF); $sa += $a; $n++ } }
    $mr = [int]($sr/$n); $mg = [int]($sg/$n); $mb = [int]($sb/$n); $ma = [int]($sa/$n)
    if ($ma -lt 20) { $line += ("{0,-11}" -f '..') } else { $line += ("{0,-11}" -f ("{0},{1},{2}/{3}" -f $mr, $mg, $mb, $ma)) }
  }
  $line
}
