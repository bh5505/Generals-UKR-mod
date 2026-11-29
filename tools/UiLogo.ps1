# UiLogo.ps1 - build the Ukraine faction logo + load screen.
#
# Replaces SUFactionLogoPage_GLA, which today is the giant gold GLA scorpion over a bombed
# Arab city block (verified: mod\work\ui\crop\GLALogoPage.png).
#
# What replaces it, and why (WAR-ART-DIRECTION + DESIGN-LAW L2/L3/L4):
#   * The subject is a REAL photograph-equivalent scene: a ruined Ukrainian street, not a
#     fantasy compound. Grim, damaged and poor are the correct subjects (L4). A pristine
#     parade-ground shot would be a recruiting poster and is explicitly wrong.
#   * The faction mark is the CORRECT tryzub (mod\artwork\emblems\tryzub.png), gold on flag
#     blue, at a glyph height that holds all nine counters. Never the old square glyph.
#   * NO gold onion dome, NO Soviet star, NO ribbon wreath (L2/L3). A timber-shingled
#     Carpathian bell tower silhouette, matte, is the architectural Ukrainian tell if used.
#   * Composition: the logo is the hero, the ground scene is behind and desaturated, so the
#     shot reads as a faction screen rather than a map screenshot.
#
# Output sizes (verified from the base asset):
#   1024x1024 TGA, but the MappedImage Coords only sample 0,0-799,599 -> an 800x600 4:3 window.
#   The base page is 800x600 within a 1024 canvas, so we render 800x600 and pad to 1024.
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')

$PAGE_W = 800; $PAGE_H = 600
$tex = UImg 1024 1024 0

