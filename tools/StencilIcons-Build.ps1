# StencilIcons-Build.ps1 - draw every identity in the stencil language.
# Each function takes an open canvas and draws the subject; the registry at the bottom maps
# MappedImage cell names to the drawing function so the packer can iterate.

. (Join-Path $PSScriptRoot 'StencilIcons.ps1')

# ---- buildings -------------------------------------------------------------
function Draw-CommandPost($cv) {
  S-Building $cv 30 44 60 34 (Pal 'body2') (Pal 'body5') -Dome -Flag
  # courtyard platform + tryzub mark (the faction read at a glance)
  S-Poly $cv @(20, 78, 100, 78, 92, 84, 28, 84) (Pal 'body4') (Pal 'ink') 1.5
  S-Poly $cv @(58, 80, 60, 86, 62, 80, 66, 80, 62, 78, 60, 74, 58, 78, 54, 80) (Pal 'yellow') '' 0
  # side annexes
  S-Rect $cv 14 60 14 18 (Pal 'body4') (Pal 'ink') 1.7
  S-Rect $cv 92 60 14 18 (Pal 'body4') (Pal 'ink') 1.7
}

function Draw-Barracks($cv) {
  S-Building $cv 26 46 68 32 (Pal 'body2') (Pal 'body5') -Flag
  # courtyard chequer (blue/yellow) - the Kazarma read
  for ($i = 0; $i -lt 6; $i++) {
    $c = if ($i % 2 -eq 0) { Pal 'steel' } else { Pal 'yellow' }
    S-Rect $cv (30 + $i * 10) 79 10 4 $c (Pal 'ink') 1.0
  }
  # flag pole
  S-Line $cv 88 46 88 26 (Pal 'body5') 1.6
  S-Poly $cv @(88, 26, 100, 29, 88, 33) (Pal 'yellow') (Pal 'ink') 1.2
}

function Draw-ArmourPlant($cv) {
  # industrial hall with a gantry crane - the Arms Dealer silhouette
  S-Rect $cv 18 52 72 26 (Pal 'body2') (Pal 'ink') 1.9
  S-Poly $cv @(18, 52, 32, 38, 76, 38, 90, 52) (Pal 'body5') (Pal 'ink') 1.9
  S-Rect $cv 28 62 20 16 (Pal 'body6') (Pal 'ink') 1.4
  S-Rect $cv 60 62 20 16 (Pal 'body6') (Pal 'ink') 1.4
  # crane rail + hook
  S-Line $cv 24 44 84 44 (Pal 'body3') 2.0
  S-Line $cv 54 44 54 56 (Pal 'body3') 1.5
  S-Circle $cv 54 58 3 '' (Pal 'cross') 1.4
}

function Draw-AidDepot($cv) {
  S-Building $cv 24 48 70 30 (Pal 'body2') (Pal 'body5')
  # the big yellow roller door
  S-Rect $cv 44 58 30 20 (Pal 'yellow') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv 44 (62 + $i * 4) 74 (62 + $i * 4) (Pal 'ink') 1.0 }
  # crates
  S-Rect $cv 20 70 12 10 (Pal 'body4') (Pal 'ink') 1.5
  S-Rect $cv 88 68 14 12 (Pal 'body3') (Pal 'ink') 1.5
}

function Draw-VolunteerCentre($cv) {
  # black market: low wide hall with an awning
  S-Rect $cv 20 56 76 24 (Pal 'body2') (Pal 'ink') 1.9
  S-Poly $cv @(14, 56, 26, 46, 90, 46, 102, 56) (Pal 'body5') (Pal 'ink') 1.9
  # awning stripes
  for ($i = 0; $i -lt 5; $i++) {
    S-Poly $cv @((24 + $i * 16), 56, (32 + $i * 16), 56, (28 + $i * 16), 50, (20 + $i * 16), 50) (Pal 'body3') '' 0
  }
  S-Rect $cv 40 64 18 16 (Pal 'body6') (Pal 'ink') 1.5
  S-Rect $cv 68 64 18 16 (Pal 'body6') (Pal 'ink') 1.5
}

