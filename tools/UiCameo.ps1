# UiCameo.ps1 - build the Ukraine cameo set from the base GLA/USA/China cameos.
#
# WHY ROUTE (a) - restyle the existing cameo art:
#   The base cameos are 60x48 photographs of the actual donor models, on a hot desert
#   background. Two things in them say "GLA": the orange/tan colour cast, and the
#   background. Everything else is hardware we actually field. Recolouring the *hulls*
#   would violate DESIGN-LAW L1 (heterogeneity is the aesthetic) and would also be a lie -
#   a Leopard does not look like a Technical. So we do what the law says instead:
#     "Coherence comes from the markings, not the hulls. ... Apply the marking overlay;
#      leave the base vehicle as it is."
#   Plus a colour grade, because a hot orange cameo in a grid of 12 buttons is what makes
#   the control bar read as GLA regardless of what is drawn on the vehicle.
#
# EXCEPTION - personnel cameos are replaced, not restyled:
#   SUWorker / SURebel / SURPG / SUTerrorist / SUHijacker / SUAngryMob / SUSaboteur /
#   SUJermanKell1 / SNBLKLotus2 are photographs of GLA militia figures. No amount of
#   blue/yellow tape turns a keffiyeh into a Ukrainian soldier, and ship it would be
#   worse than leaving GLA art. These get a deliberate silhouette icon instead, with the
#   national marking, and are listed as such in the report.
#
# Everything is [int] ARGB top-down via UiArt.ps1. No models, no shaders, no deploy.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# ------------------------------------------------------------------ IO
function CLoadBase([string]$texDir, [string]$texture, [int]$l, [int]$t, [int]$r, [int]$b) {
  $path = Join-Path $texDir $texture
  if (-not (Test-Path $path)) {
    $hit = Get-ChildItem $texDir -Recurse -File -Filter $texture | Select-Object -First 1
    if (-not $hit) { throw "base texture missing: $texture" }
    $path = $hit.FullName
  }
  $img = ReadTga $path
  $w = $r - $l; $h = $b - $t
  $out = UImg $w $h 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $gx = $l + $x; $gy = $t + $y
      if ($gx -lt 0 -or $gy -lt 0 -or $gx -ge $img.W -or $gy -ge $img.H) { continue }
      $out.Px[$y * $w + $x] = $img.Px[$gy * $img.W + $gx]
    }
  }
  return $out
}
function CSavePng($img, [string]$path, [int]$scale = 1) {
  $w = $img.W * $scale; $h = $img.H * $scale
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$w, [int]$h)
  for ($y = 0; $y -lt $img.H; $y++) {
    for ($x = 0; $x -lt $img.W; $x++) {
      $c = $img.Px[$y * $img.W + $x]
      $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
      for ($sy = 0; $sy -lt $scale; $sy++) { for ($sx = 0; $sx -lt $scale; $sx++) { $bmp.SetPixel($x * $scale + $sx, $y * $scale + $sy, $col) } }
    }
  }
  $d = Split-Path $path -Parent
  if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
function CSaveTga($img, [string]$path) {
  return WriteTga32 $path $img.W $img.H $img.Px
}

