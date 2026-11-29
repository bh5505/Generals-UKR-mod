# UiScienceIcons.ps1 - build the science/upgrade icons the Integration Engineer's new
# science tree is asking for by name.
#
# WHY THIS IS A SEPARATE, SMALLER SET THAN THE CAMEOS:
#   The base game uses 32x32 icons for science/upgrade buttons (`SNPStar###` in
#   SNUserInterface512_003/004) and 60x48 for unit/building cameos. Our new science tree
#   references 29 names of the form `ukr_sci_*`, `ukr_upg_*`, `ukr_act_*`, `ukr_unit_*` and
#   currently points at borrowed base icons (survivor: "placeholder; art asks for ...").
#
#   At 32x32 there is no room for a trident AND a concept. heraldry.md measured the ceiling:
#   a Grade-A tryzub needs 20 px of glyph height to hold its counters, and a 32 px icon cannot
#   carry one plus a readable pictogram. So these icons are built the way the real ZSU
#   brandbook builds its own pictograms: ONE flat two-value glyph, on a field, at full size,
#   with the faction colour as the field - not a miniature illustration.
#
#   Each is authored as vector strokes in a 100x100 design space then rendered at 32x32, so
#   they stay crisp and share one stroke weight (heraldry.md "Osnova": one-stroke rule).
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [int]$Size = 32,
  [int]$ColsPerRow = 8
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# ------------------------------------------------------------------ palette
# Field: deep flag blue, so the icons read as one family and sit under gold pictograms.
$fieldTop    = UArgb 255 12 66 140
$fieldBot    = UArgb 255 4 28 68
$gold        = UArgb 255 255 215 0
$goldDim     = UArgb 255 196 160 24
$white       = UArgb 255 236 238 232
$red         = UArgb 255 198 52 44
$steel       = UArgb 255 176 184 192

# ------------------------------------------------------------------ icon definitions
# Each entry: name, a pictogram drawn in a normalised 0..1 space via small lambdas.
# $D is the draw helper bundle passed in.
$script:icons = @()

function IconDef([string]$name, [scriptblock]$body) {
  $script:icons += [pscustomobject]@{ Name = $name; Body = $body }
}

# helpers available inside an icon body
function IconField($img, [int]$mode = 0) {
  # 0 = blue plate, 1 = dark steel plate (for upgrades), 2 = no plate (already has art)
  if ($mode -eq 2) { return }
  $w = $img.W; $h = $img.H
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double][Math]::Max(1, $h - 1)
    $c = if ($mode -eq 0) { UMix $fieldTop $fieldBot $t } else { UMix (UArgb 255 52 58 64) (UArgb 255 24 27 31) $t }
    URectAA $img 0 $y $w 1.0 $c
  }
  # thin gold keyline inset: makes the icon read as a badge, and separates it from the
  # button's own border at 32 px
  $ins = [Math]::Max(1.0, $w * 0.045)
  URectAA $img $ins $ins ($w - 2*$ins) $ins $goldDim
  URectAA $img $ins ($h - 2*$ins) ($w - 2*$ins) $ins $goldDim
  URectAA $img $ins $ins $ins ($h - 2*$ins) $goldDim
  URectAA $img ($w - 2*$ins) $ins $ins ($h - 2*$ins) $goldDim
}