function Draw-OfficersHouse($cv) {
  # palace: two storeys, columns, dome
  S-Rect $cv 26 46 68 32 (Pal 'body2') (Pal 'ink') 1.9
  S-Poly $cv @(20, 46, 32, 34, 88, 34, 100, 46) (Pal 'body5') (Pal 'ink') 1.9
  S-Circle $cv 60 40 7 (Pal 'body3') (Pal 'ink') 1.6
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv (38 + $i * 15) 60 (38 + $i * 15) 74 (Pal 'body4') 3.0 }
  S-Rect $cv 54 62 12 16 (Pal 'yellow') (Pal 'ink') 1.5
}

function Draw-TunnelNetwork($cv) {
  # tan pad with two tunnel mouths
  S-Poly $cv @(14, 74, 34, 56, 92, 56, 104, 74) (Pal 'body2') (Pal 'ink') 1.9
  S-Circle $cv 42 68 10 (Pal 'ink') (Pal 'body4') 2.0
  S-Circle $cv 76 66 8 (Pal 'ink') (Pal 'body4') 2.0
  S-Rect $cv 26 76 68 5 (Pal 'body4') (Pal 'ink') 1.3
}

function Draw-Airfield($cv) {
  # apron + control tower + runway marks
  S-Rect $cv 12 66 96 14 (Pal 'body4') (Pal 'ink') 1.7
  for ($i = 0; $i -lt 4; $i++) { S-Rect $cv (22 + $i * 24) 71 10 3 (Pal 'label') '' 0 }
  # tower
  S-Rect $cv 66 40 16 26 (Pal 'body2') (Pal 'ink') 1.8
  S-Rect $cv 61 34 26 9 (Pal 'body3') (Pal 'ink') 1.7
  S-Line $cv 74 34 74 24 (Pal 'body5') 1.4
}

function Draw-PatriotBattery($cv) {
  # four tilted canisters on a trailer (direct descendant of the reference SVG)
  foreach ($cfg in @(
    @(38, 40, -38, 'body2'), @(52, 34, -38, 'body3'),
    @(38, 62, -38, 'body3'), @(52, 56, -38, 'body2')
  )) {
    S-Rotated $cv $cfg[2] $cfg[0] $cfg[1] {
      S-Rect $cv ($cfg[0] - 12) ($cfg[1] - 5) 24 10 (Pal $cfg[3]) (Pal 'ink') 1.8
      S-Ellipse $cv ($cfg[0] + 12) $cfg[1] 3.2 4.6 (Pal 'body6') (Pal 'ink') 1.2
    }.GetNewClosure()
  }
  S-Rect $cv 38 56 24 14 (Pal 'body5') (Pal 'ink') 1.7
  S-Poly $cv @(26, 70, 74, 70, 80, 78, 20, 78) (Pal 'body4') (Pal 'ink') 1.7
  S-Wheel $cv 32 78 5
  S-Wheel $cv 68 78 5
  # radar arc
  S-Circle $cv 92 44 8 '' (Pal 'steel') 2.0
  S-Circle $cv 92 44 2 (Pal 'steel') '' 0
}

function Draw-HimarsBattery($cv) {
  # the static battery: a revetted emplacement, two pods, sandbag wall (not a truck)
  S-Poly $cv @(12, 74, 108, 70, 100, 86, 20, 88) (Pal 'body4') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 6; $i++) { S-Circle $cv (20 + $i * 15) 80 6 (Pal 'body3') (Pal 'ink') 1.3 }
  # two launch pods on pedestals
  foreach ($px in @(40, 78)) {
    S-Rect $cv ($px - 6) 56 12 20 (Pal 'body5') (Pal 'ink') 1.6
    S-Rotated $cv -18 $px 50 {
      S-Rect $cv ($px - 20) 44 40 12 (Pal 'body3') (Pal 'ink') 1.8
      for ($i = 0; $i -lt 3; $i++) { S-Rect $cv ($px - 15 + $i * 12) 46 8 5 (Pal 'body6') (Pal 'ink') 1.0 }
    }.GetNewClosure()
  }
  S-Circle $cv 59 62 5 (Pal 'steel') (Pal 'ink') 1.4
  S-Rect $cv 30 88 60 4 (Pal 'yellow') '' 0
}

