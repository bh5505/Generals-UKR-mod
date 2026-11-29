# A19-TrayProbe.ps1 - measure the retail tray rects in the GLA control-bar atlas.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\DdsOps.ps1')
$cb = ReadTga (Join-Path $w 'mod\work\ui\base\sucontrolbar512_001.tga')
Write-Host ('atlas ' + $cb.W + 'x' + $cb.H)
function VRect([string]$label, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $lum = 0.0; $n = 0; $rr = 0L; $gg = 0L; $bb = 0L; $op = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p = $cb.Px[$y * $cb.W + $x]
      $a = ($p -shr 24) -band 0xFF
      if ($a -ge 200) { $op++ }
      $rr += ($p -shr 16) -band 0xFF; $gg += ($p -shr 8) -band 0xFF; $bb += $p -band 0xFF
      $lum += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
      $n++
    }
  }
  '{0,-18} {1,4}x{2,-4} lum={3,6:N1} rgb=({4,3},{5,3},{6,3}) opaque={7}%' -f $label, ($x1-$x0), ($y1-$y0), ($lum/$n), [int]($rr/$n), [int]($gg/$n), [int]($bb/$n), [int](100*$op/$n)
}
VRect 'SUTraySmall' 445 112 505 168
VRect 'traysmall-top' 445 112 505 122
VRect 'traysmall-mid' 445 134 505 146
VRect 'traysmall-bot' 445 156 505 168
VRect 'SATray-rect' 241 1 301 215
VRect 'satray-top' 241 1 301 20
VRect 'satray-mid' 241 100 301 120
VRect 'satray-bot' 241 195 301 215
