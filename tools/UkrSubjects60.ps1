# UiScienceSubjects.ps1 - the 30 science / upgrade / unit cameos, drawn from scratch.
#
# Every function composes on the 60 x 48 cameo grid. Nothing here samples base-game art, so
# "is this GLA art?" is answered by construction rather than by eye.
#
# Subject briefs follow mod\work\gameplay\science-tree\ART-NEEDED.md, with two rules added:
#   * silhouette first - the read is the outline, detail is optional
#   * Ukrainian by equipment and marking, never a flag fill (DESIGN-LAW L2/L3)
#
# Convention: SgPoly takes a FLAT list of numbers. See the note in UkrArt60.ps1 - the
# two-array form is a PowerShell trap. Use SgQuad/SgTri for the common cases.

. (Join-Path $PSScriptRoot 'UkrArt60.ps1')

# ------------------------------------------------------------------ local helpers
# ------------------------------------------------------------------ explicit figures
# SFigure works at 2x but at 60x48 a generic torso+head reads as a blob. These two are drawn
# by hand with a hard silhouette: knees, a bent arm, a helmet brim, a clear gap between limbs.
# All coordinates are in the 60x48 space.
#
# A kneeling operator seen from the side at 60x48:
#   hip block, one folded leg (knee forward, shin back), one upright thigh,
#   a torso leaning slightly forward, a bent arm holding a controller out front.
function SgKneelingOperator { param($img, [double]$hx, [double]$hy, [double]$s, [int]$cloth, [int]$edge)
  # $hx,$hy = hip centre. $s = scale (1.0 ~ 14 px tall when kneeling).
  $hipX = $hx; $hipY = $hy
  # far shin, lying on the ground behind
  SgQuad $img ($hipX + 1.2 * $s) $hipY ($hipX + 6.4 * $s) ($hipY + 0.4 * $s) `
             ($hipX + 6.0 * $s) ($hipY + 2.2 * $s) ($hipX + 1.0 * $s) ($hipY + 2.0 * $s) (UScale $cloth 0.66)
  # near leg: thigh forward-up, shin down to the knee, knee is the silhouette
  SgQuad $img ($hipX - 1.0 * $s) $hipY ($hipX - 4.6 * $s) ($hipY + 1.4 * $s) `
             ($hipX - 4.2 * $s) ($hipY + 3.6 * $s) ($hipX - 1.2 * $s) ($hipY + 2.4 * $s) (UScale $cloth 0.86)
  # boot
  SgQuad $img ($hipX - 6.0 * $s) ($hipY + 1.6 * $s) ($hipX - 4.0 * $s) ($hipY + 1.2 * $s) `
             ($hipX - 3.8 * $s) ($hipY + 3.4 * $s) ($hipX - 6.2 * $s) ($hipY + 3.6 * $s) $script:SInk
  # torso, leaning forward over the knee
  SgQuad $img ($hipX - 1.4 * $s) $hipY ($hipX + 2.2 * $s) ($hipY - 0.4 * $s) `
             ($hipX + 4.2 * $s) ($hipY - 7.6 * $s) ($hipX + 0.8 * $s) ($hipY - 7.8 * $s) $cloth
  # lit edge along the back
  SgQuad $img ($hipX + 1.6 * $s) ($hipY - 0.6 * $s) ($hipX + 2.2 * $s) ($hipY - 0.4 * $s) `
             ($hipX + 4.2 * $s) ($hipY - 7.6 * $s) ($hipX + 3.6 * $s) ($hipY - 7.2 * $s) $edge
  # head and helmet, chin tucked
  $headX = $hipX + 3.4 * $s
  $headY = $hipY - 9.2 * $s
  SgDisc $img $headX $headY (1.5 * $s) (UArgb 255 44 48 42)
  SgDisc $img ($headX - 0.2 * $s) ($headY - 0.4 * $s) (1.15 * $s) (UArgb 255 96 102 92)
  # helmet brim: the single cue that reads at 60x48
  SgQuad $img ($headX - 1.7 * $s) ($headY - 0.2 * $s) ($headX + 1.8 * $s) ($headY - 0.5 * $s) `
             ($headX + 1.6 * $s) ($headY - 1.2 * $s) ($headX - 1.5 * $s) ($headY - 1.0 * $s) (UArgb 255 34 38 34)
  # arm reaching forward-down to the controller
  SgQuad $img ($hipX + 1.0 * $s) ($hipY - 6.6 * $s) ($hipX + 3.6 * $s) ($hipY - 7.2 * $s) `
             ($hipX + 7.4 * $s) ($hipY - 3.4 * $s) ($hipX + 5.6 * $s) ($hipY - 3.0 * $s) $cloth
  # blue/yellow armband on that arm
  $tpx = $hipX + 4.4 * $s; $tpy = $hipY - 5.6 * $s
  SgRect $img $tpx $tpy (1.9 * $s) (0.85 * $s) $script:SBlue
  SgRect $img $tpx ($tpy + 0.85 * $s) (1.9 * $s) (0.85 * $s) $script:SYellow
}

# A standing welder seen from behind/side, leaning in:
#   straight legs, hunched back, big helmet disc, arc at the hand.
function SgWelder { param($img, [double]$footX, [double]$footY, [double]$s, [int]$cloth, [int]$edge)
  # legs
  SgQuad $img ($footX - 2.0 * $s) ($footY - 7.0 * $s) ($footX - 0.2 * $s) ($footY - 7.0 * $s) `
             ($footX + 0.2 * $s) $footY ($footX - 1.6 * $s) $footY (UScale $cloth 0.78)
  SgQuad $img ($footX + 0.2 * $s) ($footY - 7.0 * $s) ($footX + 2.0 * $s) ($footY - 7.0 * $s) `
             ($footX + 2.4 * $s) $footY ($footX + 0.6 * $s) $footY $cloth
  # boots
  SgRect $img ($footX - 2.2 * $s) ($footY - 1.0 * $s) (2.4 * $s) (1.3 * $s) $script:SInk
  SgRect $img ($footX + 0.2 * $s) ($footY - 1.0 * $s) (2.4 * $s) (1.3 * $s) $script:SInk
  # torso, leaning forward (toward +x)
  SgQuad $img ($footX - 2.4 * $s) ($footY - 7.0 * $s) ($footX + 2.0 * $s) ($footY - 7.2 * $s) `
             ($footX + 4.0 * $s) ($footY - 13.4 * $s) ($footX - 1.2 * $s) ($footY - 13.6 * $s) $cloth
  # lit back edge
  SgQuad $img ($footX + 1.0 * $s) ($footY - 7.2 * $s) ($footX + 2.0 * $s) ($footY - 7.2 * $s) `
             ($footX + 4.0 * $s) ($footY - 13.4 * $s) ($footX + 3.2 * $s) ($footY - 13.2 * $s) $edge
  # head + welding helmet (a wedge, not a disc - the mask is the read)
  $headX = $footX + 1.8 * $s
  $headY = $footY - 15.2 * $s
  SgDisc $img $headX $headY (2.0 * $s) (UArgb 255 40 44 40)
  SgQuad $img ($headX - 2.1 * $s) ($headY + 0.9 * $s) ($headX + 2.3 * $s) ($headY + 0.5 * $s) `
             ($headX + 2.9 * $s) ($headY - 2.0 * $s) ($headX - 1.4 * $s) ($headY - 2.2 * $s) (UArgb 255 30 33 30)
  # visor slit
  SgRect $img ($headX - 0.4 * $s) ($headY - 1.2 * $s) (2.8 * $s) (0.75 * $s) (UArgb 255 120 180 190)
  # arm forward to the torch
  SgQuad $img ($footX + 2.6 * $s) ($footY - 12.4 * $s) ($footX + 4.6 * $s) ($footY - 11.6 * $s) `
             ($footX + 8.6 * $s) ($footY - 8.6 * $s) ($footX + 7.2 * $s) ($footY - 7.6 * $s) $cloth
  SgRect $img ($footX + 2.9 * $s) ($footY - 11.9 * $s) (1.9 * $s) (0.9 * $s) $script:SBlue
  SgRect $img ($footX + 2.9 * $s) ($footY - 11.0 * $s) (1.9 * $s) (0.9 * $s) $script:SYellow
}

# A tiny quadcopter for the relay chain and the cable end.
# (function body follows on the next line)
function SgMiniDrone { param($img, [double]$cx, [double]$cy, [double]$span, [double]$roll = 0.0)
  $ax = $span * 0.5; $ay = $span * 0.36
  SgLine $img ($cx - $ax) ($cy - $ay + $roll) ($cx + $ax) ($cy + $ay - $roll) ([Math]::Max(0.7, $span * 0.16)) $script:SDark
  SgLine $img ($cx + $ax) ($cy - $ay - $roll) ($cx - $ax) ($cy + $ay + $roll) ([Math]::Max(0.7, $span * 0.16)) $script:SDark
  foreach ($ddx in @(-$ax, $ax)) {
    foreach ($ddy in @(-$ay, $ay)) {
      SgDisc $img ($cx + $ddx) ($cy + $ddy + $roll) ([Math]::Max(0.7, $span * 0.13)) $script:SInk
    }
  }
  SgDisc $img $cx $cy ([Math]::Max(1.0, $span * 0.17)) $script:SMid
  SgDisc $img ($cx - $span * 0.05) ($cy - $span * 0.05) ([Math]::Max(0.4, $span * 0.07)) $script:SLit
}

# A crescent dish opening to the right.
function SgDish { param($img, [double]$cx, [double]$cy, [double]$radOut, [double]$radIn, [int]$col, [int]$lit)
  $flat = New-Object System.Collections.Generic.List[double]
  for ($a = 118; $a -le 242; $a += 8) {
    $tt = $a * [Math]::PI / 180.0
    $flat.Add(($cx + [Math]::Cos($tt) * $radOut))
    $flat.Add(($cy + [Math]::Sin($tt) * $radOut * 0.92))
  }
  for ($a = 242; $a -ge 118; $a -= 8) {
    $tt = $a * [Math]::PI / 180.0
    $flat.Add(($cx + [Math]::Cos($tt) * $radIn))
    $flat.Add(($cy + [Math]::Sin($tt) * $radIn * 0.92))
  }
  SgPoly $img $flat.ToArray() $col
  $flat2 = New-Object System.Collections.Generic.List[double]
  for ($a = 200; $a -le 250; $a += 6) {
    $tt = $a * [Math]::PI / 180.0
    $flat2.Add(($cx + [Math]::Cos($tt) * $radIn))
    $flat2.Add(($cy + [Math]::Sin($tt) * $radIn * 0.92))
  }
  if ($flat2.Count -ge 6) { SgPoly $img $flat2.ToArray() $lit }
}

# A raster outline ring used as a reticle.
function SgReticle { param($img, [double]$cx, [double]$cy, [double]$rad, [int]$col)
  SgRing $img $cx $cy $rad 0.8 $col
  SgLine $img $cx ($cy - $rad - 1.6) $cx ($cy - $rad + 1.0) 0.7 $col
  SgLine $img $cx ($cy + $rad - 1.0) $cx ($cy + $rad + 1.6) 0.7 $col
  SgLine $img ($cx - $rad - 1.6) $cy ($cx - $rad + 1.0) $cy 0.7 $col
  SgLine $img ($cx + $rad - 1.0) $cy ($cx + $rad + 1.6) $cy 0.7 $col
  SgDisc $img $cx $cy 0.9 $script:SYellow
}

# ------------------------------------------------------------------ 1. reconnaissance
# Read at 60x48: drone upper right, operator lower left, treeline between. Three silhouettes.
# The operator is drawn LIGHT against the dark treeline rather than dark against the plate,
# because a dark figure on a dark ground band was an unreadable blob in the first render.
function DrawSciRecon { param($img)
  SPlate $img $script:TintTeal
  # distant treeline: a dark band that the light figure is silhouetted against
  for ($i = 0; $i -lt 9; $i++) {
    SgDisc $img (1.0 + $i * 7.0) 35.5 (2.6 + (($i * 5) % 3)) (UArgb 235 26 44 40)
  }
  SgRect $img 0 35.0 60 5.0 (UArgb 240 22 38 34)
  SgRect $img 0 40.0 60 8.0 (UArgb 250 52 58 44)
  SgLine $img 0 40.0 60 40.0 1.0 (UArgb 200 96 104 82)
  # pale lit ground so the operator's legs read
  SgRect $img 0 43.0 60 5.0 (UArgb 120 150 156 132)
  # drone, upper right
  SQuad $img 38.0 13.0 27.0 4.4 -1.6
  # command link
  SgArcDash $img 25.0 30.0 29.0 22.0 31.0 17.0 1.1 (UArgb 225 196 236 242) 1.2 1.3
  # kneeling operator, light-clothed, lower left
  SgKneelingOperator $img 15.0 39.0 1.55 (UArgb 255 176 180 164) (UArgb 255 226 230 214)
  # controller held forward, with a lit screen
  SgPlate $img 21.0 31.2 7.4 3.9 $script:SInk $script:SSteelD $script:SInk
  SgRect $img 22.3 32.0 4.2 1.8 (UArgb 255 172 238 242)
  SgTape $img 17.0 32.8 2.4 1.9
  SgShadow $img 14.0 44.6 20.0 2.6 100
}

# ------------------------------------------------------------------ 2. field repair
# The read is: open bay (dark) + raised bonnet (lit plate) + a welder whose ARC is the light
# source, so everything else falls away from it. In the first render the mechanic vanished
# into the dark bay, so he is now built as a lit back-and-helmet against that dark.
function DrawSciRepair { param($img)
  SPlate $img $script:TintAmber
  # vehicle mass, right half
  SgQuad $img 24.0 34.0 58.0 33.0 58.0 46.0 26.0 47.0 $script:SOliveD
  SgLine $img 26.0 34.0 56.0 33.0 1.0 $script:SOlive
  SgDisc $img 45.0 46.0 7.5 $script:SInk
  SgDisc $img 45.0 46.0 5.6 $script:SDark
  # open engine bay: dark recess
  SgQuad $img 23.0 24.0 45.0 22.0 46.0 35.0 23.0 37.0 $script:SInk
  SgGlow $img 33.0 30.0 9.0 $script:TintAmber 70
  # raised bonnet, hinged right, catching light on its underside
  SgQuad $img 33.0 21.0 52.0 18.0 48.0 9.0 29.0 12.0 $script:SMid
  SgQuad $img 29.0 12.0 48.0 9.5 45.0 15.5 33.0 19.0 (UMix $script:SMid $script:SLit 0.50)
  SgLine $img 33.0 21.0 52.0 18.0 0.9 $script:SRim
  SgLine $img 29.0 12.0 48.0 9.5 0.7 $script:SInk
  # mechanic: explicit lit-back figure leaning into the bay
  SgWelder $img 12.0 43.0 1.30 (UArgb 255 150 154 140) (UArgb 255 198 202 186)
  # the arc: the light source of the whole frame
  SgGlow $img 29.4 29.4 4.8 $script:SGlow 230
  SgDisc $img 29.4 29.4 1.2 (UArgb 255 255 255 244)
  for ($a = 0; $a -lt 360; $a += 45) { SgRay $img 29.4 29.4 1.7 3.9 $a 0.75 (UArgb 220 255 240 178) }
  # wrench in the bay
  SgLine $img 35.0 35.0 41.0 28.0 1.3 $script:SSteel
  SgLine $img 40.2 27.2 42.0 28.8 1.0 $script:SSteelD
  # tape on the wing
  SgTape $img 49.5 26.0 4.2 1.8
  SgShadow $img 38.0 45.5 34.0 3.0 95
}

# ------------------------------------------------------------------ 3. FPV strike
function DrawSciFpv { param($img)
  SPlate $img $script:TintAmber
  SQuad $img 29.0 16.5 27.0 4.2 -2.0
  SgLine $img 29.0 20.5 29.0 24.4 1.3 $script:SSteelD
  SgTri $img 24.0 24.2 34.0 24.2 29.0 38.5 $script:SRust
  SgTri $img 24.0 24.2 29.0 24.2 26.6 38.0 $script:SRustL
  SgLine $img 23.4 32.4 29.6 37.6 0.7 (UScale $script:SRust 0.55)
  SgQuad $img 25.6 26.6 32.0 26.6 31.2 27.8 26.2 27.8 $script:SYellow
  # goggles, lower corner - the operator is off-frame
  SgPlate $img 40.5 37.5 16.5 6.2 $script:SInk $script:SSteelD $script:SInk
  SgRect $img 42.4 39.0 4.6 3.0 (UArgb 255 24 72 108)
  SgRect $img 48.6 39.0 4.6 3.0 (UArgb 255 24 72 108)
  SgRect $img 42.8 39.2 1.4 1.0 (UArgb 220 150 210 235)
  SgRect $img 49.0 39.2 1.4 1.0 (UArgb 220 150 210 235)
  SgLine $img 40.6 40.5 36.4 42.0 1.0 $script:SDark
  SgTape $img 17.0 10.4 3.2 1.5
  SgShadow $img 30.0 42.0 18.0 2.4 70
}

# ------------------------------------------------------------------ 4. territorial volunteer
# The volunteer is the subject, so he fills the frame. SFigure is drawn at 2.1x, and the
# hi-vis vest plus the taped magazine are the two cues that say "volunteer, not regular".
function DrawSciTerritorial { param($img)
  SPlate $img $script:TintGreen
  SgRect $img 0 41.0 60 7.0 (UArgb 245 52 58 44)
  SgLine $img 0 41.0 60 41.0 0.9 (UArgb 190 96 104 80)
  SFigure $img 29.0 43.4 2.05 'stand' (UArgb 255 52 56 48) -HiVis
  # rifle across the body, muzzle up-left
  SgLine $img 13.4 30.0 42.0 9.0 2.2 $script:SInk
  SgLine $img 14.0 29.2 41.2 9.8 0.7 $script:SSteelD
  SgQuad $img 32.6 16.4 35.0 16.0 35.8 22.6 33.4 23.0 $script:SInk
  SgRect $img 10.6 25.6 4.6 3.8 $script:SInk
  SgTape $img 10.2 26.2 5.0 1.6
  SgShadow $img 29.0 44.6 20.0 2.4 85
}

# ------------------------------------------------------------------ 5. salvage
function DrawSciSalvage { param($img)
  SPlate $img $script:TintAmber
  SgCyl $img 8.5 8.0 8.5 42.0 2.6 $script:SSteelD $script:SSteel $script:SInk
  SgCyl $img 8.5 11.0 31.0 18.0 2.8 $script:SSteel $script:SSteelL $script:SSteelD
  SgLine $img 12.0 20.5 22.0 13.0 1.1 $script:SSteelD
  SgDisc $img 32.2 18.6 3.0 $script:SSteel
  SgDisc $img 32.2 18.6 1.2 $script:SInk
  for ($i = 0; $i -lt 4; $i++) {
    SgRing $img 33.2 (21.0 + $i * 2.4) 1.3 0.6 (UArgb 230 196 202 204)
  }
  SgLine $img 33.6 31.0 36.0 33.4 1.7 $script:SSteel
  SgLine $img 36.0 33.4 36.4 36.6 1.7 $script:SSteel
  SgLine $img 36.4 36.6 33.8 37.6 1.5 $script:SSteelD
  SgQuad $img 3.0 34.0 22.0 32.0 26.0 39.0 6.0 41.0 $script:SRust
  SgQuad $img 4.0 34.2 21.0 32.4 24.0 35.4 8.0 38.0 $script:SRustL
  SgLine $img 6.0 38.0 20.0 36.6 0.8 $script:SInk
  for ($i = 0; $i -lt 5; $i++) {
    SgRect $img (3.0 + $i * 3.2) 42.0 2.2 2.0 (UArgb 255 54 58 52)
  }
  SgDisc $img 23.5 42.4 2.6 $script:SSteelD
  SgDisc $img 23.5 42.4 1.0 $script:SInk
  SgGlow $img 12.0 31.0 5.0 (UArgb 255 158 160 150) 26
  SgGlow $img 19.0 27.0 4.0 (UArgb 255 158 160 150) 18
  SgShadow $img 14.0 44.5 24.0 2.6 80
}

# ------------------------------------------------------------------ 6. motor pool
function DrawSciMotorpool { param($img)
  SPlate $img $script:TintSteel
  SgTri $img 12.0 30.0 16.4 30.0 17.2 40.5 $script:SSteelD
  SgTri $img 42.8 30.0 47.2 30.0 43.6 40.5 $script:SSteelD
  SgLine $img 11.6 39.6 17.6 39.6 1.2 $script:SSteel
  SgLine $img 42.2 39.6 48.2 39.6 1.2 $script:SSteel
  SgQuad $img 8.0 24.0 50.0 23.0 51.6 31.0 8.6 32.0 $script:SOlive
  SgLine $img 9.0 24.2 49.4 23.2 0.9 $script:SOliveL
  SgQuad $img 19.0 18.4 35.0 17.6 38.0 24.2 17.2 25.0 $script:SOliveD
  SgLine $img 20.0 18.6 34.4 17.8 0.7 $script:SOliveL
  SgCyl $img 35.4 19.4 53.0 17.4 2.2 $script:SSteel $script:SSteelL $script:SSteelD
  SgRect $img 52.2 16.4 2.2 2.4 $script:SInk
  $wheelCols = @($script:SSteelD, $script:SDark, $script:SSteelD, $script:SDark, $script:SSteelD)
  for ($i = 0; $i -lt 5; $i++) {
    $wx = 13.4 + $i * 8.2
    SgDisc $img $wx 31.6 3.1 $wheelCols[$i]
    SgDisc $img $wx 31.6 1.2 (UMix $wheelCols[$i] $script:SSteelL 0.45)
  }
  SgRect $img 2.6 40.4 20.0 3.4 (UArgb 255 46 50 46)
  for ($i = 0; $i -lt 6; $i++) {
    SgRect $img (3.6 + $i * 3.2) 40.8 1.5 2.6 (UArgb 255 78 82 76)
  }
  SgShadow $img 30.0 45.0 40.0 2.4 70
}

# ------------------------------------------------------------------ 7. relay
function DrawSciRelay { param($img)
  SPlate $img $script:TintTeal
  SgArcDash $img 17.0 12.0 24.0 16.0 29.0 21.0 1.0 (UArgb 200 168 222 232) 1.3 1.6
  SgArcDash $img 33.0 27.0 39.0 27.0 45.0 31.0 1.0 (UArgb 200 168 222 232) 1.3 1.6
  SQuad $img 15.0 14.0 14.0 2.4 -0.5
  SQuad $img 31.0 23.0 17.0 2.9 0.6
  SQuad $img 47.0 32.0 15.0 2.5 -0.4
  SgCyl $img 6.5 30.0 6.5 44.0 1.4 $script:SSteelD $script:SSteel $script:SInk
  SgLine $img 3.0 30.0 10.0 30.0 1.0 $script:SSteelL
  SgLine $img 4.2 33.0 8.8 33.0 0.8 $script:SSteel
  SgRect $img 4.6 43.0 3.8 1.6 $script:SInk
  SgShadow $img 31.0 44.0 26.0 2.2 60
}

# ------------------------------------------------------------------ 8. fibre-optic
function DrawSciFibre { param($img)
  SPlate $img $script:TintTeal
  SgRing $img 16.5 30.5 9.8 2.4 $script:SSteelD
  SgRing $img 16.5 30.5 9.4 1.6 $script:SSteel
  SgRing $img 16.5 30.5 6.6 3.2 (UArgb 255 96 104 96)
  SgRing $img 16.5 30.5 5.6 0.7 $script:SInk
  SgRing $img 16.5 30.5 4.6 0.7 $script:SInk
  SgDisc $img 16.5 30.5 2.2 $script:SInk
  SgDisc $img 16.0 30.0 0.9 $script:SSteelL
  SgLine $img 9.0 38.0 6.6 44.0 1.8 $script:SSteelD
  SgLine $img 24.0 38.0 26.4 44.0 1.8 $script:SSteelD
  $pts = @(@(25.4, 27.4), @(31.0, 23.6), @(37.0, 20.0), @(43.0, 16.4), @(49.0, 12.6))
  for ($i = 0; $i -lt $pts.Count - 1; $i++) {
    SgLine $img $pts[$i][0] $pts[$i][1] $pts[$i + 1][0] $pts[$i + 1][1] 1.1 (UArgb 245 208 214 210)
    SgLine $img $pts[$i][0] ($pts[$i][1] - 0.5) $pts[$i + 1][0] ($pts[$i + 1][1] - 0.5) 0.4 (UArgb 255 244 248 240)
  }
  SgMiniDrone $img 52.0 10.0 8.0 0.0
  SgShadow $img 16.0 45.0 18.0 2.2 60
}

# ------------------------------------------------------------------ 9. towed artillery
function DrawSciArtillery { param($img)
  SPlate $img $script:TintAmber
  SgCyl $img 27.0 31.5 8.0 43.0 2.4 $script:SOliveD $script:SOlive $script:SInk
  SgLine $img 6.4 42.4 9.6 43.8 2.0 $script:SSteelD
  SgDisc $img 31.0 36.0 3.9 $script:SInk
  SgDisc $img 31.0 36.0 2.9 $script:SDark
  SgDisc $img 22.0 35.0 5.4 $script:SInk
  SgDisc $img 22.0 35.0 4.4 $script:SDark
  SgRing $img 22.0 35.0 4.0 1.0 $script:SSteelD
  SgDisc $img 22.0 35.0 1.5 $script:SSteel
  SgQuad $img 18.6 23.2 33.4 20.6 35.6 31.4 17.4 33.4 $script:SOliveD
  SgLine $img 19.4 23.4 33.4 21.0 0.9 $script:SOliveL
  SgPlate $img 23.0 23.2 7.4 5.2 $script:SDark $script:SLit $script:SInk
  SgCyl $img 28.6 25.6 54.8 10.6 2.7 $script:SSteel $script:SSteelL $script:SSteelD
  SgCyl $img 26.4 22.6 40.0 17.0 1.2 $script:SSteelD $script:SSteel $script:SInk
  SgRect $img 52.6 9.4 3.2 2.8 $script:SInk
  SgLine $img 53.0 9.8 55.4 9.8 0.7 $script:SSteelL
  SgTape $img 30.0 24.0 3.2 1.5
  SgShadow $img 26.0 45.0 28.0 2.6 80
}

# ------------------------------------------------------------------ 10. self-propelled gun
function DrawSciSpg { param($img)
  SPlate $img $script:TintAmber
  SgQuad $img 6.6 33.0 50.0 32.0 50.0 41.0 6.6 42.0 $script:SInk
  $wc = @($script:SSteelD, $script:SDark, $script:SSteelD, $script:SDark, $script:SSteelD, $script:SDark)
  for ($i = 0; $i -lt 6; $i++) {
    SgDisc $img (11.4 + $i * 7.1) 37.0 2.5 $wc[$i]
    SgDisc $img (11.4 + $i * 7.1) 37.0 0.9 (UMix $wc[$i] $script:SSteelL 0.40)
  }
  SgQuad $img 8.0 29.4 49.4 28.6 50.6 33.4 8.6 34.2 $script:SOlive
  SgLine $img 9.0 30.0 48.8 29.2 0.8 $script:SOliveL
  SgCyl $img 8.4 34.0 3.6 44.0 2.0 $script:SSteelD $script:SSteel $script:SInk
  SgQuad $img 17.0 20.0 36.4 18.6 39.0 29.6 16.2 30.6 $script:SOliveD
  SgQuad $img 17.8 20.2 36.4 18.8 38.2 21.4 17.2 22.6 (UMix $script:SOliveD $script:SOliveL 0.35)
  SgRect $img 13.4 23.4 5.0 6.0 $script:SOliveD
  SgCyl $img 36.4 22.0 57.0 10.2 2.8 $script:SSteel $script:SSteelL $script:SSteelD
  SgRect $img 54.8 9.0 3.2 2.8 $script:SInk
  SgLine $img 55.2 9.4 57.4 9.6 0.7 $script:SSteelL
  SgTape $img 20.0 24.8 3.4 1.6
  SgShadow $img 30.0 45.0 40.0 2.6 80
}

# ------------------------------------------------------------------ 11. ammunition
# Two heavy rounds, large in frame, angled so the case/penetrator split is the read. The first
# build drew them vertical and pale, which read as two strips of paper - so they now lean and
# carry a dark outline, an olive case, and a visible brass-yellow driving band.
function DrawSciAmmo { param($img)
  SPlate $img $script:TintAmber
  # back round
  SRound $img 15.0 45.0 30.0 3.0 11.0
  # front round, sectioned
  SRound $img 30.0 46.0 46.0 4.0 12.5 -Sectioned
  # outline the front round's silhouette so it separates from the plate
  SgLine $img 30.0 46.0 46.0 4.0 0.6 (UArgb 120 20 22 20)
  SgShadow $img 30.0 45.5 30.0 3.0 110
}

# ------------------------------------------------------------------ 12. applique armour
# The read must be "a plate with bricks bolted on", not "a window". The first render failed
# exactly that way: a regular 3x2 grid of light rectangles on a dark bed reads as glazing.
# Fix: a heavy angled plate with a lit top edge and a THICK bottom lip, bricks in two
# different sizes with staggered edges, bolts in relief, one recess empty, and a warped rim.
function DrawSciArmour { param($img)
  SPlate $img $script:TintSteel
  # plate, thick: the outline is drawn as four heavy bands, not thin lines
  SgQuad $img 12.0 12.0 48.0 10.0 50.0 38.0 10.0 40.0 $script:SSteelD
  SgQuad $img 13.4 13.6 46.6 11.6 48.4 36.4 11.6 38.4 (UArgb 255 96 100 92)
  # lit top bevel
  SgQuad $img 12.0 12.0 48.0 10.0 47.2 13.6 12.9 15.6 (UArgb 255 190 196 190)
  # dark bottom lip - this is what stops it reading as a frame
  SgQuad $img 10.0 40.0 50.0 38.0 49.4 42.0 9.4 44.0 $script:SInk
  # left and right bevels
  SgQuad $img 12.0 12.0 12.9 15.6 11.6 38.4 10.0 40.0 (UArgb 255 132 138 130)
  SgQuad $img 48.0 10.0 50.0 38.0 49.4 42.0 47.2 13.6 $script:SDark
  # ERA bricks: two rows of three, unequal, one missing
  $tlx = 13.4; $tly = 13.6; $trx = 46.6; $tryv = 11.6; $brx = 48.4; $bry = 36.4; $blx = 11.6; $bly = 38.4
  for ($rw = 0; $rw -lt 2; $rw++) {
    for ($cl = 0; $cl -lt 3; $cl++) {
      $u0 = $cl / 3.0 + 0.045; $u1 = ($cl + 1) / 3.0 - 0.030
      $v0 = $rw / 2.0 + 0.075; $v1 = ($rw + 1) / 2.0 - 0.075
      # stagger the middle brick down a little, so the grid is not a window pane
      if ($cl -eq 1) { $v0 += 0.035; $v1 += 0.035 }
      $c00 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u0 $v0
      $c10 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u1 $v0
      $c11 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u1 $v1
      $c01 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u0 $v1
      if ($rw -eq 1 -and $cl -eq 1) {
        # empty recess: dark, with the mounting bolts still in place
        SgQuad $img $c00[0] $c00[1] $c10[0] $c10[1] $c11[0] $c11[1] $c01[0] $c01[1] (UArgb 255 26 29 26)
        SgBolt $img ($c00[0] + 1.3) ($c00[1] + 1.2) 0.75 $script:SSteelD
        SgBolt $img ($c10[0] - 1.3) ($c10[1] + 1.2) 0.75 $script:SSteelD
        continue
      }
      # brick body with a lit top face and dark lower face = relief, not a hole
      SgQuad $img $c00[0] $c00[1] $c10[0] $c10[1] $c11[0] $c11[1] $c01[0] $c01[1] (UArgb 255 104 108 96)
      SgQuad $img $c00[0] $c00[1] $c10[0] $c10[1] ($c10[0] + ($c11[0] - $c10[0]) * 0.22) ($c10[1] + ($c11[1] - $c10[1]) * 0.22) ($c00[0] + ($c01[0] - $c00[0]) * 0.22) ($c00[1] + ($c01[1] - $c00[1]) * 0.22) (UArgb 255 176 182 172)
      SgLine $img $c01[0] $c01[1] $c11[0] $c11[1] 1.1 $script:SInk
      SgBolt $img ($c00[0] + 1.4) ($c00[1] + 1.5) 0.6 $script:SInk
      SgBolt $img ($c10[0] - 1.4) ($c10[1] + 1.5) 0.6 $script:SInk
    }
  }
  # paint a national tape mark on the plate edge
  SgTape $img 36.0 14.4 6.4 1.8
  SgShadow $img 30.0 42.0 36.0 2.6 90
}

# ------------------------------------------------------------------ 13. electronic warfare
function DrawSciEw { param($img)
  SPlate $img $script:TintViolet
  SgCyl $img 16.6 8.0 16.6 39.0 1.7 $script:SSteel $script:SSteelL $script:SSteelD
  $elemY = @(13.0, 19.0, 25.0)
  $elemL = @(9.0, 7.0, 5.0)
  for ($i = 0; $i -lt 3; $i++) {
    SgLine $img (16.6 - $elemL[$i]) $elemY[$i] (16.6 + $elemL[$i]) $elemY[$i] 1.1 $script:SSteelL
    SgDisc $img (16.6 - $elemL[$i]) $elemY[$i] 0.8 $script:SRim
    SgDisc $img (16.6 + $elemL[$i]) $elemY[$i] 0.8 $script:SRim
  }
  SgPlate $img 10.6 38.2 12.0 3.8 $script:SSteelD $script:SSteel $script:SInk
  SgLine $img 28.0 36.0 57.0 36.0 0.7 $script:SSteelD
  $tr = @(@(28.0, 36.0), @(30.5, 28.0), @(33.0, 32.0), @(35.5, 20.0), @(38.0, 30.0), @(40.0, 26.0))
  for ($i = 0; $i -lt $tr.Count - 1; $i++) {
    SgLine $img $tr[$i][0] $tr[$i][1] $tr[$i + 1][0] $tr[$i + 1][1] 1.3 $script:SCyan
  }
  SgRect $img 40.6 12.0 4.8 25.5 (UArgb 150 20 22 30)
  $tr2 = @(@(46.0, 34.0), @(48.5, 25.0), @(51.0, 30.0), @(53.5, 22.0), @(56.0, 32.0), @(57.0, 36.0))
  for ($i = 0; $i -lt $tr2.Count - 1; $i++) {
    SgLine $img $tr2[$i][0] $tr2[$i][1] $tr2[$i + 1][0] $tr2[$i + 1][1] 1.3 $script:SCyan
  }
  SgLine $img 40.6 12.0 40.6 36.0 0.6 (UArgb 200 180 186 190)
  SgLine $img 45.4 12.0 45.4 36.0 0.6 (UArgb 200 180 186 190)
  for ($i = 0; $i -lt 3; $i++) {
    SgRect $img 41.4 (16.0 + $i * 4.4) 3.0 0.9 (UArgb 170 146 214 226)
  }
  SgTape $img 13.0 36.6 3.6 1.6
}

# ------------------------------------------------------------------ 14. counter-battery
function DrawSciCounterbattery { param($img)
  SPlate $img $script:TintViolet
  SgLine $img 19.0 28.0 11.0 44.0 1.6 $script:SSteelD
  SgLine $img 19.0 28.0 19.0 44.0 1.6 $script:SSteelD
  SgLine $img 19.0 28.0 27.0 44.0 1.6 $script:SSteelD
  SgDish $img 19.0 21.0 9.2 7.4 $script:SSteel $script:SSteelL
  SgLine $img 19.0 21.0 27.4 21.0 1.0 $script:SSteelD
  SgDisc $img 28.0 21.0 1.5 $script:SRim
  SgDisc $img 28.0 21.0 0.6 $script:SInk
  SgArcDash $img 56.0 5.0 47.0 19.0 37.0 28.0 1.0 (UArgb 215 255 198 120) 1.4 1.6
  SgTri $img 37.0 28.0 39.0 27.0 38.4 30.0 $script:SYellow
  SgArcDash $img 20.0 15.0 36.0 5.0 54.0 8.0 1.0 (UArgb 215 168 222 232) 1.4 1.6
  SgReticle $img 37.0 30.0 3.6 (UArgb 235 190 224 232)
  SgShadow $img 19.0 44.5 20.0 2.2 60
}

# ------------------------------------------------------------------ 15. patched plate
function DrawSciRepair1 { param($img)
  SPlate $img $script:TintAmber
  SgQuad $img 11.0 15.0 48.0 13.6 49.6 35.6 10.0 37.4 $script:SOliveD
  SgLine $img 11.0 15.0 48.0 13.6 1.0 $script:SOliveL
  SgLine $img 10.0 37.4 49.6 35.6 0.9 $script:SInk
  $patches = @(
    @(15.0, 19.0, 8.6, 6.4, 'r'),
    @(26.0, 19.4, 10.0, 5.8, 's'),
    @(38.0, 18.8, 6.6, 7.4, 'o')
  )
  foreach ($pt in $patches) {
    $pcol = $script:SRust
    if ($pt[4] -eq 's') { $pcol = $script:SSteelD }
    if ($pt[4] -eq 'o') { $pcol = $script:SOliveL }
    SgRect $img $pt[0] $pt[1] $pt[2] $pt[3] $pcol
    SgRect $img $pt[0] $pt[1] $pt[2] 0.7 (UMix $pcol $script:SRim 0.45)
    SgRect $img $pt[0] ($pt[1] + $pt[3] - 0.7) $pt[2] 0.7 $script:SInk
    SgBolt $img ($pt[0] + 1.1) ($pt[1] + 1.2) 0.6 $script:SSteelD
    SgBolt $img ($pt[0] + $pt[2] - 1.1) ($pt[1] + $pt[3] - 1.2) 0.6 $script:SSteelD
  }
  # weld seam
  $wx = @(12.5, 17.0, 21.5, 26.0, 30.5, 35.0, 39.5, 44.0, 48.0)
  for ($i = 0; $i -lt $wx.Count - 1; $i++) {
    $y0 = 33.0 + (($i % 2) * -1.2)
    $y1 = 33.0 + ((($i + 1) % 2) * -1.2)
    SgLine $img $wx[$i] $y0 $wx[$i + 1] $y1 0.8 (UArgb 230 214 200 168)
  }
  SgTape $img 13.0 16.4 5.6 1.7
  SgShadow $img 30.0 39.5 34.0 2.4 70
}

# ------------------------------------------------------------------ 16. recovery winch
function DrawSciRepair2 { param($img)
  SPlate $img $script:TintAmber
  SgCyl $img 9.4 15.0 9.4 36.0 2.2 $script:SSteelD $script:SSteel $script:SInk
  SgCyl $img 25.0 15.0 25.0 36.0 2.2 $script:SSteelD $script:SSteel $script:SInk
  SgCyl $img 9.4 15.2 25.0 15.2 1.8 $script:SSteelD $script:SSteel $script:SInk
  SgRect $img 8.0 35.6 3.0 1.6 $script:SInk
  SgRect $img 23.4 35.6 3.0 1.6 $script:SInk
  SgDisc $img 17.2 25.0 6.8 $script:SSteel
  SgRing $img 17.2 25.0 5.6 1.0 $script:SSteelD
  SgRing $img 17.2 25.0 4.4 0.9 $script:SDark
  SgRing $img 17.2 25.0 3.2 0.9 $script:SSteelD
  SgDisc $img 17.2 25.0 1.8 $script:SInk
  SgDisc $img 16.6 24.4 0.7 $script:SSteelL
  SgLine $img 23.6 25.4 34.0 27.4 1.1 (UArgb 255 206 210 204)
  SgRing $img 35.4 27.6 2.8 1.2 $script:SSteel
  SgDisc $img 35.4 27.6 0.8 $script:SInk
  SgLine $img 37.4 29.4 44.4 32.4 1.1 (UArgb 255 206 210 204)
  SgLine $img 44.4 32.4 48.0 33.4 1.9 $script:SSteel
  SgLine $img 48.0 33.4 49.0 37.0 1.9 $script:SSteel
  SgLine $img 49.0 37.0 46.2 38.4 1.7 $script:SSteelD
  SgLine $img 46.2 38.4 43.8 37.0 1.3 $script:SSteelD
  SgGlow $img 47.6 33.6 2.2 $script:SGlow 60
  SgShadow $img 24.0 40.5 28.0 2.4 70
}

# ------------------------------------------------------------------ 17. resupply can
function DrawSciRepair3 { param($img)
  SPlate $img $script:TintAmber
  SgPlate $img 13.0 18.0 16.4 21.0 $script:SOlive $script:SOliveL $script:SInk
  SgLine $img 14.6 20.0 27.8 37.6 0.9 (UArgb 235 152 158 116)
  SgLine $img 27.8 20.0 14.6 37.6 0.9 (UArgb 235 152 158 116)
  SgLine $img 14.6 20.0 27.8 37.6 0.4 (UArgb 190 70 74 54)
  SgRect $img 16.0 13.4 10.2 3.8 $script:SOlive
  SgRect $img 17.6 14.6 7.0 1.6 $script:SInk
  SgRect $img 16.0 13.4 10.2 0.8 $script:SOliveL
  SgDisc $img 26.4 13.6 1.7 $script:SSteelD
  SgDisc $img 26.2 13.2 0.8 $script:SSteel
  $hp = @(@(28.0, 14.4), @(33.0, 14.8), @(38.0, 18.6), @(42.4, 24.4), @(46.0, 28.4))
  for ($i = 0; $i -lt $hp.Count - 1; $i++) {
    SgLine $img $hp[$i][0] $hp[$i][1] $hp[$i + 1][0] $hp[$i + 1][1] 1.2 $script:SInk
    SgLine $img $hp[$i][0] ($hp[$i][1] - 0.5) $hp[$i + 1][0] ($hp[$i + 1][1] - 0.5) 0.4 $script:SSteelD
  }
  SgPlate $img 45.2 28.4 3.4 2.4 $script:SSteelD $script:SSteelL $script:SInk
  SgDisc $img 48.4 34.0 1.2 (UArgb 235 236 196 60)
  SgRect $img 48.0 32.6 0.8 1.6 (UArgb 235 236 196 60)
  SgDisc $img 51.0 38.0 1.0 (UArgb 225 236 196 60)
  SgRect $img 50.7 36.8 0.7 1.4 (UArgb 225 236 196 60)
  SgTape $img 14.0 33.0 6.0 1.8
  SgShadow $img 24.0 40.0 22.0 2.4 70
}

# ------------------------------------------------------------------ 18. rocket artillery
function DrawSciHimars { param($img)
  SPlate $img $script:TintAmber
  $wheels = @(11.0, 25.0, 39.0)
  foreach ($wx in $wheels) {
    SgDisc $img $wx 39.0 3.4 $script:SInk
    SgDisc $img $wx 39.0 1.4 $script:SSteelD
  }
  SgQuad $img 3.4 32.0 46.0 31.6 48.0 38.0 3.0 39.0 $script:SOliveD
  SgLine $img 4.4 32.6 46.0 32.2 0.8 $script:SOlive
  SgQuad $img 3.6 23.4 15.4 23.0 17.0 33.0 3.8 34.0 $script:SOlive
  SgRect $img 6.4 25.2 5.4 4.2 (UArgb 255 92 110 116)
  SgRect $img 12.4 25.0 2.6 4.4 (UArgb 255 70 82 86)
  # launcher pod as an oriented box
  $p0x = 20.0; $p0y = 31.0; $p1x = 41.0; $p1y = 13.0
  $dx = $p1x - $p0x; $dy = $p1y - $p0y
  $ln = [Math]::Sqrt($dx * $dx + $dy * $dy)
  $nx = ($dy / $ln) * 5.2; $ny = (-$dx / $ln) * 5.2
  SgQuad $img ($p0x - $nx) ($p0y - $ny) ($p1x - $nx) ($p1y - $ny) ($p1x + $nx) ($p1y + $ny) ($p0x + $nx) ($p0y + $ny) $script:SOliveD
  SgQuad $img ($p0x - $nx) ($p0y - $ny) ($p1x - $nx) ($p1y - $ny) ($p1x - $nx * 0.55) ($p1y - $ny * 0.55) ($p0x - $nx * 0.55) ($p0y - $ny * 0.55) (UMix $script:SOliveD $script:SLit 0.38)
  for ($col = 0; $col -lt 2; $col++) {
    for ($row = 0; $row -lt 3; $row++) {
      $tt = 0.55 + $row * 0.13
      $ox = ($nx * 0.5) * (1 - 2 * $col)
      $tx = $p0x + $dx * $tt + $ox
      $ty = $p0y + $dy * $tt + ($ny * 0.5) * (1 - 2 * $col)
      SgDisc $img $tx $ty 1.5 $script:SInk
      SgDisc $img ($tx - 0.2) ($ty - 0.2) 0.7 (UArgb 255 88 94 92)
    }
  }
  SgLine $img ($p0x + $nx) ($p0y + $ny) ($p1x + $nx) ($p1y + $ny) 0.8 $script:SInk
  SgGlow $img 44.0 11.0 7.0 (UArgb 255 196 198 190) 60
  SgGlow $img 49.0 6.0 5.0 (UArgb 255 196 198 190) 40
  SgTri $img 20.0 31.0 13.6 35.4 17.4 33.6 $script:SYellow
  SgTri $img 21.0 31.2 15.8 33.6 19.4 32.6 $script:SGlow
  SgTape $img 30.0 22.4 3.4 1.6
  SgShadow $img 30.0 43.5 40.0 2.6 80
}

# ------------------------------------------------------------------ 19. air arm
function DrawSciAir { param($img)
  SPlate $img $script:TintSteel
  SgPoly $img @(4.4, 30.0, 40.0, 21.0, 47.0, 25.0, 46.2, 32.0, 12.0, 35.2) $script:SSteel
  SgPoly $img @(5.0, 29.4, 30.0, 22.0, 39.6, 24.2, 21.4, 33.4) (UMix $script:SSteel $script:SSteelL 0.30)
  SgTri $img 4.4 30.0 9.6 29.2 10.0 31.0 $script:SSteelD
  SgQuad $img 32.4 23.4 38.6 18.8 45.0 21.8 40.6 25.4 $script:SInk
  SgLine $img 34.0 22.4 43.0 21.4 0.6 (UArgb 220 120 190 224)
  SgQuad $img 22.6 27.0 32.2 26.0 33.0 31.4 23.0 32.2 $script:SInk
  SgQuad $img 39.8 30.6 57.0 26.6 53.0 36.8 42.0 35.8 $script:SOliveD
  SgLine $img 40.6 30.0 55.4 27.0 0.8 $script:SOliveL
  SgRect $img 16.0 28.0 5.2 3.0 $script:SRust
  SgRect $img 26.0 23.6 4.4 3.0 (UMix $script:SSteel $script:SSteelL 0.55)
  SgRect $img 33.0 32.0 5.0 2.8 $script:SOliveL
  SgLine $img 16.4 30.4 20.6 30.4 0.5 $script:SInk
  SgLine $img 33.4 34.2 37.6 34.2 0.5 $script:SInk
  SgLine $img 4.2 29.6 1.2 29.2 0.7 $script:SRim
  SgTape $img 45.0 31.4 4.2 1.6
  SgShadow $img 30.0 41.0 40.0 2.4 70
}

# ------------------------------------------------------------------ 20. deep strike
function DrawSciDeep2 { param($img)
  SPlate $img $script:TintViolet
  SgPoly $img @(6.0, 17.0, 16.8, 17.2, 36.0, 15.6, 45.0, 17.2, 45.0, 21.2, 36.0, 23.2, 16.8, 21.4, 6.0, 21.4) $script:SSteel
  SgPoly $img @(6.0, 17.2, 16.8, 17.4, 36.0, 15.8, 44.0, 17.6, 44.0, 18.4, 36.0, 17.4, 16.8, 18.6, 6.0, 18.6) (UMix $script:SSteel $script:SSteelL 0.45)
  SgTri $img 44.6 17.2 53.0 19.2 44.6 21.2 $script:SRim
  SgTri $img 20.0 21.2 28.4 34.0 34.0 21.2 $script:SOliveD
  SgTri $img 6.2 17.0 1.8 12.8 6.2 21.6 $script:SDark
  SgGlow $img 3.0 19.2 5.0 (UArgb 255 255 196 96) 170
  SgDisc $img 3.0 19.2 1.4 (UArgb 255 255 248 216)
  SgReticle $img 45.0 36.0 4.4 (UArgb 235 190 224 232)
  SgArcDash $img 49.0 23.0 48.0 28.0 46.0 31.6 0.9 (UArgb 210 255 200 130) 1.2 1.4
  SgTape $img 30.0 21.0 4.0 1.6
}

# ------------------------------------------------------------------ 21. mobilisation
function DrawSciMobilise { param($img)
  SPlate $img $script:TintGreen
  SgQuad $img 5.0 8.0 31.0 7.6 31.0 44.0 4.4 44.0 $script:SMid
  SgLine $img 5.4 8.4 30.6 8.0 1.0 $script:SRim
  SgRect $img 6.0 20.0 24.0 24.0 (UScale $script:SMid 0.86)
  SgRect $img 10.4 18.0 12.4 26.0 $script:SInk
  SgRect $img 11.2 18.6 3.2 25.0 (UScale $script:SDark 0.80)
  SgLine $img 10.4 18.0 22.8 18.0 0.8 $script:SLit
  SgRect $img 9.4 43.4 14.4 1.4 $script:SSteelD
  SgRect $img 9.6 11.4 14.0 4.2 $script:SBone
  SgRect $img 9.6 11.4 14.0 0.9 $script:SRim
  SgRect $img 11.0 12.8 5.2 1.2 (UArgb 255 40 44 40)
  SgRect $img 17.4 12.8 4.4 1.2 (UArgb 255 40 44 40)
  SgGlow $img 16.6 16.0 4.4 (UArgb 255 255 226 150) 90
  SgRect $img 15.0 15.2 3.2 1.4 (UArgb 255 255 236 170)
  SFigure $img 36.5 44.0 0.86 'stand' (UArgb 255 70 76 66)
  SFigure $img 44.0 44.0 0.92 'stand' (UArgb 255 58 64 56)
  SFigure $img 51.6 44.0 0.82 'stand' (UArgb 255 80 84 74)
  SgLine $img 30.0 44.6 57.0 44.6 0.7 (UArgb 150 60 64 54)
}

# ------------------------------------------------------------------ 22. upgrade: salvage
function DrawUpgSalvage { param($img)
  SPlate $img $script:TintAmber
  SgRing $img 30.0 6.4 3.2 1.3 $script:SSteel
  SgRing $img 30.0 11.4 3.2 1.3 $script:SSteelD
  SgRing $img 30.0 16.4 3.2 1.3 $script:SSteel
  $hp = @(@(30.0, 19.0), @(33.0, 21.6), @(36.0, 26.0), @(35.6, 31.0), @(32.4, 35.0), @(27.6, 34.0))
  for ($i = 0; $i -lt $hp.Count - 1; $i++) {
    SgLine $img $hp[$i][0] $hp[$i][1] $hp[$i + 1][0] $hp[$i + 1][1] 2.6 $script:SSteel
  }
  for ($i = 0; $i -lt $hp.Count - 1; $i++) {
    SgLine $img ($hp[$i][0] - 0.5) ($hp[$i][1] - 0.6) ($hp[$i + 1][0] - 0.5) ($hp[$i + 1][1] - 0.6) 0.8 $script:SSteelL
  }
  SgLine $img 27.6 34.0 25.2 30.6 2.0 $script:SSteelD
  SgBolt $img 30.0 19.2 1.4 $script:SInk
  SgTape $img 27.0 21.0 4.4 1.6
  SgShadow $img 31.0 40.0 20.0 2.4 70
}

# ------------------------------------------------------------------ 23. upgrade: APFSDS
function DrawUpgAp { param($img)
  SPlate $img $script:TintSteel
  SRound $img 23.0 43.0 38.0 5.0 9.0 -Sectioned
  SgShadow $img 31.0 44.0 20.0 2.2 80
}

# ------------------------------------------------------------------ 24. upgrade: reactive armour
function DrawUpgArmour { param($img)
  SPlate $img $script:TintSteel
  $tlx = 11.0; $tly = 12.0; $trx = 49.0; $tryv = 10.4; $brx = 48.0; $bry = 38.0; $blx = 12.0; $bly = 40.0
  SgQuad $img $tlx $tly $trx $tryv $brx $bry $blx $bly $script:SSteelD
  SgLine $img $tlx $tly $trx $tryv 1.1 $script:SSteelL
  SgLine $img $blx $bly $brx $bry 1.0 $script:SInk
  for ($rw = 0; $rw -lt 2; $rw++) {
    for ($cl = 0; $cl -lt 2; $cl++) {
      $u0 = $cl / 2.0 + 0.055; $u1 = ($cl + 1) / 2.0 - 0.055
      $v0 = $rw / 2.0 + 0.08; $v1 = ($rw + 1) / 2.0 - 0.08
      $c00 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u0 $v0
      $c10 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u1 $v0
      $c11 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u1 $v1
      $c01 = SgBilinear $tlx $tly $trx $tryv $brx $bry $blx $bly $u0 $v1
      if ($rw -eq 1 -and $cl -eq 1) {
        SgQuad $img $c00[0] $c00[1] $c10[0] $c10[1] $c11[0] $c11[1] $c01[0] $c01[1] $script:SInk
        SgBolt $img (($c00[0] + $c11[0]) * 0.5) (($c00[1] + $c11[1]) * 0.5) 1.1 $script:SSteelD
        continue
      }
      SgQuad $img $c00[0] $c00[1] $c10[0] $c10[1] $c11[0] $c11[1] $c01[0] $c01[1] $script:SMid
      SgLine $img $c00[0] $c00[1] $c10[0] $c10[1] 1.0 $script:SRim
      SgLine $img $c01[0] $c01[1] $c11[0] $c11[1] 0.9 $script:SInk
      SgBolt $img ($c00[0] + 1.6) ($c00[1] + 1.6) 0.7 $script:SSteelD
    }
  }
  SgTape $img 36.0 13.6 6.0 1.8
  SgShadow $img 30.0 42.5 34.0 2.4 70
}

# ------------------------------------------------------------------ 25. upgrade: counter-battery
function DrawUpgCbt { param($img)
  SPlate $img $script:TintViolet
  SgLine $img 15.0 7.0 38.0 32.0 2.6 $script:SSteel
  SgLine $img 14.2 6.2 37.2 31.2 0.8 $script:SSteelL
  SgTri $img 36.6 30.6 41.4 29.4 40.2 32.4 $script:SYellow
  for ($i = 0; $i -lt 3; $i++) {
    SgLine $img (6.0 + $i * 1.4) (2.0 + $i * 4.2) (11.0 + $i * 1.4) (7.6 + $i * 4.2) 1.0 (UArgb 190 214 218 210)
  }
  SgArcDash $img 12.0 38.0 30.0 46.0 53.0 30.0 1.0 (UArgb 215 168 222 232) 1.5 1.7
  SgRing $img 47.0 14.0 3.4 0.8 (UArgb 230 168 222 232)
  SgDisc $img 47.0 14.0 1.0 $script:SYellow
  SgTape $img 24.0 17.0 4.2 1.7
}

# ------------------------------------------------------------------ 26. upgrade: fibre optic
function DrawUpgFibre { param($img)
  SPlate $img $script:TintTeal
  SgRing $img 20.0 31.0 10.0 2.8 $script:SSteelD
  SgRing $img 20.0 31.0 9.2 1.6 $script:SSteel
  SgDisc $img 20.0 31.0 3.0 $script:SInk
  SgDisc $img 19.4 30.4 1.1 $script:SSteelL
  SgRing $img 20.0 31.0 5.6 0.8 (UArgb 255 92 98 92)
  $cp = @(@(29.4, 27.4), @(36.0, 22.0), @(43.0, 15.4), @(50.0, 10.4))
  for ($i = 0; $i -lt $cp.Count - 1; $i++) {
    SgLine $img $cp[$i][0] $cp[$i][1] $cp[$i + 1][0] $cp[$i + 1][1] 1.8 (UArgb 255 202 208 204)
    SgLine $img $cp[$i][0] ($cp[$i][1] - 0.6) $cp[$i + 1][0] ($cp[$i + 1][1] - 0.6) 0.5 (UArgb 255 246 250 244)
  }
  SgMiniDrone $img 52.0 9.0 10.0 0.0
  SgShadow $img 20.0 44.0 20.0 2.2 60
}

# ------------------------------------------------------------------ 27. upgrade: MiG airframe
function DrawUpgMig { param($img)
  SPlate $img $script:TintSteel
  SgPoly $img @(30.0, 18.0, 17.0, 40.6, 7.6, 36.0, 30.0, 40.6, 52.4, 36.0) $script:SOliveD
  SgLine $img 8.4 39.8 29.6 18.4 0.9 $script:SOliveL
  SgLine $img 51.6 39.8 30.4 18.4 0.9 $script:SOliveL
  SgQuad $img 28.4 6.0 31.6 6.0 31.6 43.0 28.4 43.0 $script:SSteel
  SgLine $img 28.6 8.0 28.6 41.0 0.7 $script:SSteelL
  SgTri $img 28.4 6.0 31.6 6.0 30.0 2.0 $script:SSteelD
  SgDisc $img 30.0 13.0 2.1 $script:SInk
  SgDisc $img 29.6 12.6 0.8 (UArgb 220 120 190 224)
  SgTri $img 30.0 39.0 21.0 45.0 39.0 45.0 $script:SDark
  SgRect $img 27.4 38.0 1.8 6.0 $script:SInk
  SgRect $img 30.8 38.0 1.8 6.0 $script:SInk
  SgRect $img 25.4 17.0 2.4 5.0 $script:SInk
  SgRect $img 32.2 17.0 2.4 5.0 $script:SInk
  SgTape $img 20.0 33.4 4.2 1.7
  SgShadow $img 30.0 46.0 34.0 2.0 60
}

# ------------------------------------------------------------------ 28. action: field repair
function DrawActRepair { param($img)
  SPlate $img $script:TintAmber
  SgLine $img 17.0 41.0 41.0 12.0 3.8 $script:SSteel
  SgLine $img 16.4 41.6 40.4 12.6 1.1 $script:SSteelL
  SgLine $img 18.0 40.0 42.0 11.0 0.9 $script:SSteelD
  SgRing $img 15.4 42.8 4.2 2.2 $script:SSteel
  SgRing $img 15.4 42.8 2.2 1.0 $script:SInk
  SgLine $img 39.4 13.6 37.2 8.4 2.6 $script:SSteel
  SgLine $img 42.6 10.6 46.0 6.6 2.6 $script:SSteel
  SgLine $img 39.0 12.6 37.4 9.0 0.9 $script:SSteelL
  SgLine $img 42.8 10.4 45.4 7.4 0.9 $script:SSteelL
  SgGlow $img 44.6 7.2 4.0 $script:SGlow 190
  SgDisc $img 44.6 7.2 1.1 (UArgb 255 255 255 236)
  for ($a = 20; $a -lt 360; $a += 42) { SgRay $img 44.6 7.2 1.4 3.2 $a 0.7 (UArgb 210 255 236 170) }
  SgTape $img 24.0 26.0 4.0 1.7
  SgShadow $img 30.0 44.0 26.0 2.4 70
}

# ------------------------------------------------------------------ 29. unit: recon drone
function DrawUnitRecon { param($img)
  SPlate $img $script:TintTeal
  SgTri $img 30.0 26.0 15.0 45.0 45.0 45.0 (UArgb 34 150 214 226)
  SQuad $img 30.0 19.0 40.0 6.6 0.0 -BigLens
  SgTape $img 12.0 15.4 3.4 1.6
  SgShadow $img 30.0 44.0 26.0 2.4 70
}

# ------------------------------------------------------------------ 30. unit: FPV drone
function DrawUnitFpv { param($img)
  SPlate $img $script:TintAmber
  SgLine $img 3.0 10.0 13.0 10.0 1.0 (UArgb 150 224 226 218)
  SgLine $img 1.5 18.0 12.0 18.0 1.0 (UArgb 150 224 226 218)
  SgLine $img 5.0 26.0 13.0 26.0 1.0 (UArgb 150 224 226 218)
  SQuad $img 31.0 16.0 36.0 5.2 -2.6
  SgLine $img 31.0 21.0 31.0 25.0 1.4 $script:SSteelD
  SgTri $img 25.6 25.0 36.4 25.0 31.0 40.5 $script:SRust
  SgTri $img 25.6 25.0 31.0 25.0 28.4 40.0 $script:SRustL
  SgQuad $img 27.0 27.4 34.6 27.4 32.0 28.6 27.6 28.6 $script:SYellow
  SgTape $img 16.0 9.0 3.6 1.6
  SgShadow $img 31.0 43.0 20.0 2.4 70
}