function Draw-IglaPost($cv) {
  # pad + pedestal + tube on a shoulder mount
  S-Poly $cv @(22, 76, 38, 62, 82, 62, 98, 76) (Pal 'body2') (Pal 'ink') 1.8
  S-Rect $cv 54 50 14 14 (Pal 'body4') (Pal 'ink') 1.7
  S-Rotated $cv -28 61 52 {
    S-Rect $cv 46 48 30 8 (Pal 'body3') (Pal 'ink') 1.7
    S-Circle $cv 76 52 3.2 (Pal 'body6') (Pal 'ink') 1.1
  }.GetNewClosure()
  S-Line $cv 61 50 61 42 (Pal 'body5') 1.4
}

function Draw-ControlledMine($cv) {
  # buried mine: dome + pressure plate + antenna/detonator - never a grass tile
  S-Circle $cv 60 66 20 (Pal 'body2') (Pal 'ink') 2.0
  S-Circle $cv 60 66 13 (Pal 'body4') (Pal 'ink') 1.5
  S-Circle $cv 60 66 5 (Pal 'yellow') (Pal 'ink') 1.2
  # pressure plate ring
  for ($i = 0; $i -lt 6; $i++) {
    $a = $i * 60 * [Math]::PI / 180
    S-Circle $cv (60 + 17 * [Math]::Cos($a)) (66 + 17 * [Math]::Sin($a)) 2.0 (Pal 'red') '' 0
  }
  # antenna + detonator box
  S-Line $cv 82 56 82 30 (Pal 'body5') 1.6
  S-Circle $cv 82 29 2.6 (Pal 'red') (Pal 'ink') 1.0
  S-Rect $cv 30 40 14 14 (Pal 'body3') (Pal 'ink') 1.6
  S-Line $cv 37 40 37 34 (Pal 'body5') 1.4
}

function Draw-RebuildSite($cv) {
  # the hole + a small bunker + rubble
  S-Ellipse $cv 60 70 34 12 (Pal 'ink') (Pal 'cross') 2.0
  S-Ellipse $cv 60 70 24 8 (Pal 'body6') (Pal 'ink') 1.3
  S-Building $cv 40 44 34 22 (Pal 'body2') (Pal 'body5')
  S-Rect $cv 20 76 12 6 (Pal 'body4') (Pal 'ink') 1.2
  S-Rect $cv 88 74 10 8 (Pal 'body3') (Pal 'ink') 1.2
}

function Draw-ArmourPlantCaged($cv) {
  # the caged-vehicle read for the "armour" science: a tank under a slat cage
  S-Tank $cv 58 56 58 -Cage
  # extra cage frame over the whole hull
  S-Line $cv 26 34 26 52 (Pal 'cross') 1.4
  S-Line $cv 90 34 90 52 (Pal 'cross') 1.4
  S-Line $cv 26 34 90 34 (Pal 'cross') 1.4
}

# ---- vehicles --------------------------------------------------------------
function Draw-Technical($cv) {
  S-Truck $cv 58 56 74
  # bed-mounted HMG
  S-Line $cv 34 48 34 38 (Pal 'body5') 2.0
  S-Line $cv 34 38 56 32 (Pal 'body5') 2.2
  S-Circle $cv 34 48 4 (Pal 'body3') (Pal 'ink') 1.3
}

function Draw-T72($cv) {
  S-Tank $cv 58 54 76 -LongGun
  # side skirt + marking
  S-Rect $cv 34 62 12 4 (Pal 'yellow') '' 0
  S-Line $cv 24 60 24 46 (Pal 'body4') 2.0
}

