# UiArt.ps1 - Ukraine UI/cameo art primitives.
#
# Everything here is pure 2-D raster work on [int] ARGB arrays (top-down, row-major),
# matching DdsOps.ps1. No geometry, no models, no shaders.
#
# DESIGN CONTRACT (from mod\work\DESIGN-LAW.md + WAR-ART-DIRECTION.md + heraldry.md):
#  * L1 heterogeneity is the aesthetic -> a Leopard cameo and a Technical cameo are ALLOWED to
#    look like different art families. Do not homogenise.
#  * Coherence comes from the MARKINGS layer: blue/yellow ID tape, a white cross, a board
#    number, a tryzub roundel. Apply the marking, leave the base vehicle's own texture feel.
#  * L3 Ukrainian != Russian != Soviet: tryzub only, never a star/dome/ribbon.
#  * heraldry.md measured: tryzub aspect w/h 0.609, 9 counters, Grade A needs >=20px glyph
#    height, Grade B (1 counter) for 11-20px, Grade C (solid) below that.
#  * Palette: blue #0057B7, yellow #FFD700.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------- colour helpers
function UArgb([int]$a, [int]$r, [int]$g, [int]$b) {
  return (($a -band 0xFF) -shl 24) -bor (($r -band 0xFF) -shl 16) -bor (($g -band 0xFF) -shl 8) -bor ($b -band 0xFF)
}
function UA([int]$argb) { return ($argb -shr 24) -band 0xFF }
function UR([int]$argb) { return ($argb -shr 16) -band 0xFF }
function UG([int]$argb) { return ($argb -shr 8) -band 0xFF }
function UB([int]$argb) { return $argb -band 0xFF }
function ULum([int]$argb) { return (0.299 * (UR $argb) + 0.587 * (UG $argb) + 0.114 * (UB $argb)) }
function UHex([string]$h) {
  $h = $h.TrimStart('#')
  return (UArgb 255 ([Convert]::ToInt32($h.Substring(0, 2), 16)) ([Convert]::ToInt32($h.Substring(2, 2), 16)) ([Convert]::ToInt32($h.Substring(4, 2), 16)))
}
$script:UkrBlue   = UHex '#0057B7'
$script:UkrYellow = UHex '#FFD700'
$script:Ink       = UHex '#101216'

