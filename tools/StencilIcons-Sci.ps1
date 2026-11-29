# StencilIcons-Sci.ps1 - science + upgrade icons in the stencil language.
# Each depicts what buying it actually gets (per the purchase-button repoint):
#   Recon=Leleka  FPV/Bober drones  Artillery=HIMARS  CounterBattery=Shilka  Ammo=crates
#   Armour=caged vehicle  Air=MiG  Territorial=Strilets  EW=Shtab  DeepStrike=Liutyi
#   Salvage=Worker  MotorPool=Technical  Relay/Fibre=Command Post dish
. (Join-Path $PSScriptRoot 'StencilIcons-Build.ps1')

# ---- science -----------------------------------------------------------------
function Draw-Sci-Recon($cv) {
  Draw-ReconDrone $cv
  # science variant: add the scan cone so it is not the plain unit cameo
  S-Poly $cv @(60, 62, 34, 88, 86, 88) '' (Pal 'cross') 1.4
  S-Line $cv 60 62 60 88 (Pal 'cross') 1.0
}

function Draw-Sci-Repair($cv) {
  # worker with a wrench - the repair read
  S-Figure $cv 54 82 54 (Pal 'body2') (Pal 'body5') -Helmet
  S-Rotated $cv 35 84 46 {
    S-Rect $cv 74 42 6 22 (Pal 'steel') (Pal 'ink') 1.4
    S-Circle $cv 77 40 5 '' (Pal 'steel') 2.0
  }.GetNewClosure()
  S-Rect $cv 78 66 16 10 (Pal 'body3') (Pal 'ink') 1.5
}

function Draw-Sci-FPV($cv) { Draw-FPV $cv }

function Draw-Sci-Territorial($cv) {
  # recruiting poster: two candidates presenting themselves at a muster board
  S-Rect $cv 18 22 84 16 (Pal 'body4') (Pal 'ink') 1.7
  S-Poly $cv @(24, 30, 34, 30, 34, 22, 24, 22) (Pal 'steel') '' 0
  S-Poly $cv @(24, 38, 34, 38, 34, 30, 24, 30) (Pal 'yellow') '' 0
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv (44 + $i * 14) 34 (44 + $i * 14) 26 (Pal 'label') 1.2 }
  S-Figure $cv 38 84 46 (Pal 'body2') (Pal 'body5') -Helmet -Pack
  S-Figure $cv 84 84 46 (Pal 'body3') (Pal 'body4') -Helmet -Kneel
  S-Poly $cv @(56, 70, 66, 64, 76, 70, 66, 74) (Pal 'yellow') (Pal 'ink') 1.2
}

function Draw-Sci-Salvage($cv) {
  # hook + chain over a stripped hull
  S-Line $cv 60 22 60 44 (Pal 'body4') 1.8
  S-Circle $cv 60 50 7 '' (Pal 'steel') 2.2
  S-Poly $cv @(52, 52, 68, 52, 66, 60, 54, 60) (Pal 'steel') (Pal 'ink') 1.4
  # wrecked hull
  S-Poly $cv @(20, 74, 100, 74, 92, 84, 28, 84) (Pal 'body5') (Pal 'ink') 1.9
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv (32 + $i * 18) 74 (28 + $i * 18) 84 (Pal 'ink') 1.3 }
  S-Rect $cv 66 66 20 8 (Pal 'red') (Pal 'ink') 1.3
}

function Draw-Sci-MotorPool($cv) {
  # workshop read: hull on jack stands, bonnet up, wheel off on the ground
  S-Poly $cv @(20, 62, 96, 58, 100, 74, 24, 78) (Pal 'body3') (Pal 'ink') 1.9
  S-Poly $cv @(24, 58, 52, 48, 76, 50, 78, 60) (Pal 'body2') (Pal 'ink') 1.6
  # open bonnet
  S-Poly $cv @(26, 56, 54, 40, 58, 46, 32, 58) (Pal 'body4') (Pal 'ink') 1.5
  # jack stands
  S-Line $cv 30 74 24 84 (Pal 'cross') 2.2
  S-Line $cv 46 74 52 84 (Pal 'cross') 2.2
  S-Line $cv 80 70 76 84 (Pal 'cross') 2.2
  # wheel off
  S-Circle $cv 98 80 7 (Pal 'ink') (Pal 'cross') 1.9
  S-Circle $cv 98 80 2.6 (Pal 'body4') '' 0
}

