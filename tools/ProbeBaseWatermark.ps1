# ProbeBaseWatermark.ps1 - alpha and colour of the base GLA watermark cell, so ours can match.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\work\ui\src\gen\Art\Textures\scshelluserinterface512_001.tga',
  [int]$L = 391, [int]$T = 163, [int]$R = 487, [int]$B = 323
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
if (-not (Test-Path $Sheet)) { "missing: $Sheet"; exit 1 }
$i = ReadTga $Sheet
"sheet $($i.W)x$($i.H)  cell $($R-$L)x$($B-$T)"
$sa = 0; $sr = 0; $sg = 0; $sb = 0; $n = 0; $zero = 0; $full = 0
for ($y = $T; $y -lt $B; $y++) {
  for ($x = $L; $x -lt $R; $x++) {
    $c = $i.Px[$y * $i.W + $x]
    $a = ($c -shr 24) -band 0xFF
    $sa += $a; $sr += ($c -shr 16) -band 0xFF; $sg += ($c -shr 8) -band 0xFF; $sb += $c -band 0xFF
    if ($a -eq 0) { $zero++ } elseif ($a -eq 255) { $full++ }
    $n++
  }
}
"mean alpha  : {0}" -f [int]($sa / $n)
"mean RGB    : {0},{1},{2}" -f [int]($sr/$n), [int]($sg/$n), [int]($sb/$n)
"fully transp: $zero of $n"
"fully opaque: $full of $n"
