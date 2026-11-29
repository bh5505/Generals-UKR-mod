# AirDroneLib.ps1 - pixel helpers for the Y1/E1/J1/Z1/C4 art pass.
# NOTE: this build of PS 5.1 mis-evaluates `+`/`-` inside call argument lists (silent
# corruption); every driver call site must precompute its arguments into variables.

function Clamp255([int]$v) { if ($v -lt 0) { return 0 }; if ($v -gt 255) { return 255 }; return $v }
function Blend([int]$a, [int]$b, [double]$t) { return [int]($a + ($b - $a) * $t) }
function ChR([int]$c) { return ($c -shr 16) -band 0xFF }
function ChG([int]$c) { return ($c -shr 8) -band 0xFF }
function ChB([int]$c) { return $c -band 0xFF }
function ChA([int]$c) { return ($c -shr 24) -band 0xFF }

# Re-material: keep the source luminance detail, move the hue to a target base.
function ToMaterial([int[]]$px, [int]$w, [int]$h, [int]$tr, [int]$tg, [int]$tb, [double]$mix, [double]$gain) {
  $out = [int[]]::new($px.Count)
  for ($i = 0; $i -lt $px.Count; $i++) {
    $c = $px[$i]
    $a = ChA $c
    if ($a -eq 0) { $out[$i] = $c; continue }
    $L = (0.299 * (ChR $c) + 0.587 * (ChG $c) + 0.114 * (ChB $c)) / 255.0
    $k = 0.35 + $gain * $L
    $nr = [int]($tr * $k)
    $ng = [int]($tg * $k)
    $nb = [int]($tb * $k)
    $or = Blend (ChR $c) (Clamp255 $nr) $mix
    $og = Blend (ChG $c) (Clamp255 $ng) $mix
    $ob = Blend (ChB $c) (Clamp255 $nb) $mix
    $out[$i] = ($a -shl 24) -bor ($or -shl 16) -bor ($og -shl 8) -bor $ob
  }
  return ,$out
}

function AddGrain([int[]]$px, [int]$w, [int]$h, [int]$amp, [int]$seed) {
  $out = [int[]]::new($px.Count)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $c = $px[$i]
      $a = ChA $c
      if ($a -eq 0) { $out[$i] = $c; continue }
      $hv = (($x * 73856093) -bxor ($y * 19349663) -bxor ($seed * 83492791)) -band 0xFFFF
      $d = [int](($hv % (2 * $amp + 1)) - $amp)
      $r = Clamp255 ((ChR $c) + $d)
      $g = Clamp255 ((ChG $c) + $d)
      $b = Clamp255 ((ChB $c) + $d)
      $out[$i] = ($a -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
    }
  }
  return ,$out
}

# Carbon-fibre twill: 2x2 weave at very low amplitude.
function AddWeave([int[]]$px, [int]$w, [int]$h) {
  $out = [int[]]::new($px.Count)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $c = $px[$i]
      $a = ChA $c
      if ($a -eq 0) { $out[$i] = $c; continue }
      $t1 = ((($x -shr 1) + ($y -shr 1)) % 2) * 2 - 1
      $t2 = ((($x -shr 2) + ($y -shr 2)) % 2) * 2 - 1
      $d = [int](3 * $t1 + 2 * $t2)
      $r = Clamp255 ((ChR $c) + $d)
      $g = Clamp255 ((ChG $c) + $d)
      $b = Clamp255 ((ChB $c) + $d)
      $out[$i] = ($a -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
    }
  }
  return ,$out
}

function FillRect([int[]]$px, [int]$w, [int]$h, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [int]$rgb, [double]$t) {
  $rr = ChR $rgb; $gg = ChG $rgb; $bb = ChB $rgb
  for ($y = [Math]::Max(0, $y0); $y -le [Math]::Min(($h - 1), $y1); $y++) {
    for ($x = [Math]::Max(0, $x0); $x -le [Math]::Min(($w - 1), $x1); $x++) {
      $i = $y * $w + $x
      $c = $px[$i]
      $a = ChA $c
      if ($a -eq 0) { continue }
      $nr = Blend (ChR $c) $rr $t
      $ng = Blend (ChG $c) $gg $t
      $nb = Blend (ChB $c) $bb $t
      $px[$i] = ($a -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb
    }
  }
}

# Even slat grid: Steel Front standard cage (even pitch, welded frame, lead-edge highlight).
function AddSlatGrid([int[]]$px, [int]$w, [int]$h, [int]$pitchX, [int]$pitchY, [int]$bar, [int]$steel, [double]$t) {
  $sr = ChR $steel; $sg = ChG $steel; $sb = ChB $steel
  for ($y = 0; $y -lt $h; $y++) {
    $onY = (($y % $pitchY) -lt $bar)
    for ($x = 0; $x -lt $w; $x++) {
      $onX = (($x % $pitchX) -lt $bar)
      if (-not ($onX -or $onY)) { continue }
      $i = $y * $w + $x
      $c = $px[$i]
      $a = ChA $c
      if ($a -eq 0) { continue }
      $edge = 0
      if ($onX -and (($x % $pitchX) -eq 0)) { $edge = 18 }
      if ($onY -and (($y % $pitchY) -eq 0)) { $edge = 18 }
      $rr = Clamp255 ($sr + $edge)
      $gg = Clamp255 ($sg + $edge)
      $bb = Clamp255 ($sb + $edge)
      $nr = Blend (ChR $c) $rr $t
      $ng = Blend (ChG $c) $gg $t
      $nb = Blend (ChB $c) $bb $t
      $px[$i] = ($a -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb
    }
  }
}

function Charred([int[]]$px, [int]$w, [int]$h, [double]$mul, [int]$liftBlue, [int]$seed) {
  $out = [int[]]::new($px.Count)
  for ($i = 0; $i -lt $px.Count; $i++) {
    $c = $px[$i]
    $a = ChA $c
    if ($a -eq 0) { $out[$i] = $c; continue }
    $r = [int]((ChR $c) * $mul)
    $g = [int]((ChG $c) * ($mul - 0.04))
    $b = [int]((ChB $c) * ($mul - 0.04)) + $liftBlue
    $out[$i] = ($a -shl 24) -bor ((Clamp255 $r) -shl 16) -bor ((Clamp255 $g) -shl 8) -bor (Clamp255 $b)
  }
  $g = AddGrain $out $w $h 7 $seed; return ,$g
}
