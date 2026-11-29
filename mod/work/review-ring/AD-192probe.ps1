# AD-192probe.ps1 -- is ZelenskyPortrait_192.tga a clean circular emblem? alpha/colour/geometry
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
$p = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ZelenskyPortrait_192.tga'
$img = ReadTga $p
$w = $img.W; $h = $img.H; $px = $img.Px
"$p  ${w}x${h}"
$a0 = 0; $aMid = 0; $aFull = 0
for ($i = 0; $i -lt $px.Length; $i++) {
  $a = ($px[$i] -shr 24) -band 0xFF
  if ($a -eq 0) { $a0++ } elseif ($a -ge 250) { $aFull++ } else { $aMid++ }
}
"alpha: zero=$a0 mid=$aMid full=$aFull  of $($px.Length)"
# opaque bbox
$mnx = 999; $mxx = -1; $mny = 999; $mxy = -1
for ($y = 0; $y -lt $h; $y++) {
  for ($x = 0; $x -lt $w; $x++) {
    if (((($px[$y * $w + $x] -shr 24) -band 0xFF)) -gt 8) {
      if ($x -lt $mnx) { $mnx = $x }; if ($x -gt $mxx) { $mxx = $x }
      if ($y -lt $mny) { $mny = $y }; if ($y -gt $mxy) { $mxy = $y }
    }
  }
}
"opaque bbox x=$mnx..$mxx (w=$($mxx-$mnx+1))  y=$mny..$mxy (h=$($mxy-$mny+1))"
"corner alpha tl=$(($px[0] -shr 24) -band 0xFF) tr=$(($px[$w-1] -shr 24) -band 0xFF) bl=$(($px[($h-1)*$w] -shr 24) -band 0xFF)"

# per-row opaque width, vertically through the middle -- is it a circle or an ellipse?
"per-row opaque width at y=20,60,96,140,170:"
foreach ($y in 20, 60, 96, 140, 170) {
  $rx0 = 999; $rx1 = -1
  for ($x = 0; $x -lt $w; $x++) { if (((($px[$y * $w + $x] -shr 24) -band 0xFF)) -gt 8) { if ($x -lt $rx0) { $rx0 = $x }; if ($x -gt $rx1) { $rx1 = $x } } }
  "   y{0,-4} {1}..{2} w={3}" -f $y, $rx0, $rx1, ($rx1 - $rx0 + 1)
}
# emissive/colour count inside the disc
$cols = New-Object 'System.Collections.Generic.HashSet[int]'
for ($i = 0; $i -lt $px.Length; $i++) { if (((($px[$i] -shr 24) -band 0xFF)) -gt 8) { $null = $cols.Add($px[$i]) } }
"distinct colours (opaque) = $($cols.Count)"