function Draw-T64($cv) {
  # the light tank seen from ABOVE-3/4: short hull, dome turret, short gun to the upper right
  S-Poly $cv @(24, 66, 96, 56, 102, 68, 30, 80) (Pal 'body5') (Pal 'ink') 1.9
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (34 + $i * 14) 72 4.4 (Pal 'ink') (Pal 'body4') 1.1 }
  S-Poly $cv @(26, 56, 94, 46, 98, 60, 28, 68) (Pal 'body4') (Pal 'ink') 1.9
  S-Circle $cv 56 50 15 (Pal 'body3') (Pal 'ink') 2.0
  S-Circle $cv 56 50 6 (Pal 'body4') (Pal 'ink') 1.3
  S-Rotated $cv -22 56 50 {
    S-Rect $cv 66 47 34 6 (Pal 'body5') (Pal 'ink') 1.6
  }.GetNewClosure()
  S-Rect $cv 34 78 10 4 (Pal 'yellow') '' 0
}

function Draw-TrophyTank($cv) {
  # captured prize: 3/4 view, slat cage, and a flag planted on the deck
  S-Poly $cv @(18, 66, 86, 58, 104, 70, 30, 82) (Pal 'body5') (Pal 'ink') 1.9
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (28 + $i * 14) 72 4.4 (Pal 'ink') (Pal 'body4') 1.1 }
  S-Poly $cv @(20, 54, 90, 46, 100, 60, 26, 68) (Pal 'body2') (Pal 'ink') 1.9
  S-Poly $cv @(44, 36, 82, 30, 88, 44, 48, 50) (Pal 'body3') (Pal 'ink') 1.9
  S-Rect $cv 82 30 30 5 (Pal 'body5') (Pal 'ink') 1.4
  # slat cage
  for ($i = 0; $i -lt 4; $i++) { S-Line $cv (48 + $i * 10) 28 (52 + $i * 10) 44 (Pal 'cross') 1.2 }
  S-Line $cv 44 28 86 24 (Pal 'cross') 1.3
  # capture flag on the deck
  S-Line $cv 34 50 34 24 (Pal 'body5') 1.7
  S-Poly $cv @(34, 24, 52, 28, 34, 34) (Pal 'yellow') (Pal 'ink') 1.2
}

function Draw-Abrams($cv) {
  # front-quarter view: the gun points AT the viewer, so the silhouette is a wide slab
  S-Poly $cv @(22, 64, 98, 64, 92, 84, 28, 84) (Pal 'body5') (Pal 'ink') 1.9
  for ($i = 0; $i -lt 6; $i++) { S-Circle $cv (30 + $i * 12) 74 4.4 (Pal 'ink') (Pal 'body4') 1.1 }
  # hull front plate
  S-Poly $cv @(24, 50, 96, 50, 98, 66, 22, 66) (Pal 'body2') (Pal 'ink') 1.9
  # turret, foreshortened
  S-Poly $cv @(40, 34, 80, 34, 86, 52, 34, 52) (Pal 'body3') (Pal 'ink') 1.9
  # gun barrel toward the viewer: short and wide
  S-Rect $cv 54 18 14 18 (Pal 'body5') (Pal 'ink') 1.6
  S-Rect $cv 56 14 10 6 (Pal 'body6') (Pal 'ink') 1.2
  # smoke dischargers + marking
  for ($i = 0; $i -lt 3; $i++) { S-Circle $cv (40 + $i * 5) 40 2.0 (Pal 'steel') '' 0 }
  S-Rect $cv 62 56 14 5 (Pal 'yellow') '' 0
}

function Draw-Pickup($cv) {
  S-Truck $cv 58 56 70
  S-Line $cv 30 46 30 36 (Pal 'body5') 1.8
}

function Draw-Shilka($cv) {
  # AA posture: four barrels pointing UP in a cluster (unmistakable vs a flatbed truck)
  S-Poly $cv @(20, 64, 96, 64, 92, 78, 24, 78) (Pal 'body5') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 5; $i++) { S-Circle $cv (30 + $i * 15) 71 4.2 (Pal 'ink') (Pal 'body4') 1.1 }
  S-Rect $cv 32 46 56 18 (Pal 'body2') (Pal 'ink') 1.8
  S-Circle $cv 60 44 11 (Pal 'body3') (Pal 'ink') 1.8
  for ($i = 0; $i -lt 4; $i++) {
    $x = 50 + $i * 7
    S-Line $cv $x 42 ($x + 2) 18 (Pal 'body5') 2.4
  }
  S-Rect $cv 40 52 40 5 (Pal 'yellow') '' 0
}

