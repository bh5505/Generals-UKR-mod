# UiScienceArt.ps1 - drawing library for genuinely new Ukrainian science/upgrade cameos.
#
# WHY THIS FILE EXISTS (and why it is not UiCameo.ps1):
#   The existing cameo sheet restyles base-game photographs. That is correct for vehicles
#   (DESIGN-LAW L1: leave the hull, add the marking) but wrong for the science tree, because
#   the base game's own science/upgrade icons are NOT photographs. SSRepair is a wrench on a
#   pale radial burst; SUGPS01 is a green radar face on black; SSAnthraxBomb is a biohazard
#   burst. They are bold graphic objects on a stylised glow field.
#   So the science tree gets DRAWN art in that same retail language - not a recoloured GLA
#   photograph, and not a flat vector sticker.
#
# STYLE CONTRACT:
#   * one bold object, 55-75% of the 60x48 frame, readable as a silhouette at 32 px
#   * four-value shading (rim / lit / mid / dark) plus a dark outline, so it reads as lit
#   * a soft radial field whose tint is semantic (teal optics, amber repair, steel ordnance,
#     violet strike, green mobilisation) - never a flag fill
#   * Ukrainian by equipment and marking: blue/yellow ID tape on hardware, hi-vis on the
#     volunteer, no flag rectangle, no trident below the legal 20 px glyph height
#
# POWER TRAPS PAID FOR IN THIS PROJECT:
#   * PowerShell is case-insensitive: never reuse $r/$R, $b/$B, $w/$W, $h/$H in one scope.
#   * nested functions cannot see enclosing script vars - shared state is $script:*.
#   * '@($a - $b * 0.3, $c)' parses as  $a - ($b * 0.3, $c)  and throws op_Multiply on an
#     Object[]. EVERY array element must therefore be fully parenthesised. tools\
#     CheckPolyArgs.ps1 enforces this over these files.
#
# Pure ASCII. No models, no deploy.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$script:K = 2.0   # supersample factor, set by the builder from the target canvas

# ---------------------------------------------------------------- palette
# Deliberately desaturated. The base cameos are photographs of matte military kit, and a
# saturated icon next to them reads as a mobile-game asset.
$script:SRim    = UArgb 255 214 218 206
$script:SLit    = UArgb 255 168 174 158
$script:SMid    = UArgb 255 116 122 108
$script:SDark   = UArgb 255  66  70  62
$script:SInk    = UArgb 255  30  33  30
$script:SSteel  = UArgb 255 150 158 164
$script:SSteelL = UArgb 255 198 206 210
$script:SSteelD = UArgb 255  82  88  94
$script:SOlive  = UArgb 255  94 100  68
$script:SOliveD = UArgb 255  56  60  42
$script:SOliveL = UArgb 255 132 138  96
$script:SRust   = UArgb 255 112  78  46
$script:SRustL  = UArgb 255 150 108  64
$script:SBone   = UArgb 255 176 172 156
$script:SBlue   = UArgb 255   0  87 183
$script:SYellow = UArgb 255 255 208  32
$script:SGlow   = UArgb 255 255 246 220
$script:SHiVis  = UArgb 255 156 176  56
$script:SSkin   = UArgb 255 158 128 102
$script:SCyan   = UArgb 255 156 214 226

# Field tints - semantic (teal optics, amber repair, steel ordnance, violet strike, green
# mobilisation). Measured need: the base game's own icon-class cameos average HSV saturation
# 0.307, and a pale neutral field cannot reach that. So the tints carry real chroma and the
# plate is lit from a saturated core, which is what the retail icons do (cf. SSAnthraxBomb,
# S=0.459, a magenta burst; SUSneakAttack, S=0.549, a green one).
$script:TintTeal   = UArgb 255  86 150 172
$script:TintAmber  = UArgb 255 196 138  62
$script:TintSteel  = UArgb 255 116 146 178
$script:TintViolet = UArgb 255 116 106 186
$script:TintGreen  = UArgb 255 108 148  96

