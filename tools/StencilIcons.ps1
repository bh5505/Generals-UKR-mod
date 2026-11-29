# StencilIcons.ps1 - the project's STENCIL icon set, authored in the language of
# proposal\art\*.svg (read those first: flat 2-3 tone fills, thick uniform ink outlines,
# a single accent colour, corner crosshairs, near-black olive plate, geometric simplification).
#
# Every icon is drawn in a 120x96 design box, supersampled 4x, then reduced to
#   120x96 (portrait) and 60x48 (cameo) natively.
#
# Icon names match the MappedImage names on the four sheets, 1:1. No captions.

. (Join-Path $PSScriptRoot 'StencilLib.ps1')

$script:IconW = 120
$script:IconH = 96

# ---------------------------------------------------------------- helpers
function New-Icon {
  $cv = New-StencilCanvas 120 96 4
  Set-StencilFrame $cv
  return $cv
}

# diagonal speed/hatch lines used by the reference sheets for motion
function S-SpeedLines($cv, [double]$y, [int]$n = 3, [double]$x0 = 10, [double]$len = 12) {
  for ($i = 0; $i -lt $n; $i++) {
    S-Line $cv $x0 ($y + $i * 6) ($x0 + $len) ($y + $i * 6) (Pal 'body4') 1.4
  }
}

# a wheel: dark tyre with a light rim and hub
function S-Wheel($cv, [double]$cx, [double]$cy, [double]$r) {
  S-Circle $cv $cx $cy $r (Pal 'ink') (Pal 'cross') 1.7
  S-Circle $cv $cx $cy ($r * 0.42) (Pal 'body4') '' 0
}

# a figure (infantry): head, body, legs, optional rifle
function S-Figure($cv, [double]$cx, [double]$baseY, [double]$h, [string]$bodyC, [string]$legC, [switch]$Rifle, [switch]$Helmet, [switch]$Pack, [switch]$Kneel, [string]$Accent = '') {
  if ($Kneel) { $baseY = $baseY - $h * 0.06; $h = $h * 0.78 }
  $hr = $h * 0.105
  $headY = $baseY - $h + $hr
  # legs
  S-Poly $cv @(($cx - $h * 0.10), ($baseY - $h * 0.42), ($cx - $h * 0.045), ($baseY - $h * 0.42), ($cx - $h * 0.055), $baseY, ($cx - $h * 0.11), $baseY) $legC (Pal 'ink') 1.6
  S-Poly $cv @(($cx + $h * 0.01), ($baseY - $h * 0.42), ($cx + $h * 0.065), ($baseY - $h * 0.42), ($cx + $h * 0.10), $baseY, ($cx + $h * 0.045), $baseY) $legC (Pal 'ink') 1.6
  # torso
  S-Poly $cv @(
    ($cx - $h * 0.155), ($baseY - $h * 0.38),
    ($cx - $h * 0.13), ($baseY - $h * 0.76),
    ($cx + $h * 0.13), ($baseY - $h * 0.76),
    ($cx + $h * 0.155), ($baseY - $h * 0.38)
  ) $bodyC (Pal 'ink') 1.8
  # arms
  S-Line $cv ($cx - $h * 0.125) ($baseY - $h * 0.70) ($cx - $h * 0.175) ($baseY - $h * 0.46) (Pal 'ink') 3.6
  S-Line $cv ($cx + $h * 0.125) ($baseY - $h * 0.70) ($cx + $h * 0.175) ($baseY - $h * 0.46) (Pal 'ink') 3.6
  # head
  S-Circle $cv $cx $headY $hr $bodyC (Pal 'ink') 1.7
  if ($Helmet) {
    S-Poly $cv @(
      ($cx - $hr * 1.12), ($headY - $hr * 0.15),
      ($cx - $hr * 0.95), ($headY - $hr * 1.25),
      ($cx + $hr * 0.95), ($headY - $hr * 1.25),
      ($cx + $hr * 1.12), ($headY - $hr * 0.15)
    ) (Pal 'body6') (Pal 'ink') 1.4
  }
  if ($Rifle) {
    S-Line $cv ($cx + $h * 0.045) ($baseY - $h * 0.60) ($cx + $h * 0.28) ($baseY - $h * 0.92) (Pal 'body5') 2.6
    S-Line $cv ($cx + $h * 0.20) ($baseY - $h * 0.82) ($cx + $h * 0.29) ($baseY - $h * 0.95) (Pal 'body5') 1.6
  }
  if ($Pack) {
    # rucksack behind the shoulder
    S-Rect $cv ($cx - $h * 0.215) ($baseY - $h * 0.72) ($h * 0.10) ($h * 0.22) (Pal 'body4') (Pal 'ink') 1.4
  }
  if ($Accent) {
    # chest/shoulder accent band - the per-unit signature colour
    S-Rect $cv ($cx - $h * 0.12) ($baseY - $h * 0.66) ($h * 0.24) ($h * 0.055) (Pal $Accent) (Pal 'ink') 1.0
  }
}