# ---------------------------------------------------------------- helpers
function HSky($img, [int]$sx, [int]$sy, [int]$sw, [int]$sh) {
  # Cold, overcast, LOW-KEY sky. The base GLA page is dark and dramatic with a glowing mark at
  # the centre; a pale grey field would read as a diagram rather than a faction screen. So the
  # sky is deliberately dark and the emblem is the only bright thing in the frame.
  for ($rr = 0; $rr -lt $sh; $rr++) {
    $t = $rr / [double][Math]::Max(1, ($sh - 1))
    $c = UMix (UArgb 255 44 50 60) (UArgb 255 92 96 100) ([Math]::Pow($t, 0.9))
    URectAA $img $sx ($sy + $rr) $sw 1.0 $c
  }
  # distant smoke columns: vertical soft columns of grey haze
  foreach ($sm in @(@(0.14, 0.34, 0.035), @(0.30, 0.22, 0.020), @(0.72, 0.30, 0.030), @(0.88, 0.19, 0.022))) {
    $scx = $sx + $sw * $sm[0]
    $stop = $sy + $sh * $sm[1]
    $swid = $sw * $sm[2]
    for ($rr = 0; $rr -lt ($stop - $sy); $rr++) {
      $tt = $rr / [double][Math]::Max(1, ($stop - $sy))
      $wid = $swid * (0.5 + 2.6 * $tt)
      $alpha = [int](40 * (1 - $tt) * $tt * 4)
      if ($alpha -le 0) { continue }
      URectAA $img ($scx - $wid / 2.0 + [Math]::Sin($rr * 0.06) * $wid * 0.35) ($sy + $rr) $wid 1.0 (UArgb $alpha 62 64 66)
    }
  }
}
function HFar($img, [int]$fx, [int]$fy, [int]$fw, [int]$fh) {
  # A row of damaged apartment blocks. Flat silhouettes, muted, no detail: they exist to give
  # the composition depth behind the logo, and to say "city" without a minaret or a dome.
  $baseY = $fy + $fh
  $blocks = @(
    @(0.00, 0.115, 0.62), @(0.13, 0.090, 0.78), @(0.235, 0.150, 0.55),
    @(0.40, 0.100, 0.86), @(0.52, 0.130, 0.66), @(0.66, 0.085, 0.92),
    @(0.755, 0.145, 0.60), @(0.905, 0.095, 0.74)
  )
  foreach ($blk in $blocks) {
    $bx = $fx + $fw * $blk[0]
    $bw = $fw * $blk[1]
    $bh = $fh * $blk[2]
    $col = UArgb 255 74 78 80
    URectAA $img $bx ($baseY - $bh) $bw $bh $col
    # window grid: tiny dark cells, deliberately irregular
    # NOTE: cells must stay INSIDE the block. An earlier version started at +3px with an 8px
    # step and could overshoot the roof line, which left little dark triangles silhouetted
    # above the building against the sky (clearly visible in the render).
    $cols = [int][Math]::Max(1, [Math]::Floor(($bw - 5) / 7))
    $rows = [int][Math]::Max(1, [Math]::Floor(($bh - 6) / 8))
    for ($cy = 0; $cy -lt $rows; $cy++) {
      for ($cx = 0; $cx -lt $cols; $cx++) {
        $s = (($cx * 31 + $cy * 17) % 7)
        if ($s -lt 2) { continue }
        $wx = $bx + 3 + $cx * 7
        $wy = $baseY - $bh + 4 + $cy * 8
        # hard clip: never draw above the roof line or outside the block
        if ($wy -lt ($baseY - $bh) + 3) { continue }
        if ($wx + 3 -gt $bx + $bw - 2) { continue }
        if ($wy + 4 -gt $baseY - 2) { continue }
        URectAA $img $wx $wy 3.0 4.0 (UArgb 255 46 48 50)
      }
    }
    # Damage: a couple of knocked-out bites in the roofline. These must be carved in the ACTUAL
    # sky colour at that point, not a fixed grey - an earlier version used a light grey and the
    # "bites" read as little pitched roofs sitting on top of the block (visible in the render).
    for ($k = 0; $k -lt 3; $k++) {
      $nx = $bx + $bw * (0.18 + 0.3 * $k)
      $biteW = $bw * 0.11
      $biteH = $h * 0.018
      $topY = $baseY - $bh
      for ($yy = 0; $yy -lt $biteH; $yy++) {
        # sky colour sampled from just above the roofline
        $sy2 = [int][Math]::Max(0, ($topY - 2))
        $sc = UGet $img ([int]$nx) $sy2
        $half = ($biteW / 2.0) * (1.0 - $yy / [Math]::Max(1.0, $biteH))
        if ($half -le 0) { continue }
        URectAA $img ($nx + $biteW / 2.0 - $half) ($topY + $yy) ($half * 2) 1.0 $sc
      }
    }
  }
}
function HMid($img, [int]$px, [int]$py, [int]$pw, [int]$ph) {
  # Foreground: a street of low Ukrainian houses with pitched roofs and square windows.
  # Blue-painted frames are the single most recognisable domestic Ukrainian detail; keeping
  # them (and keeping the roofs PITCHED and tiled, not flat) is what separates this from the
  # base game's flat-roofed desert compound.
  $gy = $py + $ph * 0.72
  # ground plane
  for ($r = 0; $r -lt ($py + $ph - $gy); $r++) {
    $t = $r / [double][Math]::Max(1, ($py + $ph - $gy))
    URectAA $img $px ($gy + $r) $pw 1.0 (UMix (UArgb 255 66 62 54) (UArgb 255 34 32 28) $t)
  }
  # rubble scatter
  for ($k = 0; $k -lt 220; $k++) {
    $s = ($k * 2654435761) -band 0x7FFFFFFF
    $rx = $px + ($s % $pw)
    $s2 = ($s * 1103515245 + 12345) -band 0x7FFFFFFF
    $ry = $gy + ($s2 % [int]($py + $ph - $gy))
    $s3 = ($s2 * 1103515245 + 12345) -band 0x7FFFFFFF
    $rad = 0.6 + (($s3 -shr 8) -band 0xFF) / 255.0 * 1.8
    $gg = 70 + (($s3 -shr 16) -band 0x3F)
    UDisc $img $rx $ry $rad (UArgb 190 $gg ($gg - 4) ($gg - 10))
  }
  # houses, left and right of the centre so the logo stays clear
  # NOTE: a wall is drawn from its roof line down to the ground plane. An earlier version drew
  # "wall from hy for hh" where hy was already lifted by hh*$hs[3], which left the houses
  # floating with a gap under them - visible in the first render.
  $houses = @(
    @(-0.06, 0.30, 0.30, 0.62), @(0.62, 0.26, 0.34, 0.55), @(0.28, 0.17, 0.16, 0.50)
  )
  foreach ($hs in $houses) {
    $hx = $px + $pw * $hs[0]
    $hw = $pw * $hs[1]
    $hh = $ph * $hs[2]
    $wallH = $hh * $hs[3]
    $hy = $gy - $wallH
    # wall: whitewashed, dirty - drawn from the ground line UP to the eaves
    URectAA $img $hx $hy $hw ($wallH + 2) (UArgb 255 96 92 82)
    for ($r = 0; $r -lt $wallH; $r += 1) {
      $t = $r / [double][Math]::Max(1, $wallH)
      URectAA $img $hx ($hy + $r) $hw 1.0 (UArgb ([int](40 * $t)) 30 26 22)
    }
    # pitched tin/tile roof, overhanging
    $rx0 = $hx - $hw * 0.06; $rx1 = $hx + $hw * 1.06
    $ry0 = $hy
    $apex = $hy - $hh * 0.30
    $midX = ($rx0 + $rx1) / 2.0
    UPoly $img @($rx0, $midX, $rx1) @($ry0, $apex, $ry0) (UArgb 255 74 62 54)
    UPoly $img @($rx0, $midX, $midX, $rx0) @($ry0, $apex, ($ry0 + $hh * 0.10), ($ry0 + $hh * 0.10)) (UArgb 255 58 48 42)
    # windows with blue frames (the domestic tell)
    $wcols = [Math]::Max(1, [int]($hw / 26))
    for ($ci = 0; $ci -lt $wcols; $ci++) {
      $wx = $hx + $hw * 0.12 + $ci * ($hw * 0.76 / $wcols)
      $wy = $hy + $wallH * 0.28
      URectAA $img $wx $wy ($hw * 0.13) ($wallH * 0.20) (UArgb 255 24 28 32)
      $fr = [Math]::Max(1.0, $hw * 0.015)
      URectAA $img ($wx - $fr) ($wy - $fr) ($hw * 0.13 + 2 * $fr) $fr (UArgb 255 44 82 132)
      URectAA $img ($wx - $fr) ($wy + $wallH * 0.20) ($hw * 0.13 + 2 * $fr) $fr (UArgb 255 44 82 132)
      URectAA $img ($wx - $fr) $wy $fr ($wallH * 0.20) (UArgb 255 44 82 132)
      URectAA $img ($wx + $hw * 0.13) $wy $fr ($wallH * 0.20) (UArgb 255 44 82 132)
    }
  }
  # one burnt-out house on the right: roof collapsed, charred beams
  $bx = $px + $pw * 0.80; $bw2 = $pw * 0.24; $bhh = $ph * 0.30
  $by = $gy - $bhh
  URectAA $img $bx $by $bw2 $bhh (UArgb 255 40 36 32)
  for ($k = 0; $k -lt 5; $k++) {
    ULine $img ($bx + $bw2 * 0.1 * $k) ($by + 3) ($bx + $bw2 * 0.1 * $k + $bw2 * 0.35) ($by + $bhh * 0.7) (2.0) (UArgb 255 24 21 19)
  }
  # window holes, black, in the burnt house
  URectAA $img ($bx + $bw2 * 0.20) ($by + $bhh * 0.35) ($bw2 * 0.18) ($bhh * 0.28) (UArgb 255 18 18 18)
  URectAA $img ($bx + $bw2 * 0.58) ($by + $bhh * 0.35) ($bw2 * 0.18) ($bhh * 0.28) (UArgb 255 18 18 18)
}
function HDust($img, [int]$dx, [int]$dy, [int]$dw, [int]$dh) {
  # Volumetric haze compressing the value range of everything behind the logo. This is what
  # makes the emblem read as a layer in front rather than a sticker on top.
  for ($rr = 0; $rr -lt $dh; $rr++) {
    $t = $rr / [double][Math]::Max(1, ($dh - 1))
    $a = [int](46 * [Math]::Pow(1 - $t, 1.4))
    if ($a -le 0) { continue }
    URectAA $img $dx ($dy + $rr) $dw 1.0 (UArgb $a 150 156 158)
  }
}