# ---------------------------------------------------------------- image container
function UImg([int]$w, [int]$h, [int]$fill = 0) {
  $px = New-Object 'int[]' ($w * $h)
  if ($fill -ne 0) { for ($i = 0; $i -lt $px.Length; $i++) { $px[$i] = $fill } }
  return @{ W = $w; H = $h; Px = $px }
}
function UGet($img, [int]$x, [int]$y) {
  if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { return 0 }
  return $img.Px[$y * $img.W + $x]
}
function USet($img, [int]$x, [int]$y, [int]$argb) {
  if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { return }
  $img.Px[$y * $img.W + $x] = $argb
}
# src-over composite of one pixel
function UBlend($img, [int]$x, [int]$y, [int]$argb) {
  if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { return }
  $sa = UA $argb
  if ($sa -eq 0) { return }
  if ($sa -eq 255) { $img.Px[$y * $img.W + $x] = $argb; return }
  $i = $y * $img.W + $x
  $d = $img.Px[$i]
  $da = UA $d
  $saF = $sa / 255.0
  $daF = $da / 255.0
  $oa = $saF + $daF * (1 - $saF)
  if ($oa -le 0) { $img.Px[$i] = 0; return }
  $r = [int](((UR $argb) * $saF + (UR $d) * $daF * (1 - $saF)) / $oa)
  $g = [int](((UG $argb) * $saF + (UG $d) * $daF * (1 - $saF)) / $oa)
  $b = [int](((UB $argb) * $saF + (UB $d) * $daF * (1 - $saF)) / $oa)
  $img.Px[$i] = (UArgb ([int]($oa * 255)) $r $g $b)
}
# multiply a colour's RGB by a factor, preserving alpha
function UScale([int]$argb, [double]$f) {
  $r = [int][Math]::Min(255, [Math]::Round((UR $argb) * $f))
  $g = [int][Math]::Min(255, [Math]::Round((UG $argb) * $f))
  $b = [int][Math]::Min(255, [Math]::Round((UB $argb) * $f))
  return (UArgb (UA $argb) $r $g $b)
}
# linear blend of two colours
function UMix([int]$c1, [int]$c2, [double]$t) {
  $t = [Math]::Max(0.0, [Math]::Min(1.0, $t))
  return (UArgb ([int]((UA $c1) * (1 - $t) + (UA $c2) * $t)) `
                 ([int]((UR $c1) * (1 - $t) + (UR $c2) * $t)) `
                 ([int]((UG $c1) * (1 - $t) + (UG $c2) * $t)) `
                 ([int]((UB $c1) * (1 - $t) + (UB $c2) * $t)))
}
# desaturate toward grey by t (0 = untouched, 1 = grey)
function UDesat([int]$argb, [double]$t) {
  $l = [int](ULum $argb)
  return (UMix $argb (UArgb (UA $argb) $l $l $l) $t)
}

# ---------------------------------------------------------------- raster primitives
function URect($img, [int]$x, [int]$y, [int]$w, [int]$h, [int]$argb) {
  for ($yy = $y; $yy -lt $y + $h; $yy++) { for ($xx = $x; $xx -lt $x + $w; $xx++) { UBlend $img $xx $yy $argb } }
}
function URectAA($img, [double]$x, [double]$y, [double]$w, [double]$h, [int]$argb) {
  $x0 = [int][Math]::Floor($x); $y0 = [int][Math]::Floor($y)
  $x1 = [int][Math]::Ceiling($x + $w); $y1 = [int][Math]::Ceiling($y + $h)
  for ($yy = $y0; $yy -lt $y1; $yy++) {
    $cy = [Math]::Min($yy + 1.0, $y + $h) - [Math]::Max($yy, $y)
    if ($cy -le 0) { continue }
    for ($xx = $x0; $xx -lt $x1; $xx++) {
      $cx = [Math]::Min($xx + 1.0, $x + $w) - [Math]::Max($xx, $x)
      if ($cx -le 0) { continue }
      $cov = $cx * $cy
      if ($cov -le 0.001) { continue }
      UBlend $img $xx $yy (UArgb ([int]((UA $argb) * $cov)) (UR $argb) (UG $argb) (UB $argb))
    }
  }
}
function ULine($img, [double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$wid, [int]$argb) {
  $dx = $x1 - $x0; $dy = $y1 - $y0
  $len = [Math]::Sqrt($dx * $dx + $dy * $dy)
  if ($len -le 0.0001) { return }
  $steps = [int][Math]::Ceiling($len * 2)
  $hw = $wid / 2.0
  for ($s = 0; $s -le $steps; $s++) {
    $t = $s / [double]$steps
    $cx = $x0 + $dx * $t; $cy = $y0 + $dy * $t
    for ($oy = -[int][Math]::Ceiling($hw); $oy -le [int][Math]::Ceiling($hw); $oy++) {
      for ($ox = -[int][Math]::Ceiling($hw); $ox -le [int][Math]::Ceiling($hw); $ox++) {
        $px = [int][Math]::Floor($cx) + $ox; $py = [int][Math]::Floor($cy) + $oy
        $dd = [Math]::Sqrt(([Math]::Pow(($px + 0.5) - $cx, 2)) + ([Math]::Pow(($py + 0.5) - $cy, 2)))
        $cov = $hw + 0.5 - $dd
        if ($cov -le 0) { continue }
        if ($cov -gt 1) { $cov = 1 }
        UBlend $img $px $py (UArgb ([int]((UA $argb) * $cov)) (UR $argb) (UG $argb) (UB $argb))
      }
    }
  }
}
# convex/concave polygon fill with 4x vertical supersampling and horizontal span coverage
function UPoly($img, [double[]]$xs, [double[]]$ys, [int]$argb) {
  $n = $xs.Length
  if ($n -lt 3) { return }
  $minY = [int][Math]::Floor(($ys | Measure-Object -Minimum).Minimum)
  $maxY = [int][Math]::Ceiling(($ys | Measure-Object -Maximum).Maximum)
  if ($minY -lt 0) { $minY = 0 }
  if ($maxY -ge $img.H) { $maxY = $img.H - 1 }
  $SS = 4
  for ($y = $minY; $y -le $maxY; $y++) {
    $acc = New-Object 'double[]' $img.W
    for ($sy = 0; $sy -lt $SS; $sy++) {
      $py = $y + ($sy + 0.5) / $SS
      $cross = New-Object System.Collections.Generic.List[double]
      for ($i = 0; $i -lt $n; $i++) {
        $j = ($i + 1) % $n
        $y0 = $ys[$i]; $y1 = $ys[$j]
        if (($y0 -le $py -and $y1 -gt $py) -or ($y1 -le $py -and $y0 -gt $py)) {
          $t = ($py - $y0) / ($y1 - $y0)
          $cross.Add($xs[$i] + $t * ($xs[$j] - $xs[$i]))
        }
      }
      if ($cross.Count -lt 2) { continue }
      $arr = $cross.ToArray(); [Array]::Sort($arr)
      for ($k = 0; $k + 1 -lt $arr.Count; $k += 2) {
        $xa = $arr[$k]; $xb = $arr[$k + 1]
        if ($xb -le $xa) { continue }
        $ia = [int][Math]::Floor($xa); $ib = [int][Math]::Ceiling($xb)
        for ($x = $ia; $x -lt $ib; $x++) {
          $cov = [Math]::Min($x + 1.0, $xb) - [Math]::Max([double]$x, $xa)
          if ($cov -gt 0) { $acc[$x] += $cov / $SS }
        }
      }
    }
    for ($x = 0; $x -lt $img.W; $x++) {
      if ($acc[$x] -le 0.001) { continue }
      $c = [Math]::Min(1.0, $acc[$x])
      UBlend $img $x $y (UArgb ([int]((UA $argb) * $c)) (UR $argb) (UG $argb) (UB $argb))
    }
  }
}
function UDisc($img, [double]$cx, [double]$cy, [double]$rad, [int]$argb) {
  $x0 = [int][Math]::Floor($cx - $rad - 1); $x1 = [int][Math]::Ceiling($cx + $rad + 1)
  $y0 = [int][Math]::Floor($cy - $rad - 1); $y1 = [int][Math]::Ceiling($cy + $rad + 1)
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $d = [Math]::Sqrt(([Math]::Pow($x + 0.5 - $cx, 2)) + ([Math]::Pow($y + 0.5 - $cy, 2)))
      $cov = $rad + 0.5 - $d
      if ($cov -le 0) { continue }
      if ($cov -gt 1) { $cov = 1 }
      UBlend $img $x $y (UArgb ([int]((UA $argb) * $cov)) (UR $argb) (UG $argb) (UB $argb))
    }
  }
}
function URing($img, [double]$cx, [double]$cy, [double]$radOuter, [double]$wid, [int]$argb) {
  $rin = $radOuter - $wid
  if ($rin -lt 0) { $rin = 0 }
  $x0 = [int][Math]::Floor($cx - $radOuter - 1); $x1 = [int][Math]::Ceiling($cx + $radOuter + 1)
  $y0 = [int][Math]::Floor($cy - $radOuter - 1); $y1 = [int][Math]::Ceiling($cy + $radOuter + 1)
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $d = [Math]::Sqrt(([Math]::Pow($x + 0.5 - $cx, 2)) + ([Math]::Pow($y + 0.5 - $cy, 2)))
      $cov = [Math]::Min($radOuter + 0.5 - $d, $d - $rin + 0.5)
      if ($cov -le 0) { continue }
      if ($cov -gt 1) { $cov = 1 }
      UBlend $img $x $y (UArgb ([int]((UA $argb) * $cov)) (UR $argb) (UG $argb) (UB $argb))
    }
  }
}

# ---------------------------------------------------------------- the tryzub
# Loads the ONE correct glyph (mod\artwork\emblems\tryzub.png, verified aspect 0.525, 9 counters)
# and resamples its alpha into a mask at any requested pixel height. Never re-draws the glyph:
# EMBLEM-DEFECT.md is explicit that re-deriving it by hand is what produced the wrong mark.
$script:TridentPath = 'C:\Users\libby\Default Project\mod\artwork\emblems\tryzub.png'
$script:TridentCache = $null
function UTridentSrc() {
  if ($null -ne $script:TridentCache) { return $script:TridentCache }
  $b = [System.Drawing.Bitmap]::FromFile($script:TridentPath)
  $w = $b.Width; $h = $b.Height
  $a = New-Object 'byte[]' ($w * $h)
  $minx = $w; $maxx = -1; $miny = $h; $maxy = -1
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $av = $b.GetPixel($x, $y).A
      $a[$y * $w + $x] = $av
      if ($av -gt 8) {
        if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
        if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
      }
    }
  }
  $b.Dispose()
  if ($maxx -lt 0) { throw "tryzub source has no opaque pixels" }
  # CROP to the glyph bbox. The source is a 256x256 canvas with the glyph inset; scaling the
  # padded canvas would silently shrink every emblem we draw (this bug bit once already).
  $cw = $maxx - $minx + 1; $ch = $maxy - $miny + 1
  $crop = New-Object 'byte[]' ($cw * $ch)
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) { $crop[$y * $cw + $x] = $a[($miny + $y) * $w + ($minx + $x)] }
  }
  $script:TridentCache = @{ W = $cw; H = $ch; A = $crop }
  return $script:TridentCache
}
# returns a mask @{W;H;A} of the glyph fitted to targetH pixels tall (width preserves 0.609-ish aspect)
function UTridentMask([int]$targetH) {
  if ($targetH -lt 1) { $targetH = 1 }
  $s = UTridentSrc
  $targetW = [int][Math]::Max(1, [Math]::Round($targetH * ($s.W / [double]$s.H)))
  $out = New-Object 'byte[]' ($targetW * $targetH)
  for ($y = 0; $y -lt $targetH; $y++) {
    $sy0 = [int][Math]::Floor($y * $s.H / [double]$targetH)
    $sy1 = [int][Math]::Ceiling(($y + 1) * $s.H / [double]$targetH)
    if ($sy1 -le $sy0) { $sy1 = $sy0 + 1 }
    for ($x = 0; $x -lt $targetW; $x++) {
      $sx0 = [int][Math]::Floor($x * $s.W / [double]$targetW)
      $sx1 = [int][Math]::Ceiling(($x + 1) * $s.W / [double]$targetW)
      if ($sx1 -le $sx0) { $sx1 = $sx0 + 1 }
      $sum = 0; $n = 0
      for ($yy = $sy0; $yy -lt $sy1; $yy++) {
        if ($yy -ge $s.H) { break }
        for ($xx = $sx0; $xx -lt $sx1; $xx++) {
          if ($xx -ge $s.W) { break }
          $sum += $s.A[$yy * $s.W + $xx]; $n++
        }
      }
      $v = 0
      if ($n -gt 0) { $v = [int]($sum / $n) }
      $out[$y * $targetW + $x] = [byte]$v
    }
  }
  return @{ W = $targetW; H = $targetH; A = $out }
}
# Draw the trident centred at (cx,cy) with glyph height $h in $argb.
# grade: 'A' (true shape, needs h>=20), 'B' (thickened, 1 counter), 'C' (solid silhouette)
function UTrident($img, [double]$cx, [double]$cy, [int]$h, [int]$argb, [string]$grade = 'A') {
  if ($h -lt 1) { return }
  $m = UTridentMask $h
  $ox = [int][Math]::Round($cx - $m.W / 2.0)
  $oy = [int][Math]::Round($cy - $m.H / 2.0)
  if ($grade -eq 'C') {
    # solid silhouette: fill any counter smaller than 2% of the glyph area (kills the 9 holes)
    $m = UTridentSolidify $m
  } elseif ($grade -eq 'B') {
    # keep exactly one counter: solidify, then punch back a single central lozenge
    $m = UTridentSolidify $m
    $lw = [int][Math]::Max(1, [Math]::Round($m.W * 0.10))
    $lh = [int][Math]::Max(1, [Math]::Round($m.H * 0.11))
    $lx = [int][Math]::Round($m.W * 0.50)
    $ly = [int][Math]::Round($m.H * 0.46)
    for ($y = -$lh; $y -le $lh; $y++) {
      $yy = $ly + $y
      if ($yy -lt 0 -or $yy -ge $m.H) { continue }
      $half = [int][Math]::Round($lw * (1.0 - [Math]::Abs($y) / [double]($lh + 0.5)))
      for ($x = -$half; $x -le $half; $x++) {
        $xx = $lx + $x
        if ($xx -lt 0 -or $xx -ge $m.W) { continue }
        $m.A[$yy * $m.W + $xx] = 0
      }
    }
  }
  for ($y = 0; $y -lt $m.H; $y++) {
    for ($x = 0; $x -lt $m.W; $x++) {
      $a = $m.A[$y * $m.W + $x]
      if ($a -eq 0) { continue }
      UBlend $img ($ox + $x) ($oy + $y) (UArgb ([int]((UA $argb) * $a / 255.0)) (UR $argb) (UG $argb) (UB $argb))
    }
  }
}
# Fills enclosed counters of a mask. Needed for Grade B/C reductions (heraldry.md).
function UTridentSolidify($m) {
  $w = $m.W; $h = $m.H
  # flood fill from the border through alpha<128 pixels; anything unreached and alpha<128 is a counter
  $open = New-Object 'bool[]' ($w * $h)
  $st = New-Object System.Collections.Generic.Stack[object]
  for ($x = 0; $x -lt $w; $x++) { $st.Push(@($x, 0)); $st.Push(@($x, ($h - 1))) }
  for ($y = 0; $y -lt $h; $y++) { $st.Push(@(0, $y)); $st.Push(@(($w - 1), $y)) }
  while ($st.Count -gt 0) {
    $p = $st.Pop(); $x = $p[0]; $y = $p[1]
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $w -or $y -ge $h) { continue }
    $i = $y * $w + $x
    if ($open[$i]) { continue }
    if ($m.A[$i] -ge 128) { continue }
    $open[$i] = $true
    $st.Push(@(($x + 1), $y)); $st.Push(@(($x - 1), $y)); $st.Push(@($x, ($y + 1))); $st.Push(@($x, ($y - 1)))
  }
  $out = New-Object 'byte[]' ($w * $h)
  for ($i = 0; $i -lt $out.Length; $i++) {
    if ($open[$i]) { $out[$i] = $m.A[$i] } else { $out[$i] = 255 }
  }
  return @{ W = $w; H = $h; A = $out }
}

# ---------------------------------------------------------------- small-size trident
# MEASURED PROBLEM (mod\work\ui\crop\glyph_study.png): our full Grade A glyph, rendered at
# 14-32 px of height, loses its lateral prongs and reads as "a crown on a plinth". Solidifying
# the counters (the naive Grade B) makes it worse - one blob. The three TEETH are the single
# diagnostic feature of the tryzub; if they merge, the mark is gone.
#
# So Grade B is not a solidified Grade A. It is an explicit reduction, built from the measured
# geometry in initial-research / concepts\brainstorm\heraldry.md section 0:
#     aspect w/h              0.609
#     centre tooth            tallest, reaches the top of the bbox
#     side teeth peak         7.5% of glyph height BELOW the centre tooth
#     widest band             25% from the top
#     base bar                72% from the top
#     stroke weight           12-13% of glyph width (thickened for small sizes, per the doc)
#     counters                1 (a single lozenge on the axis)
# This is a reduction of the SAME object, not a different glyph: same aspect, same three teeth,
# same centre-dominance, same base. It is legal to use below 20 px where Grade A becomes mud.
function UTridentSmall($img, [double]$cx, [double]$cy, [int]$h, [int]$argb) {
  if ($h -lt 5) { return }
  $w = $h * 0.609
  $x0 = $cx - $w / 2.0
  $y0 = $cy - $h / 2.0
  $sw = [Math]::Max(1.0, $w * 0.135)        # one stroke
  $midX = $cx
  # vertical landmarks
  $topY    = $y0 + $h * 0.02
  $sideTop = $y0 + $h * 0.02 + $h * 0.075   # side teeth 7.5% lower
  $bandY   = $y0 + $h * 0.25                # widest band
  $baseY   = $y0 + $h * 0.72                # base bar
  $botY    = $y0 + $h * 0.98

  # ---- centre tooth: a tapered spike, tallest
  $tw = $sw * 1.35
  UPoly $img @($midX, ($midX + $tw / 2), ($midX + $tw / 2), $midX, ($midX - $tw / 2), ($midX - $tw / 2)) `
              @($topY, ($topY + $h * 0.10), $baseY, ($botY - $h * 0.06), $baseY, ($topY + $h * 0.10)) $argb

  # ---- side teeth: outward blades, SEPARATED from the centre tooth by a real gap.
  # The gap is the whole point: if the three teeth merge, the mark is a blob, which is exactly
  # why we are not just solidifying Grade A.
  $gap = [Math]::Max(1.0, $sw * 0.55)
  foreach ($s in @(-1, 1)) {
    $inner = $midX + $s * ($tw / 2 + $gap)
    $outerX = $midX + $s * $w * 0.50
    # blade: starts narrow at the shoulder, widens at the band, tapers to a point at the top-outer
    UPoly $img @(
      $inner,
      ($midX + $s * $w * 0.30),
      $outerX,
      ($midX + $s * $w * 0.34),
      $inner
    ) @(
      ($topY + $h * 0.16),
      $sideTop,
      $bandY,
      ($bandY + $h * 0.13),
      ($baseY - $h * 0.06)
    ) $argb
  }

  # ---- base arch: the "boat", a shallow bar across the bottom
  $baseW = $sw * 1.15
  URectAA $img ($midX - $w * 0.42) $baseY ($w * 0.84) $baseW $argb
  # the little foot that closes the arch
  URectAA $img ($midX - $sw * 0.6) $baseY ($sw * 1.2) ($botY - $baseY) $argb

  # ---- the single legal counter: a lozenge on the centre axis
  $lw = [Math]::Max(0.8, $sw * 0.80)
  $lh = [Math]::Max(0.8, $h * 0.055)
  $ly = $y0 + $h * 0.20
  # punch it out by drawing the field colour? We cannot know the field, so erase instead.
  UEraseLozenge $img $midX $ly $lw $lh
}
# Punch a diamond hole (alpha 0) - used for the single counter of the small trident.
function UEraseLozenge($img, [double]$cx, [double]$cy, [double]$hw, [double]$hh) {
  $x0 = [int][Math]::Floor($cx - $hw - 1); $x1 = [int][Math]::Ceiling($cx + $hw + 1)
  $y0 = [int][Math]::Floor($cy - $hh - 1); $y1 = [int][Math]::Ceiling($cy + $hh + 1)
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $dx = [Math]::Abs(($x + 0.5) - $cx) / $hw
      $dy = [Math]::Abs(($y + 0.5) - $cy) / $hh
      if (($dx + $dy) -le 1.0) {
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { continue }
        $img.Px[$y * $img.W + $x] = 0
      }
    }
  }
}
# Dispatcher: use the true glyph where it is legal, the reduction where it is not.
# MEASURED THRESHOLD (mod\work\ui\crop\glyph_study.png): the literal asset holds a readable
# three-tooth silhouette from about 40 px of glyph height upward. Below that the lateral prongs
# merge into the centre tooth and it reads as a crown on a plinth. heraldry.md's 20 px figure
# was for holding the nine COUNTERS; the three TEETH survive to a larger size than that in our
# own render, so we switch at 40 px, not 20. This is stricter than the concept doc and is
# justified by the render, which is the authority (DESIGN-LAW L8).
function UTridentAny($img, [double]$cx, [double]$cy, [int]$h, [int]$argb) {
  if ($h -ge 40) { UTrident $img $cx $cy $h $argb 'A' }
  else { UTridentSmall $img $cx $cy $h $argb }
}