# a block/tracked hull with turret + gun; used by every tank icon
function S-Tank($cv, [double]$cx, [double]$cy, [double]$s, [switch]$LongGun, [switch]$Cage, [string]$hullC = '') {
  if (-not $hullC) { $hullC = Pal 'body2' }
  # track band
  S-Poly $cv @(
    ($cx - $s * 0.46), ($cy + $s * 0.10), ($cx + $s * 0.46), ($cy + $s * 0.10),
    ($cx + $s * 0.42), ($cy + $s * 0.30), ($cx - $s * 0.42), ($cy + $s * 0.30)
  ) (Pal 'body5') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 5; $i++) {
    $wx = $cx - $s * 0.34 + $i * $s * 0.17
    S-Circle $cv $wx ($cy + $s * 0.195) ($s * 0.055) (Pal 'ink') (Pal 'body4') 1.2
  }
  # hull
  S-Poly $cv @(
    ($cx - $s * 0.46), ($cy + $s * 0.10), ($cx - $s * 0.40), ($cy - $s * 0.06),
    ($cx + $s * 0.40), ($cy - $s * 0.06), ($cx + $s * 0.46), ($cy + $s * 0.10)
  ) $hullC (Pal 'ink') 1.8
  # turret
  S-Poly $cv @(
    ($cx - $s * 0.20), ($cy - $s * 0.06), ($cx - $s * 0.14), ($cy - $s * 0.24),
    ($cx + $s * 0.16), ($cy - $s * 0.24), ($cx + $s * 0.22), ($cy - $s * 0.06)
  ) (Pal 'body3') (Pal 'ink') 1.8
  # gun
  $gl = if ($LongGun) { 0.62 } else { 0.44 }
  S-Line $cv ($cx + $s * 0.14) ($cy - $s * 0.17) ($cx + $s * 0.14 + $s * $gl) ($cy - $s * 0.19) (Pal 'body5') 2.6
  if ($Cage) {
    # slat cage over the turret: the visual the upgrade actually delivers
    for ($i = 0; $i -lt 4; $i++) {
      $gx = $cx - $s * 0.19 + $i * $s * 0.12
      S-Line $cv $gx ($cy - $s * 0.30) ($gx + $s * 0.05) ($cy - $s * 0.05) (Pal 'cross') 1.3
    }
    S-Line $cv ($cx - $s * 0.22) ($cy - $s * 0.30) ($cx + $s * 0.24) ($cy - $s * 0.30) (Pal 'cross') 1.3
  }
}

# a truck: cab + bed; the base for technical / HIMARS / bomb truck / shilka
function S-Truck($cv, [double]$cx, [double]$cy, [double]$s, [switch]$Box, [switch]$Flat, [string]$bodyC = '') {
  if (-not $bodyC) { $bodyC = Pal 'body2' }
  # bed / box
  if ($Box) {
    S-Rect $cv ($cx - $s * 0.44) ($cy - $s * 0.26) ($s * 0.60) ($s * 0.30) (Pal 'body4') (Pal 'ink') 1.8
  } else {
    S-Poly $cv @(
      ($cx - $s * 0.44), ($cy + $s * 0.04), ($cx - $s * 0.44), ($cy - $s * 0.20),
      ($cx + $s * 0.14), ($cy - $s * 0.20), ($cx + $s * 0.14), ($cy + $s * 0.04)
    ) (Pal 'body4') (Pal 'ink') 1.8
  }
  # cab
  S-Poly $cv @(
    ($cx + $s * 0.16), ($cy + $s * 0.04), ($cx + $s * 0.22), ($cy - $s * 0.24),
    ($cx + $s * 0.40), ($cy - $s * 0.24), ($cx + $s * 0.44), ($cy + $s * 0.04)
  ) $bodyC (Pal 'ink') 1.8
  # windscreen
  S-Poly $cv @(
    ($cx + $s * 0.24), ($cy - $s * 0.21), ($cx + $s * 0.28), ($cy - $s * 0.10),
    ($cx + $s * 0.38), ($cy - $s * 0.10), ($cx + $s * 0.39), ($cy - $s * 0.21)
  ) (Pal 'body6') (Pal 'ink') 1.2
  # wheels
  S-Wheel $cv ($cx - $s * 0.30) ($cy + $s * 0.14) ($s * 0.085)
  S-Wheel $cv ($cx + $s * 0.28) ($cy + $s * 0.14) ($s * 0.085)
  if (-not $Flat) { S-Wheel $cv ($cx + $s * 0.02) ($cy + $s * 0.14) ($s * 0.075) }
}

