# ProbeCellRows.ps1 - where is the national bar, row by row, in a named cell?
# Diagnosis for: the compare render appeared to show the blue/yellow rule at the TOP of a portrait
# cell. Either the sheet is stored bottom-up relative to what ReadTga assumes (in which case every
# rect is vertically mirrored and the whole set needs re-packing), or the render/read is fine and my
# eye was wrong. This prints, for each row, how blue and how yellow it is. No pixels are printed.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$L = 125, [int]$T = 401, [int]$W = 120, [int]$H = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet
"sheet $($img.W)x$($img.H)  cell at ($L,$T) ${W}x${H}"
''
"row  meanR meanG meanB  blueFrac yellowFrac"
for ($y = 0; $y -lt $H; $y++) {
  $r = 0.0; $g = 0.0; $b = 0.0; $blue = 0; $yel = 0
  for ($x = 0; $x -lt $W; $x++) {
    $c = $img.Px[($T + $y) * $img.W + ($L + $x)]
    $cr = ($c -shr 16) -band 0xFF; $cg = ($c -shr 8) -band 0xFF; $cb = $c -band 0xFF
    $r += $cr; $g += $cg; $b += $cb
    # faction blue 0,87,183 and yellow 255,215,0
    if ($cb -gt ($cr + 40) -and $cb -gt 120) { $blue++ }
    if ($cr -gt 180 -and $cg -gt 150 -and $cb -lt 90) { $yel++ }
  }
  if ($y -lt 6 -or $y -ge $H - 6) {
    '{0,3} {1,5:N0} {2,5:N0} {3,5:N0} {4,9} {5,10}' -f $y, ($r/$W), ($g/$W), ($b/$W), $blue, $yel
  }
}
''
'expect: the blue/yellow rule at rows H-4..H-1 (92..95). If it is at 0..3, the cell is flipped.'