# ------------------------------------------------------------------ the 29 icons
# ---- SCIENCE: doctrine / capability unlocks
IconDef 'ukr_sci_territorial' {
  # Territorial defence: a heraldic shield with a trident on it. The shield is the doctrine.
  param($img, $w, $h)
  IconField $img 0
  # shield: a proper 6-point escutcheon (flat top, straight sides, pointed bottom)
  UPoly $img @(($w*0.18),($w*0.82),($w*0.50),($w*0.82),($w*0.50),($w*0.18),($w*0.18)) `
              @(($h*0.18),($h*0.18),($h*0.86),($h*0.18)) $gold
  # inner field, inset, so the shield reads as a rim
  UPoly $img @(($w*0.26),($w*0.74),($w*0.50),($w*0.74),($w*0.50),($w*0.26),($w*0.26)) `
              @(($h*0.26),($h*0.26),($h*0.76),($h*0.26)) $fieldBot
  UTridentSmall $img ($w*0.50) ($h*0.50) ([int]($h*0.40)) $gold
}
IconDef 'ukr_sci_recon' {
  # Recon: a binocular/optics pair. Two rings + bridge.
  param($img, $w, $h)
  IconField $img 0
  URing $img ($w*0.32) ($h*0.50) ($w*0.17) ($w*0.075) $gold
  URing $img ($w*0.68) ($h*0.50) ($w*0.17) ($w*0.075) $gold
  URectAA $img ($w*0.44) ($h*0.46) ($w*0.12) ($h*0.075) $gold
  URectAA $img ($w*0.30) ($h*0.26) ($w*0.06) ($h*0.10) $goldDim
  URectAA $img ($w*0.64) ($h*0.26) ($w*0.06) ($h*0.10) $goldDim
}
IconDef 'ukr_sci_salvage' {
  # Salvage: a hook/wrench over a crate. Recovering enemy kit is the mechanic.
  param($img, $w, $h)
  IconField $img 0
  URectAA $img ($w*0.26) ($h*0.55) ($w*0.48) ($h*0.26) $goldDim
  URectAA $img ($w*0.26) ($h*0.55) ($w*0.48) ($h*0.055) $gold
  ULine $img ($w*0.34) ($h*0.34) ($w*0.62) ($h*0.20) ($h*0.085) $gold
  UDisc $img ($w*0.68) ($h*0.19) ($w*0.085) $gold
}
IconDef 'ukr_sci_motorpool' {
  # Motor pool: a simplified gear over a road line.
  param($img, $w, $h)
  IconField $img 0
  # 8-tooth gear
  for ($k = 0; $k -lt 8; $k++) {
    $a = $k * [Math]::PI / 4.0
    $x0 = $w*0.5 + [Math]::Cos($a) * $w*0.13
    $y0 = $h*0.40 + [Math]::Sin($a) * $h*0.13
    URectAA $img ($x0 - $w*0.045) ($y0 - $h*0.045) ($w*0.09) ($h*0.09) $gold
  }
  URing $img ($w*0.5) ($h*0.40) ($w*0.17) ($w*0.085) $gold
  # road
  URectAA $img ($w*0.14) ($h*0.76) ($w*0.72) ($h*0.045) $goldDim
  for ($k = 0; $k -lt 3; $k++) { URectAA $img ($w*(0.28 + $k*0.20)) ($h*0.76) ($w*0.075) ($h*0.045) $gold }
}
IconDef 'ukr_sci_fpv' {
  # FPV: quadcopter X with 4 props, as the drone cameo but at icon scale.
  param($img, $w, $h)
  IconField $img 0
  $cx = $w*0.5; $cy = $h*0.48
  ULine $img ($cx-$w*0.22) ($cy-$h*0.20) ($cx+$w*0.22) ($cy+$h*0.20) ($h*0.075) $gold
  ULine $img ($cx+$w*0.22) ($cy-$h*0.20) ($cx-$w*0.22) ($cy+$h*0.20) ($h*0.075) $gold
  UDisc $img $cx $cy ($w*0.085) $white
  foreach ($o in @(@(-0.22,-0.20), @(0.22,-0.20), @(-0.22,0.20), @(0.22,0.20))) {
    URing $img ($cx+$w*$o[0]) ($cy+$h*$o[1]) ($w*0.10) ($w*0.035) $white
  }
  URing $img $cx ($cy+$h*0.19) ($w*0.055) ($w*0.030) $gold
}
IconDef 'ukr_sci_relay' {
  # Relay / repeater: a mast with three concentric signal arcs, drawn as arcs (not rings) so
  # they read as radiation rather than a target.
  param($img, $w, $h)
  IconField $img 0
  # mast and base
  ULine $img ($w*0.50) ($h*0.86) ($w*0.50) ($h*0.42) ($h*0.085) $gold
  ULine $img ($w*0.30) ($h*0.86) ($w*0.70) ($h*0.86) ($h*0.065) $goldDim
  UDisc $img ($w*0.50) ($h*0.40) ($w*0.065) $gold
  # arcs above the mast: draw with ULine along a parametric arc
  foreach ($k in @(1,2,3)) {
    $r = $w * (0.10 + $k * 0.075)
    $prevX = $null; $prevY = $null
    for ($a = -1.05; $a -le 1.05; $a += 0.05) {
      $x0 = $w*0.50 + [Math]::Sin($a) * $r
      $y0 = $h*0.40 - [Math]::Cos($a) * $r
      if ($null -ne $prevX) { ULine $img $prevX $prevY $x0 $y0 ([Math]::Max(1.0,$w*0.045)) $goldDim }
      $prevX = $x0; $prevY = $y0
    }
  }
}
IconDef 'ukr_sci_fibre' {
  # Fibre-optic: a spool, with a cable paying out.
  param($img, $w, $h)
  IconField $img 0
  URing $img ($w*0.40) ($h*0.48) ($w*0.20) ($w*0.10) $gold
  UDisc $img ($w*0.40) ($h*0.48) ($w*0.075) $goldDim
  # the cable, an S-curve to the right edge
  for ($k = 0; $k -le 40; $k++) {
    $t = $k / 40.0
    $x = $w*(0.40 + 0.56*$t)
    $y = $h*(0.48 + 0.26*[Math]::Sin($t * [Math]::PI * 2.0))
    UDisc $img $x $y ([Math]::Max(0.7, $w*0.020)) $white
  }
}
IconDef 'ukr_sci_artillery' {
  # Artillery: a barrel on a trail, elevating. A single gun silhouette.
  param($img, $w, $h)
  IconField $img 0
  ULine $img ($w*0.16) ($h*0.62) ($w*0.82) ($h*0.26) ($h*0.10) $gold
  UDisc $img ($w*0.36) ($h*0.62) ($w*0.11) $goldDim
  ULine $img ($w*0.36) ($h*0.64) ($w*0.22) ($h*0.86) ($h*0.065) $goldDim
  ULine $img ($w*0.36) ($h*0.64) ($w*0.58) ($h*0.84) ($h*0.055) $goldDim
  # muzzle blast ticks
  ULine $img ($w*0.84) ($h*0.24) ($w*0.92) ($h*0.18) ($h*0.045) $white
  ULine $img ($w*0.80) ($h*0.31) ($w*0.90) ($h*0.30) ($h*0.038) $white
}
IconDef 'ukr_sci_spg' {
  # SPG: a tracked chassis with a long barrel - distinct from the towed gun above.
  param($img, $w, $h)
  IconField $img 0
  URectAA $img ($w*0.12) ($h*0.64) ($w*0.62) ($h*0.18) $goldDim
  for ($k = 0; $k -lt 4; $k++) { UDisc $img ($w*(0.20+$k*0.15)) ($h*0.73) ($w*0.055) $fieldBot }
  URectAA $img ($w*0.26) ($h*0.48) ($w*0.26) ($h*0.16) $gold
  ULine $img ($w*0.48) ($h*0.52) ($w*0.94) ($h*0.30) ($h*0.070) $gold
}
IconDef 'ukr_sci_ammo' {
  # Ammunition: three standing cartridges.
  param($img, $w, $h)
  IconField $img 0
  foreach ($k in @(0,1,2)) {
    $x = $w*(0.24 + $k*0.20)
    $hh = $h * (0.44 + ($k % 2) * 0.06)
    $top = $h*0.80 - $hh
    URectAA $img $x $top ($w*0.115) $hh $goldDim
    UPoly $img @($x, ($x+$w*0.115), ($x+$w*0.058)) @($top, $top, ($top - $h*0.10)) $gold
    URectAA $img $x ($h*0.80) ($w*0.115) ($h*0.045) $gold
  }
}
IconDef 'ukr_sci_armour' {
  # Armour: a plate with a strike ricochet.
  param($img, $w, $h)
  IconField $img 0
  UPoly $img @(($w*0.20),($w*0.80),($w*0.74),($w*0.26)) @(($h*0.24),($h*0.24),($h*0.70),($h*0.70)) $gold
  UPoly $img @(($w*0.28),($w*0.72),($w*0.66),($w*0.34)) @(($h*0.32),($h*0.32),($h*0.64),($h*0.64)) $fieldBot
  # incoming round + ricochet
  ULine $img ($w*0.10) ($h*0.10) ($w*0.38) ($h*0.38) ($h*0.055) $white
  ULine $img ($w*0.38) ($h*0.36) ($w*0.60) ($h*0.16) ($h*0.038) $red
}
IconDef 'ukr_sci_ew' {
  # Electronic warfare: a jammer mast with crossed-out signal waves.
  param($img, $w, $h)
  IconField $img 0
  ULine $img ($w*0.5) ($h*0.84) ($w*0.5) ($h*0.40) ($h*0.075) $gold
  foreach ($k in @(1,2)) {
    $r = $w*(0.14 + $k*0.10)
    for ($a = -1.0; $a -le 1.0; $a += 0.05) {
      $x0 = $w*0.5 + [Math]::Sin($a) * $r
      $y0 = $h*0.40 - [Math]::Cos($a) * $r * 0.9
      UDisc $img $x0 $y0 ([Math]::Max(0.6,$w*0.016)) $goldDim
    }
  }
  # the jam: a bold red slash
  ULine $img ($w*0.16) ($h*0.16) ($w*0.84) ($h*0.84) ($h*0.085) $red
}
IconDef 'ukr_sci_counterbattery' {
  # Counter-battery: a radar dish over a target reticle.
  param($img, $w, $h)
  IconField $img 0
  # dish
  UPoly $img @(($w*0.14),($w*0.46),($w*0.52),($w*0.16)) @(($h*0.20),($h*0.20),($h*0.56),($h*0.56)) $gold
  ULine $img ($w*0.34) ($h*0.38) ($w*0.46) ($h*0.72) ($h*0.055) $goldDim
  # reticle
  URing $img ($w*0.70) ($h*0.66) ($w*0.17) ($w*0.038) $white
  ULine $img ($w*0.70) ($h*0.46) ($w*0.70) ($h*0.86) ([Math]::Max(0.8,$h*0.030)) $white
  ULine $img ($w*0.50) ($h*0.66) ($w*0.90) ($h*0.66) ([Math]::Max(0.8,$h*0.030)) $white
}
IconDef 'ukr_sci_repair1' { param($img,$w,$h) IconField $img 0; ULine $img ($w*0.24) ($h*0.78) ($w*0.66) ($h*0.26) ($h*0.11) $gold; URing $img ($w*0.70) ($h*0.22) ($w*0.13) ($w*0.065) $gold; ULine $img ($w*0.20) ($h*0.72) ($w*0.40) ($h*0.74) ($h*0.065) $goldDim }
IconDef 'ukr_sci_repair2' { param($img,$w,$h) IconField $img 0; ULine $img ($w*0.24) ($h*0.78) ($w*0.66) ($h*0.26) ($h*0.11) $gold; URing $img ($w*0.70) ($h*0.22) ($w*0.13) ($w*0.065) $gold; ULine $img ($w*0.20) ($h*0.72) ($w*0.40) ($h*0.74) ($h*0.065) $goldDim; URectAA $img ($w*0.52) ($h*0.50) ($w*0.36) ($h*0.045) $white }
IconDef 'ukr_sci_repair3' { param($img,$w,$h) IconField $img 0; ULine $img ($w*0.24) ($h*0.78) ($w*0.66) ($h*0.26) ($h*0.11) $gold; URing $img ($w*0.70) ($h*0.22) ($w*0.13) ($w*0.065) $gold; ULine $img ($w*0.20) ($h*0.72) ($w*0.40) ($h*0.74) ($h*0.065) $goldDim; URectAA $img ($w*0.50) ($h*0.48) ($w*0.40) ($h*0.045) $white; URectAA $img ($w*0.66) ($h*0.34) ($w*0.045) ($h*0.30) $white }
IconDef 'ukr_sci_himars' {
  # HIMARS: a truck with an elevated rocket pod, 6 tubes visible.
  param($img, $w, $h)
  IconField $img 0
  URectAA $img ($w*0.14) ($h*0.66) ($w*0.72) ($h*0.16) $goldDim
  UDisc $img ($w*0.26) ($h*0.84) ($w*0.075) $gold
  UDisc $img ($w*0.62) ($h*0.84) ($w*0.075) $gold
  URectAA $img ($w*0.34) ($h*0.50) ($w*0.34) ($h*0.18) $gold
  # 6 tubes in a 3x2 grid on the elevated pod
  for ($r = 0; $r -lt 2; $r++) {
    for ($c = 0; $c -lt 3; $c++) {
      URectAA $img ($w*(0.36 + $c*0.085)) ($h*(0.52 - $r*0.075)) ($w*0.055) ($h*0.055) $fieldBot
    }
  }
}
IconDef 'ukr_sci_air' {
  # Air: a fast-jet planform seen from above, nose up. One clean silhouette.
  param($img, $w, $h)
  IconField $img 0
  # fuselage: a narrow spindle, pointed at both ends
  # NOTE: UPoly takes SEPARATE $xs and $ys arrays. Passing one interleaved array silently binds
  # the colour to $ys and draws nothing - that is why this icon first rendered blank.
  UPoly $img @(($w*0.50),($w*0.565),($w*0.545),($w*0.50),($w*0.455),($w*0.435)) `
              @(($h*0.08),($h*0.34),($h*0.70),($h*0.86),($h*0.70),($h*0.34)) $gold
  # swept wings, from mid-fuselage out and back
  UPoly $img @(($w*0.47),($w*0.08),($w*0.12),($w*0.47)) @(($h*0.36),($h*0.62),($h*0.68),($h*0.52)) $goldDim
  UPoly $img @(($w*0.53),($w*0.92),($w*0.88),($w*0.53)) @(($h*0.36),($h*0.62),($h*0.68),($h*0.52)) $goldDim
  # tailplanes
  UPoly $img @(($w*0.48),($w*0.34),($w*0.36),($w*0.48)) @(($h*0.72),($h*0.82),($h*0.86),($h*0.80)) $goldDim
  UPoly $img @(($w*0.52),($w*0.66),($w*0.64),($w*0.52)) @(($h*0.72),($h*0.82),($h*0.86),($h*0.80)) $goldDim
  # cockpit glint
  URectAA $img ($w*0.478) ($h*0.22) ($w*0.044) ($h*0.10) $white
}
IconDef 'ukr_sci_deep2' {
  # Deep strike: a target reticle with an inbound chevron.
  param($img, $w, $h)
  IconField $img 0
  URing $img ($w*0.54) ($h*0.56) ($w*0.22) ($w*0.050) $gold
  ULine $img ($w*0.54) ($h*0.26) ($w*0.54) ($h*0.86) ([Math]::Max(0.9,$h*0.038)) $gold
  ULine $img ($w*0.24) ($h*0.56) ($w*0.84) ($h*0.56) ([Math]::Max(0.9,$h*0.038)) $gold
  UDisc $img ($w*0.54) ($h*0.56) ($w*0.055) $red
  # inbound arrow from upper left
  ULine $img ($w*0.10) ($h*0.10) ($w*0.34) ($h*0.34) ($h*0.055) $white
}
IconDef 'ukr_sci_mobilise' {
  # Mobilise: three figures abreast - the cheapest "many people" pictogram.
  param($img, $w, $h)
  IconField $img 0
  foreach ($k in @(0,1,2)) {
    $x = $w*(0.22 + $k*0.28)
    $sc = if ($k -eq 1) { 1.0 } else { 0.86 }
    UDisc $img $x ($h*(0.34 - (1-$sc)*0.06)) ($w*0.075*$sc) $gold
    UPoly $img @(($x-$w*0.085*$sc),($x+$w*0.085*$sc),($x+$w*0.070*$sc),($x-$w*0.070*$sc)) @(($h*0.44),($h*0.44),($h*0.82),($h*0.82)) $gold
  }
}

# ---- UPGRADES: steel plate field, so upgrades look different from doctrines at a glance
IconDef 'ukr_upg_salvage' { param($img,$w,$h) IconField $img 1; URectAA $img ($w*0.24) ($h*0.54) ($w*0.50) ($h*0.28) $goldDim; URectAA $img ($w*0.24) ($h*0.54) ($w*0.50) ($h*0.06) $gold; ULine $img ($w*0.32) ($h*0.34) ($w*0.60) ($h*0.20) ($h*0.090) $gold; UDisc $img ($w*0.66) ($h*0.19) ($w*0.090) $gold }
IconDef 'ukr_upg_ap' {
  param($img,$w,$h)
  IconField $img 1
  # armour-piercing: a penetrator rod through a plate
  URectAA $img ($w*0.16) ($h*0.42) ($w*0.68) ($h*0.18) $steel
  UPoly $img @(($w*0.84),($w*0.96),($w*0.84)) @(($h*0.42),($h*0.51),($h*0.60)) $gold
  URectAA $img ($w*0.20) ($h*0.48) ($w*0.60) ($h*0.055) $gold
}
IconDef 'ukr_upg_armour' {
  param($img,$w,$h)
  IconField $img 1
  # reactive armour: a plate with a grid of blocks
  URectAA $img ($w*0.18) ($h*0.24) ($w*0.64) ($h*0.52) $steel
  for ($r = 0; $r -lt 3; $r++) {
    for ($c = 0; $c -lt 3; $c++) {
      URectAA $img ($w*(0.22+$c*0.20)) ($h*(0.29+$r*0.155)) ($w*0.16) ($h*0.120) $goldDim
    }
  }
  ULine $img ($w*0.18) ($h*0.24) ($w*0.82) ($h*0.24) ($h*0.045) $gold
}
IconDef 'ukr_upg_cbt' {
  param($img,$w,$h)
  IconField $img 1
  URing $img ($w*0.5) ($h*0.50) ($w*0.26) ($w*0.060) $gold
  ULine $img ($w*0.5) ($h*0.16) ($w*0.5) ($h*0.84) ([Math]::Max(1.0,$h*0.042)) $gold
  ULine $img ($w*0.16) ($h*0.50) ($w*0.84) ($h*0.50) ([Math]::Max(1.0,$h*0.042)) $gold
  URectAA $img ($w*0.44) ($h*0.44) ($w*0.12) ($h*0.12) $red
}
IconDef 'ukr_upg_fibre' {
  param($img,$w,$h)
  IconField $img 1
  URing $img ($w*0.38) ($h*0.46) ($w*0.19) ($w*0.085) $gold
  UDisc $img ($w*0.38) ($h*0.46) ($w*0.070) $goldDim
  for ($k = 0; $k -le 34; $k++) {
    $t = $k/34.0
    UDisc $img ($w*(0.38+0.58*$t)) ($h*(0.46+0.22*[Math]::Sin($t*[Math]::PI*2.0))) ([Math]::Max(0.7,$w*0.020)) $white
  }
  # an "upgraded" chevron
  ULine $img ($w*0.70) ($h*0.16) ($w*0.84) ($h*0.24) ($h*0.045) $gold
  ULine $img ($w*0.84) ($h*0.24) ($w*0.70) ($h*0.32) ($h*0.045) $gold
}
IconDef 'ukr_upg_mig' {
  param($img,$w,$h)
  IconField $img 1
  UPoly $img @(($w*0.50),($w*0.57),($w*0.54),($w*0.50),($w*0.46),($w*0.43)) @(($h*0.10),($h*0.34),($h*0.64),($h*0.58),($h*0.64),($h*0.34)) $gold
  UPoly $img @(($w*0.46),($w*0.12),($w*0.16),($w*0.46)) @(($h*0.42),($h*0.60),($h*0.66),($h*0.54)) $goldDim
  UPoly $img @(($w*0.54),($w*0.88),($w*0.84),($w*0.54)) @(($h*0.42),($h*0.60),($h*0.66),($h*0.54)) $goldDim
  URectAA $img ($w*0.42) ($h*0.72) ($w*0.16) ($h*0.045) $white
}

# ---- ACTIONS
IconDef 'ukr_act_repair' {
  param($img,$w,$h)
  IconField $img 0
  # Open-ended spanner: a shaft with a C-shaped jaw at the top. Unmistakable at 32 px.
  # The earlier version punched a triangle out of the ring in the FIELD colour, which left a
  # black notch on a blue plate - visible in the first icon render.
  $cx = $w*0.52
  ULine $img ($w*0.34) ($h*0.86) ($w*0.52) ($h*0.34) ($h*0.15) $gold
  # head: a thick ring, opened at the top by drawing a field-coloured wedge AFTER the ring
  URing $img $cx ($h*0.26) ($w*0.17) ($w*0.090) $gold
  # jaw opening: fill the top of the ring with the plate colour (matching the gradient)
  for ($y = [int]($h*0.06); $y -lt [int]($h*0.24); $y++) {
    for ($x = [int]($cx - $w*0.10); $x -lt [int]($cx + $w*0.10); $x++) {
      $dx = ($x + 0.5 - $cx) / ($w*0.075)
      if ([Math]::Abs($dx) -lt 1.0) {
        $t = $y / [double][Math]::Max(1,$h-1)
        if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h) {
          $img.Px[$y*$w+$x] = UMix $fieldTop $fieldBot $t
        }
      }
    }
  }
}

# ---- UNIT portraits at icon size (recon drone, FPV)
IconDef 'ukr_unit_recon' {
  # Recon drone: a small fixed-wing UAV planform with a camera ball. Distinct from the
  # quadcopter: this reads as a long-loiter recon aircraft.
  param($img,$w,$h)
  IconField $img 0
  $cy = $h*0.46
  # slim fuselage, nose right (separate x/y arrays - see the note on sci_air)
  UPoly $img @(($w*0.10),($w*0.72),($w*0.90),($w*0.72),($w*0.10)) `
              @(($cy-$h*0.06),($cy-$h*0.09),($cy),($cy+$h*0.09),($cy+$h*0.06)) $gold
  # long straight wing across
  URectAA $img ($w*0.16) ($cy-$h*0.30) ($w*0.56) ($h*0.085) $goldDim
  # tail
  URectAA $img ($w*0.10) ($cy-$h*0.16) ($w*0.075) ($h*0.32) $goldDim
  # camera ball under the nose
  UDisc $img ($w*0.66) ($cy+$h*0.14) ($w*0.085) $white
  UDisc $img ($w*0.66) ($cy+$h*0.14) ($w*0.040) $fieldBot
}
IconDef 'ukr_unit_fpv' {
  param($img,$w,$h)
  IconField $img 0
  $cx=$w*0.5; $cy=$h*0.46
  ULine $img ($cx-$w*0.24) ($cy-$h*0.22) ($cx+$w*0.24) ($cy+$h*0.22) ($h*0.070) $gold
  ULine $img ($cx+$w*0.24) ($cy-$h*0.22) ($cx-$w*0.24) ($cy+$h*0.22) ($h*0.070) $gold
  UDisc $img $cx $cy ($w*0.080) $white
  foreach ($o in @(@(-0.24,-0.22), @(0.24,-0.22), @(-0.24,0.22), @(0.24,0.22))) {
    URing $img ($cx+$w*$o[0]) ($cy+$h*$o[1]) ($w*0.105) ($w*0.032) $white
  }
  URectAA $img ($cx-$w*0.035) ($cy+$h*0.16) ($w*0.070) ($h*0.16) $gold
  URing $img $cx ($cy-$h*0.18) ($w*0.050) ($w*0.026) $white
}

