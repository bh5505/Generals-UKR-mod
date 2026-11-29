# StencilIcons-More.ps1 - the remaining build-button / support icons (the 23 cells the packer
# reported as undrawn), in the same stencil language.
. (Join-Path $PSScriptRoot 'StencilIcons-Sci.ps1')

# ---- artillery / barrage ----------------------------------------------------
function Draw-ArtilleryBarrage($cv) {
  # falling shells + impact bursts on the horizon
  for ($i = 0; $i -lt 3; $i++) {
    $x = 30 + $i * 26
    S-Rotated $cv -20 $x 40 {
      S-Rect $cv ($x - 3) (30 + $i * 4) 6 20 (Pal 'steel') (Pal 'ink') 1.3
      S-Poly $cv @(($x - 3), (30 + $i * 4), ($x + 3), (30 + $i * 4), $x, (20 + $i * 4)) (Pal 'yellow') (Pal 'ink') 1.1
    }.GetNewClosure()
  }
  S-Poly $cv @(10, 80, 110, 76, 100, 86, 20, 88) (Pal 'body4') (Pal 'ink') 1.7
  for ($i = 0; $i -lt 3; $i++) {
    $bx = 26 + $i * 28
    S-Circle $cv $bx 72 7 (Pal 'red') (Pal 'ink') 1.4
    for ($k = 0; $k -lt 5; $k++) {
      $a = $k * 72 * [Math]::PI / 180
      S-Line $cv ($bx + 8 * [Math]::Cos($a)) (72 + 8 * [Math]::Sin($a)) ($bx + 14 * [Math]::Cos($a)) (72 + 14 * [Math]::Sin($a)) (Pal 'yellow') 1.6
    }
  }
}

function Draw-BattleDrone($cv) {
  # armed strike quad: 4 missile rails under a boxy frame, red warheads (no sensor gimbal)
  S-Rect $cv 44 38 32 20 (Pal 'body3') (Pal 'ink') 1.9
  S-Rect $cv 50 42 20 10 (Pal 'yellow') (Pal 'ink') 1.3
  foreach ($q in @(@(30, 32), @(90, 32), @(30, 64), @(90, 64))) {
    S-Line $cv 60 48 $q[0] $q[1] (Pal 'body5') 2.8
    S-Rect $cv ($q[0] - 7) ($q[1] - 5) 14 10 (Pal 'body2') (Pal 'ink') 1.5
    S-Circle $cv $q[0] $q[1] 8 '' (Pal 'cross') 1.3 '3 2.2'
  }
  # missile rails + warheads
  for ($i = 0; $i -lt 2; $i++) {
    S-Rect $cv (38 + $i * 34) 60 12 6 (Pal 'body5') (Pal 'ink') 1.3
    S-Poly $cv @((38 + $i * 34), 60, (50 + $i * 34), 60, (44 + $i * 34), 54) (Pal 'red') (Pal 'ink') 1.1
  }
}

function Draw-ScoutDrone($cv) {
  # small recon drone, single sensor ball
  foreach ($q in @(@(40, 36), @(80, 36), @(40, 60), @(80, 60))) {
    S-Line $cv 60 48 $q[0] $q[1] (Pal 'body5') 2.6
    S-Rect $cv ($q[0] - 8) ($q[1] - 5) 16 10 (Pal 'body2') (Pal 'ink') 1.4
    S-Circle $cv $q[0] $q[1] 7 '' (Pal 'cross') 1.4 '3 2.2'
  }
  S-Circle $cv 60 48 8 (Pal 'body3') (Pal 'ink') 1.7
  S-Circle $cv 60 48 4 (Pal 'steel') (Pal 'ink') 1.3
}