# ---------------------------------------------------------------- markings layer
# The shared Ukrainian layer from DESIGN-LAW L1: "coherence comes from the markings".
# Blue/yellow ID tape: the most photographed, least stylised Ukrainian vehicle marking of the war.
# Two bands laid across the tape axis: Ukrainian blue and yellow, side by side, no gap.
function UTape($img, [double]$x, [double]$y, [double]$len, [double]$thick, [double]$angleDeg, [double]$fade = 1.0) {
  $rad = $angleDeg * [Math]::PI / 180.0
  $dx = [Math]::Cos($rad); $dy = [Math]::Sin($rad)
  $cx = $x + $dx * $len / 2.0
  $cy = $y + $dy * $len / 2.0
  $hx = $len / 2.0                 # half length, along the tape
  $hy = $thick / 4.0               # half of ONE band, across the tape
  # band 0 = blue (on the -normal side), band 1 = yellow
  for ($band = 0; $band -lt 2; $band++) {
    $col = if ($band -eq 0) { $script:UkrBlue } else { $script:UkrYellow }
    if ($fade -lt 1.0) { $col = UArgb ([int](255 * $fade)) (UR $col) (UG $col) (UB $col) }
    # offset this band across the tape normal
    $off = (($band - 0.5) * 2.0) * $hy
    $bcx = $cx - $dy * $off
    $bcy = $cy + $dx * $off
    $ax = $bcx - $dx * $hx; $ay = $bcy - $dy * $hx
    $bx = $bcx + $dx * $hx; $by = $bcy + $dy * $hx
    $px = -$dy * $hy; $py = $dx * $hy
    UPoly $img @(($ax - $px), ($bx - $px), ($bx + $px), ($ax + $px)) @(($ay - $py), ($by - $py), ($by + $py), ($ay + $py)) $col
  }
}