function Draw-DemolitionTruck($cv) {
  # box van with a rear ramp down and ONE bomb on the ground: the demolition read
  S-Rect $cv 18 40 62 30 (Pal 'body2') (Pal 'ink') 1.9
  S-Rect $cv 30 46 38 18 (Pal 'body4') (Pal 'ink') 1.4
  S-Poly $cv @(80, 40, 104, 46, 104, 70, 80, 70) (Pal 'body3') (Pal 'ink') 1.8
  S-Rect $cv 84 48 14 9 (Pal 'body6') (Pal 'ink') 1.2
  S-Wheel $cv 32 74 7
  S-Wheel $cv 88 74 7
  # ramp
  S-Poly $cv @(18, 70, 40, 62, 40, 70, 18, 80) (Pal 'body4') (Pal 'ink') 1.5
  # the bomb (single load, per the in-game NONE state)
  S-Circle $cv 56 84 7 (Pal 'red') (Pal 'ink') 1.6
  S-Line $cv 56 77 62 72 (Pal 'body5') 1.3
  S-Circle $cv 64 71 2.2 (Pal 'yellow') '' 0
}

function Draw-HimarsMobile($cv) {
  # the launcher is UP and firing: the defining silhouette of the mobile variant
  S-Poly $cv @(16, 62, 84, 62, 88, 74, 20, 74) (Pal 'body2') (Pal 'ink') 1.9
  S-Wheel $cv 30 78 7
  S-Wheel $cv 48 78 7
  S-Wheel $cv 74 78 7
  S-Poly $cv @(84, 62, 104, 52, 108, 66, 88, 74) (Pal 'body3') (Pal 'ink') 1.8
  # pod raised to near-vertical
  S-Rotated $cv -68 48 50 {
    S-Rect $cv 22 42 52 16 (Pal 'body3') (Pal 'ink') 1.9
    for ($i = 0; $i -lt 3; $i++) { S-Rect $cv (28 + $i * 16) 44 12 5 (Pal 'body6') (Pal 'ink') 1.1 }
  }.GetNewClosure()
  # launch flash
  S-Poly $cv @(44, 26, 52, 10, 60, 26) (Pal 'yellow') (Pal 'ink') 1.2
  S-Poly $cv @(47, 26, 52, 16, 57, 26) (Pal 'red') '' 0
}

function Draw-Shtab($cv) {
  # staff van: boxy with a dish and an antenna farm
  S-Rect $cv 18 50 70 24 (Pal 'body2') (Pal 'ink') 1.9
  S-Poly $cv @(88, 50, 96, 58, 96, 74, 88, 74) (Pal 'body3') (Pal 'ink') 1.8
  S-Wheel $cv 34 76 6
  S-Wheel $cv 78 76 6
  # dish + antennae
  S-Circle $cv 40 42 11 '' (Pal 'steel') 2.2
  S-Line $cv 40 42 52 34 (Pal 'steel') 1.6
  S-Line $cv 62 50 62 30 (Pal 'body5') 1.5
  S-Line $cv 70 50 70 36 (Pal 'body5') 1.3
}

