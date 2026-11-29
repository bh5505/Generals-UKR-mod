# Measure-CameraShift.ps1 - decide whether the camera TRANSLATED, or the pixels just changed.
#
# THE PROBLEM WITH A RAW DELTA
#   The previous verdict declared the camera immobile from the RADAR region (0/24336 px changed).
#   The radar is a static whole-map widget, so that measure cannot see the camera at all.
#   But a raw VIEWPORT delta is no better: a live match animates units, smoke and dust, so a
#   same-camera pair can differ by 34-43% purely from animation. Measured on the recorded set:
#
#       different camera positions : 27.9 - 46.4 % viewport delta
#       SAME camera, time passes   : 33.9 - 43.5 % viewport delta     <-- control
#
#   The ranges overlap completely. A raw delta therefore CANNOT answer "did the camera move".
#   Repeating the earlier mistake in the opposite direction would be just as wrong.
#
# THE DISCRIMINATOR
#   A camera translation slides the whole scene coherently. Animation does not. So compute the
#   integer shift (dx,dy) that best aligns frame B onto frame A (normalised cross-correlation
#   over a coarse luma grid) and report BOTH the best score and the best score at zero shift.
#
#       camera moved     : best shift != (0,0), score improves substantially over zero
#       animation only   : best shift == (0,0) or no meaningful improvement
#
# USAGE
#   powershell -File tools\Measure-CameraShift.ps1 -A a.png -B b.png
#   powershell -File tools\Measure-CameraShift.ps1 -SelfTest
param(
  [string]$A = '',
  [string]$B = '',
  [int]$MaxShift = 24,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Load-Luma([string]$p) {
  $img = [System.Drawing.Image]::FromFile($p)
  $bmp = New-Object System.Drawing.Bitmap $img
  $img.Dispose()
  return $bmp
}

# Coarse luma grid over the viewport (excludes the control bar).
function Get-Grid($bmp, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [int]$gw, [int]$gh) {
  $g = New-Object 'double[]' ($gw * $gh)
  for ($gy = 0; $gy -lt $gh; $gy++) {
    for ($gx = 0; $gx -lt $gw; $gx++) {
      $sx0 = [int]($x0 + ($gx * ($x1 - $x0) / $gw)); $sx1 = [int]($x0 + (($gx + 1) * ($x1 - $x0) / $gw))
      $sy0 = [int]($y0 + ($gy * ($y1 - $y0) / $gh)); $sy1 = [int]($y0 + (($gy + 1) * ($y1 - $y0) / $gh))
      if ($sx1 -le $sx0) { $sx1 = $sx0 + 1 }; if ($sy1 -le $sy0) { $sy1 = $sy0 + 1 }
      $sum = 0.0; $n = 0
      for ($y = $sy0; $y -lt $sy1; $y++) {
        for ($x = $sx0; $x -lt $sx1; $x++) {
          if ($x -lt 0 -or $y -lt 0 -or $x -ge $bmp.Width -or $y -ge $bmp.Height) { continue }
          $p = $bmp.GetPixel($x, $y)
          $sum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $n++
        }
      }
      $g[$gy * $gw + $gx] = if ($n -gt 0) { $sum / $n } else { 0.0 }
    }
  }
  return $g
}

# Normalised mean-absolute-difference of A and B at a given integer shift.
# SAD is far more sensitive than correlation for a sub-cell translation: correlation stays
# high (~0.997) even when the scene has visibly slid, because most of the frame still matches.
function Score-Shift($ga, $gb, [int]$gw, [int]$gh, [int]$dx, [int]$dy) {
  $sum = 0.0; $n = 0
  for ($y = 0; $y -lt $gh; $y++) {
    for ($x = 0; $x -lt $gw; $x++) {
      $xb = $x + $dx;    $yb = $y + $dy
      if ($xb -lt 0 -or $yb -lt 0 -or $xb -ge $gw -or $yb -ge $gh) { continue }
      $sum += [Math]::Abs($ga[$y * $gw + $x] - $gb[$yb * $gw + $xb]); $n++
    }
  }
  if ($n -lt 16) { return 9999.0 }
  return $sum / $n     # LOWER IS BETTER
}

function Find-BestShift($ga, $gb, [int]$gw, [int]$gh, [int]$maxShift) {
  $best = 9999.0; $bdx = 0; $bdy = 0
  for ($dy = -$maxShift; $dy -le $maxShift; $dy += 2) {
    for ($dx = -$maxShift; $dx -le $maxShift; $dx += 2) {
      $s = Score-Shift $ga $gb $gw $gh $dx $dy
      if ($s -lt $best) { $best = $s; $bdx = $dx; $bdy = $dy }
    }
  }
  for ($dy = $bdy - 2; $dy -le $bdy + 2; $dy++) {
    for ($dx = $bdx - 2; $dx -le $bdx + 2; $dx++) {
      $s = Score-Shift $ga $gb $gw $gh $dx $dy
      if ($s -lt $best) { $best = $s; $bdx = $dx; $bdy = $dy }
    }
  }
  return @{ Score = $best; DX = $bdx; DY = $bdy }
}

function Compare-Shift([string]$pa, [string]$pb, [string]$label) {
  $a = Load-Luma $pa; $b = Load-Luma $pb
  $W = $a.Width; $H = $a.Height
  # finer grid -> one cell is a few pixels, so a real translation is several cells
  $gw = 96; $gh = 54
  $ga = Get-Grid $a 8 8 ($W - 8) 418 $gw $gh
  $gb = Get-Grid $b 8 8 ($W - 8) 418 $gh $gh
  $gb = Get-Grid $b 8 8 ($W - 8) 418 $gw $gh
  $zero = Score-Shift $ga $gb $gw $gh 0 0
  $best = Find-BestShift $ga $gb $gw $gh $MaxShift
  $a.Dispose(); $b.Dispose()
  # improvement = how much of the zero-shift error is explained by a pure slide
  $gain = if ($zero -gt 1e-6) { ($zero - $best.Score) / $zero } else { 0 }
  $moved = ($best.DX -ne 0 -or $best.DY -ne 0) -and ($gain -gt 0.35)
  $verdict = if ($moved) { 'CAMERA SHIFTED' } else { 'no coherent shift' }
  return [pscustomobject]@{
    Label = $label; Zero = [Math]::Round($zero, 3); Best = [Math]::Round($best.Score, 3)
    DX = $best.DX; DY = $best.DY; Gain = [Math]::Round($gain, 3); Verdict = $verdict; Moved = $moved
  }
}

if ($SelfTest) {
  "=== Measure-CameraShift -SelfTest ==="
  ""
  # Build synthetic pairs: (1) a pure translation, (2) a pure content change, no shift.
  # The texture must be NON-PERIODIC: a sin/cos pattern aliases and the correlator reports
  # spurious shifts (that is what the first version of this self-test caught).
  $w = 200; $h = 120
  $script:seed = 12345
  function Next-Rand() {
    # deterministic LCG - reproducible across runs, no dependency on Get-Random's state
    $script:seed = ([int64]$script:seed * 1103515245 + 12345) % 2147483648
    return ([int64]$script:seed)
  }
  $noise = New-Object 'double[]' ($w * $h)
  for ($i = 0; $i -lt $noise.Length; $i++) { $noise[$i] = (Next-Rand) % 256 }
  # smooth the noise slightly so it looks like terrain, not static
  $smooth = New-Object 'double[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $s = 0.0; $c = 0
      for ($dy = -1; $dy -le 1; $dy++) {
        for ($dx = -1; $dx -le 1; $dx++) {
          $nx = $x + $dx; $ny = $y + $dy
          if ($nx -ge 0 -and $ny -ge 0 -and $nx -lt $w -and $ny -lt $h) { $s += $noise[$ny * $w + $nx]; $c++ }
        }
      }
      $smooth[$y * $w + $x] = $s / $c
    }
  }

  function Make-Pattern([int]$shiftX, [int]$shiftY, [int]$brightBlobSeed) {
    # NOTE: does NOT wrap. Wrapping a non-periodic texture creates a seam that aliases.
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    for ($y = 0; $y -lt $h; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        $vx = $x + $shiftX; $vy = $y + $shiftY
        $v = 128
        if ($vx -ge 0 -and $vy -ge 0 -and $vx -lt $w -and $vy -lt $h) { $v = [int]$smooth[$vy * $w + $vx] }
        if ($v -lt 0) { $v = 0 }; if ($v -gt 255) { $v = 255 }
        $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($v, $v, $v))
      }
    }
    # an animating object that is NOT shifted: proves the detector ignores animation
    for ($yy = $brightBlobSeed; $yy -lt $brightBlobSeed + 12; $yy++) {
      for ($xx = 20; $xx -lt 32; $xx++) {
        if ($xx -lt $w -and $yy -lt $h) { $bmp.SetPixel($xx, $yy, [System.Drawing.Color]::White) }
      }
    }
    return $bmp
  }
  $p1 = Join-Path $env:TEMP 'mshift_a.png'
  $p2 = Join-Path $env:TEMP 'mshift_shifted.png'
  $p3 = Join-Path $env:TEMP 'mshift_animated.png'
  $m1 = Make-Pattern 0 0 10;      $m1.Save($p1, [System.Drawing.Imaging.ImageFormat]::Png); $m1.Dispose()
  $m2 = Make-Pattern 6 4 10;      $m2.Save($p2, [System.Drawing.Imaging.ImageFormat]::Png); $m2.Dispose()
  $m3 = Make-Pattern 0 0 60;      $m3.Save($p3, [System.Drawing.Imaging.ImageFormat]::Png); $m3.Dispose()

  $r1 = Compare-Shift $p1 $p2 'case A: known 6,4 translation (must say SHIFTED)'
  $r2 = Compare-Shift $p1 $p3 'case B: animation only, no shift (must say no shift)'
  "{0,-58} zero={1,7} best={2,7} dx={3,3} dy={4,3} gain={5,6}  {6}" -f $r1.Label, $r1.Zero, $r1.Best, $r1.DX, $r1.DY, $r1.Gain, $r1.Verdict
  "{0,-58} zero={1,7} best={2,7} dx={3,3} dy={4,3} gain={5,6}  {6}" -f $r2.Label, $r2.Zero, $r2.Best, $r2.DX, $r2.DY, $r2.Gain, $r2.Verdict
  ""
  $pass = ($r1.Moved -eq $true) -and ($r2.Moved -eq $false)
  if ($pass) {
    "SELFTEST RESULT: PASS - detects a real shift and does NOT mistake animation for one."
    exit 0
  } else {
    "SELFTEST RESULT: FAIL - case A moved=$($r1.Moved), case B moved=$($r2.Moved)"
    exit 1
  }
}

if (-not (Test-Path $A) -or -not (Test-Path $B)) { "usage: -A frameA.png -B frameB.png   (or -SelfTest)"; exit 2 }
$r = Compare-Shift $A $B ((Split-Path -Leaf $A) + ' -> ' + (Split-Path -Leaf $B))
"label                       : $($r.Label)"
"correlation at zero shift   : $($r.Zero)"
"best correlation            : $($r.Best)"
"best shift (dx,dy)          : ($($r.DX), $($r.DY))"
"improvement over zero       : $($r.Gain)"
"VERDICT                     : $($r.Verdict)"
if ($r.Moved) { exit 0 } else { exit 1 }