# 2022 counteroffensive white cross: plain equilateral, arm width ~1/3 of height,
# soft overspray edge, deliberately not perfectly square (heraldry.md concept 4).
function UWhiteCross($img, [double]$cx, [double]$cy, [double]$size, [double]$rotDeg = 0.0, [double]$alpha = 0.92) {
  $arm = $size / 3.0
  $half = $size / 2.0
  $h = $arm / 2.0
  $corners = @(
    @(-$h, -$half), @($h, -$half), @($h, -$h), @($half, -$h), @($half, $h), @($h, $h),
    @($h, $half), @(-$h, $half), @(-$h, $h), @(-$half, $h), @(-$half, -$h), @(-$h, -$h)
  )
  $rad = $rotDeg * [Math]::PI / 180.0
  $cs = [Math]::Cos($rad); $sn = [Math]::Sin($rad)
  $xs = @(); $ys = @()
  foreach ($c in $corners) {
    $xs += $cx + ($c[0] * $cs - $c[1] * $sn)
    $ys += $cy + ($c[0] * $sn + $c[1] * $cs)
  }
  $col = UArgb ([int](255 * $alpha)) 236 236 230
  $soft = UArgb ([int](255 * $alpha * 0.30)) 232 232 226
  # overspray halo: draw a slightly bigger version first at low alpha
  $hs = @(); $ys2 = @()
  for ($i = 0; $i -lt $xs.Length; $i++) {
    $hs += $cx + ($xs[$i] - $cx) * 1.12
    $ys2 += $cy + ($ys[$i] - $cy) * 1.12
  }
  UPoly $img $hs $ys2 $soft
  UPoly $img $xs $ys $col
}