# ------------------------------------------------------------------ colour grade
# MEASURED DECISION (see mod\work\ui\GRADE-STUDY.md; study render UiGradeStudy.ps1):
#   four candidate grades were rendered side by side over five cameo types.
#   A "global cool balance" and B "desaturate then cool" both fail: they turn an olive-drab
#   Marauder grey and turn a tan Technical pale, i.e. they normalise the equipment, which is
#   DESIGN-LAW L1's specific prohibition.
#   C "hue-selective neutralisation" is the winner: sand and sky haze go cool-grey, the
#   vehicle's own tan/olive survives almost untouched. No connectivity search, so it cannot
#   leak the way a flood-fill does (a tan Battle Bus is, colour-wise, sand).
#   D (C + environment darkening) was rejected: it crushes the Marauder's mid-tones.
#
# So: neutralise on an "orange-ness" weight - red clearly dominant over blue, and mid-to-bright.
# Dark or olive hardware scores ~0 and is left exactly as the artist drew it.
function COrangeW([int]$r, [int]$g, [int]$b) {
  $l = (0.299 * $r + 0.587 * $g + 0.114 * $b) / 255.0
  $dom = [Math]::Max(0.0, [Math]::Min(1.0, ($r - $b) / 90.0))
  $val = [Math]::Max(0.0, [Math]::Min(1.0, ($l - 0.22) / 0.40))
  return [Math]::Min(1.0, $dom * $val * 1.25)
}
# Local "busy-ness" = how much luminance structure is in the 3x3 neighbourhood. A vehicle hull
# is full of panel lines, rivets, tracks and highlights; open sand and sky are smooth. We use
# this to PROTECT the equipment, which colour alone cannot do: a tan Technical is, colour-wise,
# indistinguishable from the desert it is parked on.
function CBusyMap($img) {
  $w = $img.W; $h = $img.H
  $busy = New-Object 'double[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $l0 = ULum $img.Px[$i]
      $mx = 0.0
      for ($oy = -1; $oy -le 1; $oy++) {
        for ($ox = -1; $ox -le 1; $ox++) {
          if ($ox -eq 0 -and $oy -eq 0) { continue }
          $xx = $x + $ox; $yy = $y + $oy
          if ($xx -lt 0 -or $yy -lt 0 -or $xx -ge $w -or $yy -ge $h) { continue }
          $d = [Math]::Abs((ULum $img.Px[$yy * $w + $xx]) - $l0)
          if ($d -gt $mx) { $mx = $d }
        }
      }
      $busy[$i] = [Math]::Min(1.0, $mx / 42.0)
    }
  }
  return @{ W = $w; H = $h; V = $busy }
}
# Grade: neutralise desert on FLAT orange regions only. Protected by local detail, so a tan
# truck keeps its paint while the sand and haze behind it go cool grey (DESIGN-LAW L1).
function CGrade($img, [double]$strength = 0.92, [double]$cool = 1.0, [hashtable]$busyMap = $null) {
  if ($null -eq $busyMap) { $busyMap = CBusyMap $img }
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    $a = UA $c
    if ($a -eq 0) { continue }
    $r = [double](UR $c); $g = [double](UG $c); $b = [double](UB $c)
    $l = 0.299 * $r + 0.587 * $g + 0.114 * $b
    $t = $l / 255.0
    $o = (COrangeW (UR $c) (UG $c) (UB $c)) * $strength
    # Protect hardware: the busier the neighbourhood, the less we neutralise. The floor and
    # gain are tuned against the full 47-cameo sheet - too high and leftover desert survives in
    # the corners (seen on the Scorpion), too low and tan hulls get bleached.
    $protect = [Math]::Max(0.0, [Math]::Min(1.0, ($busyMap.V[$i] - 0.30) * 1.45))
    $o = $o * (1.0 - $protect)
    if ($o -gt 0) {
      # target: cool desaturated grey of the same value - overcast light, not desert noon
      $tr = $l * 0.88
      $tg = $l * 0.95
      $tb = $l * 1.10
      $r = $r * (1 - $o) + $tr * $o
      $g = $g * (1 - $o) + $tg * $o
      $b = $b * (1 - $o) + $tb * $o
    }
    # a small global cool bias so all plates sit with the cooler control bar
    $r -= 6 * $t * $cool
    $b += 10 * $t * $cool
    $r = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($r)))
    $g = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($g)))
    $b = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($b)))
    $img.Px[$i] = (UArgb $a $r $g $b)
  }
  return $busyMap
}

function CVignette($img, [double]$strength = 0.42) {
  $cx = ($img.W - 1) / 2.0; $cy = ($img.H - 1) / 2.0
  $maxd = [Math]::Sqrt($cx * $cx + $cy * $cy)
  for ($y = 0; $y -lt $img.H; $y++) {
    for ($x = 0; $x -lt $img.W; $x++) {
      $i = $y * $img.W + $x
      $c = $img.Px[$i]
      if ((UA $c) -eq 0) { continue }
      $d = [Math]::Sqrt([Math]::Pow($x - $cx, 2) + [Math]::Pow($y - $cy, 2)) / $maxd
      $f = 1.0 - $strength * [Math]::Pow($d, 2.2)
      $img.Px[$i] = (UArgb (UA $c) ([int]((UR $c) * $f)) ([int]((UG $c) * $f)) ([int]((UB $c) * $f)))
    }
  }
}
# A little film-style grain. Real photographs of real vehicles are not airbrushed, and a
# dead-flat cameo next to a base-game one looks like a placeholder (DESIGN-LAW L8 spirit).
function CGrain($img, [double]$amt = 5.0, [int]$seed = 7) {
  $s = $seed
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    if ((UA $c) -eq 0) { continue }
    $s = ($s * 1103515245 + 12345) -band 0x7FFFFFFF
    $n = (($s -shr 16) -band 0xFF) / 255.0 - 0.5
    $dv = [int][Math]::Round($n * $amt * 2)
    $img.Px[$i] = (UArgb (UA $c) ([int][Math]::Max(0, [Math]::Min(255, (UR $c) + $dv))) ([int][Math]::Max(0, [Math]::Min(255, (UG $c) + $dv))) ([int][Math]::Max(0, [Math]::Min(255, (UB $c) + $dv))))
  }
}