# ------------------------------------------------------------------ render
$imgs = @()
foreach ($ic in $script:icons) {
  $img = UImg $Size $Size 0
  & $ic.Body $img $Size $Size
  $imgs += [pscustomobject]@{ Name = $ic.Name; Img = $img }
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
New-Item -ItemType Directory -Force $PreviewDir | Out-Null

# pack into a sheet: 32x32 cells on a 34px pitch, 12 per row.
# The sheet is padded to 512x512: the engine's image collection loads the 512 size class, and a
# non-power-of-two page is an unnecessary risk for zero gain (empty cells cost only disk).
$perRow = 12
$rows = [int][Math]::Ceiling($imgs.Count / $perRow)
$sheetW = 512
$sheetH = 512
$sheet = UImg $sheetW $sheetH 0
$i = 0
$report = @()
foreach ($e in $imgs) {
  $col = $i % $perRow
  $row = [int][Math]::Floor($i / $perRow)
  $dx = 1 + $col * 34
  $dy = 1 + $row * 34
  for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
      $c = $e.Img.Px[$y*$Size+$x]
      if ((($c -shr 24) -band 0xFF) -eq 0) { continue }
      USet $sheet ($dx+$x) ($dy+$y) $c
    }
  }
  $report += [pscustomobject]@{ Name = $e.Name; X = $dx; Y = $dy }
  $i++
}
$bytes = WriteTga32 (Join-Path $OutDir 'ukr_ui_science_icons.tga') $sheetW $sheetH $sheet.Px
"wrote ukr_ui_science_icons.tga  ${sheetW}x${sheetH}  $bytes bytes  ($($imgs.Count) icons)"