# ---- infantry --------------------------------------------------------------
function Draw-Saper($cv) {
  # engineer: full pack, hard hat, entrenching tool, yellow hi-vis band
  S-Figure $cv 58 82 56 (Pal 'body2') (Pal 'body5') -Helmet -Pack -Accent 'yellow'
  S-Line $cv 44 62 34 76 (Pal 'body5') 2.2
  S-Rect $cv 30 76 8 5 (Pal 'steel') (Pal 'ink') 1.2
}
function Draw-Strilets($cv) {
  # rifleman standing tall with the rifle held vertically (a totally different silhouette)
  S-Figure $cv 62 84 60 (Pal 'body2') (Pal 'body5') -Helmet -Accent 'red'
  S-Line $cv 44 82 40 30 (Pal 'body5') 3.0
  S-Rect $cv 37 40 6 12 (Pal 'body4') (Pal 'ink') 1.2
  S-Rect $cv 37 26 6 14 (Pal 'ink') '' 0
}
function Draw-Hranatometnyk($cv) {
  # anti-tank gunner: tube ACROSS the whole frame with a big red warhead (dominant silhouette)
  S-Figure $cv 54 84 48 (Pal 'body3') (Pal 'body5') -Kneel
  S-Rotated $cv -14 58 50 {
    S-Rect $cv 18 46 66 9 (Pal 'body5') (Pal 'ink') 1.8
    S-Circle $cv 86 50 6.5 (Pal 'red') (Pal 'ink') 1.4
    S-Rect $cv 30 44 8 5 (Pal 'body4') (Pal 'ink') 1.1
  }.GetNewClosure()
}
function Draw-Pidryvnyk($cv) {
  S-Figure $cv 60 82 54 (Pal 'body3') (Pal 'body6') -Helmet
  # satchel + detonator
  S-Rect $cv 70 58 12 12 (Pal 'red') (Pal 'ink') 1.5
  S-Line $cv 70 64 60 66 (Pal 'ink') 1.3
}
function Draw-Diversant($cv) {
  # saboteur: crouched, hooded, suppressed pistol + demo bag
  S-Figure $cv 58 82 50 (Pal 'body6') (Pal 'body5') -Kneel
  S-Poly $cv @(46, 32, 54, 24, 66, 24, 74, 32, 66, 28, 54, 28) (Pal 'body4') (Pal 'ink') 1.4
  S-Line $cv 68 52 88 46 (Pal 'body5') 2.6
  S-Rect $cv 86 42 8 4 (Pal 'ink') '' 0
  S-Rect $cv 30 66 16 14 (Pal 'body4') (Pal 'ink') 1.4
  S-Line $cv 38 66 38 60 (Pal 'body5') 1.3
}
function Draw-TrophyTeam($cv) {
  S-Figure $cv 60 82 58 (Pal 'body3') (Pal 'body5')
  # trophy: a captured weapon held up
  S-Line $cv 48 44 86 34 (Pal 'body5') 2.6
  S-Rect $cv 84 30 8 8 (Pal 'yellow') (Pal 'ink') 1.3
}
function Draw-Volunteer($cv) {
  S-Figure $cv 60 82 54 (Pal 'body3') (Pal 'body4') -Accent 'body6'
  # hi-vis vest band
  S-Rect $cv 50 56 20 5 (Pal 'yellow') (Pal 'ink') 1.1
}
function Draw-Mobilisation($cv) {
  S-Figure $cv 34 82 44 (Pal 'body2') (Pal 'body5') -Helmet
  S-Figure $cv 60 82 46 (Pal 'body3') (Pal 'body5') -Helmet
  S-Figure $cv 86 82 44 (Pal 'body2') (Pal 'body5') -Helmet
  # recruit chevron accent (from the militia reference)
  S-Poly $cv @(52, 30, 60, 24, 68, 30, 60, 34) (Pal 'yellow') (Pal 'ink') 1.2
}
function Draw-Sokol($cv) {
  S-Figure $cv 60 82 56 (Pal 'body6') (Pal 'body5') -Helmet
  # long sniper rifle for the hero silhouette
  S-Line $cv 46 46 96 30 (Pal 'body5') 2.0
  S-Rect $cv 62 38 10 4 (Pal 'body3') (Pal 'ink') 1.1
  S-Circle $cv 96 30 2.6 (Pal 'steel') '' 0
}
function Draw-Vesna($cv) {
  S-Figure $cv 58 82 54 (Pal 'body2') (Pal 'body5')
  # equipment case
  S-Rect $cv 76 62 16 12 (Pal 'body3') (Pal 'ink') 1.6
  S-Line $cv 84 62 84 56 (Pal 'body5') 1.3
}