# ------------------------------------------------------------------ silhouette icon
# Deliberate icon style for the cameos whose base photograph is a GLA militia figure.
#
# A flat black silhouette does not work here: at 60x48 on a dark control bar it is a blob, and
# the player cannot tell a rifleman from an RPG team. Real Ukrainian infantry cameos need LIGHT.
# So the figure is built in four values - rim light, lit face, mid, shadow - which is exactly
# how the base game's own infantry cameos read, and it is what makes the armband legible.
function CSilhouette($w, $h, [string]$role = 'rifle', [switch]$NoBackdrop) {
  $img = UImg $w $h 0
  if (-not $NoBackdrop) {
    # olive-grey field, lit from upper left, matching the graded vehicle cameos
    for ($y = 0; $y -lt $h; $y++) {
      $t = $y / [double][Math]::Max(1, $h - 1)
      $col = UMix (UArgb 255 96 102 92) (UArgb 255 30 34 31) ([Math]::Pow($t, 0.85))
      URectAA $img 0 $y $w 1.0 $col
    }
    # dusty haze band at the horizon
    for ($y = [int]($h * 0.55); $y -lt [int]($h * 0.78); $y++) {
      $t = 1.0 - [Math]::Abs(($y - $h * 0.66) / ($h * 0.11))
      if ($t -le 0) { continue }
      URectAA $img 0 $y $w 1.0 (UArgb ([int](30 * $t)) 200 192 170)
    }
    # ground line
    URectAA $img 0 ([int]($h * 0.85)) $w ($h * 0.15) (UArgb 255 62 58 48)
    for ($y = [int]($h * 0.85); $y -lt $h; $y++) {
      $t = ($y - $h * 0.85) / ($h * 0.15)
      URectAA $img 0 $y $w 1.0 (UArgb ([int](80 * (1 - $t))) 30 28 24)
    }
  }

  # value ladder - four steps, all warm-grey so it reads as cloth and webbing, not a cut-out
  $vRim  = UArgb 255 206 208 190   # upper-left rim light
  $vLit  = UArgb 255 158 162 146   # lit side
  $vMid  = UArgb 255 108 112 100   # mid tone
  $vDark = UArgb 255  62  66  58   # shadow side
  $vInk  = UArgb 255  30  33  30   # boots / weapon furniture
  $cx = $w * 0.5

  # ---- ground shadow under the boots
  UPoly $img @(($cx - $w*0.26), ($cx + $w*0.26), ($cx + $w*0.15), ($cx - $w*0.17)) @(($h*0.945), ($h*0.945), ($h*0.915), ($h*0.915)) (UArgb 110 10 10 8)

  if ($role -eq 'drone') {
    # A drone cameo must NOT contain a soldier: the whole point of the unit is that there is
    # nobody in it. Body omitted entirely.
    $dcx = $cx; $dcy = $h * 0.47
    # X-frame arms
    ULine $img ($dcx - $w*0.30) ($dcy - $h*0.19) ($dcx + $w*0.30) ($dcy + $h*0.19) ($h*0.048) $vMid
    ULine $img ($dcx + $w*0.30) ($dcy - $h*0.19) ($dcx - $w*0.30) ($dcy + $h*0.19) ($h*0.048) $vMid
    # lit top edge of the arms
    ULine $img ($dcx - $w*0.30) ($dcy - $h*0.205) ($dcx + $w*0.30) ($dcy + $h*0.175) ($h*0.014) $vRim
    # body
    UDisc $img $dcx $dcy ($w*0.098) $vDark
    UDisc $img ($dcx - $w*0.012) ($dcy - $h*0.014) ($w*0.062) $vMid
    # camera bump
    UDisc $img $dcx ($dcy + $h*0.038) ($w*0.030) $vInk
    # motors + props
    foreach ($o in @(@(-0.30,-0.19), @(0.30,-0.19), @(-0.30,0.19), @(0.30,0.19))) {
      $mx = $dcx + $w*$o[0]; $my = $dcy + $h*$o[1]
      UDisc $img $mx $my ($w*0.040) $vInk
      URing $img $mx $my ($w*0.078) ($w*0.011) (UArgb 200 198 202 206)
    }
    # underslung munition, faction yellow - reads instantly as a live FPV
    URectAA $img ($dcx - $w*0.036) ($dcy + $h*0.052) ($w*0.072) ($h*0.115) $script:UkrYellow
    URectAA $img ($dcx - $w*0.036) ($dcy + $h*0.052) ($w*0.072) ($h*0.018) $vInk
    # fibre-optic spool cylinder on the spine - the 2024+ Ukraine signature
    URing $img $dcx ($dcy - $h*0.115) ($w*0.052) ($w*0.019) (UArgb 240 200 202 196)
    URectAA $img ($dcx - $w*0.010) ($dcy - $h*0.130) ($w*0.020) ($h*0.030) (UArgb 240 200 202 196)
    return $img
  }

  # ---- legs: far leg darker, near leg lit. Two values = depth without a model.
  UPoly $img @(($cx - $w*0.215), ($cx - $w*0.035), ($cx + $w*0.012), ($cx - $w*0.115)) @(($h*0.555), ($h*0.555), ($h*0.935), ($h*0.935)) $vDark
  UPoly $img @(($cx + $w*0.015), ($cx + $w*0.185), ($cx + $w*0.275), ($cx + $w*0.105)) @(($h*0.555), ($h*0.555), ($h*0.935), ($h*0.935)) $vMid
  # boots
  UPoly $img @(($cx - $w*0.125), ($cx - $w*0.005), ($cx + $w*0.035), ($cx - $w*0.09)) @(($h*0.90), ($h*0.90), ($h*0.945), ($h*0.945)) $vInk
  UPoly $img @(($cx + $w*0.095), ($cx + $w*0.215), ($cx + $w*0.295), ($cx + $w*0.175)) @(($h*0.90), ($h*0.90), ($h*0.945), ($h*0.945)) $vInk

  # ---- torso: plate carrier over a smock. Shoulders wider than hips = reads as armour.
  UPoly $img @(($cx - $w*0.235), ($cx + $w*0.235), ($cx + $w*0.185), ($cx - $w*0.185)) @(($h*0.300), ($h*0.300), ($h*0.585), ($h*0.585)) $vMid
  # lit near side of the torso
  UPoly $img @(($cx + $w*0.02), ($cx + $w*0.235), ($cx + $w*0.185), ($cx + $w*0.02)) @(($h*0.300), ($h*0.300), ($h*0.585), ($h*0.585)) $vLit
  # plate carrier: a slightly darker panel across the chest with a hard bottom edge
  UPoly $img @(($cx - $w*0.165), ($cx + $w*0.175), ($cx + $w*0.155), ($cx - $w*0.150)) @(($h*0.355), ($h*0.352), ($h*0.520), ($h*0.523)) $vDark
  # magazine pouches: three small blocks on the carrier - the single most "modern infantry" cue
  for ($k = 0; $k -lt 3; $k++) {
    $px = $cx - $w*0.095 + $k * $w*0.085
    URectAA $img ($px) ($h*0.395) ($w*0.062) ($h*0.082) $vInk
    URectAA $img ($px) ($h*0.395) ($w*0.062) ($h*0.012) $vMid
  }

  # ---- head: helmet covers most of it; a thin lit slice of face on the near side
  UDisc $img $cx ($h*0.212) ($w*0.108) $vMid
  UPoly $img @(($cx - $w*0.135), ($cx + $w*0.135), ($cx + $w*0.118), ($cx - $w*0.118)) @(($h*0.093), ($h*0.093), ($h*0.196), ($h*0.196)) $vDark
  # rim light along the top-left of the helmet
  UPoly $img @(($cx - $w*0.128), ($cx - $w*0.010), ($cx - $w*0.020), ($cx - $w*0.122)) @(($h*0.108), ($h*0.092), ($h*0.105), ($h*0.130)) $vRim
  # face slice (near side, catching light)
  UPoly $img @(($cx + $w*0.010), ($cx + $w*0.092), ($cx + $w*0.072), ($cx + $w*0.008)) @(($h*0.183), ($h*0.178), ($h*0.255), ($h*0.258)) (UArgb 255 150 132 108)
  # eye / brow shadow
  URectAA $img ($cx + $w*0.020) ($h*0.205) ($w*0.060) ($h*0.020) $vDark

  # ---- blue/yellow armband on the near upper arm - this is the Ukrainian tell
  $bw = $w * 0.100
  $bx = $cx + $w * 0.115
  $by = $h * 0.330
  URectAA $img $bx $by $bw ($h*0.040) $script:UkrBlue
  URectAA $img $bx ($by + $h*0.040) $bw ($h*0.040) $script:UkrYellow
  # arm under the band, so it is not floating
  UPoly $img @(($cx + $w*0.100), ($cx + $w*0.205), ($cx + $w*0.185), ($cx + $w*0.085)) @(($h*0.345), ($h*0.330), ($h*0.470), ($h*0.480)) $vMid

  # ---- weapon
  if ($role -eq 'rpg') {
    # launcher tube over the shoulder, cone forward, backblast flared behind
    ULine $img ($cx - $w*0.33) ($h*0.315) ($cx + $w*0.30) ($h*0.268) ($h*0.078) $vDark
    ULine $img ($cx - $w*0.33) ($h*0.315) ($cx + $w*0.30) ($h*0.268) ($h*0.028) $vInk
    UPoly $img @(($cx + $w*0.28), ($cx + $w*0.45), ($cx + $w*0.45), ($cx + $w*0.28)) @(($h*0.248), ($h*0.222), ($h*0.315), ($h*0.292)) $vMid
    # warhead tip in faction yellow: reads as a live round at a glance
    UPoly $img @(($cx + $w*0.42), ($cx + $w*0.50), ($cx + $w*0.42)) @(($h*0.240), ($h*0.268), ($h*0.300)) $script:UkrYellow
  } elseif ($role -eq 'mg') {
    # belt-fed MG on a bipod, fired from the hip - a genuinely different silhouette read:
    # the gun is horizontal and long, with an ammunition belt hanging.
    ULine $img ($cx - $w*0.42) ($h*0.415) ($cx + $w*0.34) ($h*0.400) ($h*0.070) $vInk
    ULine $img ($cx - $w*0.42) ($h*0.415) ($cx - $w*0.20) ($h*0.408) ($h*0.030) $vDark
    # bipod legs
    ULine $img ($cx + $w*0.22) ($h*0.430) ($cx + $w*0.16) ($h*0.600) ([Math]::Max(1.0,$h*0.028)) $vDark
    ULine $img ($cx + $w*0.22) ($h*0.430) ($cx + $w*0.28) ($h*0.600) ([Math]::Max(1.0,$h*0.028)) $vDark
    # ammo belt arc from the receiver down to the pouches
    for ($b = 0; $b -lt 7; $b++) {
      $bx = $cx + $w * (0.04 - $b * 0.026)
      $by = $h * (0.455 + $b * 0.026)
      URectAA $img $bx $by ($w*0.030) ($h*0.024) $vMid
    }
  } elseif ($role -eq 'at') {
    # man-portable ATGM: a long tube on the shoulder with a distinct sight box on top.
    # Reads as "anti-tank team", which is a different unit from a rifleman.
    ULine $img ($cx - $w*0.36) ($h*0.300) ($cx + $w*0.34) ($h*0.255) ($h*0.082) $vDark
    ULine $img ($cx - $w*0.36) ($h*0.300) ($cx + $w*0.34) ($h*0.255) ($h*0.030) $vInk
    # sight/CLU box riding on top
    URectAA $img ($cx - $w*0.06) ($h*0.215) ($w*0.13) ($h*0.065) $vMid
    URectAA $img ($cx - $w*0.045) ($h*0.228) ($w*0.055) ($h*0.040) $vInk
    # tripod under the front
    ULine $img ($cx + $w*0.24) ($h*0.285) ($cx + $w*0.30) ($h*0.470) ([Math]::Max(1.0,$h*0.030)) $vDark
  } elseif ($role -eq 'marksman') {
    # scoped rifle, horizontal, with a visible scope tube - the narrowest silhouette in the set
    ULine $img ($cx - $w*0.40) ($h*0.360) ($cx + $w*0.30) ($h*0.375) ($h*0.042) $vInk
    URectAA $img ($cx - $w*0.05) ($h*0.325) ($w*0.16) ($h*0.030) $vMid
    ULine $img ($cx + $w*0.12) ($h*0.375) ($cx + $w*0.24) ($h*0.500) ([Math]::Max(1.0,$h*0.026)) $vDark
  } elseif ($role -eq 'medic') {
    # rifle lowered across the body so the armlet is not occluded by the weapon
    ULine $img ($cx - $w*0.285) ($h*0.545) ($cx + $w*0.205) ($h*0.425) ($h*0.050) $vInk
    # red cross on a white armlet, on the near upper arm
    URectAA $img ($cx - $w*0.150) ($h*0.315) ($w*0.090) ($h*0.090) (UArgb 255 236 236 230)
    URectAA $img ($cx - $w*0.128) ($h*0.328) ($w*0.038) ($h*0.064) (UArgb 255 176 38 34)
    URectAA $img ($cx - $w*0.145) ($h*0.343) ($w*0.076) ($h*0.034) (UArgb 255 176 38 34)
  } elseif ($role -eq 'saboteur') {
    # crouched, no visible long weapon: a satchel charge held low. Different posture read.
    ULine $img ($cx - $w*0.11) ($h*0.560) ($cx + $w*0.14) ($h*0.640) ($h*0.060) $vInk
    URectAA $img ($cx + $w*0.10) ($h*0.605) ($w*0.16) ($h*0.115) (UArgb 255 92 78 54)
    URectAA $img ($cx + $w*0.10) ($h*0.605) ($w*0.16) ($h*0.022) $vDark
    ULine $img ($cx + $w*0.26) ($h*0.615) ($cx + $w*0.34) ($h*0.560) ([Math]::Max(1.0,$h*0.020)) $script:UkrYellow
  } elseif ($role -eq 'mob') {
    # improvised-weapon irregular: a bottle/pipe raised, no body armour. Reads as a volunteer,
    # not a regular - which for a "storm volunteer" unit is the correct read.
    ULine $img ($cx - $w*0.24) ($h*0.520) ($cx + $w*0.16) ($h*0.245) ($h*0.052) $vInk
    UPoly $img @(($cx + $w*0.13), ($cx + $w*0.22), ($cx + $w*0.19)) @(($h*0.255), ($h*0.245), ($h*0.180)) (UArgb 255 116 148 82)
  } else {
    # rifle held diagonally across the chest, muzzle up-left
    ULine $img ($cx - $w*0.30) ($h*0.315) ($cx + $w*0.22) ($h*0.560) ($h*0.055) $vInk
    ULine $img ($cx - $w*0.30) ($h*0.315) ($cx - $w*0.165) ($h*0.385) ($h*0.038) $vDark
    # magazine hanging below the receiver
    UPoly $img @(($cx + $w*0.020), ($cx + $w*0.090), ($cx + $w*0.110), ($cx + $w*0.040)) @(($h*0.430), ($h*0.452), ($h*0.540), ($h*0.520)) $vInk
  }
  return $img
}