# a building block: walls + roof + a marking panel; base for every structure
function S-Building($cv, [double]$x, [double]$y, [double]$w, [double]$h, [string]$wallC = '', [string]$roofC = '', [switch]$Dome, [switch]$Flag) {
  if (-not $wallC) { $wallC = Pal 'body2' }
  if (-not $roofC) { $roofC = Pal 'body5' }
  # body
  S-Rect $cv $x $y $w $h $wallC (Pal 'ink') 1.9
  # roof band
  S-Rect $cv $x ($y - 5) $w 7 $roofC (Pal 'ink') 1.9
  # door
  S-Rect $cv ($x + $w * 0.40) ($y + $h - 13) ($w * 0.20) 13 (Pal 'body6') (Pal 'ink') 1.4
  # windows
  S-Rect $cv ($x + $w * 0.12) ($y + 7) ($w * 0.15) 7 (Pal 'body6') (Pal 'ink') 1.2
  S-Rect $cv ($x + $w * 0.72) ($y + 7) ($w * 0.15) 7 (Pal 'body6') (Pal 'ink') 1.2
  if ($Dome) {
    S-Circle $cv ($x + $w * 0.5) ($y - 5) ($w * 0.20) (Pal 'body3') (Pal 'ink') 1.7
    S-Line $cv ($x + $w * 0.5) ($y - 5 - $w * 0.20) ($x + $w * 0.5) ($y - 5 - $w * 0.30) (Pal 'body3') 1.6
  }
  if ($Flag) {
    $fx = $x + $w * 0.86
    S-Line $cv $fx ($y - 5) $fx ($y - 24) (Pal 'body5') 1.6
    S-Poly $cv @($fx, ($y - 24), ($fx + 12), ($y - 21), $fx, ($y - 17)) (Pal 'yellow') (Pal 'ink') 1.2
  }
}

# a faceted aerial view (used for air + drones)
function S-AirTop($cv, [double]$cx, [double]$cy, [double]$s, [switch]$Tri, [switch]$Prop) {
  if ($Tri) {
    S-Poly $cv @(
      ($cx - $s * 0.05), ($cy - $s * 0.42),
      ($cx + $s * 0.34), ($cy + $s * 0.20),
      ($cx + $s * 0.10), ($cy + $s * 0.20),
      ($cx - $s * 0.10), ($cy + $s * 0.20),
      ($cx - $s * 0.30), ($cy + $s * 0.16),
      ($cx - $s * 0.36), ($cy + $s * 0.06),
      ($cx - $s * 0.16), ($cy - $s * 0.10)
    ) (Pal 'body3') (Pal 'ink') 1.8
    S-Poly $cv @(($cx - $s * 0.05), ($cy - $s * 0.42), ($cx + $s * 0.02), ($cy - $s * 0.20), ($cx - $s * 0.12), ($cy - $s * 0.18)) (Pal 'body4') (Pal 'ink') 1.2
  } else {
    S-Poly $cv @(
      ($cx - $s * 0.34), ($cy - $s * 0.06), ($cx - $s * 0.10), ($cy - $s * 0.05),
      ($cx + $s * 0.30), ($cy - $s * 0.05), ($cx + $s * 0.40), ($cy),
      ($cx + $s * 0.30), ($cy + $s * 0.05), ($cx - $s * 0.10), ($cy + $s * 0.05),
      ($cx - $s * 0.34), ($cy + $s * 0.06)
    ) (Pal 'body3') (Pal 'ink') 1.8
    S-Poly $cv @(($cx - $s * 0.02), ($cy - $s * 0.04), ($cx + $s * 0.18), ($cy - $s * 0.34), ($cx + $s * 0.24), ($cy - $s * 0.33), ($cx + $s * 0.06), ($cy - $s * 0.04)) (Pal 'body4') (Pal 'ink') 1.3
    S-Poly $cv @(($cx - $s * 0.02), ($cy + $s * 0.04), ($cx + $s * 0.18), ($cy + $s * 0.34), ($cx + $s * 0.24), ($cy + $s * 0.33), ($cx + $s * 0.06), ($cy + $s * 0.04)) (Pal 'body5') (Pal 'ink') 1.3
    if ($Prop) { S-Circle $cv ($cx - $s * 0.36) ($cy) ($s * 0.10) '' (Pal 'cross') 1.4 '3 2.5' }
  }
}

# ---------------------------------------------------------------- ICONS (one function each)
