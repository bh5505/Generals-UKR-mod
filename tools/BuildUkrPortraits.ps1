# BuildUkrPortraits.ps1 - build the 120x96 `SelectPortrait` set and pack it into one sheet.
#
# WHAT WAS WRONG
#   `ButtonImage` and `SelectPortrait` are two separate fields on ThingTemplate. My cameo pass
#   repointed `ButtonImage` on all 79 buttons; `SelectPortrait` was never touched, so the portrait
#   window in the top-right of the build bar still rendered base-game art - a masked GLA insurgent
#   for the rifleman, a GLA worker with a wrench for the sapper. 32 distinct base images, all GLA
#   or USA or China. That is the last GLA object a player sees in normal play.
#
# TWO ROUTES, AND WHY THIS ONE
#   (a) upscale our finished 60x48 cameo to 120x96.
#       Cheap and perfectly consistent, but it can never be sharper than 60x48. At 2x nearest it is
#       blocky; at 2x bilinear/smooth it is soft. A portrait is drawn in a 120x96 hole, so the
#       player would be looking at a visibly enlarged thumbnail. Bad.
#   (b) run the SAME pipeline (grade -> vignette -> marking -> grain) on the base 120x96 `_L`
#       source instead of on the 60x48 cameo. Native resolution, not an upscale.
#
#   (b) is only legitimate if the `_L` image is the SAME RENDER as the cameo - otherwise the
#   portrait would be a different drawing of the same subject, which the brief forbids.
#   MEASURED, tools\ProbePortraitMatch.ps1: a 120x96 `_L` downsampled to 60x48 correlates with the
#   shipped 60x48 cameo at Pearson r = 0.936-0.979 on luminance across 9 subjects (Scorpion,
#   Technical, Marauder, Command Centre, Worker, Terrorist, MiG, Scout, USA Command). Same render,
#   same framing, exactly 2x. The "centre crop" framing scored r = 0.50-0.72, confirming the `_L`
#   is the SAME full frame doubled, not a tighter crop. So (b) is correct and (a) is unnecessary.
#
# WHAT "SAME IDENTITY AS THE CAMEO" MEANS HERE
#   Same source render, same grade function, same marking tier, same grain - only the resolution
#   differs. A portrait is therefore literally the cameo at 2x, rebuilt rather than resampled.
#   The 120x96 cell gets a 4 px national rule (2x the cameo's 3 px at 2x scale would be 6; 4 reads
#   correctly at this size and does not eat the subject).
#
# NON-BASE SUBJECTS
#   Personnel (sapper, rifleman, RPG, saboteur, trophy team, volunteer, the two heroes) cannot be
#   restyled into correctness - blue/yellow tape on a keffiyeh is still a keffiyeh, which is worse
#   than leaving base art. Those get the SAME generated figurine art as their 60x48 cameo, drawn at
#   120x96 so it is native too. That is the one place the portrait set is deliberately a different
#   GENRE from the vehicle portraits, and DESIGN-LAW L1 says heterogeneity is the aesthetic.
#
# Output: mod\uk\Art\Textures\ukr_ui_portraits.tga  (1024x1024, 120x96 cells, 124x100 pitch)
#         mod\work\ui\portraits-mappedimages.ini     (fragment; UiWriteIni.ps1 appends it)
param(
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [string]$FragOut = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [string]$SheetName = 'ukr_ui_portraits.tga',
  [int]$CellW = 120,
  [int]$CellH = 96,
  [int]$PitchX = 124,
  [int]$PitchY = 100,
  [int]$SheetSize = 1024,
  [int]$CellsPerRow = 8
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'UiCameo.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# ============================================================================
# THE SUBJECT TABLE
#   key      = the name we ship (UkrPortrait_<key>)
#   src      = base `_L` MappedImage to restyle, or $null for a drawn figurine
#   role     = drawn-figure role ('rifle','rpg','saboteur','marksman','mob','drone') or $null
#   tier     = marking tier for restyled art: 'hardware' | 'building'
#   why      = one line the report can quote
# Priorities from the brief: starting building + starting unit, the worker/sapper, the infantry
# line, the vehicles, the four drones. Everything buildable is covered; the rebuild-site hole is
# not (it is a scorch mark, and the engine substitutes the real template for it - ControlBar.cpp
# 2211-2218 - so a player selecting one sees the building's portrait, not the hole).
# ============================================================================
$subjects = @(
  # ---- the four starting objects (one per PlayerTemplate) -------------------
  @{ K='CmdCenter';   Role='cmdcenter';    Tier='building'; Obj='Ukr_GLACommandCenter';  Why='starting building in all four templates. DRAWN because the base SUHeadquarters_L is the GLA mosque - a dome and a minaret, which is geometry, not a tint' }
  @{ K='Saper';       Role='rifle';           Tier='infantry'; Obj='Ukr_GLAInfantryWorker'; Why='starting unit; GLA worker with a wrench was the visible defect' }

  # ---- infantry line -------------------------------------------------------
  @{ K='Strilets';      Role='rifle';      Tier='infantry'; Obj='Ukr_GLAInfantryRebel';     Why='rifleman' }
  @{ K='Hranatometnyk'; Role='rpg';        Tier='infantry'; Obj='Ukr_GLAInfantryRPGTrooper'; Why='grenade launcher' }
  @{ K='Pidryvnyk';     Role='saboteur2';  Tier='infantry'; Obj='Ukr_GLAInfantryTerrorist'; Why='demolition: satchel carried forward, running' }
  @{ K='Diversant';     Role='saboteur';   Tier='infantry'; Obj='Ukr_GLAInfantrySaboteur';  Why='saboteur: charge held low, crouched' }
  @{ K='TrophyTeam';    Role='marksman2';  Tier='infantry'; Obj='Ukr_GLAInfantryHijacker'; Why='captured-equipment team: scoped rifle + tow strap' }
  @{ K='Volunteer';     Role='mob';        Tier='infantry'; Obj='Ukr_StormVolunteer';      Why='storm volunteer' }
  @{ K='Mobilisation';  Role='mob2';       Tier='infantry'; Obj='Ukr_GLAInfantryAngryMob'; Why='mobilisation point: two figures, not one' }
  @{ K='Sokol';         Role='marksman';   Tier='infantry'; Obj='Ukr_Sokol';                Why='hero marksman' }
  @{ K='Vesna';         Role='rifle2';     Tier='infantry'; Obj='Ukr_Vesna';                Why='hero, weapon at rest' }

  # ---- buildings -----------------------------------------------------------
  # TWO OF THESE CANNOT BE RESTYLED, and the contact sheet is why the rule from the cameo pass has
  # to be applied here too: a colour grade removes a DESERT, it does not remove a PERSON or a
  # FAMOUS WEAPON.
  #   * SUStinger_L (the Stinger/AA site) is a photograph of a MASKED INSURGENT holding an RPG.
  #     That is the single most GLA object in the whole base UI and exactly the defect this batch
  #     exists to remove. It is drawn instead.
  #   * SUScudStorm_L (which the HIMARS battery inherited) is a Scud Storm on its launch rails - a
  #     GLA superweapon seen nowhere else. Also drawn instead.
  # Both are recorded in WHAT-IS-STILL-GENERIC.md as the reason the drawn set grew.
  @{ K='IglaPost';      Role='aapost';      Tier='hardware'; Obj='Ukr_GLAStingerSite';   Why='AA post: man-portable SAM on its mount. DRAWN because the base SUStinger_L is a masked insurgent with an RPG - see the note above' }
  @{ K='Himars';        Role='himars';      Tier='hardware'; Obj='Ukr_HimarsBattery';    Why='HIMARS battery. DRAWN because the base SUScudStorm_L is a GLA Scud Storm, not a HIMARS' }
  @{ K='Barracks';      Role='barracks';    Tier='building'; Obj='Ukr_GLABarracks';      Why='infantry producer. DRAWN because the base SUBarracks_L is GLA architecture' }
  @{ K='ArmourPlant';   Role='armourplant'; Tier='building'; Obj='Ukr_GLAArmsDealer';    Why='vehicle producer. DRAWN because the base SUArmsDealer_L is GLA architecture' }
  @{ K='AidDepot';      Role='aiddepot';    Tier='building'; Obj='Ukr_GLASupplyStash';   Why='supply drop point. DRAWN because the base SUSupplyCenter_L is GLA architecture' }
  @{ K='VolunteerCentre'; Role='volunteer'; Tier='building'; Obj='Ukr_GLABlackMarket';   Why='upgrade building. DRAWN because the base SUBlackMarket_L is GLA architecture' }
  @{ K='OfficersHouse'; Role='officers';    Tier='building'; Obj='Ukr_GLAPalace';        Why='officers house. DRAWN because the base SUPalace_L is the GLA Palace - onion domes and gold finials, a SHAPE no colour grade can remove' }
  @{ K='Pidpillia';     Role='pidpillia';   Tier='building'; Obj='Ukr_GLATunnelNetwork'; Why='tunnel network. DRAWN because the base SUTunnel_L is a desert sand mound with a GLA fighter standing in it' }
  @{ K='ControlledMine';Src='SUAdvDeTrap_L';    Tier='building'; Obj='Ukr_GLADemoTrap';      Why='controlled mine' }
  @{ K='Airfield';      Src='SAACommand_L';      Tier='building'; Obj='Ukr_Airfield';         Why='airfield' }
  @{ K='Patriot';       Src='SAPatriot_L';       Tier='building'; Obj='Ukr_PatriotBattery';   Why='Patriot battery' }
  @{ K='Shtab';         Src='SAACommand_L';      Tier='building'; Obj='Ukr_Shtab';            Why='staff HQ. NB: its ButtonImage is UkrSAACommand (a USA Command Centre), so the portrait is built from the same source to keep the two consistent - see the report note on that button' }

  # ---- vehicles ------------------------------------------------------------
  @{ K='T72';           Src='SUScorpion_L';      Tier='hardware'; Obj='Ukr_GATankScorpion';   Why='main tank (was the Scorpion)' }
  @{ K='TrophyTank';    Src='SUMarauder_L';      Tier='hardware'; Obj='Ukr_GATankMarauder';   Why='trophy tank (was the Marauder)' }
  @{ K='Pickup';        Src='SUTechnical_L';     Tier='hardware'; Obj='Ukr_GAVehicleTechnical'; Why='technical / pickup' }
  @{ K='Shilka';        Src='SUQuadCannon_L';    Tier='hardware'; Obj='Ukr_GAVehicleQuadCannon'; Why='SPAAG (was the quad cannon)' }
  @{ K='DemolitionTruck'; Src='SUBombTruck_L';   Tier='hardware'; Obj='Ukr_GAVehicleBombTruck'; Why='demolition truck' }
  @{ K='HimarsMobile';  Src='SUScudLauncher_L';  Tier='hardware'; Obj='Ukr_GAVehicleHimarsTruck'; Why='HIMARS launcher (was the Scud launcher)' }
  @{ K='Abrams';        Src='SACLeopard_L';      Tier='hardware'; Obj='Ukr_AmericaTankAbrams'; Why='Abrams' }
  @{ K='T64';           Role='tank';             Tier='hardware'; Obj='Ukr_GALightTank';      Why='T-64: no base portrait of its own, so drawn' }

  # ---- air ----------------------------------------------------------------
  @{ K='MiG';           Src='SNMig_L';           Tier='hardware'; Obj='Ukr_ChinaJetMIG';      Why='MiG' }

  # ---- the four drones ----------------------------------------------------
  @{ K='FPV';           Role='drone:fpv';        Tier='hardware'; Obj='Ukr_FPVDrone';        Why='FPV strike drone' }
  @{ K='Bober';         Role='drone';            Tier='hardware'; Obj='Ukr_Bober';          Why='long-range recon/strike quad. Its ButtonImage is UkrSAScout (the drawn quad CSilhouette), and its MODEL (UKRC4SCOUT) is that same quadcopter, so the portrait is the same silhouette at 2x - not a different drawing' }
  @{ K='ReconDrone';    Role='drone:recon';      Tier='hardware'; Obj='Ukr_SpyDrone';       Why='recon drone' }
  @{ K='Liutyi';        Role='drone:liutyi';     Tier='hardware'; Obj='Ukr_Liutyi';         Why='Liutyi loitering munition' }
  # ---- the rebuild site (see DrawRebuildSite for why this is not an edge case) ----
  @{ K='RebuildSite';   Role='rebuild';         Tier='building'; Obj='Ukr_GLAHoleBase';     Why='destroyed-building rebuild site. The same image for all four templates is correct: the hole object is identical in every PlayerTemplate and this portrait is a rubble field, not a faction identity' }
)

# name collision guard - one definition per key, and it must not shadow a base image
$keys = @{}
foreach ($s in $subjects) {
  if ($keys.ContainsKey($s.K)) { throw "duplicate portrait key: $($s.K)" }
  $keys[$s.K] = $true
}

# ------------------------------------------------------------------ drawn figures at 120x96
# The cameo silhouettes are drawn at 60x48 with proportions tied to width/height. Rendering the
# same routines at 120x96 would double every stroke and read as a fat, cartoonish soldier, so the
# figure is drawn on a 60x48 canvas and then sampled up with a Lanczos-ish 2-tap filter at the end.
# That would be an upscale - which is exactly what we are avoiding for photographs. The honest
# answer for a DRAWN subject is different from the honest answer for a photograph: a vector figure
# has no more detail at 120x96 than at 60x48, because there is nothing to resolve. So we draw at
# 120x96 with the SAME proportions, not by scaling, by passing the geometry through a scale factor
# that is applied to every coordinate. That keeps line weight proportional and adds real pixels of
# anti-aliasing, which is what actually improves a vector figure at 2x.
# ---- markings at 120x96 without a 120x96 search -------------------------------
# CMarkings() locates the marking by sliding a (glyph+2)^2 window over every candidate pixel and
# scoring each one. At 60x48 that is affordable; at 120x96 the window is ~44 px and the canvas is
# 4x the pixels, so a straight call is ~16x more expensive. MEASURED (tools\TimePortraitSubject.ps1,
# one 120x96 subject): CGrade 39.3 s, CFindSpot 90.9 s, total 200 s per portrait - i.e. two hours
# for the set, which is why the first run had to be killed.
#
# The cause is not the algorithm, it is PowerShell: every ULum/UR/UG/UB call in an inner loop costs
# microseconds, and CGrade makes ~8 of them per pixel for the busy map alone. So the portrait
# pipeline computes luma ONCE into an array, keeps the marking-placement search at HALF RESOLUTION
# (it is a coarse compositional choice - "busiest patch in the lower-left" - and does not need
# 120x96 precision), and inlines the per-pixel arithmetic. The marking itself is still drawn at
# full resolution, so output quality is unchanged.
function PBusyMap($img, [int]$step = 2) {
  # local max luminance step over the 3x3 neighbourhood, computed every $step px
  $w = $img.W; $h = $img.H
  $bw = [int][Math]::Floor($w / $step); $bh = [int][Math]::Floor($h / $step)
  $lum = New-Object 'double[]' ($w * $h)
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    $lum[$i] = 0.299 * (($c -shr 16) -band 0xFF) + 0.587 * (($c -shr 8) -band 0xFF) + 0.114 * ($c -band 0xFF)
  }
  $v = New-Object 'double[]' ($bw * $bh)
  for ($by = 0; $by -lt $bh; $by++) {
    for ($bx = 0; $bx -lt $bw; $bx++) {
      $x = $bx * $step; $y = $by * $step
      $l0 = $lum[$y * $w + $x]
      $mx = 0.0
      for ($oy = -1; $oy -le 1; $oy++) {
        $yy = $y + $oy
        if ($yy -lt 0 -or $yy -ge $h) { continue }
        for ($ox = -1; $ox -le 1; $ox++) {
          if ($ox -eq 0 -and $oy -eq 0) { continue }
          $xx = $x + $ox
          if ($xx -lt 0 -or $xx -ge $w) { continue }
          $d = [Math]::Abs($lum[$yy * $w + $xx] - $l0)
          if ($d -gt $mx) { $mx = $d }
        }
      }
      $m = $mx / 42.0
      if ($m -gt 1.0) { $m = 1.0 }
      $v[$by * $bw + $bx] = $m
    }
  }
  return @{ W = $bw; H = $bh; Step = $step; V = $v; Lum = $lum }
}

