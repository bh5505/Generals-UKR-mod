# CCXRadialCheck.ps1 - radial profile of a texture centred at (w/2,h/2): is the motif actually where
# the dome's disc-UV will read it?  Prints mean colour per radial band + the exact centre pixel.
param(
  [Parameter(Mandatory=$true)][string]$Tga,
  [int]$Rings = 8
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$r = ReadTga $Tga
$w = $r.W; $h = $r.H; $P = $r.Px
$cx = ($w - 1) / 2.0; $cy = ($h - 1) / 2.0
$maxR = [Math]::Sqrt($cx * $cx + $cy * $cy)
$cAll = $P[[int]$cy * $w + [int]$cx]
$cc = $cAll
'centre pixel: #{0:X2}{1:X2}{2:X2}  a={3}' -f (($cc -shr 16) -band 0xFF), (($cc -shr 8) -band 0xFF), ($cc -band 0xFF), (($cc -shr 24) -band 0xFF)
$sr = New-Object 'double[]' $Rings
$sg = New-Object 'double[]' $Rings
$sb = New-Object 'double[]' $Rings
$cnt = New-Object 'int[]' $Rings
for ($y = 0; $y -lt $h; $y++) {
  for ($x = 0; $x -lt $w; $x++) {
    $dx = $x - $cx; $dy = $y - $cy
    $rr = [Math]::Sqrt($dx * $dx + $dy * $dy) / $maxR
    $ri = [int]($rr * $Rings)
    if ($ri -ge $Rings) { $ri = $Rings - 1 }
    $c = $P[$y * $w + $x]
    $sr[$ri] += ($c -shr 16) -band 0xFF
    $sg[$ri] += ($c -shr 8) -band 0xFF
    $sb[$ri] += $c -band 0xFF
    $cnt[$ri]++
  }
}
'radial profile (r=0 at centre -> r=1 at corner):'
for ($i = 0; $i -lt $Rings; $i++) {
  if ($cnt[$i] -eq 0) { continue }
  $R = [int]($sr[$i] / $cnt[$i]); $G = [int]($sg[$i] / $cnt[$i]); $B = [int]($sb[$i] / $cnt[$i])
  '  r {0:N2}..{1:N2}  n={2,5}  #{3:X2}{4:X2}{5:X2}  ({6,3},{7,3},{8,3})' -f ($i / [double]$Rings), (($i + 1) / [double]$Rings), $cnt[$i], $R, $G, $B, $R, $G, $B
}
# 4-fold symmetry check: compare pixel (x,y) with its 90-degree rotations
$diff = 0.0; $k = 0
for ($y = 0; $y -lt $h; $y += 3) {
  for ($x = 0; $x -lt $w; $x += 3) {
    $c0 = $P[$y * $w + $x]
    $xr = $w - 1 - $y; $yr = $x                  # rotate 90
    if ($xr -lt 0 -or $xr -ge $w -or $yr -lt 0 -or $yr -ge $h) { continue }
    $c1 = $P[$yr * $w + $xr]
    $d = [Math]::Abs((($c0 -shr 16) -band 0xFF) - (($c1 -shr 16) -band 0xFF))
    $diff += $d; $k++
  }
}
'2-fold (180deg) mean |dR| = {0:N1} over {1} samples' -f ($diff / [Math]::Max(1, $k)), $k