# Board number in a condensed stencil-grotesque (baked to pixels; no font shipped)
# heraldry.md concept 5: 2-4 digit block, 20-28% of hull height, hard edge + overspray.
function USegDigit($img, [int]$digit, [double]$x, [double]$y, [double]$w, [double]$h, [int]$argb, [double]$sw = 0) {
  # 7-segment construction, squared shoulders, stencil gaps on 0/4/6/8/9
  if ($sw -le 0) { $sw = [Math]::Max(1.0, $h * 0.13) }
  $gap = $sw * 0.55
  $L = $x; $R = $x + $w; $T = $y; $B = $y + $h
  $M = $y + $h / 2.0
  function Seg([double]$x0, [double]$y0, [double]$x1, [double]$y1) {
    ULine $img $x0 $y0 $x1 $y1 $sw $argb
  }
  $segs = @{
    '0' = 'a b c d e f'; '1' = 'b c'; '2' = 'a b g e d'; '3' = 'a b g c d'
    '4' = 'f g b c'; '5' = 'a f g c d'; '6' = 'a f g e d c'; '7' = 'a b c'
    '8' = 'a b c d e f g'; '9' = 'a b c d f g'
  }
  $use = $segs["$digit"]
  foreach ($s in ($use -split ' ')) {
    switch ($s) {
      'a' { Seg ($L + $gap) $T ($R - $gap) $T }
      'b' { Seg $R ($T + $gap) $R ($M - $gap) }
      'c' { Seg $R ($M + $gap) $R ($B - $gap) }
      'd' { Seg ($L + $gap) $B ($R - $gap) $B }
      'e' { Seg $L ($M + $gap) $L ($B - $gap) }
      'f' { Seg $L ($T + $gap) $L ($M - $gap) }
      'g' { Seg ($L + $gap) $M ($R - $gap) $M }
    }
  }
}
function UBoardNumber($img, [string]$text, [double]$cx, [double]$cy, [double]$h, [int]$argb, [double]$alpha = 0.88) {
  $dw = $h * 0.52
  $track = $dw * 1.28
  $total = $track * $text.Length - ($track - $dw)
  $x0 = $cx - $total / 2.0
  $col = UArgb ([int](255 * $alpha)) (UR $argb) (UG $argb) (UB $argb)
  for ($i = 0; $i -lt $text.Length; $i++) {
    $ch = $text.Substring($i, 1)
    if ($ch -match '\d') {
      USegDigit $img ([int]$ch) ($x0 + $i * $track) ($cy - $h / 2.0) $dw $h $col
    }
  }
}