# CGrade, inlined against a precomputed luma array and a stepped busy map.
# Semantics are identical to UiCameo.ps1 CGrade: hue-selective neutralisation of flat orange,
# protected by local detail, plus a small global cool bias.
function PGrade($img, $bm) {
  $w = $img.W
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    $a = ($c -shr 24) -band 0xFF
    if ($a -eq 0) { continue }
    $r = [double](($c -shr 16) -band 0xFF)
    $g = [double](($c -shr 8) -band 0xFF)
    $b = [double]($c -band 0xFF)
    $l = 0.299 * $r + 0.587 * $g + 0.114 * $b
    $t = $l / 255.0
    # orange-ness weight
    $dom = ($r - $b) / 90.0
    if ($dom -lt 0) { $dom = 0.0 } elseif ($dom -gt 1) { $dom = 1.0 }
    $val = ($l / 255.0 - 0.22) / 0.40
    if ($val -lt 0) { $val = 0.0 } elseif ($val -gt 1) { $val = 1.0 }
    $o = $dom * $val * 1.25
    if ($o -gt 1) { $o = 1.0 }
    $o = $o * 0.92
    # protect hardware using the stepped busy map (nearest sample)
    $x = $i % $w; $y = [int][Math]::Floor($i / $w)
    $bx = [int][Math]::Floor($x / $bm.Step); $by = [int][Math]::Floor($y / $bm.Step)
    if ($bx -ge $bm.W) { $bx = $bm.W - 1 }; if ($by -ge $bm.H) { $by = $bm.H - 1 }
    $busy = $bm.V[$by * $bm.W + $bx]
    $protect = ($busy - 0.30) * 1.45
    if ($protect -lt 0) { $protect = 0.0 } elseif ($protect -gt 1) { $protect = 1.0 }
    $o = $o * (1.0 - $protect)
    if ($o -gt 0) {
      $tr = $l * 0.88; $tg = $l * 0.95; $tb = $l * 1.10
      $r = $r * (1 - $o) + $tr * $o
      $g = $g * (1 - $o) + $tg * $o
      $b = $b * (1 - $o) + $tb * $o
    }
    $r -= 6 * $t; $b += 10 * $t
    if ($r -lt 0) { $r = 0 } elseif ($r -gt 255) { $r = 255 }
    if ($g -lt 0) { $g = 0 } elseif ($g -gt 255) { $g = 255 }
    if ($b -lt 0) { $b = 0 } elseif ($b -gt 255) { $b = 255 }
    $img.Px[$i] = ($a -shl 24) -bor ([int]$r -shl 16) -bor ([int]$g -shl 8) -bor [int]$b
  }
}

# CVignette, inlined with the radial factor precomputed per row.
function PVignette($img, [double]$strength) {
  $w = $img.W; $h = $img.H
  $cx = ($w - 1) / 2.0; $cy = ($h - 1) / 2.0
  $maxd = [Math]::Sqrt($cx * $cx + $cy * $cy)
  for ($y = 0; $y -lt $h; $y++) {
    $dy2 = ($y - $cy) * ($y - $cy)
    $rowF = New-Object 'double[]' $w
    for ($x = 0; $x -lt $w; $x++) {
      $d = [Math]::Sqrt(($x - $cx) * ($x - $cx) + $dy2) / $maxd
      $rowF[$x] = 1.0 - $strength * [Math]::Pow($d, 2.2)
    }
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $c = $img.Px[$i]
      $a = ($c -shr 24) -band 0xFF
      if ($a -eq 0) { continue }
      $f = $rowF[$x]
      $r = [int](($c -shr 16 -band 0xFF) * $f)
      $g = [int](($c -shr 8 -band 0xFF) * $f)
      $b = [int](($c -band 0xFF) * $f)
      $img.Px[$i] = ($c -band 0xFF000000) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
    }
  }
}

# CFindSpot with a stride, so the placement search is not the dominant cost.
function PFindSpot($bm, [int]$bw, [int]$bh, [string]$mode, [string]$quadrant, [int]$stride = 2) {
  $w = $bm.W; $h = $bm.H
  $x0 = 0; $x1 = $w - $bw; $y0 = 0; $y1 = $h - $bh
  switch ($quadrant) {
    'UR' { $x0 = [int]($w * 0.50); $y0 = 0;               $x1 = $w - $bw; $y1 = [int]($h * 0.52) - $bh }
    'UL' { $x0 = 0;               $y0 = 0;               $x1 = [int]($w * 0.50) - $bw; $y1 = [int]($h * 0.52) - $bh }
    'LL' { $x0 = 0;               $y0 = [int]($h * 0.46); $x1 = [int]($w * 0.50) - $bw; $y1 = $h - $bh }
    'LR' { $x0 = [int]($w * 0.50); $y0 = [int]($h * 0.46); $x1 = $w - $bw; $y1 = $h - $bh }
  }
  if ($x1 -lt $x0) { $x1 = $x0 }
  if ($y1 -lt $y0) { $y1 = $y0 }
  $bestX = $x0; $bestY = $y0; $bestScore = -1e9
  for ($y = $y0; $y -le $y1; $y += $stride) {
    for ($x = $x0; $x -le $x1; $x += $stride) {
      $sb = 0.0; $n = 0
      for ($yy = $y; $yy -lt $y + $bh; $yy++) {
        $off = $yy * $w
        for ($xx = $x; $xx -lt $x + $bw; $xx++) { $sb += $bm.V[$off + $xx]; $n++ }
      }
      if ($n -eq 0) { continue }
      $score = ($sb / $n) * 1.6
      if ($score -gt $bestScore) { $bestScore = $score; $bestX = $x; $bestY = $y }
    }
  }
  return @{ X = $bestX; Y = $bestY }
}

# Apply the marking at full resolution, using a half-res placement search.
function PMarkings($img, [string]$tier) {
  $w = $img.W; $h = $img.H
  $bm = PBusyMap $img 2
  if ($tier -eq 'hardware') {
    $csS = [Math]::Round($bm.H * 0.24)
    $spot = PFindSpot $bm ([int]$csS + 1) ([int]$csS + 1) 'hw' 'UR' 2
    $cx = ($spot.X + $csS / 2.0) * 2
    $cy = ($spot.Y + $csS / 2.0) * 2
    UWhiteCross $img $cx $cy ($csS * 2) -5.0 0.86
  } elseif ($tier -eq 'building') {
    $ghS = [Math]::Round($bm.H * 0.44)
    $gwS = [int][Math]::Round($ghS * 0.61)
    $spot = PFindSpot $bm ([int]$gwS + 1) ([int]$ghS + 1) 'hw' 'LL' 2
    $cx = ($spot.X + $gwS / 2.0) * 2
    $cy = ($spot.Y + $ghS / 2.0) * 2
    # SIZE, measured off the contact sheet: at 44% of a 96 px cell the glyph is ~42 px, which on a
    # building portrait reads as a sticker pasted over the subject rather than a marking ON it. The
    # cameo uses 44% of 48 = 21 px on a 60x48 cell, i.e. exactly 44% of cell height - that is right
    # at cameo size because the subject is small, but a portrait is the SAME picture at 2x, so the
    # mark must scale with the SUBJECT, not the canvas. 30% of 96 = 29 px keeps it comfortably above
    # the ~20 px Grade A minimum and lets the building read.
    $ghDraw = [int][Math]::Round($bm.H * 0.30 * 2)
    UTridentAny $img $cx $cy $ghDraw (UArgb 240 255 215 0)
  }
}