# preview at 6x
$sc = 6
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($sheetW*$sc), [int]($sheetH*$sc))
for ($y = 0; $y -lt $sheetH; $y++) {
  for ($x = 0; $x -lt $sheetW; $x++) {
    $c = $sheet.Px[$y*$sheetW+$x]
    $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
    for ($sy = 0; $sy -lt $sc; $sy++) { for ($sx = 0; $sx -lt $sc; $sx++) { $bmp.SetPixel($x*$sc+$sx, $y*$sc+$sy, $col) } }
  }
}
$bmp.Save((Join-Path $PreviewDir 'ukr_science_icons.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"preview: $PreviewDir\ukr_science_icons.png"

# emit the MappedImage blocks
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('; ---------------------------------------------------------------- science/upgrade icons')
[void]$sb.AppendLine('; 32x32 pictograms for the science + upgrade tree (see UiScienceIcons.ps1 for the design')
[void]$sb.AppendLine('; rationale: one flat glyph per icon, shared stroke weight, faction field).')
[void]$sb.AppendLine("; Packed sheet ukr_ui_science_icons.tga ${sheetW}x${sheetH}, 32x32 cells, 34px pitch.")
[void]$sb.AppendLine('')
foreach ($r in $report) {
  [void]$sb.AppendLine("MappedImage $($r.Name)")
  [void]$sb.AppendLine('  Texture = ukr_ui_science_icons.tga')
  [void]$sb.AppendLine("  TextureWidth = $sheetW")
  [void]$sb.AppendLine("  TextureHeight = $sheetH")
  [void]$sb.AppendLine("  Coords = Left:$($r.X) Top:$($r.Y) Right:$($r.X + 32) Bottom:$($r.Y + 32)")
  [void]$sb.AppendLine('  Status = NONE')
  [void]$sb.AppendLine('End')
  [void]$sb.AppendLine('')
}
$iniOut = 'C:\Users\libby\Default Project\mod\work\ui\science-icons-mappedimages.ini'
[System.IO.File]::WriteAllText($iniOut, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
"wrote $iniOut"