function Draw-Gunship($cv) {
  # attack helicopter, side profile
  S-Poly $cv @(24, 44, 78, 42, 92, 48, 78, 54, 24, 54, 18, 49) (Pal 'body3') (Pal 'ink') 1.9
  S-Poly $cv @(78, 44, 96, 46, 96, 52, 78, 52) (Pal 'body4') (Pal 'ink') 1.5
  # rotor
  S-Line $cv 22 30 100 30 (Pal 'body5') 2.4
  S-Line $cv 58 30 58 44 (Pal 'body5') 2.0
  # tail rotor
  S-Circle $cv 22 44 7 '' (Pal 'cross') 1.5 '3 2.2'
  # weapon pods
  S-Rect $cv 40 54 16 6 (Pal 'body5') (Pal 'ink') 1.3
  S-Rect $cv 62 54 16 6 (Pal 'body5') (Pal 'ink') 1.3
  S-Wheel $cv 44 62 4
  S-Wheel $cv 74 62 4
}

function Draw-BlackLotus($cv) {
  # the enemy hero read: long coat, twin pistols, high collar
  S-Figure $cv 60 84 58 (Pal 'body6') (Pal 'body6') -Kneel
  # coat tails
  S-Poly $cv @(38, 84, 30, 66, 46, 62, 52, 84) (Pal 'body5') (Pal 'ink') 1.4
  S-Poly $cv @(82, 84, 90, 66, 74, 62, 68, 84) (Pal 'body5') (Pal 'ink') 1.4
  # twin pistols
  S-Line $cv 46 56 34 48 (Pal 'body5') 2.6
  S-Line $cv 74 56 86 48 (Pal 'body5') 2.6
  S-Rect $cv 28 44 8 5 (Pal 'steel') (Pal 'ink') 1.1
  S-Rect $cv 84 44 8 5 (Pal 'steel') (Pal 'ink') 1.1
  # high collar
  S-Poly $cv @(46, 32, 54, 26, 66, 26, 74, 32, 66, 30, 54, 30) (Pal 'body3') (Pal 'ink') 1.3
  S-Rect $cv 52 58 16 4 (Pal 'red') '' 0
}

function Draw-InfernoCannon($cv) {
  # flame-projector emplacement
  S-Poly $cv @(22, 74, 98, 74, 90, 84, 30, 84) (Pal 'body5') (Pal 'ink') 1.8
  S-Rect $cv 44 44 32 26 (Pal 'body2') (Pal 'ink') 1.9
  S-Rotated $cv -12 78 48 {
    S-Rect $cv 74 44 28 8 (Pal 'body5') (Pal 'ink') 1.7
  }.GetNewClosure()
  # flame
  S-Poly $cv @(104, 44, 116, 40, 110, 48, 116, 54, 104, 50) (Pal 'red') (Pal 'ink') 1.2
  S-Poly $cv @(104, 46, 111, 44, 107, 48, 111, 51, 104, 49) (Pal 'yellow') '' 0
}

function Draw-APShells($cv) {
  # three APFSDS rounds in a rack
  for ($i = 0; $i -lt 3; $i++) {
    $x = 30 + $i * 26
    S-Rect $cv ($x - 4) 44 8 30 (Pal 'steel') (Pal 'ink') 1.4
    S-Poly $cv @(($x - 4), 44, ($x + 4), 44, $x, 34) (Pal 'yellow') (Pal 'ink') 1.2
    S-Circle $cv $x 74 4 (Pal 'body4') (Pal 'ink') 1.1
  }
  S-Rect $cv 20 72 76 6 (Pal 'body5') (Pal 'ink') 1.3
}

function Draw-CompositeArmor($cv) {
  # exploded STACK read: three plates lifted vertically apart with tie rods,
  # a tall narrow column - clearly not the flat ERA-brick plate
  S-Poly $cv @(36, 24, 84, 20, 90, 32, 42, 36) (Pal 'body3') (Pal 'ink') 1.9
  S-Poly $cv @(35, 42, 83, 38, 89, 50, 41, 54) (Pal 'body4') (Pal 'ink') 1.9
  S-Poly $cv @(34, 60, 82, 56, 88, 68, 40, 72) (Pal 'body5') (Pal 'ink') 1.9
  foreach ($x in @(48, 63, 78)) { S-Line $cv $x 22 $x 74 (Pal 'steel') 2.0 }
  S-Circle $cv 63 46 5 (Pal 'steel') (Pal 'ink') 1.3
  S-Rect $cv 44 28 8 3 (Pal 'yellow') '' 0
}