# ---- air ------------------------------------------------------------------
function Draw-FPV($cv) {
  # quad frame over a yellow body + red warhead (direct descendant of the reference)
  foreach ($q in @(@(38, 32), @(82, 32), @(38, 64), @(82, 64))) {
    S-Line $cv 60 48 $q[0] $q[1] (Pal 'body5') 3.4
    $rot = 45
    if ($q[1] -ge 48) { $rot = -45 }
    S-Rotated $cv $rot $q[0] $q[1] {
      S-Rect $cv ($q[0] - 11) ($q[1] - 7) 22 14 (Pal 'body2') (Pal 'ink') 1.6
    }.GetNewClosure()
    S-Circle $cv $q[0] $q[1] 9 '' (Pal 'cross') 1.6 '3.6 2.8'
  }
  S-Rect $cv 52 42 16 12 (Pal 'yellow') (Pal 'ink') 1.6
  S-Circle $cv 60 48 3 (Pal 'ink') '' 0
  S-Poly $cv @(55, 54, 65, 54, 62, 64, 58, 64) (Pal 'red') (Pal 'ink') 1.2
}

function Draw-Bober($cv) {
  # fixed-wing long-range drone
  S-SpeedLines $cv 40 3 8 12
  S-Poly $cv @(34, 44, 58, 30, 62, 30, 48, 48) (Pal 'body2') (Pal 'ink') 1.7
  S-Poly $cv @(34, 52, 58, 66, 62, 66, 48, 48) (Pal 'body4') (Pal 'ink') 1.7
  S-Poly $cv @(30, 42, 92, 42, 100, 48, 92, 54, 30, 54, 24, 48) (Pal 'body3') (Pal 'ink') 1.8
  S-Circle $cv 97 48 2.8 (Pal 'ink') '' 0
  S-Rect $cv 22 36 3 24 (Pal 'body5') (Pal 'ink') 1.1
  S-Circle $cv 23.5 48 8 '' (Pal 'cross') 1.5 '3 2.5'
  S-Poly $cv @(56, 54, 74, 54, 72, 62, 58, 62) (Pal 'red') (Pal 'ink') 1.2
  S-Rect $cv 40 45 12 4 (Pal 'yellow') '' 0
}

function Draw-ReconDrone($cv) {
  # quad with a big sensor lens (the Leleka read)
  foreach ($q in @(@(36, 30), @(84, 30), @(36, 62), @(84, 62))) {
    S-Line $cv 60 46 $q[0] $q[1] (Pal 'body5') 3.0
    S-Rect $cv ($q[0] - 9) ($q[1] - 6) 18 12 (Pal 'body2') (Pal 'ink') 1.6
    S-Circle $cv $q[0] $q[1] 8 '' (Pal 'cross') 1.5 '3.5 2.6'
  }
  S-Rect $cv 50 40 20 12 (Pal 'body3') (Pal 'ink') 1.7
  # sensor gimbal: the defining feature
  S-Circle $cv 60 60 8 (Pal 'body5') (Pal 'ink') 1.8
  S-Circle $cv 60 60 4.4 (Pal 'steel') (Pal 'ink') 1.4
  S-Circle $cv 60 60 1.8 (Pal 'ink') '' 0
}

function Draw-Liutyi($cv) {
  # swept-wing deep-strike silhouette (direct descendant of the reference)
  S-SpeedLines $cv 38 3 8 12
  S-AirTop $cv 60 48 100 -Tri
  S-Poly $cv @(64, 54, 84, 54, 82, 63, 66, 63) (Pal 'red') (Pal 'ink') 1.2
  S-Rect $cv 44 45 14 4 (Pal 'yellow') '' 0
}

function Draw-MiG($cv) {
  S-AirTop $cv 60 48 92 -Prop:$false
  S-Poly $cv @(72, 52, 86, 52, 84, 60, 74, 60) (Pal 'red') (Pal 'ink') 1.1
  S-Rect $cv 40 45 12 4 (Pal 'yellow') '' 0
}
