# BkxLib.ps1 - shared surface-painting helpers for the UKRBKX Ukrainian barracks textures.
# Pure ASCII. All functions operate on int[] ARGB (0xAARRGGBB) in TOP-DOWN row order,
# which is exactly what DdsOps.ps1 WriteTga32 expects.
#
# Why hand-rolled maths instead of System.Drawing: this PS build is known to break
# comma/array semantics, and GDI+ silently misdecodes some PNGs. Plain int[] arithmetic is
# deterministic and reviewable, and these are procedural materials, not traced artwork.

$script:Inv = [System.Globalization.CultureInfo]::InvariantCulture

# ---------- deterministic value noise (no RNG state, reproducible per pixel) ----------
function BkxHash([int]$x, [int]$y, [int]$seed) {
  # integer-only hash -> [0,1). Avoids [byte] shl truncation by widening first.
  $h = [int](($x * 374761393) -band 0x7FFFFFFF)
  $h = [int](($h + ($y * 668265263)) -band 0x7FFFFFFF)
  $h = [int](($h + ($seed * 1442695041)) -band 0x7FFFFFFF)
  $h = [int]((($h -bxor ($h -shr 13)) * 1274126177) -band 0x7FFFFFFF)
  $h = [int]($h -bxor ($h -shr 16))
  return ([double]($h -band 0xFFFF)) / 65536.0
}

function BkxSmooth([double]$t) { return $t * $t * (3.0 - 2.0 * $t) }

# value noise with bilinear smoothing on a lattice of $cell pixels
function BkxNoise([double]$x, [double]$y, [double]$cell, [int]$seed) {
  if ($cell -lt 0.5) { $cell = 0.5 }
  $gx = $x / $cell; $gy = $y / $cell
  $x0 = [int][Math]::Floor($gx); $y0 = [int][Math]::Floor($gy)
  $fx = BkxSmooth ($gx - $x0); $fy = BkxSmooth ($gy - $y0)
  $n00 = BkxHash $x0 $y0 $seed
  $n10 = BkxHash ($x0 + 1) $y0 $seed
  $n01 = BkxHash $x0 ($y0 + 1) $seed
  $n11 = BkxHash ($x0 + 1) ($y0 + 1) $seed
  $a = $n00 + ($n10 - $n00) * $fx
  $b = $n01 + ($n11 - $n01) * $fx
  return $a + ($b - $a) * $fy
}

# multi-octave fractal noise, returns approx [0,1]
function BkxFbm([double]$x, [double]$y, [double]$cell, [int]$seed, [int]$oct) {
  $sum = 0.0; $amp = 1.0; $norm = 0.0; $c = $cell
  for ($i = 0; $i -lt $oct; $i++) {
    $sum += $amp * (BkxNoise $x $y $c ($seed + $i * 17))
    $norm += $amp
    $amp *= 0.5
    $c *= 0.5
    if ($c -lt 0.6) { break }
  }
  if ($norm -le 0) { return 0.5 }
  return $sum / $norm
}

function BkxClamp([double]$v, [double]$lo, [double]$hi) {
  if ($v -lt $lo) { return $lo }
  if ($v -gt $hi) { return $hi }
  return $v
}
function BkxByte([double]$v) {
  $i = [int][Math]::Round($v)
  if ($i -lt 0) { return 0 }
  if ($i -gt 255) { return 255 }
  return $i
}
function BkxArgb([int]$a, [int]$r, [int]$g, [int]$b) {
  return (($a -band 0xFF) -shl 24) -bor (($r -band 0xFF) -shl 16) -bor (($g -band 0xFF) -shl 8) -bor ($b -band 0xFF)
}

# ---------- canvas ----------
function BkxNew([int]$w, [int]$h, [int]$r, [int]$g, [int]$b, [int]$a = 255) {
  $c = BkxArgb $a $r $g $b
  $px = New-Object int[] ($w * $h)
  for ($i = 0; $i -lt $px.Length; $i++) { $px[$i] = $c }
  return $px
}

# palette entries: array of @(r,g,b)
function BkxFillNoise([int[]]$px, [int]$w, [int]$h, [object[]]$pal, [double]$cell, [int]$seed, [int]$oct = 3, [double]$amt = 1.0) {
  $n = $pal.Length
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $f = BkxFbm $x $y $cell ($seed + 1) $oct
      $t = BkxClamp (0.5 + ($f - 0.5) * 1.35) 0.0 0.9999
      $idx = [int]($t * $n)
      if ($idx -ge $n) { $idx = $n - 1 }
      $p = $pal[$idx]
      $px[$y * $w + $x] = BkxArgb 255 ([int]$p[0]) ([int]$p[1]) ([int]$p[2])
    }
  }
  return $px
}

