# MakeHowitzerTexture.ps1 - author the missing NVehicles texture for the towed howitzer.
#
# CONTEXT: NVTHowtzr.W3D (a real, unreferenced towed howitzer mesh in W3DZH.big) references
# "NVehicles.tga", which does NOT exist in any texture archive of the install - a base-game defect.
# Its ONE mesh uses ONE texture, so we can author a clean vehicle-paint texture without worrying about
# an atlas layout hiding other parts.
#
# Palette per DESIGN-LAW / WAR-ART-DIRECTION: olive drab / grey-green matte, not GLA green-and-rust,
# not flag-blue (the shipped livery pass was wrong to wash everything blue).
param(
  [int]$Size = 128,
  [string]$Out = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_nvehicles.tga'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$w = $Size; $h = $Size
$px = New-Object 'int[]' ($w * $h)

# olive drab base with subtle panel variation + grime, deterministic (no RNG so it is reproducible)
$seed = 12345
function NextRnd {
  $script:seed = ($script:seed * 1103515245 + 12345) -band 0x7FFFFFFF
  return ($script:seed / [double]0x7FFFFFFF)
}

for ($y = 0; $y -lt $h; $y++) {
  for ($x = 0; $x -lt $w; $x++) {
    # large-scale panel shading
    $px1 = [Math]::Sin($x * 0.055) * 6 + [Math]::Cos($y * 0.041) * 5
    # fine noise (paint tooth)
    $n = (NextRnd - 0.5) * 12
    # weathered streaks
    $streak = [Math]::Sin($x * 0.31 + $y * 0.07) * 3
    $l = 92 + $px1 + $n + $streak
    $r = [int]($l * 0.82); $g = [int]($l * 0.88); $b = [int]($l * 0.68)
    if ($r -lt 0) { $r = 0 }; if ($g -lt 0) { $g = 0 }; if ($b -lt 0) { $b = 0 }
    if ($r -gt 255) { $r = 255 }; if ($g -gt 255) { $g = 255 }; if ($b -gt 255) { $b = 255 }
    $px[$y * $w + $x] = (0xFF -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  }
}

# seam lines (panel edges) - horizontal band and two verticals, darker
for ($x = 0; $x -lt $w; $x++) {
  $y = [int]($h * 0.62)
  $c = $px[$y * $w + $x]
  $r = [int](($c -shr 16 -band 0xFF) * 0.72); $g = [int](($c -shr 8 -band 0xFF) * 0.72); $b = [int](($c -band 0xFF) * 0.72)
  $px[$y * $w + $x] = (0xFF -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
}
foreach ($fx in @(0.34, 0.68)) {
  $x = [int]($w * $fx)
  for ($y = 0; $y -lt $h; $y++) {
    $c = $px[$y * $w + $x]
    $r = [int](($c -shr 16 -band 0xFF) * 0.78); $g = [int](($c -shr 8 -band 0xFF) * 0.78); $b = [int](($c -band 0xFF) * 0.78)
    $px[$y * $w + $x] = (0xFF -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  }
}

# a small blue/yellow identification stripe (field marking, not full-surface paint)
$sx = [int]($w * 0.10); $sy = [int]($h * 0.30)
for ($i = 0; $i -lt 30; $i++) {
  for ($j = 0; $j -lt 4; $j++) {
    $px[($sy + $j) * $w + ($sx + $i)] = (0xFF -shl 24) -bor (0x00 -shl 16) -bor (0x57 -shl 8) -bor 0xB7
    $px[($sy + 4 + $j) * $w + ($sx + $i)] = (0xFF -shl 24) -bor (0xFF -shl 16) -bor (0xD7 -shl 8) -bor 0x00
  }
}

$bytes = WriteTga32 $Out $w $h $px
"wrote $Out  (${w}x${h}, $bytes bytes)"