# CGrain, inlined (the LCG is cheap; the per-pixel function calls were not).
function PGrain($img, [double]$amt, [int]$seed) {
  $s = $seed
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    $a = ($c -shr 24) -band 0xFF
    if ($a -eq 0) { continue }
    $s = ($s * 1103515245 + 12345) -band 0x7FFFFFFF
    $n = (($s -shr 16) -band 0xFF) / 255.0 - 0.5
    $dv = [int][Math]::Round($n * $amt * 2)
    $r = (($c -shr 16) -band 0xFF) + $dv
    $g = (($c -shr 8) -band 0xFF) + $dv
    $b = ($c -band 0xFF) + $dv
    if ($r -lt 0) { $r = 0 } elseif ($r -gt 255) { $r = 255 }
    if ($g -lt 0) { $g = 0 } elseif ($g -gt 255) { $g = 255 }
    if ($b -lt 0) { $b = 0 } elseif ($b -gt 255) { $b = 255 }
    $img.Px[$i] = ($a -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  }
}

# ---- fit a source of the wrong size into the 120x96 cell ---------------------
# Most base `_L` portraits are 120x96, but a few are not: `SACLeopard_L` (the Abrams donor) and
# `SACWeaponsfact_L` are 108x89. Dropping them would leave two vehicles with base art, so they are
# bilinearly resampled to the cell. The scale factor is 1.11x - small enough that it is invisible,
# and recorded in the build log so the claim stays honest: 33 of 35 sources are native.
function PFit($img, [int]$tw, [int]$th) {
  if ($img.W -eq $tw -and $img.H -eq $th) { return $img }
  $out = UImg $tw $th 0
  $sx = $img.W / [double]$tw
  $sy = $img.H / [double]$th
  for ($y = 0; $y -lt $th; $y++) {
    $fy = ($y + 0.5) * $sy - 0.5
    $y0 = [int][Math]::Floor($fy)
    $ty = $fy - $y0
    if ($y0 -lt 0) { $y0 = 0; $ty = 0 }
    $y1 = $y0 + 1; if ($y1 -ge $img.H) { $y1 = $img.H - 1 }
    for ($x = 0; $x -lt $tw; $x++) {
      $fx = ($x + 0.5) * $sx - 0.5
      $x0 = [int][Math]::Floor($fx)
      $tx = $fx - $x0
      if ($x0 -lt 0) { $x0 = 0; $tx = 0 }
      $x1 = $x0 + 1; if ($x1 -ge $img.W) { $x1 = $img.W - 1 }
      $c00 = $img.Px[$y0 * $img.W + $x0]; $c10 = $img.Px[$y0 * $img.W + $x1]
      $c01 = $img.Px[$y1 * $img.W + $x0]; $c11 = $img.Px[$y1 * $img.W + $x1]
      $accR = 0.0; $accG = 0.0; $accB = 0.0; $accA = 0.0
      $ws = @(((1 - $tx) * (1 - $ty)), ($tx * (1 - $ty)), ((1 - $tx) * $ty), ($tx * $ty))
      $cs = @($c00, $c10, $c01, $c11)
      for ($k = 0; $k -lt 4; $k++) {
        $wgt = $ws[$k]; if ($wgt -le 0) { continue }
        $c = $cs[$k]
        $accR += (($c -shr 16) -band 0xFF) * $wgt
        $accG += (($c -shr 8) -band 0xFF) * $wgt
        $accB += ($c -band 0xFF) * $wgt
        $accA += (($c -shr 24) -band 0xFF) * $wgt
      }
      $out.Px[$y * $tw + $x] = ([int]$accA -shl 24) -bor ([int]$accR -shl 16) -bor ([int]$accG -shl 8) -bor [int]$accB
    }
  }
  return $out
}

