# CCXCornerCheck.ps1 - report the colour at the four corners and the centre of a texture, plus the
# average within 10% of each corner. Used to confirm the dome's gold crown lands where its disc-centre uv does.
param([Parameter(Mandatory=$true)][string]$Tga)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$r = ReadTga $Tga
$w = $r.W; $h = $r.H; $P = $r.Px
function Hex([int]$c) { return ('{0:X2}{1:X2}{2:X2}' -f (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)) }
'file: ' + (Split-Path $Tga -Leaf) + "  ${w}x${h}   (Px is TOP-DOWN: row 0 = image top)"
'{0,-12} {1,-8} {2}' -f 'sample', 'pixel', 'hex'
'{0,-12} {1,-8} {2}' -f 'TL', "#$(Hex $P[0])", (Hex $P[0])
$tr = $P[$w - 1]; '{0,-12} {1,-8} {2}' -f 'TR', "#$(Hex $tr)", (Hex $tr)
$bl = $P[($h - 1) * $w]; '{0,-12} {1,-8} {2}' -f 'BL', "#$(Hex $bl)", (Hex $bl)
$br = $P[($h - 1) * $w + $w - 1]; '{0,-12} {1,-8} {2}' -f 'BR', "#$(Hex $br)", (Hex $br)
$ct = $P[[int](($h - 1) / 2) * $w + [int](($w - 1) / 2)]; '{0,-12} {1,-8} {2}' -f 'centre', "#$(Hex $ct)", (Hex $ct)
''
'corner patch means (10% box):'
$bw = [Math]::Max(2, [int]($w * 0.10)); $bh = [Math]::Max(2, [int]($h * 0.10))
$corners = @(
  @{ N = 'TL'; X0 = 0; Y0 = 0 },
  @{ N = 'TR'; X0 = ($w - $bw); Y0 = 0 },
  @{ N = 'BL'; X0 = 0; Y0 = ($h - $bh) },
  @{ N = 'BR'; X0 = ($w - $bw); Y0 = ($h - $bh) }
)
foreach ($c in $corners) {
  $sr = 0; $sg = 0; $sb = 0; $k = 0
  for ($y = $c.Y0; $y -lt ($c.Y0 + $bh); $y++) {
    for ($x = $c.X0; $x -lt ($c.X0 + $bw); $x++) {
      $v = $P[$y * $w + $x]
      $sr += ($v -shr 16) -band 0xFF; $sg += ($v -shr 8) -band 0xFF; $sb += $v -band 0xFF; $k++
    }
  }
  $R = [int]($sr / $k); $G = [int]($sg / $k); $B = [int]($sb / $k)
  '{0,-4} mean #{1:X2}{2:X2}{3:X2}  ({4,3},{5,3},{6,3})  {7}' -f $c.N, $R, $G, $B, $R, $G, $B, $(if ($R -gt 150 -and $G -gt 120 -and $B -lt 130) { 'GILT' } elseif ($R -gt 180 -and $G -gt 180 -and $B -gt 170) { 'whitewash' } else { 'dark' })
}