function Draw-Sci-Relay($cv) {
  # three drones daisy-chained with signal arcs
  S-Circle $cv 30 40 3.4 (Pal 'yellow') (Pal 'ink') 1.1
  S-Circle $cv 60 30 3.4 (Pal 'yellow') (Pal 'ink') 1.1
  S-Circle $cv 90 40 3.4 (Pal 'yellow') (Pal 'ink') 1.1
  S-Line $cv 33 40 57 32 (Pal 'cross') 1.4 '3 2.4'
  S-Line $cv 63 32 87 40 (Pal 'cross') 1.4 '3 2.4'
  # ground station
  S-Building $cv 40 64 40 18 (Pal 'body2') (Pal 'body5')
  S-Line $cv 60 64 60 52 (Pal 'body5') 1.5
  S-Circle $cv 60 50 4 (Pal 'steel') '' 0
}

function Draw-Sci-Fibre($cv) {
  # cable spool with a drone at the loose end
  S-Circle $cv 38 58 20 (Pal 'body3') (Pal 'ink') 2.0
  S-Circle $cv 38 58 8 (Pal 'ink') (Pal 'body4') 1.5
  for ($i = 0; $i -lt 6; $i++) {
    $a = $i * 60 * [Math]::PI / 180
    S-Line $cv 38 58 (38 + 17 * [Math]::Cos($a)) (58 + 17 * [Math]::Sin($a)) (Pal 'body5') 1.3
  }
  # cable out to the drone
  S-Path $cv 'M56 64 C 70 70, 76 54, 88 50' '' (Pal 'yellow') 1.8
  S-Circle $cv 92 48 4 (Pal 'yellow') (Pal 'ink') 1.2
  S-Line $cv 88 44 96 52 (Pal 'body5') 1.2
  S-Line $cv 96 44 88 52 (Pal 'body5') 1.2
}

function Draw-Sci-Artillery($cv) {
  # towed howitzer: long barrel, split trail
  S-Wheel $cv 42 72 9
  S-Wheel $cv 62 72 9
  S-Poly $cv @(46, 68, 62, 68, 60, 56, 48, 56) (Pal 'body3') (Pal 'ink') 1.7
  S-Rotated $cv -20 60 54 {
    S-Rect $cv 52 51 48 6 (Pal 'body5') (Pal 'ink') 1.7
  }.GetNewClosure()
  # split trail
  S-Line $cv 46 68 20 84 (Pal 'body4') 3.0
  S-Line $cv 50 70 30 84 (Pal 'body4') 3.0
  S-Circle $cv 100 48 4 (Pal 'body6') (Pal 'ink') 1.2
}

function Draw-Sci-SPG($cv) {
  # tracked SPG: turret and long barrel
  S-Tank $cv 58 58 70 -LongGun
  S-Line $cv 40 44 96 36 (Pal 'body5') 2.6
}

function Draw-Sci-Ammo($cv) {
  # supply crates + two APFSDS rounds
  S-Rect $cv 18 60 34 22 (Pal 'body3') (Pal 'ink') 1.9
  S-Line $cv 18 71 52 71 (Pal 'body5') 1.4
  S-Line $cv 35 60 35 82 (Pal 'body5') 1.4
  S-Rect $cv 56 64 24 18 (Pal 'body4') (Pal 'ink') 1.9
  # two rounds leaning
  S-Rotated $cv -12 92 58 {
    S-Rect $cv 86 30 6 26 (Pal 'steel') (Pal 'ink') 1.3
    S-Poly $cv @(86, 30, 92, 30, 89, 20) (Pal 'yellow') (Pal 'ink') 1.1
  }.GetNewClosure()
  S-Rotated $cv -12 76 60 {
    S-Rect $cv 70 36 6 24 (Pal 'steel') (Pal 'ink') 1.3
    S-Poly $cv @(70, 36, 76, 36, 73, 27) (Pal 'yellow') (Pal 'ink') 1.1
  }.GetNewClosure()
}

function Draw-Sci-Armour($cv) { Draw-ArmourPlantCaged $cv }