# ------------------------------------------------------------------ drones, four distinct airframes
# A drone portrait must NOT contain a soldier (the point of the unit is that there is nobody in it),
# and the four drones must NOT be the same picture. The 60x48 cameo set already distinguishes a
# recon quad (`ukr_unit_recon`) from an FPV quad (`ukr_unit_fpv`); the first build of this script
# passed `role='drone'` for all four and produced four identical cells - measured, mean luminance
# 77 and edge density 6.68 on every one. That is a visible defect: four different units with one
# picture. Each is now drawn as the airframe it actually is, in the same four-value language.
#
#   FPV        small X quad, underslung shaped charge, low and fast           (60x48 twin: ukr_unit_fpv)
#   Bober      long-range QUAD - twin antennas, big battery pack, no charge   (60x48 twin: UkrSAScout)
#   ReconDrone quad with a large gimballed sensor ball and a scan cone       (60x48 twin: ukr_unit_recon)
#   Liutyi     delta-wing loitering munition seen from above, no prop       (the Shahed-analogue)
#
# MEASURED (tools\W3DBounds.ps1): UKRC4SCOUT (Bober), UKRC5SPY (recon) and UKRZ1SCOUT (FPV) all have
# the SAME bounding box, 9.62 x 12.82 x 2.17 - three quadcopters. The first version of this script
# drew Bober as a fixed-wing pusher, which was simply wrong about the model. Only UKRC3LIUTYI is a
# different airframe (10.66 x 10.92 x 7.69, a delta). So Bober is a quad and is differentiated from
# the other two by FIT-OUT - long-range antennas and a battery pack - not by wing planform.
function DrawDrone($w, $h, [string]$kind) {
  $img = UImg $w $h 0
  # field: dark cool sky, lit from the upper left, so a dark airframe still separates
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 92 100 110) (UArgb 255 26 30 34) ([Math]::Pow($t, 0.75)))
  }
  $ink  = UArgb 255 22 24 26
  $dark = UArgb 255 52 56 60
  $mid  = UArgb 255 92 98 102
  $lit  = UArgb 255 140 146 148
  $rim  = UArgb 255 196 200 200
  $cx = $w * 0.50
  $cy = $h * 0.46

  if ($kind -eq 'liutyi') {
    # delta wing from above: the single most recognisable silhouette in this set
    UPoly $img @($cx, ($cx + $w*0.42), ($cx + $w*0.36), ($cx - $w*0.36), ($cx - $w*0.42)) `
                @(($h*0.14), ($h*0.86), ($h*0.92), ($h*0.92), ($h*0.86)) $mid
    # lit leading edge on the upper-left, shadow on the trailing edge
    UPoly $img @($cx, ($cx - $w*0.42), ($cx - $w*0.30)) @(($h*0.14), ($h*0.86), ($h*0.80)) $lit
    UPoly $img @($cx, ($cx + $w*0.42), ($cx + $w*0.32)) @(($h*0.14), ($h*0.86), ($h*0.86)) $dark
    # centre spine and nose
    UPoly $img @(($cx - $w*0.045), ($cx + $w*0.045), $cx) @(($h*0.30), ($h*0.30), ($h*0.10)) $rim
    ULine $img $cx ($h*0.16) $cx ($h*0.78) ([Math]::Max(1.0, $w*0.026)) $dark
    # wingtip control surfaces
    UPoly $img @(($cx - $w*0.40), ($cx - $w*0.30), ($cx - $w*0.30)) @(($h*0.84), ($h*0.84), ($h*0.74)) $ink
    UPoly $img @(($cx + $w*0.40), ($cx + $w*0.30), ($cx + $w*0.30)) @(($h*0.84), ($h*0.84), ($h*0.74)) $ink
    # faction band on the spine, not a flag ground - one marking, applied once
    UTape $img ($cx - $w*0.055) ($h*0.545) ($w*0.11) ($h*0.055) 90 1.0
    return $img
  }

  if ($kind -eq 'bober') {
    # Long-range quad. Same X frame as the other two (that is what the model is), but a much bigger
    # centre body, two long blade antennas and a slung battery pack: the read is "this one goes far",
    # which is what distinguishes it from the short-range FPV and the sensor recon quad.
    # NOTE ON CONTRAST: the arms sit on a dark field, so they are drawn in the dark value with a lit
    # rim line over them. The first version used the mid value and the four prop rings appeared to
    # float with nothing joining them - visible in preview\_z_drones.png.
    #
    # BUG WORTH RECORDING: this block first referenced $armLen, which is only assigned further down
    # in the quadcopter branch. PowerShell does not error on an undefined variable, it yields $null,
    # so every arm coordinate collapsed to $cx and the arms vanished - the airframe rendered as four
    # floating rings and a box. It type-checked, it ran, and only the picture showed it. That is the
    # second time in this project a silent $null produced a blank-looking asset.
    $bArm = $w * 0.34
    ULine $img ($cx - $bArm) ($cy - $h*0.17) ($cx + $bArm) ($cy + $h*0.17) ($h*0.075) $dark
    ULine $img ($cx + $bArm) ($cy - $h*0.17) ($cx - $bArm) ($cy + $h*0.17) ($h*0.075) $dark
    ULine $img ($cx - $bArm) ($cy - $h*0.185) ($cx + $bArm) ($cy + $h*0.155) ([Math]::Max(1.0, $h*0.026)) $lit
    ULine $img ($cx + $bArm) ($cy - $h*0.185) ($cx - $bArm) ($cy + $h*0.155) ([Math]::Max(1.0, $h*0.026)) $lit
    # broad body
    UPoly $img @(($cx - $w*0.145), ($cx + $w*0.145), ($cx + $w*0.115), ($cx - $w*0.115)) `
                @(($cy - $h*0.145), ($cy - $h*0.145), ($cy + $h*0.165), ($cy + $h*0.165)) $dark
    UPoly $img @(($cx - $w*0.125), ($cx + $w*0.020), ($cx + $w*0.010), ($cx - $w*0.110)) `
                @(($cy - $h*0.125), ($cy - $h*0.125), ($cy + $h*0.120), ($cy + $h*0.140)) $mid
    foreach ($o in @(@(-0.34,-0.17), @(0.34,-0.17), @(-0.34,0.17), @(0.34,0.17))) {
      $mx = $cx + $w*$o[0]; $my = $cy + $h*$o[1]
      UDisc $img $mx $my ($w*0.050) $ink
      URing $img $mx $my ($w*0.094) ([Math]::Max(1.0, $w*0.013)) (UArgb 210 206 210 214)
    }
    # two long blade antennas swept back from the shoulders - the "long range" tell
    ULine $img ($cx - $w*0.10) ($cy - $h*0.14) ($cx - $w*0.24) ($cy - $h*0.42) ([Math]::Max(1.0, $w*0.020)) $lit
    ULine $img ($cx + $w*0.10) ($cy - $h*0.14) ($cx + $w*0.24) ($cy - $h*0.42) ([Math]::Max(1.0, $w*0.020)) $lit
    UDisc $img ($cx - $w*0.24) ($cy - $h*0.42) ($w*0.018) $rim
    UDisc $img ($cx + $w*0.24) ($cy - $h*0.42) ($w*0.018) $rim
    # slung battery pack
    UPoly $img @(($cx - $w*0.095), ($cx + $w*0.095), ($cx + $w*0.080), ($cx - $w*0.080)) `
                @(($cy + $h*0.175), ($cy + $h*0.175), ($cy + $h*0.330), ($cy + $h*0.330)) $ink
    URectAA $img ($cx - $w*0.075) ($cy + $h*0.195) ($w*0.150) ($h*0.022) $mid
    UTape $img ($cx - $w*0.075) ($cy - $h*0.020) ($w*0.075) ($h*0.048) 0 1.0
    # ground shadow so it does not float
    UPoly $img @(($cx - $w*0.26), ($cx + $w*0.26), ($cx + $w*0.19), ($cx - $w*0.19)) `
                @(($h*0.965), ($h*0.965), ($h*0.940), ($h*0.940)) (UArgb 90 10 12 14)
    return $img
  }

  # ---- quadcopter family: recon and FPV share the X frame, differ in fit-out
  $armLen = $w * 0.34
  ULine $img ($cx - $armLen) ($cy - $h*0.21) ($cx + $armLen) ($cy + $h*0.21) ($h*0.055) $mid
  ULine $img ($cx + $armLen) ($cy - $h*0.21) ($cx - $armLen) ($cy + $h*0.21) ($h*0.055) $mid
  ULine $img ($cx - $armLen) ($cy - $h*0.225) ($cx + $armLen) ($cy + $h*0.195) ([Math]::Max(1.0, $h*0.016)) $rim
  # body
  UDisc $img $cx $cy ($w*0.115) $dark
  UDisc $img ($cx - $w*0.014) ($cy - $h*0.016) ($w*0.072) $mid
  # motors and prop rings
  foreach ($o in @(@(-0.34,-0.21), @(0.34,-0.21), @(-0.34,0.21), @(0.34,0.21))) {
    $mx = $cx + $w*$o[0]; $my = $cy + $h*$o[1]
    UDisc $img $mx $my ($w*0.046) $ink
    URing $img $mx $my ($w*0.090) ([Math]::Max(1.0, $w*0.013)) (UArgb 200 198 202 206)
  }

  if ($kind -eq 'recon') {
    # a big gimballed sensor ball under the belly + a scan cone: the read is "it is looking at you"
    UPoly $img @(($cx - $w*0.22), ($cx + $w*0.22), ($cx + $w*0.34), ($cx - $w*0.34)) `
                @(($h*0.72), ($h*0.72), ($h*0.93), ($h*0.93)) (UArgb 40 150 214 226)
    UDisc $img $cx ($cy + $h*0.115) ($w*0.072) $ink
    UDisc $img $cx ($cy + $h*0.115) ($w*0.040) (UArgb 255 34 150 214)
    UDisc $img ($cx - $w*0.012) ($cy + $h*0.102) ($w*0.016) (UArgb 255 190 228 240)
    # datalink stub on the spine
    ULine $img $cx ($cy - $h*0.10) $cx ($cy - $h*0.20) ([Math]::Max(1.0, $w*0.018)) $dark
  } else {
    # FPV: underslung shaped charge and streaks, no sensor ball.
    # The charge needs its yellow CASE, not just a yellow band - in the first render the cone read as
    # a grey spike against a grey field (preview\_z_drones.png). The body is drawn first and the
    # faction colour band sits on top of it, so the object is legible at 1x.
    ULine $img ($cx - $w*0.30) ($h*0.10) ($cx - $w*0.18) ($h*0.16) ([Math]::Max(1.0, $h*0.012)) (UArgb 150 224 226 218)
    ULine $img ($cx + $w*0.30) ($h*0.10) ($cx + $w*0.18) ($h*0.16) ([Math]::Max(1.0, $h*0.012)) (UArgb 150 224 226 218)
    ULine $img $cx ($cy + $h*0.10) $cx ($cy + $h*0.16) ([Math]::Max(1.0, $w*0.020)) $ink
    # shaped-charge body: warm olive case so it separates from the cool field
    UPoly $img @(($cx - $w*0.062), ($cx + $w*0.062), ($cx + $w*0.030), ($cx - $w*0.030)) `
                @(($h*0.625), ($h*0.625), ($h*0.790), ($h*0.790)) (UArgb 255 116 122 88)
    UPoly $img @(($cx - $w*0.030), ($cx + $w*0.030), $cx) @(($h*0.790), ($h*0.790), ($h*0.895)) $mid
    UPoly $img @(($cx - $w*0.062), $cx, ($cx - $w*0.030)) @(($h*0.625), ($h*0.790), ($h*0.790)) (UArgb 255 158 164 126)
    # faction band across the case
    URectAA $img ($cx - $w*0.056) ($h*0.650) ($w*0.112) ($h*0.032) $script:UkrYellow
    # goggles: the operator is not in shot, the kit is
    URing $img ($w*0.14) ($h*0.80) ($w*0.055) ([Math]::Max(1.0, $w*0.014)) (UArgb 190 220 224 226)
  }
  UTape $img ($cx - $w*0.075) ($cy - $h*0.145) ($w*0.075) ($h*0.048) 0 1.0
  return $img
}

# ------------------------------------------------------------------ rebuild site
# A destroyed Ukrainian building leaves a rebuild "hole" object. This is NOT a cosmetic edge case:
# ControlBar.cpp:2211-2218 tries to substitute the rebuild template's portrait for a
# KINDOF_REBUILD_HOLE object, but it assigns the result to a local `thing` that is never read, then
# calls setPortraitByObject(obj), which re-derives the template from the hole itself. So the dead
# override means a player who clicks their own destroyed building sees that hole's own SelectPortrait
# - which was SUHole_L, a base GLA crater. That is the last place base art could appear in the
# portrait window, so it gets its own cell: a rubble field with the national rule, which is what the
# object honestly is.
function DrawRebuildSite($w, $h) {
  $img = UImg $w $h 0
  # scorched ground, cool ash rather than desert sand
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 92 92 96) (UArgb 255 34 34 38) ([Math]::Pow($t, 0.7)))
  }
  $ash  = UArgb 255 78 78 82
  $dark = UArgb 255 44 44 48
  $mid  = UArgb 255 112 110 108
  $lit  = UArgb 255 156 152 146
  $cx = $w * 0.50
  # a shallow excavation: dark ellipse with a lit near lip
  UDisc $img $cx ($h * 0.66) ($w * 0.34) $dark
  for ($k = 0; $k -lt 26; $k++) {
    $a = $k / 26.0 * [Math]::PI * 2
    $px = $cx + [Math]::Cos($a) * $w * 0.34
    $py = $h * 0.66 + [Math]::Sin($a) * $h * 0.20
    if ([Math]::Sin($a) -gt 0.2) { UDisc $img $px $py ($w * 0.022) $ash }
  }
  # broken concrete slabs at angles - a collapsed wall, not a neat crater
  $slabs = @(
    @{ X = -0.26; Y = 0.50; W = 0.30; H = 0.11; A = -14 },
    @{ X = 0.04;  Y = 0.46; W = 0.26; H = 0.10; A = 9 },
    @{ X = 0.20;  Y = 0.60; W = 0.22; H = 0.09; A = -22 },
    @{ X = -0.10; Y = 0.72; W = 0.34; H = 0.10; A = 5 }
  )
  foreach ($s in $slabs) {
    $sx = $cx + $w * $s.X; $sy = $h * $s.Y
    $rad = $s.A * [Math]::PI / 180.0
    $cs = [Math]::Cos($rad); $sn = [Math]::Sin($rad)
    $hw = $w * $s.W / 2; $hh = $h * $s.H / 2
    $xs = @(); $ys = @()
    foreach ($c in @(@(-$hw, -$hh), @($hw, -$hh), @($hw, $hh), @(-$hw, $hh))) {
      $xs += $sx + ($c[0] * $cs - $c[1] * $sn)
      $ys += $sy + ($c[0] * $sn + $c[1] * $cs)
    }
    UPoly $img $xs $ys $mid
    # top face catches the light
    $ys2 = @(); for ($q = 0; $q -lt 4; $q++) { $ys2 += $ys[$q] - ($h * 0.026) }
    UPoly $img $xs $ys2 $lit
  }
  # exposed rebar
  foreach ($r in @(@(-0.14, 0.40), @(0.10, 0.38), @(0.22, 0.52))) {
    $bx = $cx + $w * $r[0]; $by = $h * $r[1]
    ULine $img $bx $by ($bx + $w * 0.03) ($by - $h * 0.10) ([Math]::Max(1.0, $w * 0.010)) (UArgb 255 96 72 52)
  }
  return $img
}

# ------------------------------------------------------------------ the two drawn buildings
# Why these are drawn rather than graded: see the note in $subjects. In short, a colour grade
# neutralises a DESERT. It cannot neutralise a MASKED INSURGENT holding an RPG (the base Stinger-site
# portrait) or a GLA Scud Storm (which the HIMARS battery inherited). Those are objects, and only
# replacement art removes an object.
#
# IglaPost: a man-portable SAM on a ground mount. Read at 120x96 = tripod legs, a launch tube angled
# up-right, an optical sight box, and a sandbag ring. No figure, because a figure is what the base
# art got wrong.
function DrawAaPost($w, $h) {
  $img = UImg $w $h 0
  # ground: packed earth and grass, cool and low-key
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 104 108 96) (UArgb 255 44 48 40) ([Math]::Pow($t, 0.8)))
  }
  $ink  = UArgb 255 26 29 27
  $dark = UArgb 255 60 66 56
  $mid  = UArgb 255 104 112 96
  $lit  = UArgb 255 150 158 138
  $steel= UArgb 255 76 84 88
  $steelL = UArgb 255 132 142 146
  $cx = $w * 0.50

  # ---- sandbag ring: an arc of fat rounded blocks, lower half of the frame
  for ($k = 0; $k -lt 11; $k++) {
    $a = [Math]::PI * (0.10 + 0.80 * ($k / 10.0))
    $bx = $cx + [Math]::Cos($a) * $w * 0.40
    $by = $h * 0.80 + [Math]::Sin($a) * $h * 0.10
    $col = if ($k % 2 -eq 0) { $mid } else { $dark }
    UPoly $img @(($bx - $w*0.055), ($bx + $w*0.055), ($bx + $w*0.048), ($bx - $w*0.048)) `
                @(($by - $h*0.045), ($by - $h*0.045), ($by + $h*0.045), ($by + $h*0.045)) $col
    UPoly $img @(($bx - $w*0.050), ($bx + $w*0.050), ($bx + $w*0.045), ($bx - $w*0.045)) `
                @(($by - $h*0.040), ($by - $h*0.040), ($by - $h*0.022), ($by - $h*0.022)) $lit
  }

  # ---- tripod: three legs meeting at a hub
  $hubX = $cx - $w * 0.03; $hubY = $h * 0.52
  ULine $img $hubX $hubY ($cx - $w*0.17) ($h*0.795) ([Math]::Max(1.5, $w*0.026)) $steel
  ULine $img $hubX $hubY ($cx + $w*0.15) ($h*0.795) ([Math]::Max(1.5, $w*0.026)) $steel
  ULine $img $hubX $hubY ($cx + $w*0.02) ($h*0.780) ([Math]::Max(1.5, $w*0.022)) $dark
  # ---- launch tube, angled up-right, with a distinct muzzle and a rear venturi
  ULine $img ($cx - $w*0.22) ($h*0.545) ($cx + $w*0.34) ($h*0.235) ([Math]::Max(3.0, $h*0.090)) $steel
  ULine $img ($cx - $w*0.22) ($h*0.520) ($cx + $w*0.34) ($h*0.212) ([Math]::Max(1.0, $h*0.022)) $steelL
  # muzzle ring
  ULine $img ($cx + $w*0.315) ($h*0.250) ($cx + $w*0.370) ($h*0.225) ([Math]::Max(2.0, $h*0.120)) $ink
  # rear venturi flare
  UPoly $img @(($cx - $w*0.30), ($cx - $w*0.20), ($cx - $w*0.18)) @(($h*0.515), ($h*0.575), ($h*0.545)) $dark
  # ---- optical sight box riding on the tube
  URectAA $img ($cx - $w*0.085) ($h*0.360) ($w*0.115) ($h*0.090) $dark
  URectAA $img ($cx - $w*0.072) ($h*0.375) ($w*0.090) ($h*0.058) $ink
  UDisc $img ($cx + $w*0.030) ($h*0.405) ($w*0.026) (UArgb 255 60 96 96)
  # grip under the tube
  ULine $img ($cx - $w*0.045) ($h*0.500) ($cx - $w*0.045) ($h*0.585) ([Math]::Max(1.5, $w*0.024)) $ink
  # ---- a ready round leaning against the ring: reads as "there is more than one"
  ULine $img ($cx + $w*0.235) ($h*0.760) ($cx + $w*0.300) ($h*0.545) ([Math]::Max(2.0, $h*0.062)) $mid
  UPoly $img @(($cx + $w*0.285), ($cx + $w*0.325), ($cx + $w*0.305)) @(($h*0.545), ($h*0.545), ($h*0.480)) $lit
  return $img
}

# Himars: a wheeled launcher with the rocket pod elevated. The pod is the subject - six tubes in two
# banks of three, which is what distinguishes a HIMARS from every other truck in the game.
function DrawHimars($w, $h) {
  $img = UImg $w $h 0
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 112 118 110) (UArgb 255 40 44 40) ([Math]::Pow($t, 0.8)))
  }
  $ink  = UArgb 255 24 27 25
  $dark = UArgb 255 58 64 52
  $mid  = UArgb 255 96 104 78
  $lit  = UArgb 255 142 150 116
  $oliv = UArgb 255 86 96 66
  $cx = $w * 0.50

  # ground shadow
  UPoly $img @(($cx - $w*0.40), ($cx + $w*0.40), ($cx + $w*0.33), ($cx - $w*0.33)) `
              @(($h*0.930), ($h*0.930), ($h*0.880), ($h*0.880)) (UArgb 120 12 14 12)

  # ---- chassis and cab (cab to the left, launcher to the right)
  URectAA $img ($cx - $w*0.40) ($h*0.700) ($w*0.80) ($h*0.150) $dark
  URectAA $img ($cx - $w*0.40) ($h*0.700) ($w*0.80) ($h*0.026) $mid
  # cab: a boxy bonneted cab, deliberately truck-like
  UPoly $img @(($cx - $w*0.385), ($cx - $w*0.115), ($cx - $w*0.115), ($cx - $w*0.385)) `
              @(($h*0.575), ($h*0.545), ($h*0.705), ($h*0.705)) $oliv
  UPoly $img @(($cx - $w*0.385), ($cx - $w*0.115), ($cx - $w*0.115), ($cx - $w*0.385)) `
              @(($h*0.575), ($h*0.545), ($h*0.560), ($h*0.592)) $lit
  # windscreen
  URectAA $img ($cx - $w*0.345) ($h*0.588) ($w*0.175) ($h*0.072) (UArgb 255 96 122 128)
  URectAA $img ($cx - $w*0.345) ($h*0.588) ($w*0.175) ($h*0.016) (UArgb 255 168 190 196)

  # ---- wheels: three axles, dark tyres with a lit hub
  foreach ($wx in @(-0.285, -0.020, 0.235)) {
    $px = $cx + $w * $wx
    UDisc $img $px ($h*0.845) ($w*0.062) $ink
    UDisc $img $px ($h*0.845) ($w*0.030) $dark
    UDisc $img $px ($h*0.845) ($w*0.012) $mid
  }

  # ---- launcher: a rectangular pod block, ELEVATED. The elevation is the read.
  # pod outline in a rotated frame
  $podCX = $cx + $w * 0.115; $podCY = $h * 0.400
  $ang = -26.0 * [Math]::PI / 180.0
  $cs = [Math]::Cos($ang); $sn = [Math]::Sin($ang)
  function Rot($px, $py, $ox, $oy, $cs, $sn) {
    $dx = $px - $ox; $dy = $py - $oy
    return @(($ox + $dx * $cs - $dy * $sn), ($oy + $dx * $sn + $dy * $cs))
  }
  $phw = $w * 0.185; $phh = $h * 0.135
  $corner = @(@(-$phw,-$phh), @($phw,-$phh), @($phw,$phh), @(-$phw,$phh))
  $xs = @(); $ys = @()
  foreach ($c in $corner) { $r = Rot ($podCX+$c[0]) ($podCY+$c[1]) $podCX $podCY $cs $sn; $xs += $r[0]; $ys += $r[1] }
  UPoly $img $xs $ys $oliv
  # lit top face
  $ys2 = @(); for ($q = 0; $q -lt 4; $q++) { $ys2 += $ys[$q] - ($h * 0.030) }
  UPoly $img $xs $ys2 $lit
  # six tubes in two banks of three, drawn inside the pod in pod-local space
  for ($bank = 0; $bank -lt 2; $bank++) {
    for ($k = 0; $k -lt 3; $k++) {
      $lx = $podCX - $w*0.100 + $k * $w*0.100
      $ly = $podCY - $h*0.048 + $bank * $h*0.098
      $r = Rot $lx $ly $podCX $podCY $cs $sn
      UDisc $img $r[0] $r[1] ($w*0.036) $ink
      UDisc $img ($r[0] - $w*0.004) ($r[1] - $h*0.006) ($w*0.022) $dark
    }
  }
  # mount arm from chassis to pod
  ULine $img ($cx + $w*0.020) ($h*0.700) ($podCX - $w*0.030) ($podCY + $h*0.130) ([Math]::Max(2.0, $w*0.030)) $dark
  # blast deflector behind the pod
  UPoly $img @(($cx + $w*0.285), ($cx + $w*0.355), ($cx + $w*0.345)) @(($h*0.590), ($h*0.640), ($h*0.760)) $mid
  return $img
}