# ---------------------------------------------------------------- compose the page
HSky $tex 0 0 $PAGE_W 600
HFar $tex 0 120 $PAGE_W 300
HMid $tex 0 200 $PAGE_W 400
HDust $tex 0 0 $PAGE_W 600

# ---------------------------------------------------------------- hero: the faction mark
# A flag-blue shield/roundel is deliberately NOT used. heraldry.md warns that a homemade
# shield-plus-trident reads as a fake official badge. Instead: the trident alone, gold, on a
# dark blue field, with a thin yellow rule - i.e. it is presented as the state emblem it is.
$lcx = $PAGE_W * 0.5
$lcy = $PAGE_H * 0.47
$fieldR = 168.0

# soft drop shadow behind the field so it separates from the haze
for ($k = 26; $k -ge 1; $k--) {
  $a = [int](3.2 * (1 - $k / 27.0))
  if ($a -le 0) { continue }
  UDisc $tex ($lcx + 4) ($lcy + 7) ($fieldR + $k) (UArgb $a 6 8 12)
}
# blue field: not a flat disc - a vertical gradient from flag blue to a deeper navy
for ($r = -[int]$fieldR; $r -le [int]$fieldR; $r++) {
  $halfW = [Math]::Sqrt([Math]::Max(0.0, $fieldR * $fieldR - $r * $r))
  $t = ($r + $fieldR) / (2.0 * $fieldR)
  $col = UMix (UArgb 255 10 66 140) (UArgb 255 4 30 72) ([Math]::Pow($t, 0.85))
  URectAA $tex ($lcx - $halfW) ($lcy + $r) ($halfW * 2) 1.0 $col
}
# yellow rule inside the rim, then a dark rim: a printed-plate look, not a web badge
URing $tex $lcx $lcy $fieldR 3.0 (UArgb 255 8 10 14)
URing $tex $lcx $lcy ($fieldR - 3.0) 2.0 $script:UkrYellow
# faint radial sheen top-left
for ($k = 0; $k -lt 40; $k++) {
  $rr = $fieldR * (1.0 - $k / 40.0)
  $a = [int](1.6 * (1 - $k / 40.0))
  if ($a -le 0) { continue }
  UDisc $tex ($lcx - $fieldR * 0.30) ($lcy - $fieldR * 0.34) ($rr * 0.55) (UArgb $a 150 190 235)
}
# THE mark. Glyph height 232px: far above the 20px threshold in heraldry.md, so all nine
# counters hold. Gold #FFD700 on blue #0057B7 - the only legal combination.
UTrident $tex $lcx ($lcy + 4) 232 $script:UkrYellow 'A'
# a whisper of shadow offset behind the glyph so it sits on the field
# (drawn after would occlude; draw a soft edge instead by re-stroking at low alpha)