function Draw-EMP($cv) {
  # pulse rings from an emitter
  S-Circle $cv 56 56 9 (Pal 'steel') (Pal 'ink') 1.8
  S-Circle $cv 56 56 3 (Pal 'yellow') '' 0
  for ($i = 1; $i -le 3; $i++) {
    $r = 9 + $i * 11
    S-Circle $cv 56 56 $r '' (Pal 'red') 1.6
  }
  S-Line $cv 56 30 56 18 (Pal 'body5') 1.6
}

function Draw-Ambush($cv) {
  # sandbagged fighting position with a rifle
  S-Poly $cv @(16, 78, 100, 78, 92, 88, 24, 88) (Pal 'body4') (Pal 'ink') 1.7
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (26 + $i * 17) 72 8 (Pal 'body3') (Pal 'ink') 1.4 }
  S-Line $cv 34 52 92 40 (Pal 'body5') 2.4
  S-Line $cv 56 46 56 58 (Pal 'body5') 1.6
  S-Poly $cv @(80, 24, 92, 18, 100, 24, 88, 30) (Pal 'yellow') (Pal 'ink') 1.2
}

function Draw-HideBomb($cv) {
  # truck with a concealed charge (the decoy read)
  S-Truck $cv 54 60 70 -Box
  S-Rect $cv 76 34 22 22 (Pal 'body3') (Pal 'ink') 1.8
  S-Circle $cv 87 45 6 '' (Pal 'red') 1.6 '3 2.2'
  S-Line $cv 87 39 87 33 (Pal 'body5') 1.4
}

function Draw-JunkRepair($cv) {
  # welded plate over a damaged hull
  S-Poly $cv @(16, 56, 104, 56, 96, 84, 24, 84) (Pal 'body5') (Pal 'ink') 1.9
  S-Poly $cv @(30, 40, 92, 36, 96, 60, 26, 62) (Pal 'body3') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (34 + $i * 14) 44 1.8 (Pal 'cross') '' 0 }
  for ($i = 0; $i -lt 3; $i++) { S-Line $cv (40 + $i * 18) 40 (36 + $i * 18) 62 (Pal 'ink') 1.4 }
}

function Draw-MigArmor($cv) {
  # the upgrade read: armoured pods bolted under the wing, seen from below-front
  S-Poly $cv @(14, 54, 78, 44, 100, 50, 86, 66, 20, 68) (Pal 'body3') (Pal 'ink') 1.9
  S-Poly $cv @(50, 46, 70, 18, 76, 20, 62, 48) (Pal 'body4') (Pal 'ink') 1.4
  S-Poly $cv @(50, 66, 70, 92, 76, 90, 62, 64) (Pal 'body5') (Pal 'ink') 1.4
  # armour pods under each wing
  S-Ellipse $cv 40 52 12 7 (Pal 'steel') (Pal 'ink') 1.5
  S-Ellipse $cv 40 62 12 7 (Pal 'steel') (Pal 'ink') 1.5
  S-Rect $cv 84 48 12 6 (Pal 'red') (Pal 'ink') 1.2
  for ($i = 0; $i -lt 3; $i++) { S-Circle $cv (34 + $i * 6) 52 1.3 (Pal 'ink') '' 0 }
}

function Draw-RadarVanScan($cv) {
  # the SCAN: a mast-mounted rotating array with a sweep wedge (no vehicle)
  S-Line $cv 58 92 58 46 (Pal 'body5') 3.0
  S-Poly $cv @(58, 92, 38, 92, 78, 92) (Pal 'body4') (Pal 'ink') 1.7
  # the array: a vertical bar of dipoles
  S-Rect $cv 48 20 20 26 (Pal 'body3') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv 52 (24 + $i * 6) 64 (24 + $i * 6) (Pal 'steel') 1.5 }
  # sweep wedge
  S-Poly $cv @(58, 44, 96, 18, 104, 30, 70, 50) (Pal 'yellow') '' 0
  for ($i = 1; $i -le 2; $i++) { S-Circle $cv 58 44 ($i * 22) '' (Pal 'cross') 1.2 }
}