# OfficersHouse: a Ukrainian officers' house / civic building. The base SUPalace_L is the GLA Palace
# - onion domes with gold finials, arcaded courtyard, Middle-Eastern brickwork - and no colour grade
# touches architecture. A dome is a SHAPE, not a tint, so it has to be redrawn. This is a plain
# two-storey masonry block with a shallow hipped roof, regular windows and a flag: a civic building
# of the sort that actually appears in every Ukrainian town, and specifically NOT a dome.
function DrawOfficersHouse($w, $h) {
  $img = UImg $w $h 0
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 116 124 132) (UArgb 255 46 50 54) ([Math]::Pow($t, 0.8)))
  }
  $ink  = UArgb 255 26 28 30
  $dark = UArgb 255 56 60 62
  $mid  = UArgb 255 112 112 108
  $lit  = UArgb 255 158 156 148
  $roof = UArgb 255 74 66 62
  $roofL= UArgb 255 108 98 92
  $win  = UArgb 255 44 60 68
  $winL = UArgb 255 96 126 136
  $cx = $w * 0.50

  # ground
  URectAA $img 0 ($h*0.845) $w ($h*0.155) (UArgb 255 62 66 62)
  URectAA $img 0 ($h*0.845) $w ($h*0.020) (UArgb 255 88 92 86)

  # ---- main block: two storeys, slightly off-centre so it does not read as a diagram
  $bx = $cx - $w*0.295; $bw = $w*0.575
  $by = $h*0.330; $bh2 = $h*0.515
  URectAA $img $bx $by $bw $bh2 $mid
  # lit left face / shaded right face
  URectAA $img $bx $by ($w*0.075) $bh2 $lit
  URectAA $img ($bx + $bw - $w*0.075) $by ($w*0.075) $bh2 $dark
  # plinth
  URectAA $img $bx ($by + $bh2 - $h*0.030) $bw ($h*0.030) $dark
  # ---- shallow hipped roof with a hard eave line (the anti-dome)
  UPoly $img @(($bx - $w*0.045), ($bx + $bw + $w*0.045), ($bx + $bw - $w*0.055), ($bx + $w*0.055)) `
              @(($by + $h*0.022), ($by + $h*0.022), ($by - $h*0.098), ($by - $h*0.098)) $roof
  UPoly $img @(($bx - $w*0.045), ($bx + $bw + $w*0.045), ($bx + $bw + $w*0.010), ($bx - $w*0.010)) `
              @(($by + $h*0.026), ($by + $h*0.026), ($by + $h*0.004), ($by + $h*0.004)) $roofL
  # ---- windows: two rows of three, deep-set, with a lit upper pane
  for ($r = 0; $r -lt 2; $r++) {
    for ($c = 0; $c -lt 3; $c++) {
      $wx = $bx + $w*0.085 + $c * $w*0.150
      $wy = $by + $h*0.075 + $r * $h*0.205
      $ww = $w*0.078; $wh = $h*0.135
      URectAA $img $wx $wy $ww $wh $ink
      URectAA $img ($wx + $w*0.008) ($wy + $h*0.010) ($ww - $w*0.016) ($wh - $h*0.020) $win
      URectAA $img ($wx + $w*0.008) ($wy + $h*0.010) ($ww - $w*0.016) ($h*0.032) $winL
      # mullion
      URectAA $img ($wx + $ww/2 - $w*0.004) ($wy + $h*0.010) ($w*0.008) ($wh - $h*0.020) $ink
    }
  }
  # ---- door: a double leaf with a step, centre bottom
  $dx = $cx - $w*0.055
  URectAA $img $dx ($h*0.700) ($w*0.110) ($h*0.145) $ink
  URectAA $img ($dx + $w*0.008) ($h*0.710) ($w*0.042) ($h*0.125) (UArgb 255 72 58 44)
  URectAA $img ($dx + $w*0.060) ($h*0.710) ($w*0.042) ($h*0.125) (UArgb 255 72 58 44)
  URectAA $img ($dx - $w*0.020) ($h*0.836) ($w*0.150) ($h*0.018) $lit

  # ---- flag on a mast: the faction identity, applied once, on the building
  $mx = $bx + $bw - $w*0.030
  ULine $img $mx ($by - $h*0.075) $mx ($by + $h*0.190) ([Math]::Max(1.5, $w*0.014)) $ink
  UPoly $img @($mx, ($mx + $w*0.120), ($mx + $w*0.120), $mx) @(($by - $h*0.070), ($by - $h*0.070), ($by - $h*0.008), ($by - $h*0.008)) $script:UkrBlue
  UPoly $img @($mx, ($mx + $w*0.120), ($mx + $w*0.120), $mx) @(($by - $h*0.008), ($by - $h*0.008), ($by + $h*0.052), ($by + $h*0.052)) $script:UkrYellow
  return $img
}