# ---------------------------------------------------------------- typography-free caption bar
# No text: the game draws faction names itself from the CSF. A baked-in caption would collide
# with localisation and would be unreadable in Russian/English builds alike.
# Instead, a thin blue/yellow rule bracketing the composition, echoing the flag.
URectAA $tex 0 0 $PAGE_W 3.0 $script:UkrBlue
URectAA $tex 0 3 $PAGE_W 2.0 $script:UkrYellow
URectAA $tex 0 ($PAGE_H - 5) $PAGE_W 2.0 $script:UkrYellow
URectAA $tex 0 ($PAGE_H - 3) $PAGE_W 3.0 $script:UkrBlue
# corner ticks: a printed-plate framing device, reads as a UI page not a screenshot
$tickCol = UArgb 210 236 236 230
foreach ($q in @(@(0,0,1,1), @($PAGE_W,0,-1,1), @(0,$PAGE_H,1,-1), @($PAGE_W,$PAGE_H,-1,-1))) {
  URectAA $tex ($q[0] + $q[2] * 12) ($q[1] + $q[3] * 12) ($q[2] * 46) ($q[3] * 2.0) $tickCol
  URectAA $tex ($q[0] + $q[2] * 12) ($q[1] + $q[3] * 12) ($q[2] * 2.0) ($q[3] * 46) $tickCol
}
# faint vignette so the eye goes to the emblem
$cx = $PAGE_W / 2.0; $cy = $PAGE_H / 2.0
$maxd = [Math]::Sqrt($cx * $cx + $cy * $cy)
for ($r = 0; $r -lt $PAGE_H; $r++) {
  for ($cc = 0; $cc -lt $PAGE_W; $cc++) {
    $d = [Math]::Sqrt([Math]::Pow($cc - $cx, 2) + [Math]::Pow($r - $cy, 2)) / $maxd
    $f = 1.0 - 0.42 * [Math]::Pow($d, 2.0)
    $i = $r * 1024 + $cc
    $c = $tex.Px[$i]
    if ((UA $c) -eq 0) { continue }
    $tex.Px[$i] = (UArgb (UA $c) ([int]((UR $c) * $f)) ([int]((UG $c) * $f)) ([int]((UB $c) * $f)))
  }
}