function Draw-Sci-EW($cv) {
  # jamming station: mast array + a blocked spectrum trace (not the Shtab van)
  S-Rect $cv 14 58 60 22 (Pal 'body2') (Pal 'ink') 1.9
  S-Wheel $cv 28 82 6
  S-Wheel $cv 62 82 6
  for ($i = 0; $i -lt 3; $i++) {
    $x = 26 + $i * 14
    S-Line $cv $x 58 $x (30 + $i * 5) (Pal 'body5') 1.8
    S-Circle $cv $x (28 + $i * 5) 2.8 (Pal 'steel') '' 0
  }
  # spectrum trace with one band blacked out (the jamming read)
  S-Path $cv 'M80 78 L88 60 L96 74 L104 64 L112 76' '' (Pal 'red') 1.8
  S-Rect $cv 92 56 12 22 (Pal 'ink') '' 0
  S-Line $cv 92 56 92 78 (Pal 'cross') 1.1
  S-Line $cv 104 56 104 78 (Pal 'cross') 1.1
  for ($i = 1; $i -le 2; $i++) { S-Circle $cv 44 44 ($i * 10) '' (Pal 'red') 1.2 }
}

function Draw-Sci-CounterBattery($cv) {
  # radar dish + incoming arc + impact reticle
  S-Circle $cv 44 40 16 '' (Pal 'steel') 2.2
  S-Line $cv 44 40 30 26 (Pal 'steel') 1.6
  S-Poly $cv @(44, 24, 52, 40, 44, 56, 36, 40) (Pal 'body5') (Pal 'ink') 1.5
  # incoming trajectory
  S-Path $cv 'M92 18 Q 78 40, 70 62' '' (Pal 'red') 2.2
  # impact reticle
  S-Circle $cv 66 68 9 '' (Pal 'red') 1.8
  S-Line $cv 66 56 66 62 (Pal 'red') 1.6
  S-Line $cv 66 74 66 80 (Pal 'red') 1.6
  S-Line $cv 54 68 60 68 (Pal 'red') 1.6
  S-Line $cv 72 68 78 68 (Pal 'red') 1.6
}

function Draw-Sci-Repair1($cv) {
  # welding torch on a patch seam: sparks + a repaired joint
  S-Rotated $cv -30 46 52 {
    S-Rect $cv 40 46 10 30 (Pal 'body5') (Pal 'ink') 1.7
    S-Rect $cv 36 42 18 8 (Pal 'steel') (Pal 'ink') 1.4
  }.GetNewClosure()
  # the seam being welded
  S-Line $cv 18 72 100 64 (Pal 'body4') 3.0
  S-Line $cv 18 76 100 68 (Pal 'ink') 1.4
  for ($i = 0; $i -lt 8; $i++) {
    $a = $i * 45 * [Math]::PI / 180
    S-Line $cv (72 + 6 * [Math]::Cos($a)) (62 + 6 * [Math]::Sin($a)) (72 + 13 * [Math]::Cos($a)) (62 + 13 * [Math]::Sin($a)) (Pal 'yellow') 1.5
  }
  S-Line $cv 60 62 72 62 (Pal 'steel') 1.6
}

function Draw-Sci-Repair2($cv) {
  # recovery winch, snatch block, tow hook
  S-Circle $cv 34 50 15 (Pal 'body3') (Pal 'ink') 2.0
  S-Circle $cv 34 50 5 (Pal 'ink') (Pal 'steel') 1.4
  S-Path $cv 'M48 56 C 64 66, 78 44, 96 52' '' (Pal 'yellow') 2.0
  S-Circle $cv 96 52 6 '' (Pal 'steel') 2.0
  S-Poly $cv @(90, 58, 102, 58, 96, 70) (Pal 'steel') (Pal 'ink') 1.5
}

function Draw-Sci-Repair3($cv) {
  # jerrycan feeding a vehicle
  S-Rect $cv 20 44 26 34 (Pal 'body2') (Pal 'ink') 1.9
  S-Rect $cv 26 38 10 6 (Pal 'body4') (Pal 'ink') 1.2
  S-Line $cv 46 52 66 52 (Pal 'body5') 1.5
  # fuel drops
  for ($i = 0; $i -lt 3; $i++) { S-Poly $cv @((62 + $i * 6), (58 + $i * 6), (66 + $i * 6), (58 + $i * 6), (64 + $i * 6), (64 + $i * 6)) (Pal 'yellow') '' 0 }
  # vehicle nose
  S-Poly $cv @(78, 40, 104, 46, 104, 72, 78, 78) (Pal 'body3') (Pal 'ink') 1.8
  S-Wheel $cv 88 78 6
}