# Pidpillia: the tunnel network. The base SUTunnel_L is a DESERT SAND MOUND with a green cloth
# entrance AND a GLA fighter standing in the opening. Both are wrong here and neither is a tint: the
# landscape is wrong and there is a person in it. Drawn as a concrete portal cut into a wooded bank,
# which is what a prepared underground position actually looks like.
function DrawPidpillia($w, $h) {
  $img = UImg $w $h 0
  # sky at the top, a treeline, then the bank
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 128 140 148) (UArgb 255 40 46 44) ([Math]::Pow($t, 0.65)))
  }
  $ink  = UArgb 255 20 22 22
  $dark = UArgb 255 52 58 50
  $mid  = UArgb 255 84 92 78
  $lit  = UArgb 255 124 132 112
  $conc = UArgb 255 128 126 118
  $concL= UArgb 255 172 170 160
  $concD= UArgb 255 84 82 78
  $cx = $w * 0.50

  # treeline: overlapping dark conifers behind the bank
  # NOTE: UPoly does NOT clip X, so a shape may not extend past the image. The last tree is pulled
  # inside the right edge rather than hanging over it.
  for ($k = 0; $k -lt 13; $k++) {
    $tx = $k * ($w / 12.0)
    $th = $h * (0.20 + 0.09 * [Math]::Sin($k * 1.7))
    $xl = [Math]::Max(0.0, $tx - $w*0.055)
    $xr = [Math]::Min([double]$w - 0.01, $tx + $w*0.055)
    $xc = [Math]::Min([double]$w - 0.01, [Math]::Max(0.01, $tx))
    UPoly $img @($xl, $xr, $xc) @(($h*0.44), ($h*0.44), ($h*0.44 - $th)) (UArgb 255 34 46 38)
  }
  # bank: an earth slope filling the lower two thirds.
  # NOTE: UPoly clamps Y to the image but NOT X - a coordinate of $w+1 throws IndexOutOfRange inside
  # its span loop rather than being clipped. The bank is therefore inset to the exact image bounds.
  UPoly $img @(0.0, ([double]$w), ([double]$w), 0.0) @(($h*0.50), ($h*0.44), ([double]$h), ([double]$h)) $mid
  UPoly $img @(0.0, ([double]$w), ([double]$w), 0.0) @(($h*0.50), ($h*0.44), ($h*0.50), ($h*0.56)) $lit
  # scattered earth texture
  for ($k = 0; $k -lt 40; $k++) {
    $px = ($k * 37) % $w
    $py = $h * (0.56 + (($k * 23) % 100) / 260.0)
    if ($py -gt $h - 8) { continue }
    UDisc $img $px $py ($w * 0.008) $dark
  }

  # ---- concrete portal: a rectangular frame with a recessed dark opening
  $pw = $w * 0.300; $ph = $h * 0.330
  $px0 = $cx - $pw / 2; $py0 = $h * 0.855 - $ph
  # retaining wall wing walls either side
  UPoly $img @(($px0 - $w*0.150), $px0, $px0, ($px0 - $w*0.150)) `
              @(($py0 + $h*0.030), $py0, ($py0 + $ph), ($py0 + $ph)) $concD
  UPoly $img @(($px0 + $pw), ($px0 + $pw + $w*0.150), ($px0 + $pw + $w*0.150), ($px0 + $pw)) `
              @($py0, ($py0 + $h*0.030), ($py0 + $ph), ($py0 + $ph)) $concD
  # portal head and jambs
  URectAA $img $px0 $py0 $pw ($h*0.058) $conc
  URectAA $img $px0 $py0 $pw ($h*0.016) $concL
  URectAA $img $px0 $py0 ($w*0.034) $ph $conc
  URectAA $img ($px0 + $pw - $w*0.034) $py0 ($w*0.034) $ph $concD
  # the opening: dark, with a faint interior light so it reads as depth not a hole
  URectAA $img ($px0 + $w*0.034) ($py0 + $h*0.058) ($pw - $w*0.068) ($ph - $h*0.058) $ink
  UDisc $img ($cx - $w*0.010) ($h*0.790) ($w*0.055) (UArgb 90 190 176 120)
  # a lamp over the door
  URectAA $img ($cx - $w*0.020) ($py0 + $h*0.070) ($w*0.040) ($h*0.026) (UArgb 255 226 214 150)
  # steel blast door, half lowered
  URectAA $img ($px0 + $w*0.040) ($py0 + $h*0.100) ($pw - $w*0.080) ($h*0.120) (UArgb 255 92 96 96)
  for ($k = 0; $k -lt 4; $k++) {
    URectAA $img ($px0 + $w*0.050) ($py0 + $h*0.112 + $k * $h*0.026) ($pw - $w*0.100) ($h*0.012) (UArgb 255 62 66 66)
  }
  # sandbags flanking the entrance - a field work, not a palace
  for ($k = 0; $k -lt 3; $k++) {
    $sx = $px0 - $w*0.120 + $k * $w*0.042
    UPoly $img @($sx, ($sx + $w*0.038), ($sx + $w*0.034), ($sx + $w*0.004)) `
                @(($h*0.790), ($h*0.790), ($h*0.860), ($h*0.860)) $mid
  }
  return $img
}

# ------------------------------------------------------------------ a Ukrainian building generator
# WHY THIS IS PARAMETERISED RATHER THAN FIVE HAND-DRAWN FUNCTIONS:
#   The base building portraits are Middle-Eastern architecture - onion domes, minarets, arched
#   arcades, striped awnings, ochre brickwork. A colour grade cannot touch any of that, because it is
#   GEOMETRY AND MATERIAL, not a tint. So the command centre (#0, the GLA mosque with a dome and a
#   minaret), the barracks, the arms dealer, the aid depot and the volunteer centre all have to be
#   redrawn - five buildings.
#
#   They must also READ DIFFERENTLY from each other at 120x96, or the set trades one defect (GLA
#   architecture) for another (five identical sheds). A single generator with style parameters gives
#   both properties at once: one visual language (coherent faction), five distinct silhouettes.
#
#   $spec keys:
#     Storeys  1..3   window rows
#     Roof     'flat' | 'hip' | 'gable' | 'saw'
#     Width    0.4..0.75 of the cell
#     Annex    $true/$false   a lower side wing, which changes the massing
#     Flag     $true/$false
#     Yard     0..1     how much open ground in front
#     Tint     base wall colour index 0..2 (brick / render / concrete)
function DrawCivic($w, $h, $spec) {
  $img = UImg $w $h 0
  $storeys = [int]$spec.Storeys
  $roof = [string]$spec.Roof
  $bw = $w * [double]$spec.Width
  $hasAnnex = [bool]$spec.Annex
  $hasFlag = [bool]$spec.Flag
  $yard = [double]$spec.Yard
  $tint = [int]$spec.Tint

  $walls = @(
    @{ base = (UArgb 255 138 132 120); dark = (UArgb 255 96 92 84);  lit = (UArgb 255 178 172 158) },  # render
    @{ base = (UArgb 255 124 106 94);  dark = (UArgb 255 86 72 64);  lit = (UArgb 255 162 142 126) },  # brick
    @{ base = (UArgb 255 128 130 132); dark = (UArgb 255 88 90 92);  lit = (UArgb 255 168 170 172) }   # concrete
  )[$tint]
  $ink  = UArgb 255 24 26 28
  $roofC= UArgb 255 68 64 60
  $roofL= UArgb 255 104 98 92
  $winD = UArgb 255 42 56 64
  $winL = UArgb 255 104 134 146
  $cx = $w * 0.50

  # sky then ground; the ground line moves with $yard so each building sits differently in frame
  $groundY = $h * (0.845 + 0.045 * $yard)
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 122 132 140) (UArgb 255 44 48 52) ([Math]::Pow($t, 0.75)))
  }
  URectAA $img 0 $groundY $w ($h - $groundY) (UArgb 255 66 70 64)
  URectAA $img 0 $groundY $w ($h*0.016) (UArgb 255 94 98 88)

  # annex: a lower wing on the left, which is the cheapest way to break the box symmetry
  if ($hasAnnex) {
    $aw = $bw * 0.42
    $ax = $cx - $bw/2 - $aw * 0.80
    $ah = ($groundY - $h*0.10) * 0.62
    $ay = $groundY - $ah
    URectAA $img $ax $ay $aw $ah $walls.dark
    URectAA $img $ax $ay $aw ($h*0.020) $walls.lit
    # a single strip window on the annex
    URectAA $img ($ax + $aw*0.18) ($ay + $ah*0.32) ($aw*0.64) ($ah*0.22) $winD
    URectAA $img ($ax + $aw*0.18) ($ay + $ah*0.32) ($aw*0.64) ($ah*0.08) $winL
    # flat annex roof
    URectAA $img ($ax - $w*0.010) ($ay - $h*0.014) ($aw + $w*0.020) ($h*0.020) $roofL
  }

  # main block
  $bx = $cx - $bw/2
  $roofH = switch ($roof) { 'flat' { $h*0.030 } 'hip' { $h*0.105 } 'gable' { $h*0.125 } 'saw' { $h*0.070 } default { $h*0.060 } }
  $by = $h * 0.275
  $bh = $groundY - $by - $roofH
  URectAA $img $bx $by $bw $bh $walls.base
  # vertical face shading: lit left third, shaded right third
  URectAA $img $bx $by ($bw*0.16) $bh $walls.lit
  URectAA $img ($bx + $bw*0.80) $by ($bw*0.20) $bh $walls.dark
  # plinth
  URectAA $img $bx ($groundY - $h*0.028) $bw ($h*0.028) $walls.dark

  # roof per style
  switch ($roof) {
    'flat' {
      # parapet with a slight overhang - a flat-roofed block, common and modern
      URectAA $img ($bx - $w*0.018) ($by - $h*0.026) ($bw + $w*0.036) ($h*0.030) $roofC
      URectAA $img ($bx - $w*0.018) ($by - $h*0.026) ($bw + $w*0.036) ($h*0.010) $roofL
      # rooftop plant box
      URectAA $img ($cx + $bw*0.10) ($by - $h*0.070) ($bw*0.26) ($h*0.046) $walls.dark
    }
    'hip' {
      UPoly $img @(($bx - $w*0.040), ($bx + $bw + $w*0.040), ($bx + $bw - $w*0.050), ($bx + $w*0.050)) `
                  @(($by + $h*0.004), ($by + $h*0.004), ($by - $roofH), ($by - $roofH)) $roofC
      UPoly $img @(($bx - $w*0.040), ($bx + $bw + $w*0.040), ($bx + $bw + $w*0.010), ($bx - $w*0.010)) `
                  @(($by + $h*0.010), ($by + $h*0.010), ($by - $h*0.012), ($by - $h*0.012)) $roofL
    }
    'gable' {
      # a symmetrical pitched roof seen front-on: a triangle over the block
      UPoly $img @(($bx - $w*0.045), ($cx), ($bx + $bw + $w*0.045)) `
                  @(($by + $h*0.004), ($by - $roofH), ($by + $h*0.004)) $roofC
      UPoly $img @(($bx - $w*0.045), ($cx - $w*0.010), ($cx + $w*0.020), ($bx + $bw + $w*0.045)) `
                  @(($by + $h*0.004), ($by - $roofH), ($by - $roofH + $h*0.020), ($by + $h*0.004)) $roofL
    }
    'saw' {
      # sawtooth: an industrial roof, the most distinct silhouette of the four
      $teeth = 4
      for ($k = 0; $k -lt $teeth; $k++) {
        $tx0 = $bx + $k * ($bw / $teeth)
        $tx1 = $tx0 + ($bw / $teeth)
        UPoly $img @($tx0, $tx1, $tx1) @(($by + $h*0.004), ($by + $h*0.004), ($by - $roofH)) $roofC
        UPoly $img @($tx0, $tx1, $tx0) @(($by + $h*0.004), ($by + $h*0.004), ($by - $h*0.016)) $roofL
        # a glazed strip on each riser
        URectAA $img ($tx1 - $w*0.026) ($by - $roofH*0.72) ($w*0.020) ($roofH*0.52) $winL
      }
    }
  }

  # windows: rows by storey count, 3 across, deep-set with a lit upper pane
  $rows = $storeys
  $cols = 3
  $gridW = $bw * 0.72
  $gridH = $bh * 0.66
  $gx = $bx + ($bw - $gridW) / 2
  $gy = $by + $bh * 0.14
  $ww = $gridW / ($cols * 1.42)
  $wh = [Math]::Min($gridH / ($rows * 1.52), $h*0.145)
  for ($r = 0; $r -lt $rows; $r++) {
    for ($c = 0; $c -lt $cols; $c++) {
      $wx = $gx + $gridW * (($c + 0.5) / $cols) - $ww/2
      $wy = $gy + $gridH * (($r + 0.5) / $rows) - $wh/2
      if ($wy + $wh -gt $groundY - $h*0.070) { continue }
      URectAA $img ($wx - $w*0.006) ($wy - $h*0.008) ($ww + $w*0.012) ($wh + $h*0.014) $walls.dark
      URectAA $img $wx $wy $ww $wh $winD
      URectAA $img $wx $wy $ww ($wh*0.30) $winL
      URectAA $img ($wx + $ww/2 - $w*0.003) $wy ($w*0.006) $wh $walls.dark
    }
  }

  # door: a single industrial leaf at the bottom centre, or a pair when the ground is open
  $dw = $bw * 0.16
  $dh = [Math]::Min($bh * 0.30, $h*0.150)
  $dx = $cx - $dw/2
  $dy = $groundY - $dh - $h*0.028
  URectAA $img ($dx - $w*0.008) ($dy - $h*0.012) ($dw + $w*0.016) ($dh + $h*0.024) $walls.dark
  URectAA $img $dx $dy $dw $dh (UArgb 255 76 62 48)
  URectAA $img ($dx + $dw*0.47) ($dy + $h*0.006) ($w*0.006) ($dh - $h*0.012) $ink

  # flag: identity applied once, ON the building
  if ($hasFlag) {
    $mx = $bx + $bw - $w*0.045
    $mTop = $by - $roofH - $h*0.020
    ULine $img $mx ($by + $h*0.10) $mx $mTop ([Math]::Max(1.5, $w*0.013)) $walls.dark
    $fw = $w * 0.105
    $fh = $h * 0.060
    UPoly $img @($mx, ($mx + $fw), ($mx + $fw), $mx) @($mTop, $mTop, ($mTop + $fh/2), ($mTop + $fh/2)) $script:UkrBlue
    UPoly $img @($mx, ($mx + $fw), ($mx + $fw), $mx) @(($mTop + $fh/2), ($mTop + $fh/2), ($mTop + $fh), ($mTop + $fh)) $script:UkrYellow
  }
  return $img
}

# The per-building specs. Distinct silhouettes, one visual language.
function DrawCmdCenter($w, $h) {
  # The command centre is the STARTING BUILDING in all four PlayerTemplates, so it is the first
  # building a player ever sees. It gets the tallest massing, a gable roof, an annex and a flag.
  return DrawCivic $w $h @{ Storeys = 3; Roof = 'gable'; Width = 0.50; Annex = $true;  Flag = $true;  Yard = 0.0; Tint = 0 }
}
function DrawBarracks($w, $h) {
  # low and long, flat roof: a barracks is a hut block, not a palace
  return DrawCivic $w $h @{ Storeys = 2; Roof = 'flat';  Width = 0.62; Annex = $false; Flag = $true;  Yard = 0.3; Tint = 1 }
}
function DrawArmourPlant($w, $h) {
  # a factory: sawtooth roof, wide, no flag (industry, not headquarters)
  return DrawCivic $w $h @{ Storeys = 1; Roof = 'saw';   Width = 0.70; Annex = $true;  Flag = $false; Yard = 0.6; Tint = 2 }
}
function DrawAidDepot($w, $h) {
  # a warehouse: one storey, hip roof, wide door, flag (it is a state depot)
  return DrawCivic $w $h @{ Storeys = 1; Roof = 'hip';   Width = 0.66; Annex = $false; Flag = $true;  Yard = 0.8; Tint = 2 }
}
function DrawVolunteerCentre($w, $h) {
  # a civic hall: two storeys, hip roof, annex, flag
  return DrawCivic $w $h @{ Storeys = 2; Roof = 'hip';   Width = 0.52; Annex = $true;  Flag = $true;  Yard = 0.5; Tint = 0 }
}

function DrawFigure($w, $h, [string]$role) {
  # CSilhouette is authored against $w/$h as fractions, so calling it at 120x96 is a genuine
  # re-render with correct relative geometry, not an upscale. A vector figure has no more detail at
  # 120x96 than at 60x48 - there is nothing to resolve - but it does gain real anti-aliasing, which
  # is what actually improves one.
  #
  # THE 4 VARIANT ROLES: six of the nine infantry roles are shared by two units (Pidryvnyk and
  # Diversant are both 'saboteur'; Volunteer and Mobilisation both 'mob'; TrophyTeam and Sokol both
  # 'marksman'). The first build shipped those pairs as IDENTICAL portraits - measured, identical
  # mean luminance and edge density. Two different units with one picture is a visible defect, so
  # each pair gets a variant that changes POSTURE AND KIT, not colour.
  $base = $role
  $variant = $false
  if ($role -match '^(.*)2$') { $base = $matches[1]; $variant = $true }
  $img = CSilhouette $w $h $base
  if (-not $variant) { return $img }

  $ink  = UArgb 255 24 27 26
  $dark = UArgb 255 62 66 58
  $mid  = UArgb 255 108 112 100
  $lit  = UArgb 255 158 162 146
  $cx = $w * 0.50

  switch ($base) {
    'saboteur' {
      # Pidryvnyk: the charge is CARRIED FORWARD at chest height with both hands and a det cord runs
      # to a clacker. Reads as "about to place it", not "holding a bag".
      UPoly $img @(($cx - $w*0.30), ($cx + $w*0.16), ($cx + $w*0.16), ($cx - $w*0.30)) `
                  @(($h*0.430), ($h*0.430), ($h*0.585), ($h*0.585)) $dark
      URectAA $img ($cx - $w*0.30) ($h*0.430) ($w*0.46) ($h*0.026) $mid
      URectAA $img ($cx - $w*0.055) ($h*0.448) ($w*0.21) ($h*0.120) (UArgb 255 118 104 74)
      URectAA $img ($cx - $w*0.055) ($h*0.448) ($w*0.21) ($h*0.020) $ink
      URectAA $img ($cx + $w*0.020) ($h*0.448) ($w*0.022) ($h*0.120) $ink
      ULine $img ($cx + $w*0.155) ($h*0.500) ($cx + $w*0.285) ($h*0.610) ([Math]::Max(1.0, $h*0.018)) (UArgb 255 176 150 60)
      URectAA $img ($cx + $w*0.245) ($h*0.585) ($w*0.085) ($h*0.075) $ink
      URectAA $img ($cx + $w*0.255) ($h*0.600) ($w*0.065) ($h*0.030) (UArgb 255 168 40 36)
    }
    'mob' {
      # Mobilisation: a SECOND, smaller figure behind the first plus a raised placard, so the unit
      # reads as a crowd being raised rather than one irregular with a pipe.
      # PLACEMENT NOTE: the sign must sit CLEAR of the front figure's helmet, which spans
      # cx +/- 0.135w. The first version put it at cx - 0.10w and it landed across the face - a white
      # box where an eye should be (preview\_z_inf2.png). It now sits at the far left, above the
      # SECOND figure, and the raised arm reaches outward to it rather than across the torso.
      $bx = $cx - $w*0.290
      UDisc $img $bx ($h*0.300) ($w*0.070) $dark
      UPoly $img @(($bx - $w*0.115), ($bx + $w*0.115), ($bx + $w*0.095), ($bx - $w*0.095)) `
                  @(($h*0.375), ($h*0.375), ($h*0.585), ($h*0.585)) $dark
      UPoly $img @(($bx - $w*0.075), ($bx + $w*0.075), ($bx + $w*0.062), ($bx - $w*0.062)) `
                  @(($h*0.395), ($h*0.395), ($h*0.560), ($h*0.560)) $mid
      # raised arm out to the left, holding the placard's stick
      ULine $img ($bx - $w*0.02) ($h*0.400) ($bx - $w*0.105) ($h*0.230) ([Math]::Max(1.0, $h*0.030)) $mid
      # placard: a small sign on a stick, above and left of the second figure
      $sx = $bx - $w*0.150
      ULine $img $sx ($h*0.235) $sx ($h*0.395) ([Math]::Max(1.0, $w*0.016)) $ink
      URectAA $img ($sx - $w*0.090) ($h*0.075) ($w*0.180) ($h*0.165) (UArgb 255 202 204 196)
      URectAA $img ($sx - $w*0.090) ($h*0.075) ($w*0.180) ($h*0.022) $mid
      # two lines of "text" so it reads as a sign and not a blank card
      URectAA $img ($sx - $w*0.060) ($h*0.130) ($w*0.120) ($h*0.016) (UArgb 255 96 98 94)
      URectAA $img ($sx - $w*0.060) ($h*0.175) ($w*0.090) ($h*0.016) (UArgb 255 96 98 94)
    }
    'marksman' {
      # TrophyTeam: a slung tow strap, two magazines taped together, and a captured-pattern helmet
      # cover. The read is "we took this off them and we are using it".
      ULine $img ($cx - $w*0.24) ($h*0.400) ($cx + $w*0.20) ($h*0.245) ([Math]::Max(1.0, $h*0.030)) (UArgb 255 92 84 60)
      ULine $img ($cx + $w*0.20) ($h*0.245) ($cx + $w*0.24) ($h*0.430) ([Math]::Max(1.0, $h*0.024)) (UArgb 255 92 84 60)
      URectAA $img ($cx - $w*0.055) ($h*0.400) ($w*0.048) ($h*0.090) $ink
      URectAA $img ($cx + $w*0.000) ($h*0.400) ($w*0.048) ($h*0.090) $ink
      URectAA $img ($cx - $w*0.060) ($h*0.428) ($w*0.115) ($h*0.020) (UArgb 255 198 200 190)
      UPoly $img @(($cx - $w*0.130), ($cx + $w*0.030), ($cx + $w*0.020), ($cx - $w*0.125)) `
                  @(($h*0.112), ($h*0.112), ($h*0.155), ($h*0.158)) (UArgb 255 84 96 66)
      UPoly $img @(($cx + $w*0.030), ($cx + $w*0.132), ($cx + $w*0.118), ($cx + $w*0.020)) `
                  @(($h*0.114), ($h*0.114), ($h*0.155), ($h*0.155)) (UArgb 255 66 72 52)
    }
    'rifle' {
      # Vesna (hero): weapon at rest, muzzle down, both hands on it, helmet lamp, rank tab.
      # A hero portrait should read calm and senior, not mid-assault.
      ULine $img ($cx - $w*0.20) ($h*0.600) ($cx + $w*0.16) ($h*0.330) ([Math]::Max(1.0, $h*0.052)) $ink
      ULine $img ($cx - $w*0.20) ($h*0.600) ($cx - $w*0.10) ($h*0.520) ([Math]::Max(1.0, $h*0.034)) $dark
      URectAA $img ($cx - $w*0.235) ($h*0.590) ($w*0.060) ($h*0.045) $mid
      URectAA $img ($cx + $w*0.055) ($h*0.108) ($w*0.042) ($h*0.038) (UArgb 255 52 56 58)
      UDisc $img ($cx + $w*0.076) ($h*0.126) ($w*0.016) (UArgb 255 246 240 200)
      URectAA $img ($cx - $w*0.045) ($h*0.360) ($w*0.070) ($h*0.026) $script:UkrYellow
    }
  }
  return $img
}