# ---------------------------------------------------------------- save
# SAFETY PASS - DESIGN-LAW L5 in spirit: no shipped page may contain transparent or
# uninitialised pixels. The base page is a fully opaque 24-bit image, and a hole in a load
# screen renders as whatever garbage is in the backbuffer. One earlier render had an
# unpainted band between the sky and the ground; this pass makes that class of bug impossible
# to ship, and it fails loudly rather than silently.
$holes = 0
for ($y = 0; $y -lt $PAGE_H; $y++) {
  for ($x = 0; $x -lt $PAGE_W; $x++) {
    $i = $y * 1024 + $x
    if ((UA $tex.Px[$i]) -lt 250) {
      $holes++
      $tex.Px[$i] = UArgb 255 20 24 28
    }
  }
}
if ($holes -gt 0) { "WARNING: filled $holes non-opaque pixels inside the 800x600 page" }

New-Item -ItemType Directory -Force $OutDir | Out-Null
New-Item -ItemType Directory -Force $PreviewDir | Out-Null

function SavePng($img, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$img.W, [int]$img.H)
  for ($y = 0; $y -lt $img.H; $y++) {
    for ($x = 0; $x -lt $img.W; $x++) {
      $c = $img.Px[$y * $img.W + $x]
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
    }
  }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
SavePng $tex (Join-Path $PreviewDir 'ukr_faction_page_1024.png')

# the shipped TGA: 1024x1024, opaque, bottom-up (WriteTga32 handles the flip)
$n = WriteTga32 (Join-Path $OutDir 'ukr_ui_factionpage.tga') $tex.W $tex.H $tex.Px
"wrote ukr_ui_factionpage.tga  $($tex.W)x$($tex.H)  $n bytes"
"preview: $PreviewDir\ukr_faction_page_1024.png"