function Draw-Sci-Himars($cv) { Draw-HimarsBattery $cv }
function Draw-Sci-Air($cv) { Draw-MiG $cv }
function Draw-Sci-Deep2($cv) {
  # winged strike missile + reticle
  S-Poly $cv @(20, 52, 76, 44, 96, 48, 76, 52, 20, 60) (Pal 'body3') (Pal 'ink') 1.8
  S-Poly $cv @(56, 48, 74, 30, 78, 32, 66, 50) (Pal 'body4') (Pal 'ink') 1.3
  S-Poly $cv @(56, 56, 74, 74, 78, 72, 66, 54) (Pal 'body5') (Pal 'ink') 1.3
  S-Circle $cv 30 76 10 '' (Pal 'red') 1.8
  S-Line $cv 30 64 30 70 (Pal 'red') 1.5
  S-Line $cv 20 76 26 76 (Pal 'red') 1.5
}

function Draw-Sci-Mobilise($cv) {
  # lit recruiting doorway with a queue
  S-Rect $cv 22 34 34 50 (Pal 'body2') (Pal 'ink') 1.9
  S-Rect $cv 28 44 22 40 (Pal 'yellow') (Pal 'ink') 1.5
  for ($i = 0; $i -lt 3; $i++) { S-Figure $cv (70 + $i * 14) 84 (34 - $i * 2) (Pal 'body3') (Pal 'body5') }
}

# ---- upgrades ----------------------------------------------------------------
function Draw-Upg-Salvage($cv) { Draw-Sci-Salvage $cv }
function Draw-Upg-AP($cv) {
  # one sectioned APFSDS round
  S-Rotated $cv -18 60 52 {
    S-Rect $cv 30 46 56 10 (Pal 'steel') (Pal 'ink') 1.8
    S-Poly $cv @(86, 46, 96, 51, 86, 56) (Pal 'yellow') (Pal 'ink') 1.4
    # section hatching
    for ($i = 0; $i -lt 4; $i++) { S-Line $cv (40 + $i * 10) 46 (40 + $i * 10) 56 (Pal 'body5') 1.2 }
  }.GetNewClosure()
  S-Circle $cv 40 70 9 (Pal 'body3') (Pal 'ink') 1.8
  S-Circle $cv 40 70 4 (Pal 'red') '' 0
}
function Draw-Upg-Armour($cv) {
  # plate with THREE ERA bricks, one missing (the upgrade is the brick kit)
  S-Poly $cv @(20, 34, 100, 34, 96, 72, 24, 72) (Pal 'body3') (Pal 'ink') 2.0
  for ($r = 0; $r -lt 2; $r++) {
    for ($c = 0; $c -lt 2; $c++) {
      if ($r -eq 1 -and $c -eq 1) { continue }
      S-Rect $cv (32 + $c * 30) (40 + $r * 16) 26 12 (Pal 'body5') (Pal 'ink') 1.6
      S-Line $cv (34 + $c * 30) (44 + $r * 16) (54 + $c * 30) (44 + $r * 16) (Pal 'body4') 1.1
    }
  }
  # the missing brick's dashed slot
  S-Rect $cv 62 56 26 12 '' (Pal 'red') 1.4
  S-Line $cv 62 62 88 62 (Pal 'red') 1.0 '2 2'
}
function Draw-Upg-CBT($cv) { Draw-Sci-CounterBattery $cv }
function Draw-Upg-Fibre($cv) { Draw-Sci-Fibre $cv }
function Draw-Upg-MiG($cv) {
  Draw-MiG $cv
  # armour plating on the fuselage
  S-Rect $cv 52 44 20 5 (Pal 'steel') (Pal 'ink') 1.2
}