# ------------------------------------------------------------------ markings
# MEASURED DECISION - what survives at 60x48:
#   A cameo on the command bar is 60x48 logical pixels. heraldry.md measured that a trident
#   stops being a trident below ~20 px of GLYPH height (Grade B holds 1 counter from 18 px,
#   below that it is mud), and that stencil digits collapse below ~20 px of digit height.
#   So an automatic "paint a trident + a board number on every button" pass produces
#   illegible noise, not identity. Three tiers instead:
#
#   hardware (vehicles/aircraft): one sprayed white cross, upper-right, 22-26% of height.
#       The cross is the one mark in this vocabulary that is BETTER at low resolution than the
#       trident - it is a plus sign with a white core - so it is the correct mark at this size.
#   building: one tryzub at 20-22 px glyph height on the wall area. Legal (Grade A boundary)
#       and meaningful: a state emblem painted on a state building.
#   infantry: replaced with a lit silhouette (see CSilhouette); no decal at all.
#
#   Every cameo gets the bottom national rule (3 px, blue over yellow). At 60x48 this is the
#   cheapest faction-wide identifier in existence: 180 pixels, and a row of 12 buttons reads
#   as one army even though the vehicles underneath are four different donor art families.
# Find the calmest / busiest box of (bw x bh), restricted to a named quadrant.
function CFindSpot($img, [hashtable]$busyMap, [int]$bw, [int]$bh, [string]$mode, [string]$quadrant = 'any') {
  $w = $img.W; $h = $img.H
  $x0 = 1; $x1 = $w - $bw - 1; $y0 = 1; $y1 = $h - $bh - 1
  switch ($quadrant) {
    'UR' { $x0 = [int]($w * 0.50); $y0 = 1;                 $x1 = $w - $bw - 1; $y1 = [int]($h * 0.52) }
    'UL' { $x0 = 1;               $y0 = 1;                 $x1 = [int]($w * 0.50) - $bw; $y1 = [int]($h * 0.52) }
    'LL' { $x0 = 1;               $y0 = [int]($h * 0.46);   $x1 = [int]($w * 0.50) - $bw; $y1 = $h - $bh - 1 }
    'LR' { $x0 = [int]($w * 0.50); $y0 = [int]($h * 0.46);   $x1 = $w - $bw - 1; $y1 = $h - $bh - 1 }
  }
  if ($x1 -lt $x0) { $x1 = $x0 }
  if ($y1 -lt $y0) { $y1 = $y0 }
  $best = $null; $bestScore = -1e9
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $se = 0.0; $sb = 0.0; $n = 0
      for ($yy = $y; $yy -lt $y + $bh; $yy++) {
        $row = $yy * $w
        for ($xx = $x; $xx -lt $x + $bw; $xx++) {
          $cc = $img.Px[$row + $xx]
          $se += (COrangeW (UR $cc) (UG $cc) (UB $cc))
          $sb += $busyMap.V[$row + $xx]
          $n++
        }
      }
      if ($n -eq 0) { continue }
      $me = $se / $n; $mb = $sb / $n
      $score = if ($mode -eq 'env') { $me * 1.4 - $mb * 1.2 } else { $mb * 1.6 - $me * 0.35 }
      if ($score -gt $bestScore) { $bestScore = $score; $best = @{ X = $x; Y = $y; Score = $bestScore } }
    }
  }
  if ($null -eq $best) { $best = @{ X = $x0; Y = $y0; Score = 0 } }
  return $best
}
# Apply the faction layer. $tier is 'hardware' | 'building' | 'none'.
function CMarkings($img, [string]$tier = 'hardware', [string]$seed = '23', [double]$crossRot = -5, [hashtable]$busyMap = $null) {
  $w = $img.W; $h = $img.H
  if ($null -eq $busyMap) { $busyMap = CBusyMap $img }
  if ($tier -eq 'hardware') {
    $cs = [Math]::Round($h * 0.24)
    $spot = CFindSpot $img $busyMap ([int]$cs + 2) ([int]$cs + 2) 'hw' 'UR'
    UWhiteCross $img ($spot.X + $cs / 2.0 + 1) ($spot.Y + $cs / 2.0 + 1) $cs $crossRot 0.86
  } elseif ($tier -eq 'building') {
    # The emblem must sit ON the structure, not in the sky. 'env' mode (calmest patch) put it
    # in empty air above the roofline - visible in the first full render. 'hw' mode picks the
    # busiest patch, which is the building mass itself.
    $gh = [Math]::Round($h * 0.44)     # ~21 px at 48: legal Grade A glyph height
    $gw = [int][Math]::Round($gh * 0.61)
    $spot = CFindSpot $img $busyMap ([int]$gw + 2) ([int]$gh + 2) 'hw' 'LL'
    UTridentAny $img ($spot.X + $gw / 2.0 + 1) ($spot.Y + $gh / 2.0 + 1) $gh (UArgb 240 255 215 0)
  }
  CFlagBar $img
}
# A 2px national bar on the very bottom row of every cameo. At 60x48 in a 12-slot command
# bar this is the cheapest faction-wide identifier available: it costs 120 pixels and makes
# the whole row read as one army even when the vehicles underneath are four donor families.
function CFlagBar($img) {
  $h = $img.H; $w = $img.W
  for ($y = $h - 3; $y -lt $h; $y++) {
    $col = if ($y -eq $h - 3) { $script:UkrBlue } else { $script:UkrYellow }
    if ($y -eq $h - 2) { $col = $script:UkrBlue }
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $img.Px[$i] = (UArgb 200 (UR $col) (UG $col) (UB $col))
    }
  }
}
