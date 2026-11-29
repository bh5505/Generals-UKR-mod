# A19-ChromeVerify.ps1 - numeric probe of the authored chrome TGAs.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\DdsOps.ps1')

function VRect($tex, [string]$label, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $lum = 0.0; $n = 0; $rr = 0.0; $gg = 0.0; $bb = 0.0; $op = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p = $tex.Px[$y * $tex.W + $x]
      $a = ($p -shr 24) -band 0xFF
      if ($a -ge 200) { $op++ }
      $rr += ($p -shr 16) -band 0xFF; $gg += ($p -shr 8) -band 0xFF; $bb += $p -band 0xFF
      $lum += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
      $n++
    }
  }
  '{0,-24} {1,4}x{2,-4} lum={3,6:N1} rgb=({4,3},{5,3},{6,3}) opaque={7}%' -f $label, ($x1-$x0), ($y1-$y0), ($lum/$n), [int]($rr/$n), [int]($gg/$n), [int]($bb/$n), [int](100*$op/$n)
}

$base = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_base.tga')
Write-Host ('== ukr_cb_base: ' + $base.W + 'x' + $base.H)
VRect $base 'band(y55-65)'      0 55 799 65
VRect $base 'yellow hairline'   0 75 799 77
VRect $base 'body(y75-255)'     0 75 799 255
VRect $base 'left panel'        0 82 190 253
VRect $base 'right zone'        620 82 799 253
VRect $base 'watermark zone'    670 100 750 190
VRect $base 'transparent top'   0 0 799 55
VRect $base 'transparent right' 800 55 1023 255

$logo = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_logo.tga')
Write-Host ('== ukr_cb_logo: ' + $logo.W + 'x' + $logo.H)
VRect $logo 'plaque(1,1-140,110)' 1 1 140 110
VRect $logo 'top hairline'        2 2 138 4
VRect $logo 'trident zone'        40 25 100 90

$lvl = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_levelup.tga')
Write-Host ('== ukr_cb_levelup: ' + $lvl.W + 'x' + $lvl.H)
VRect $lvl 'arrow(1,1-98,431)'  1 1 98 431
VRect $lvl 'transparent right'  99 1 127 511

$pwr = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_power.tga')
Write-Host ('== ukr_cb_power: ' + $pwr.W + 'x' + $pwr.H)
VRect $pwr 'window(1,1-393,431)' 1 1 393 431
VRect $pwr 'header band'         3 3 389 34
VRect $pwr 'slot(14,52)'         14 52 102 140
VRect $pwr 'transparent right'   394 1 511 511

$sm = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_small.tga')
Write-Host ('== ukr_cb_small: ' + $sm.W + 'x' + $sm.H)
VRect $sm 'options cell'   1  1  35 25
VRect $sm 'general cell'   137 65 202 94
VRect $sm 'minmax cell'    205 97 264 123
VRect $sm 'queue slot'     1 200 55 216
VRect $sm 'empty frame'    60 200 115 247
VRect $sm 'expbar'         120 200 141 307
$bluePx = 0; $yelPx = 0
for ($y = 0; $y -lt 512; $y++) {
  for ($x = 0; $x -lt 512; $x++) {
    $p = $sm.Px[$y * 512 + $x]
    $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF; $a = ($p -shr 24) -band 0xFF
    if ($a -gt 128) {
      if ($b -gt $r + 40 -and $b -gt 90) { $bluePx++ }
      if ($r -gt 180 -and $g -gt 140 -and $b -lt 90) { $yelPx++ }
    }
  }
}
Write-Host ('atlas blue px: {0}  yellow px: {1}' -f $bluePx, $yelPx)