# Blue/yellow roundel with a tryzub inside - the "institutional" faction mark for UI use.
# Keeps L3 clean: tryzub only, never a star.
function URoundel($img, [double]$cx, [double]$cy, [double]$rad, [double]$alpha = 1.0, [switch]$NoGlyph) {
  $a = [int](255 * $alpha)
  # gold rim
  URing $img $cx $cy $rad ($rad * 0.16) (UArgb $a (UR $script:UkrYellow) (UG $script:UkrYellow) (UB $script:UkrYellow))
  # blue field
  UDisc $img $cx $cy ($rad * 0.86) (UArgb $a (UR $script:UkrBlue) (UG $script:UkrBlue) (UB $script:UkrBlue))
  if (-not $NoGlyph) {
    $glyphH = [int]($rad * 0.60)
    if ($glyphH -ge 11) {
      $grade = if ($glyphH -ge 20) { 'A' } else { 'B' }
      UTrident $img $cx ($cy - $rad * 0.02) $glyphH (UArgb $a (UR $script:UkrYellow) (UG $script:UkrYellow) (UB $script:UkrYellow)) $grade
    } else {
      # too small for a legible trident: a plain yellow bar reads better than mud
      URectAA $img ($cx - $rad * 0.18) ($cy - $rad * 0.30) ($rad * 0.36) ($rad * 0.60) (UArgb $a (UR $script:UkrYellow) (UG $script:UkrYellow) (UB $script:UkrYellow))
    }
  }
}

# ---------------------------------------------------------------- 2-D flag
# Vertical/horizontal blue-over-yellow with a subtle fold shading. Real flag, not a gradient.
function UFlag($img, [double]$x, [double]$y, [double]$w, [double]$h, [double]$alpha = 1.0, [double]$wave = 0.0) {
  $a = [int](255 * $alpha)
  $rows = [int][Math]::Ceiling($h)
  for ($r = 0; $r -lt $rows; $r++) {
    $t = $r / [double][Math]::Max(1, ($rows - 1))
    $base = if ($t -lt 0.5) { $script:UkrBlue } else { $script:UkrYellow }
    # fold shading: a slow sine across the flag
    $shade = 0.82 + 0.24 * (0.5 + 0.5 * [Math]::Sin($t * [Math]::PI * 3.0 + $wave))
    $col = UScale (UArgb $a (UR $base) (UG $base) (UB $base)) $shade
    URectAA $img $x ($y + $r) $w 1.0 $col
  }
  # hard centre edge
  $mid = $y + $h * 0.5
  URectAA $img $x $mid $w ([Math]::Max(1.0, $h * 0.012)) (UArgb $a 0 0 0)
}