# ---------------------------------------------------------------- scaled drawing helpers
# All coordinates are in the 60 x 48 cameo space; P() converts to canvas pixels.
function P([double]$v) { return $v * $script:K }

function SgRect { param($img, [double]$x, [double]$y, [double]$wd, [double]$ht, [int]$col)
  URectAA $img (P $x) (P $y) (P $wd) (P $ht) $col
}
function SgLine { param($img, [double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$wd, [int]$col)
  ULine $img (P $x0) (P $y0) (P $x1) (P $y1) (P $wd) $col
}
function SgDisc { param($img, [double]$cx, [double]$cy, [double]$rad, [int]$col)
  UDisc $img (P $cx) (P $cy) (P $rad) $col
}
function SgRing { param($img, [double]$cx, [double]$cy, [double]$rad, [double]$wd, [int]$col)
  URing $img (P $cx) (P $cy) (P $rad) (P $wd) $col
}

# Polygon from a FLAT coordinate list: @(x0,y0, x1,y1, ...).
# A flat list removes the two-array form entirely, and with it the comma-precedence trap.
function SgPoly { param($img, [double[]]$xy, [int]$col)
  $n = [int]($xy.Length / 2)
  if ($n -lt 3) { return }
  $xs = New-Object 'double[]' $n
  $ys = New-Object 'double[]' $n
  for ($i = 0; $i -lt $n; $i++) {
    $xs[$i] = $xy[$i * 2] * $script:K
    $ys[$i] = $xy[$i * 2 + 1] * $script:K
  }
  UPoly $img $xs $ys $col
}

# Triangle convenience: SgTri x0 y0 x1 y1 x2 y2 col
function SgTri { param($img, [double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$x2, [double]$y2, [int]$col)
  SgPoly $img @($x0, $y0, $x1, $y1, $x2, $y2) $col
}
# Quad convenience: SgQuad x0 y0 x1 y1 x2 y2 x3 y3 col
function SgQuad { param($img, [double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$x2, [double]$y2, [double]$x3, [double]$y3, [int]$col)
  SgPoly $img @($x0, $y0, $x1, $y1, $x2, $y2, $x3, $y3) $col
}

# A soft point light: accumulating low-alpha discs. Welding arcs, exhaust, lamp glow.
function SgGlow { param($img, [double]$cx, [double]$cy, [double]$rad, [int]$col, [int]$a0)
  $n = 10
  for ($i = $n; $i -ge 1; $i--) {
    $rr = $rad * ($i / [double]$n)
    SgDisc $img $cx $cy $rr (UArgb ([int]($a0 / $n)) (UR $col) (UG $col) (UB $col))
  }
}
function SgRay { param($img, [double]$cx, [double]$cy, [double]$r0, [double]$r1, [double]$angDeg, [double]$wd, [int]$col)
  $t = $angDeg * [Math]::PI / 180.0
  SgLine $img ($cx + [Math]::Cos($t) * $r0) ($cy + [Math]::Sin($t) * $r0) `
              ($cx + [Math]::Cos($t) * $r1) ($cy + [Math]::Sin($t) * $r1) $wd $col
}

# A tube with a lit top edge and a dark underside. $wd is the full diameter.
function SgCyl { param($img, [double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$wd, [int]$col, [int]$lit, [int]$dark)
  SgLine $img $x0 $y0 $x1 $y1 $wd $col
  $dx = $x1 - $x0; $dy = $y1 - $y0
  $len = [Math]::Sqrt($dx * $dx + $dy * $dy)
  if ($len -lt 0.001) { return }
  $nx = -$dy / $len; $ny = $dx / $len
  $o = $wd * 0.30
  SgLine $img ($x0 - $nx * $o) ($y0 - $ny * $o) ($x1 - $nx * $o) ($y1 - $ny * $o) ([Math]::Max(0.5, $wd * 0.26)) $lit
  SgLine $img ($x0 + $nx * $o) ($y0 + $ny * $o) ($x1 + $nx * $o) ($y1 + $ny * $o) ([Math]::Max(0.5, $wd * 0.22)) $dark
}

# Dashed quadratic curve. Sampling by arc length keeps the dashes even.
function SgArcDash { param($img, [double]$x0, [double]$y0, [double]$cx, [double]$cy, [double]$x1, [double]$y1, [double]$wd, [int]$col, [double]$dash, [double]$gap)
  $steps = 90
  $px = $x0; $py = $y0
  $acc = 0.0
  for ($i = 1; $i -le $steps; $i++) {
    $t = $i / [double]$steps
    $u = 1 - $t
    $qx = $u * $u * $x0 + 2 * $u * $t * $cx + $t * $t * $x1
    $qy = $u * $u * $y0 + 2 * $u * $t * $cy + $t * $t * $y1
    $seg = [Math]::Sqrt(($qx - $px) * ($qx - $px) + ($qy - $py) * ($qy - $py))
    $acc += $seg
    $period = $dash + $gap
    $phase = $acc % $period
    if ($phase -lt $dash) { SgDisc $img $qx $qy ([Math]::Max(0.32, $wd * 0.5)) $col }
    $px = $qx; $py = $qy
  }
}

# A raised plate: face + lit top/left + dark bottom/right.
function SgPlate { param($img, [double]$x, [double]$y, [double]$wd, [double]$ht, [int]$face, [int]$lit, [int]$dark)
  SgRect $img $x $y $wd $ht $face
  SgRect $img $x $y $wd ([Math]::Max(0.6, $ht * 0.13)) $lit
  SgRect $img $x $y ([Math]::Max(0.6, $wd * 0.10)) $ht $lit
  SgRect $img $x ($y + $ht - [Math]::Max(0.6, $ht * 0.12)) $wd ([Math]::Max(0.6, $ht * 0.12)) $dark
  SgRect $img ($x + $wd - [Math]::Max(0.6, $wd * 0.09)) $y ([Math]::Max(0.6, $wd * 0.09)) $ht $dark
}

# Bilinear point inside a quad, u across, v down. Lays a perspective grid without a 3-D pass.
function SgBilinear { param([double]$tlx, [double]$tly, [double]$trx, [double]$try_, [double]$brx, [double]$bry, [double]$blx, [double]$bly, [double]$u, [double]$v)
  $tx = $tlx + ($trx - $tlx) * $u
  $ty = $tly + ($try_ - $tly) * $u
  $bx = $blx + ($brx - $blx) * $u
  $by = $bly + ($bry - $bly) * $u
  return @(($tx + ($bx - $tx) * $v), ($ty + ($by - $ty) * $v))
}

function SgBolt { param($img, [double]$cx, [double]$cy, [double]$rad, [int]$col)
  SgDisc $img $cx $cy $rad $col
  SgRing $img $cx $cy $rad ([Math]::Max(0.35, $rad * 0.32)) (UScale $col 0.55)
}

# Two bands of national ID tape. A small accent, never a flag fill (DESIGN-LAW L2/L3).
function SgTape { param($img, [double]$x, [double]$y, [double]$wd, [double]$ht)
  SgRect $img $x $y $wd ($ht * 0.5) $script:SBlue
  SgRect $img $x ($y + $ht * 0.5) $wd ($ht * 0.5) $script:SYellow
}

# ---------------------------------------------------------------- the field
# A radial "work light" plate: saturated core, deep corners, dimmer floor. This is the retail
# science-icon language (cf. SSRepair's pale radial burst, SSAnthraxBomb's magenta one).
#
# MEASURED (tools\UiIconClassStats.ps1): base-game icon cameos average L=130 S=0.307 SD=64.
# A neutral-grey plate cannot reach S=0.31 at all, so the plate is built from a saturated
# core and a near-black edge. That gives both the chroma and the value range in one pass,
# with no post-hoc saturation stretch (which was clipping at the ceiling in the first build).
function SPlate { param($img, [int]$tint)
  $iw = $img.W; $ih = $img.H
  $cx = $iw * 0.50; $cy = $ih * 0.40
  $maxr = [Math]::Sqrt($cx * $cx + $ih * $ih) * 0.96
  $core = UMix $tint (UArgb 255 246 244 236) 0.44
  $edge = UScale $tint 0.20
  $edge = UMix $edge (UArgb 255 14 17 21) 0.58
  for ($yy = 0; $yy -lt $ih; $yy++) {
    $row = $yy * $iw
    for ($xx = 0; $xx -lt $iw; $xx++) {
      $dd = [Math]::Sqrt(($xx - $cx) * ($xx - $cx) + ($yy - $cy) * ($yy - $cy)) / $maxr
      if ($dd -gt 1.0) { $dd = 1.0 }
      $tt = [Math]::Pow($dd, 1.15)
      $cc = UMix $core $edge $tt
      # brushed-steel streaks: deterministic, 3 % luminance, every third row
      if (($yy % 3) -eq 0) {
        $sv = ((($xx * 7 + $yy * 13) % 19) - 9) / 9.0
        $cc = UScale $cc (1.0 + 0.030 * $sv)
      }
      # dim the bottom sixth so objects sit on something, without killing the floor value
      $ft = ($yy / [double]$ih - 0.84) / 0.16
      if ($ft -gt 0) { $cc = UScale $cc (1.0 - 0.20 * $ft) }
      $img.Px[$row + $xx] = $cc
    }
  }
}

# Contact shadow under an object.
function SgShadow { param($img, [double]$cx, [double]$cy, [double]$wd, [double]$ht, [int]$a0 = 90)
  $n = 6
  for ($i = $n; $i -ge 1; $i--) {
    $fx = $i / [double]$n
    $al = [int]($a0 * (1.0 - $fx) / $n * 1.7)
    if ($al -lt 1) { continue }
    SgRect $img ($cx - $wd * $fx * 0.5) ($cy - $ht * $fx * 0.5) ($wd * $fx) ($ht * $fx) (UArgb $al 8 10 8)
  }
}

# ---------------------------------------------------------------- shared objects
# Quadcopter: X arms, body, camera, four motor + prop discs.
function SQuad { param($img, [double]$cx, [double]$cy, [double]$span, [double]$bodyR, [double]$roll = 0.0, [switch]$BigLens)
  $ax = $span * 0.5
  $ay = $span * 0.36
  $lx0 = $cx - $ax; $ly0 = $cy - $ay + $roll
  $lx1 = $cx + $ax; $ly1 = $cy + $ay - $roll
  $rx0 = $cx + $ax; $ry0 = $cy - $ay - $roll
  $rx1 = $cx - $ax; $ry1 = $cy + $ay + $roll
  SgLine $img $lx0 $ly0 $lx1 $ly1 ([Math]::Max(1.2, $span * 0.055)) $script:SDark
  SgLine $img $rx0 $ry0 $rx1 $ry1 ([Math]::Max(1.2, $span * 0.055)) $script:SDark
  SgLine $img $lx0 $ly0 $lx1 $ly1 ([Math]::Max(0.5, $span * 0.020)) $script:SLit
  SgLine $img $rx0 $ry0 $rx1 $ry1 ([Math]::Max(0.5, $span * 0.020)) $script:SLit
  $pts = @(@($lx0, $ly0), @($lx1, $ly1), @($rx0, $ry0), @($rx1, $ry1))
  foreach ($pt in $pts) {
    SgDisc $img $pt[0] $pt[1] ([Math]::Max(1.0, $span * 0.048)) $script:SInk
    SgRing $img $pt[0] $pt[1] ([Math]::Max(1.8, $span * 0.125)) ([Math]::Max(0.45, $span * 0.026)) (UArgb 150 208 212 204)
    SgRing $img $pt[0] $pt[1] ([Math]::Max(1.2, $span * 0.075)) ([Math]::Max(0.35, $span * 0.016)) (UArgb 110 208 212 204)
  }
  SgDisc $img $cx $cy $bodyR $script:SInk
  SgDisc $img ($cx - $bodyR * 0.10) ($cy - $bodyR * 0.16) ($bodyR * 0.82) $script:SDark
  SgDisc $img ($cx - $bodyR * 0.28) ($cy - $bodyR * 0.34) ($bodyR * 0.34) $script:SLit
  if ($BigLens) {
    SgDisc $img $cx ($cy + $bodyR * 0.55) ($bodyR * 0.92) $script:SSteelD
    SgDisc $img $cx ($cy + $bodyR * 0.55) ($bodyR * 0.64) $script:SInk
    SgDisc $img $cx ($cy + $bodyR * 0.55) ($bodyR * 0.40) (UArgb 255 26 70 110)
    SgDisc $img ($cx - $bodyR * 0.12) ($cy + $bodyR * 0.42) ($bodyR * 0.15) (UArgb 235 206 236 246)
  } else {
    SgDisc $img $cx ($cy + $bodyR * 0.52) ([Math]::Max(0.8, $bodyR * 0.24)) $script:SInk
    SgDisc $img ($cx - 0.2) ($cy + $bodyR * 0.46) ([Math]::Max(0.4, $bodyR * 0.11)) (UArgb 230 90 150 200)
  }
}

# Standing / kneeling person. Used for the volunteer, the queue and the mechanic.
function SFigure { param($img, [double]$cx, [double]$footY, [double]$scale, [string]$pose = 'stand', [int]$cloth = 0, [switch]$Helmet, [switch]$HiVis)
  if ($cloth -eq 0) { $cloth = UArgb 255 74 80 70 }
  $hh = 13.0 * $scale
  $topY = $footY - $hh
  $headR = 2.5 * $scale
  $headY = $topY + $headR
  $shoulderY = $headY + $headR * 1.1
  $hipY = $footY - $hh * 0.40
  $sw = 4.2 * $scale

  if ($pose -eq 'kneel') {
    SgQuad $img ($cx - $sw * 1.05) $hipY ($cx + $sw * 1.10) ($hipY - 1.0 * $scale) ($cx + $sw * 1.45) ($footY - 1.0 * $scale) ($cx + $sw * 0.55) ($footY + 0.6 * $scale) $script:SInk
    SgQuad $img ($cx - $sw * 0.95) $hipY ($cx + $sw * 0.10) $hipY ($cx + $sw * 0.20) ($footY - 3.0 * $scale) ($cx - $sw * 0.85) ($footY - 3.0 * $scale) $cloth
  } else {
    SgQuad $img ($cx - $sw * 0.85) $hipY ($cx - $sw * 0.10) $hipY ($cx + $sw * 0.10) $footY ($cx - $sw * 0.65) $footY (UScale $cloth 0.72)
    SgQuad $img ($cx + $sw * 0.05) $hipY ($cx + $sw * 0.82) $hipY ($cx + $sw * 1.00) $footY ($cx + $sw * 0.22) $footY (UScale $cloth 0.92)
    SgRect $img ($cx - $sw * 0.75) ($footY - 1.2 * $scale) ($sw * 0.95) (1.4 * $scale) $script:SInk
    SgRect $img ($cx + $sw * 0.15) ($footY - 1.2 * $scale) ($sw * 0.95) (1.4 * $scale) $script:SInk
  }
  SgQuad $img ($cx - $sw) $shoulderY ($cx + $sw) $shoulderY ($cx + $sw * 0.80) $hipY ($cx - $sw * 0.80) $hipY $cloth
  SgQuad $img ($cx + $sw * 0.10) $shoulderY ($cx + $sw) $shoulderY ($cx + $sw * 0.80) $hipY ($cx + $sw * 0.10) $hipY (UMix $cloth $script:SLit 0.30)
  if ($HiVis) {
    SgQuad $img ($cx - $sw * 0.86) ($shoulderY + 0.8) ($cx + $sw * 0.88) ($shoulderY + 0.8) ($cx + $sw * 0.70) ($hipY - 1.6 * $scale) ($cx - $sw * 0.70) ($hipY - 1.6 * $scale) $script:SHiVis
    SgRect $img ($cx - $sw * 0.80) ($shoulderY + 2.4 * $scale) ($sw * 1.62) (1.1 * $scale) (UArgb 255 208 208 198)
    SgRect $img ($cx - $sw * 0.76) ($shoulderY + 4.2 * $scale) ($sw * 1.52) (1.1 * $scale) (UArgb 255 208 208 198)
  }
  SgDisc $img $cx $headY $headR $script:SSkin
  SgDisc $img ($cx + $headR * 0.25) ($headY - $headR * 0.10) ($headR * 0.55) (UMix $script:SSkin $script:SLit 0.35)
  if ($Helmet) {
    SgDisc $img $cx ($headY - $headR * 0.28) ($headR * 1.06) $script:SDark
    SgQuad $img ($cx - $headR * 1.02) ($headY - $headR * 0.30) ($cx + $headR * 1.02) ($headY - $headR * 0.30) ($cx + $headR * 0.92) ($headY - $headR * 0.05) ($cx - $headR * 0.92) ($headY - $headR * 0.05) $script:SDark
    SgQuad $img ($cx - $headR * 0.95) ($headY - $headR * 0.40) ($cx - $headR * 0.05) ($headY - $headR * 0.52) ($cx - $headR * 0.12) ($headY - $headR * 0.26) ($cx - $headR * 0.92) ($headY - $headR * 0.18) $script:SRim
  } else {
    SgQuad $img ($cx - $headR * 1.02) ($headY - $headR * 0.22) ($cx + $headR * 1.02) ($headY - $headR * 0.22) ($cx + $headR * 0.86) ($headY - $headR * 0.95) ($cx - $headR * 0.86) ($headY - $headR * 0.95) (UScale $cloth 0.80)
  }
  # armband - blue over yellow, on the near upper arm
  SgTape $img ($cx + $sw * 0.34) ($shoulderY + 1.2 * $scale) (1.7 * $scale) (1.5 * $scale)
}

# One APFSDS-style round from base (bx,by) to tip (tx,ty).
function SRound { param($img, [double]$bx, [double]$by, [double]$tx, [double]$ty, [double]$wd, [switch]$Sectioned)
  $dx = $tx - $bx; $dy = $ty - $by
  $len = [Math]::Sqrt($dx * $dx + $dy * $dy)
  if ($len -lt 0.001) { return }
  $ux = $dx / $len; $uy = $dy / $len
  $nx = -$uy; $ny = $ux
  $hw = $wd * 0.5
  $wxCase = $hw; $wxBody = $hw * 0.74; $wxNeck = $hw * 0.58

  # case
  $caseCol = if ($Sectioned) { $script:SOliveD } else { $script:SOlive }
  SgQuad $img `
    ($bx + $ux * $len * 0.00 + $nx * $wxCase) ($by + $uy * $len * 0.00 + $ny * $wxCase) `
    ($bx + $ux * $len * 0.00 - $nx * $wxCase) ($by + $uy * $len * 0.00 - $ny * $wxCase) `
    ($bx + $ux * $len * 0.44 - $nx * $wxCase) ($by + $uy * $len * 0.44 - $ny * $wxCase) `
    ($bx + $ux * $len * 0.44 + $nx * $wxCase) ($by + $uy * $len * 0.44 + $ny * $wxCase) $caseCol
  # body
  SgQuad $img `
    ($bx + $ux * $len * 0.44 + $nx * $wxCase) ($by + $uy * $len * 0.44 + $ny * $wxCase) `
    ($bx + $ux * $len * 0.44 - $nx * $wxCase) ($by + $uy * $len * 0.44 - $ny * $wxCase) `
    ($bx + $ux * $len * 0.62 - $nx * $wxBody) ($by + $uy * $len * 0.62 - $ny * $wxBody) `
    ($bx + $ux * $len * 0.62 + $nx * $wxBody) ($by + $uy * $len * 0.62 + $ny * $wxBody) $script:SSteel
  # neck taper
  SgQuad $img `
    ($bx + $ux * $len * 0.62 + $nx * $wxBody) ($by + $uy * $len * 0.62 + $ny * $wxBody) `
    ($bx + $ux * $len * 0.62 - $nx * $wxBody) ($by + $uy * $len * 0.62 - $ny * $wxBody) `
    ($bx + $ux * $len * 0.86 - $nx * $wxNeck) ($by + $uy * $len * 0.86 - $ny * $wxNeck) `
    ($bx + $ux * $len * 0.86 + $nx * $wxNeck) ($by + $uy * $len * 0.86 + $ny * $wxNeck) $script:SSteelD
  # tip
  SgTri $img `
    ($bx + $ux * $len * 0.86 + $nx * $wxNeck) ($by + $uy * $len * 0.86 + $ny * $wxNeck) `
    ($bx + $ux * $len * 0.86 - $nx * $wxNeck) ($by + $uy * $len * 0.86 - $ny * $wxNeck) `
    ($bx + $ux * $len) ($by + $uy * $len) $script:SRim
  # lit and dark edges
  SgLine $img ($bx + $nx * $wxCase * 0.82) ($by + $ny * $wxCase * 0.82) `
              ($bx + $ux * $len * 0.86 + $nx * $wxNeck * 0.82) ($by + $uy * $len * 0.86 + $ny * $wxNeck * 0.82) `
              ([Math]::Max(0.5, $wd * 0.11)) $script:SLit
  SgLine $img ($bx - $nx * $wxCase * 0.90) ($by - $ny * $wxCase * 0.90) `
              ($bx + $ux * $len * 0.86 - $nx * $wxNeck * 0.90) ($by + $uy * $len * 0.86 - $ny * $wxNeck * 0.90) `
              ([Math]::Max(0.5, $wd * 0.10)) $script:SInk
  if ($Sectioned) {
    # cutaway: the dart penetrator on the axis
    $rx0 = $bx + $ux * $len * 0.30; $ry0 = $by + $uy * $len * 0.30
    $rx1 = $bx + $ux * $len * 0.97; $ry1 = $by + $uy * $len * 0.97
    SgLine $img $rx0 $ry0 $rx1 $ry1 ([Math]::Max(1.0, $wd * 0.20)) $script:SSteelL
    SgLine $img $rx0 $ry0 $rx1 $ry1 ([Math]::Max(0.4, $wd * 0.06)) $script:SRim
    SgLine $img ($rx0 - $nx * $wd * 0.30) ($ry0 - $ny * $wd * 0.30) ($rx0 + $nx * $wd * 0.30) ($ry0 + $ny * $wd * 0.30) ([Math]::Max(0.6, $wd * 0.12)) $script:SSteel
  }
  # yellow band at the case/body junction
  SgLine $img ($bx + $ux * $len * 0.40 + $nx * $wxCase) ($by + $uy * $len * 0.40 + $ny * $wxCase) `
              ($bx + $ux * $len * 0.40 - $nx * $wxCase) ($by + $uy * $len * 0.40 - $ny * $wxCase) `
              ([Math]::Max(0.8, $wd * 0.16)) $script:SYellow
}