# A T-64 portrait. There is no base `_L` for a T-64 (GLALightTank's own portrait in retail is
# SNDozer_L - a dozer, which is why it reads as nothing in particular). Drawn as a turret-and-hull
# icon in the same four-value language as the hardware plates: silhouette first, then the marking.
function DrawTank($w, $h) {
  $img = UImg $w $h 0
  # field: overcast, cool - matches the graded vehicle plates rather than the desert originals
  for ($y = 0; $y -lt $h; $y++) {
    $t = $y / [double]($h - 1)
    URectAA $img 0 $y $w 1.0 (UMix (UArgb 255 116 122 128) (UArgb 255 44 48 52) ([Math]::Pow($t, 0.85)))
  }
  $ink  = UArgb 255 26 28 30
  $dark = UArgb 255 54 58 62
  $mid  = UArgb 255 88 94 98
  $lit  = UArgb 255 132 138 142
  $rim  = UArgb 255 186 192 194
  $cx = $w * 0.50
  # ground shadow
  UPoly $img @(($cx - $w*0.40), ($cx + $w*0.40), ($cx + $w*0.34), ($cx - $w*0.34)) @(($h*0.895), ($h*0.895), ($h*0.845), ($h*0.845)) (UArgb 120 12 14 16)
  # track run: a dark band with road wheels showing as lighter discs
  UPoly $img @(($cx - $w*0.40), ($cx + $w*0.40), ($cx + $w*0.40), ($cx - $w*0.40)) @(($h*0.700), ($h*0.690), ($h*0.845), ($h*0.855)) $ink
  for ($k = 0; $k -lt 5; $k++) {
    $wx = $cx - $w*0.31 + $k * $w*0.155
    UDisc $img $wx ($h*0.775) ($w*0.052) $dark
    UDisc $img $wx ($h*0.775) ($w*0.026) $mid
  }
  # hull: a long low wedge, wider at the rear
  UPoly $img @(($cx - $w*0.40), ($cx + $w*0.40), ($cx + $w*0.36), ($cx - $w*0.34)) @(($h*0.640), ($h*0.640), ($h*0.720), ($h*0.720)) $mid
  UPoly $img @(($cx - $w*0.40), ($cx - $w*0.10), ($cx - $w*0.10), ($cx - $w*0.34)) @(($h*0.640), ($h*0.560), ($h*0.640), ($h*0.720)) $lit
  # glacis highlight and lower hull shadow
  UPoly $img @(($cx - $w*0.34), ($cx - $w*0.10), ($cx - $w*0.10), ($cx - $w*0.32)) @(($h*0.652), ($h*0.572), ($h*0.586), ($h*0.664)) $rim
  UPoly $img @(($cx - $w*0.34), ($cx + $w*0.36), ($cx + $w*0.36), ($cx - $w*0.34)) @(($h*0.690), ($h*0.690), ($h*0.720), ($h*0.720)) $dark
  # turret: a squat dome, not a box - the T-64 read is the low rounded turret
  UDisc $img ($cx - $w*0.04) ($h*0.505) ($w*0.150) $mid
  UDisc $img ($cx - $w*0.055) ($h*0.495) ($w*0.115) $lit
  UPoly $img @(($cx - $w*0.19), ($cx + $w*0.11), ($cx + $w*0.09), ($cx - $w*0.17)) @(($h*0.545), ($h*0.545), ($h*0.610), ($h*0.610)) $dark
  # gun barrel, long and thin, pointing left with a bore evacuator
  ULine $img ($cx - $w*0.12) ($h*0.520) ($cx - $w*0.52) ($h*0.500) ($h*0.036) $dark
  ULine $img ($cx - $w*0.12) ($h*0.516) ($cx - $w*0.52) ($h*0.496) ($h*0.014) $lit
  URectAA $img ($cx - $w*0.30) ($h*0.492) ($w*0.058) ($h*0.040) $ink
  # commander's cupola + machine gun so it is not read as a self-propelled gun
  UDisc $img ($cx + $w*0.055) ($h*0.455) ($w*0.040) $dark
  ULine $img ($cx + $w*0.055) ($h*0.455) ($cx + $w*0.055) ($h*0.380) ([Math]::Max(1.0, $w*0.014)) $ink
  # stowage box on the rear deck, a small asymmetric detail that makes it read as a real vehicle
  URectAA $img ($cx + $w*0.20) ($h*0.585) ($w*0.110) ($h*0.055) $dark
  URectAA $img ($cx + $w*0.20) ($h*0.585) ($w*0.110) ($h*0.012) $mid
  return $img
}