# ---- winter coats / roof cages / net & paint / vehicle cages ----------------
function Draw-Upg2-Coats($cv) {
  # worker close-up: parka, hood up, quilted body, yellow trim
  S-Circle $cv 60 34 18 (Pal 'body2') (Pal 'ink') 2.0          # hood
  S-Circle $cv 60 36 11 (Pal 'body4') (Pal 'ink') 1.5          # face opening
  S-Poly $cv @(30, 84, 38, 54, 60, 46, 82, 54, 90, 84) (Pal 'body3') (Pal 'ink') 2.0
  # quilting
  for ($i = 0; $i -lt 3; $i++) { S-Line $cv 36 (58 + $i * 8) 84 (58 + $i * 8) (Pal 'body4') 1.2 }
  # yellow trim
  S-Line $cv 40 56 80 56 (Pal 'yellow') 2.0
  S-Line $cv 44 84 76 84 (Pal 'yellow') 1.6
}
function Draw-Upg2-RoofCages($cv) {
  # the UPGRADE read: a heavy welded cage roof as the subject, sandbags under it
  for ($i = 0; $i -lt 5; $i++) {
    $x = 22 + $i * 19
    S-Line $cv $x 74 ($x + 5) 30 (Pal 'steel') 2.4
  }
  for ($i = 0; $i -lt 4; $i++) {
    S-Line $cv 18 (34 + $i * 13) 104 (28 + $i * 13) (Pal 'steel') 2.2
  }
  S-Rect $cv 18 74 88 8 (Pal 'body4') (Pal 'ink') 1.7
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (26 + $i * 17) 84 6 (Pal 'body3') (Pal 'ink') 1.3 }
  S-Rect $cv 44 58 10 6 (Pal 'yellow') '' 0
}
function Draw-Upg2-NetPaint($cv) {
  # draped camo net over a treeline + paint splotches
  S-Poly $cv @(14, 70, 34, 40, 60, 34, 88, 42, 106, 70) (Pal 'body3') (Pal 'ink') 2.0
  for ($i = 0; $i -lt 10; $i++) {
    $x = 22 + ($i % 5) * 18; $y = 48 + [int]($i / 5) * 12
    S-Circle $cv $x $y 4 (Pal 'body5') '' 0
  }
  # net mesh
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv (20 + $i * 22) 44 (26 + $i * 22) 70 (Pal 'body4') 1.1 }
  # paint pot
  S-Rect $cv 86 74 14 10 (Pal 'yellow') (Pal 'ink') 1.4
}
function Draw-Upg2-VehicleCages($cv) {
  # the upgrade, not the vehicle: a cage FRAME drawn large with a hull corner beneath it
  S-Poly $cv @(16, 72, 104, 72, 96, 84, 24, 84) (Pal 'body5') (Pal 'ink') 1.8
  # cage: heavy grid, the subject
  for ($i = 0; $i -lt 5; $i++) {
    $x = 20 + $i * 20
    S-Line $cv $x 78 ($x + 6) 34 (Pal 'steel') 2.2
  }
  for ($i = 0; $i -lt 3; $i++) {
    S-Line $cv 18 (38 + $i * 16) 104 (32 + $i * 18) (Pal 'steel') 2.0
  }
  # mounted on a visible turret corner
  S-Poly $cv @(46, 66, 74, 62, 80, 72, 52, 76) (Pal 'body3') (Pal 'ink') 1.7
  S-Rect $cv 56 60 6 4 (Pal 'yellow') '' 0
}

# ---- unit cameos that are not science ---------------------------------------
function Draw-Unit-Recon($cv) { Draw-ReconDrone $cv }
function Draw-Unit-FPV($cv) { Draw-FPV $cv }
function Draw-Act-Repair($cv) {
  # oversized wrench with a spark at the jaw
  S-Rotated $cv 30 60 48 {
    S-Rect $cv 54 44 10 44 (Pal 'steel') (Pal 'ink') 1.8
    S-Circle $cv 59 40 9 '' (Pal 'steel') 2.6
    S-Poly $cv @(52, 32, 59, 44, 66, 32) (Pal 'bg') '' 0
  }.GetNewClosure()
  for ($i = 0; $i -lt 4; $i++) {
    $a = $i * 90 * [Math]::PI / 180
    S-Line $cv (80 + 6 * [Math]::Cos($a)) (32 + 6 * [Math]::Sin($a)) (80 + 14 * [Math]::Cos($a)) (32 + 14 * [Math]::Sin($a)) (Pal 'yellow') 1.8
  }
}