# blend a colour over the canvas with amount 0..1
function BkxBlend([int[]]$px, [int]$i, [int]$r, [int]$g, [int]$b, [double]$k) {
  if ($k -le 0) { return }
  if ($k -gt 1) { $k = 1.0 }
  $c = $px[$i]
  $cr = ($c -shr 16) -band 0xFF; $cg = ($c -shr 8) -band 0xFF; $cb = $c -band 0xFF
  $px[$i] = BkxArgb 255 ([int]($cr + ($r - $cr) * $k)) ([int]($cg + ($g - $cg) * $k)) ([int]($cb + ($b - $cb) * $k))
}

# add a signed offset to a pixel's channels
function BkxShift([int[]]$px, [int]$i, [int]$dr, [int]$dg, [int]$db) {
  $c = $px[$i]
  $px[$i] = BkxArgb 255 (BkxByte ((($c -shr 16) -band 0xFF) + $dr)) (BkxByte ((($c -shr 8) -band 0xFF) + $dg)) (BkxByte (($c -band 0xFF) + $db))
}

# rectangle fill
function BkxRect([int[]]$px, [int]$w, [int]$h, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [int]$r, [int]$g, [int]$b, [double]$k = 1.0) {
  for ($y = $y0; $y -le $y1; $y++) {
    if ($y -lt 0 -or $y -ge $h) { continue }
    for ($x = $x0; $x -le $x1; $x++) {
      if ($x -lt 0 -or $x -ge $w) { continue }
      BkxBlend $px ($y * $w + $x) $r $g $b $k
    }
  }
}

# horizontal line (1px)
function BkxHLine([int[]]$px, [int]$w, [int]$h, [int]$y, [int]$x0, [int]$x1, [int]$r, [int]$g, [int]$b, [double]$k = 1.0) {
  BkxRect $px $w $h $x0 $y $x1 $y $r $g $b $k
}
function BkxVLine([int[]]$px, [int]$w, [int]$h, [int]$x, [int]$y0, [int]$y1, [int]$r, [int]$g, [int]$b, [double]$k = 1.0) {
  BkxRect $px $w $h $x $y0 $x $y1 $r $g $b $k
}

# multiply overall brightness
function BkxMul([int[]]$px, [double]$k) {
  for ($i = 0; $i -lt $px.Length; $i++) {
    $c = $px[$i]
    $px[$i] = BkxArgb 255 (BkxByte ((($c -shr 16) -band 0xFF) * $k)) (BkxByte ((($c -shr 8) -band 0xFF) * $k)) (BkxByte (($c -band 0xFF) * $k))
  }
  return $px
}

# wrap an image vertically by shifting rows (used to put a seam where a band ends)
function BkxShiftRows([int[]]$px, [int]$w, [int]$h, [int]$dy) {
  $out = New-Object int[] ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = (($y - $dy) % $h + $h) % $h
    for ($x = 0; $x -lt $w; $x++) { $out[$y * $w + $x] = $px[$sy * $w + $x] }
  }
  return $out
}

# Make an image vertically symmetric about its middle row: this is the safety net for
# textures whose meshes have mirrored/ambiguous V. A symmetric image renders the same
# regardless of V flip, so a trim band cannot jump to the wrong end of the wall.
function BkxMirrorV([int[]]$px, [int]$w, [int]$h) {
  $out = New-Object int[] ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = $y
    if ($y -ge [int]($h / 2)) { $sy = $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) { $out[$y * $w + $x] = $px[$sy * $w + $x] }
  }
  return $out
}

# ---------- written measurements ----------
function BkxStats([int[]]$px, [int]$w, [int]$h) {
  $r = 0.0; $g = 0.0; $b = 0.0; $a = 0.0
  $mn = 255; $mx = 0
  for ($i = 0; $i -lt $px.Length; $i++) {
    $c = $px[$i]
    $r += ($c -shr 16) -band 0xFF
    $g += ($c -shr 8) -band 0xFF
    $b += $c -band 0xFF
    $av = ($c -shr 24) -band 0xFF
    $a += $av
    if ($av -lt $mn) { $mn = $av }
    if ($av -gt $mx) { $mx = $av }
  }
  $n = [double]$px.Length
  return @{ R = $r / $n; G = $g / $n; B = $b / $n; A = $a / $n; AMin = $mn; AMax = $mx }
}