function Draw-RepairIcon($cv) {
  # wrench + gear
  S-Rotated $cv 28 56 50 {
    S-Rect $cv 50 46 10 42 (Pal 'steel') (Pal 'ink') 1.8
    S-Circle $cv 55 42 9 '' (Pal 'steel') 2.6
  }.GetNewClosure()
  S-Circle $cv 86 68 13 (Pal 'body3') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 6; $i++) {
    $a = $i * 60 * [Math]::PI / 180
    S-Rect $cv (86 + 13 * [Math]::Cos($a) - 2) (68 + 13 * [Math]::Sin($a) - 2) 4 4 (Pal 'body4') (Pal 'ink') 1.0
  }
  S-Circle $cv 86 68 5 (Pal 'bg') (Pal 'ink') 1.3
}

function Draw-ScudStorm($cv) {
  # three upright missiles on a base
  S-Poly $cv @(14, 82, 106, 82, 96, 88, 24, 88) (Pal 'body5') (Pal 'ink') 1.7
  foreach ($x in @(34, 60, 86)) {
    S-Rect $cv ($x - 6) 40 12 42 (Pal 'body3') (Pal 'ink') 1.8
    S-Poly $cv @(($x - 6), 40, ($x + 6), 40, $x, 24) (Pal 'red') (Pal 'ink') 1.4
    S-Line $cv ($x - 8) 62 ($x + 8) 62 (Pal 'body5') 1.2
  }
}

function Draw-SpySat($cv) {
  # satellite with solar panels
  S-Rect $cv 48 40 24 16 (Pal 'body3') (Pal 'ink') 1.8
  S-Rect $cv 16 42 26 12 (Pal 'steel') (Pal 'ink') 1.4
  S-Rect $cv 78 42 26 12 (Pal 'steel') (Pal 'ink') 1.4
  for ($i = 0; $i -lt 3; $i++) {
    S-Line $cv (20 + $i * 8) 42 (20 + $i * 8) 54 (Pal 'body5') 1.1
    S-Line $cv (82 + $i * 8) 42 (82 + $i * 8) 54 (Pal 'body5') 1.1
  }
  S-Circle $cv 60 64 7 '' (Pal 'cross') 1.6
  S-Line $cv 60 56 60 48 (Pal 'body5') 1.4
}

function Draw-GPS01($cv) {
  # hand terminal showing a jammed map
  S-Rect $cv 30 26 44 50 (Pal 'body2') (Pal 'ink') 1.9
  S-Rect $cv 36 34 32 30 (Pal 'body6') (Pal 'ink') 1.4
  S-Path $cv 'M38 50 L48 42 L58 50 L66 44' '' (Pal 'red') 1.8
  for ($i = 0; $i -lt 3; $i++) { S-Line $cv (40 + $i * 8) 60 (44 + $i * 8) 60 (Pal 'steel') 1.4 }
  S-Line $cv 84 30 84 20 (Pal 'body5') 1.4
  S-Circle $cv 84 18 3 (Pal 'yellow') '' 0
}

function Draw-JarmenKell($cv) {
  # hero marksman: figure + long rifle + scope glint
  S-Figure $cv 58 82 58 (Pal 'body3') (Pal 'body5') -Helmet
  S-Line $cv 40 44 100 26 (Pal 'body5') 2.2
  S-Rect $cv 60 34 12 4 (Pal 'body4') (Pal 'ink') 1.1
  S-Circle $cv 100 26 3 (Pal 'steel') '' 0
  S-Poly $cv @(46, 30, 54, 24, 62, 30, 54, 34) (Pal 'yellow') (Pal 'ink') 1.2
}

function Draw-RadarUpgrade($cv) {
  # dish array on a mast
  S-Line $cv 60 84 60 44 (Pal 'body5') 2.2
  S-Poly $cv @(60, 84, 44, 88, 76, 88) (Pal 'body4') (Pal 'ink') 1.6
  S-Circle $cv 60 40 16 '' (Pal 'steel') 2.4
  S-Line $cv 60 40 46 28 (Pal 'steel') 1.8
  S-Circle $cv 46 27 3 (Pal 'yellow') '' 0
  for ($i = 1; $i -le 2; $i++) { S-Circle $cv 60 40 (16 + $i * 9) '' (Pal 'cross') 1.2 }
}