# ------------------------------------------------------------------ build
$sheet = UImg $SheetSize $SheetSize (UArgb 255 0 0 0)
$log = @()
$i = 0
foreach ($s in $subjects) {
  Write-Host ("[{0,2}/{1}] {2}" -f ($i + 1), $subjects.Count, $s.K)
  $w = $CellW; $h = $CellH
  if ($s.Src) {
    # base rect comes from the retail index, looked up by name so a typo fails loudly
    if (-not $script:BaseIndex) {
      $script:BaseIndex = @{}
      foreach ($f in (Get-ChildItem 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages' -Recurse -Filter *.ini)) {
        $lines = [System.IO.File]::ReadAllLines($f.FullName)
        $cur = $null
        for ($j = 0; $j -lt $lines.Count; $j++) {
          $t = $lines[$j] -replace '\s*;.*$', ''
          if ($t -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $script:BaseIndex[$cur] = @{ T = ''; L = 0; tp = 0; R = 0; B = 0 }; continue }
          if (-not $cur) { continue }
          if ($t -match '^\s*Texture\s*=\s*(\S+)') { $script:BaseIndex[$cur].T = $matches[1] }
          if ($t -match '^\s*Coords\s*=\s*(.+)$') {
            $n = @([regex]::Matches($matches[1], '-?\d+') | ForEach-Object { [int]$_.Value })
            if ($n.Count -ge 4) { $script:BaseIndex[$cur].L = $n[0]; $script:BaseIndex[$cur].tp = $n[1]; $script:BaseIndex[$cur].R = $n[2]; $script:BaseIndex[$cur].B = $n[3] }
          }
          if ($t -match '^\s*End\s*$') { $cur = $null }
        }
      }
    }
    if (-not $script:BaseIndex.ContainsKey($s.Src)) { throw "unknown base portrait source: $($s.Src)" }
    $bi = $script:BaseIndex[$s.Src]
    $img = CLoadBase $BaseDir $bi.T $bi.L $bi.tp $bi.R $bi.B
  } elseif ($s.Role -eq 'tank') {
    $img = DrawTank $w $h
  } elseif ($s.Role -eq 'rebuild') {
    $img = DrawRebuildSite $w $h
  } elseif ($s.Role -eq 'aapost') {
    $img = DrawAaPost $w $h
  } elseif ($s.Role -eq 'himars') {
    $img = DrawHimars $w $h
  } elseif ($s.Role -eq 'officers') {
    $img = DrawOfficersHouse $w $h
  } elseif ($s.Role -eq 'pidpillia') {
    $img = DrawPidpillia $w $h
  } elseif ($s.Role -eq 'cmdcenter') {
    $img = DrawCmdCenter $w $h
  } elseif ($s.Role -eq 'barracks') {
    $img = DrawBarracks $w $h
  } elseif ($s.Role -eq 'armourplant') {
    $img = DrawArmourPlant $w $h
  } elseif ($s.Role -eq 'aiddepot') {
    $img = DrawAidDepot $w $h
  } elseif ($s.Role -eq 'volunteer') {
    $img = DrawVolunteerCentre $w $h
  } elseif ($s.Role -like 'drone:*') {
    $img = DrawDrone $w $h ($s.Role.Split(':')[1])
  } else {
    $img = DrawFigure $w $h $s.Role
  }

  if ($img.W -ne $w -or $img.H -ne $h) {
    $srcW = $img.W; $srcH = $img.H
    $img = PFit $img $w $h
    $scaled = "${srcW}x${srcH}->${w}x${h}"
  } else { $scaled = '' }

  # ---- the SAME grade/vignette/marking chain the cameos use, at this size
  if ($s.Src) {
    $bm = PBusyMap $img 2
    PGrade $img $bm
    PVignette $img $(if ($s.Tier -eq 'building') { 0.16 } else { 0.18 })
    PMarkings $img $s.Tier
  }
  PGrain $img 2.0 (31 + $i)

  # ---- 4 px national rule (the cameo carries 3 px at 60x48; 4 reads right at 120x96)
  for ($y = $h - 4; $y -lt $h; $y++) {
    $band = if ($y -lt $h - 2) { $script:UkrBlue } else { $script:UkrYellow }
    for ($x = 0; $x -lt $w; $x++) {
      $img.Px[$y * $w + $x] = UArgb 210 (UR $band) (UG $band) (UB $band)
    }
  }

  # ---- blit at the base-grid pitch
  $col = $i % $CellsPerRow
  $row = [int][Math]::Floor($i / $CellsPerRow)
  $dx = 1 + $col * $PitchX
  $dy = 1 + $row * $PitchY
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $img.Px[$y * $w + $x]
      if ((UA $c) -eq 0) { continue }
      USet $sheet ($dx + $x) ($dy + $y) $c
    }
  }
  $log += [pscustomobject]@{ Key = $s.K; Name = "UkrPortrait_$($s.K)"; Source = $(if ($s.Src) { $s.Src } else { 'drawn:' + $s.Role }); X = $dx; Y = $dy; Obj = $s.Obj; Scaled = $scaled }
  $i++
}

if ($i -gt ($CellsPerRow * [int][Math]::Floor($SheetSize / $PitchY))) {
  throw "portrait set overflows the ${SheetSize}x${SheetSize} sheet at $PitchX x $PitchY pitch"
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
$bytes = WriteTga32 (Join-Path $OutDir $SheetName) $SheetSize $SheetSize $sheet.Px
"wrote $SheetName  ${SheetSize}x${SheetSize}  $bytes bytes  ($i portraits)"

# ---- MappedImage fragment (ONE source of truth; UiWriteIni.ps1 appends it)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('; ===== PORTRAITS-BEGIN (generated by tools\BuildUkrPortraits.ps1) =====')
[void]$sb.AppendLine('; 120x96 SelectPortrait art. `SelectPortrait` is a DIFFERENT ThingTemplate field from')
[void]$sb.AppendLine('; `ButtonImage`; the cameo pass repointed ButtonImage and never this one, so the portrait')
[void]$sb.AppendLine('; window in the build bar was still base-game GLA art.')
[void]$sb.AppendLine("; Sheet $SheetName is ${SheetSize}x${SheetSize}, ${CellW}x${CellH} cells on a ${PitchX}x${PitchY} pitch.")
[void]$sb.AppendLine('; These are the SAME RENDER as the matching 60x48 cameo, rebuilt at native 120x96 from the')
[void]$sb.AppendLine('; base `_L` source - not an upscale. See tools\ProbePortraitMatch.ps1.')
[void]$sb.AppendLine('')
foreach ($r in $log) {
  [void]$sb.AppendLine("; $($r.Obj)  <- was $($r.Source)")
  [void]$sb.AppendLine("MappedImage $($r.Name)")
  [void]$sb.AppendLine("  Texture = $SheetName")
  [void]$sb.AppendLine("  TextureWidth = $SheetSize")
  [void]$sb.AppendLine("  TextureHeight = $SheetSize")
  [void]$sb.AppendLine("  Coords = Left:$($r.X) Top:$($r.Y) Right:$($r.X + $CellW) Bottom:$($r.Y + $CellH)")
  [void]$sb.AppendLine('  Status = NONE')
  [void]$sb.AppendLine('End')
  [void]$sb.AppendLine('')
}
[void]$sb.AppendLine('; ===== PORTRAITS-END =====')
[System.IO.File]::WriteAllText($FragOut, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
"wrote $FragOut  ($($log.Count) MappedImage blocks)"

# ---- preview: the whole sheet at 2x, labelled by index. One file, inspected by a human.
New-Item -ItemType Directory -Force $PreviewDir | Out-Null
$scale = 2
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($SheetSize * $scale), [int]($SheetSize * $scale))
for ($y = 0; $y -lt $SheetSize; $y++) {
  for ($x = 0; $x -lt $SheetSize; $x++) {
    $c = $sheet.Px[$y * $SheetSize + $x]
    $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
    for ($sy = 0; $sy -lt $scale; $sy++) { for ($sx = 0; $sx -lt $scale; $sx++) { $bmp.SetPixel($x * $scale + $sx, $y * $scale + $sy, $col) } }
  }
}
$bmp.Save((Join-Path $PreviewDir 'ukr_portraits_sheet_2x.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# ---- per-cell metrics, so "is it blank / is it dim / does it have structure" is checkable
''
'{0,-22} {1,-22} {2,-18} {3,4} {4,4} {5,4} {6,5} {7,5}' -f 'MappedImage','source','object','meanL','meanA','SD','edge','cells'
$allL = @()
foreach ($r in $log) {
  $sumL = 0.0; $sumA = 0.0; $n = 0; $ls = New-Object System.Collections.Generic.List[double]
  for ($y = 0; $y -lt $CellH; $y++) {
    for ($x = 0; $x -lt $CellW; $x++) {
      $c = $sheet.Px[($r.Y + $y) * $SheetSize + ($r.X + $x)]
      $l = 0.299 * (UR $c) + 0.587 * (UG $c) + 0.114 * (UB $c)
      $sumL += $l; $sumA += (UA $c); $ls.Add($l); $n++
    }
  }
  $mL = $sumL / $n; $allL += $mL
  $sd = 0.0; foreach ($v in $ls) { $sd += ($v - $mL) * ($v - $mL) }
  $sd = [Math]::Sqrt($sd / $n)
  # edge density: mean absolute luminance step across 4-neighbours
  $e = 0.0; $en = 0
  for ($y = 1; $y -lt $CellH - 1; $y++) {
    for ($x = 1; $x -lt $CellW - 1; $x++) {
      $c0 = $sheet.Px[($r.Y + $y) * $SheetSize + ($r.X + $x)]
      $l0 = 0.299 * (UR $c0) + 0.587 * (UG $c0) + 0.114 * (UB $c0)
      foreach ($o in @(@(1,0), @(-1,0), @(0,1), @(0,-1))) {
        $c1 = $sheet.Px[($r.Y + $y + $o[1]) * $SheetSize + ($r.X + $x + $o[0])]
        $l1 = 0.299 * (UR $c1) + 0.587 * (UG $c1) + 0.114 * (UB $c1)
        $e += [Math]::Abs($l1 - $l0); $en++
      }
    }
  }
  $r.Name 2>$null | Out-Null
  '{0,-22} {1,-22} {2,-18} {3,4:N0} {4,4:N0} {5,4:N0} {6,5:N2}' -f ("UkrPortrait_" + $r.Key), $r.Source, $r.Obj, $mL, ($sumA / $n), $sd, ($e / $en)
}
''
"set mean luminance : $([Math]::Round((($allL | Measure-Object -Average).Average), 1))"
"portraits built    : $($log.Count)"
"distinct objects   : $((($log.Obj | Sort-Object -Unique)).Count)"
