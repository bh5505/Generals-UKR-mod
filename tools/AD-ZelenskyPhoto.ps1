# AD-ZelenskyPhoto.ps1 - rebuild the Zelenskyy general portraits from the REAL photograph.
#
# WHY: mod\work\WAR-ART-DIRECTION.md section 5 records a deliberate project decision - the general
# portrait must be the official 2022 photograph, NOT a stylised likeness. A generated portrait of a
# living head of state is out of bounds by that decision. This tool re-derives every Zelenskyy
# portrait from mod\artwork\portraits\zelensky_source.jpg.
#
# WHAT IT DOES: crop and grade ONLY. It never repaints, retouches or "improves" the face.
#   1. square crop (CropBias 0 - the framing already approved as prev_zel_192.png, verified r=1.000)
#   2. HighQualityBicubic downscale to 192
#   3. gentle S-curve contrast lift + black-point clamp
#   4. elliptical background vignette pulled toward the set's charcoal corners
#   5. optional unsharp for the 48 px build (the picker size needs edge recovery, not contrast)
#   6. TGA 32bpp bottom-up (desc 0x08), art at 0,0 on a POT canvas, pad = edge-clamped (seamless)
#   7. 48 px is downscaled FROM the graded 192 so picker and dossier cannot disagree
#
# LANE: L7-adjacent (mod\uk\Art\Textures\ZelenskyPortrait*.tga). No INI is touched.
# ASCII only. Never use a bare '+' inside @() - PS 5.1 corrupts it silently.
param(
  [string]$Src   = '',
  [string]$OutDir = '',
  [string]$PreviewDir = '',
  [switch]$DryRun,
  [switch]$SelfTest,
  [switch]$Sweep,               # measure the annulus across vignette strengths, write nothing
  [double]$VigInner = 0.50,     # no darkening inside this radius (fraction of the subject ellipse)
  [double]$VigOuter = 1.15,     # full darkening at or beyond this radius
  [double]$VigFloor = 0.22,     # multiplier at the corners (swept against the approved set)
  [double]$Desat = 0.42,        # background neutralisation at full mask (set bgSat is 0.189)
  [double]$BgInner = 0.24,      # desaturation mask starts here (own mask: wider than the vignette)
  [double]$BgOuter = 0.95
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
if (-not $Src)      { $Src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg' }
if (-not $OutDir)   { $OutDir = Join-Path $root 'mod\uk\Art\Textures' }
if (-not $PreviewDir) { $PreviewDir = Join-Path $root 'mod\work\round6\redone' }

# ---- treatment constants (documented so a reviewer can argue with them, not with the code) ----
$BlackIn   = 10.0    # input luma mapped to 0
$WhiteIn   = 238.0   # input luma mapped to 255
$Contrast  = 1.14    # S-curve strength (gentle: the photo is already well-exposed)
$Pivot     = 112.0   # S-curve pivot, sits just above the shot's median (76) to protect the face
$EllCx     = 96.0    # subject ellipse centre x  (192 space)
$EllCy     = 88.0    # subject ellipse centre y
$EllRx     = 74.0    # subject ellipse semi-axis x
$EllRy     = 84.0    # subject ellipse semi-axis y
# VigInner / VigOuter / VigFloor come from the parameters above so they can be swept without
# editing this file. Values chosen by AD6-vigsweep against the approved set band (20..55).

function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }
function Clamp255([double]$v) { if ($v -lt 0) { return 0.0 }; if ($v -gt 255) { return 255.0 }; return $v }
function SmoothStep([double]$t) { if ($t -lt 0) { return 0.0 }; if ($t -gt 1) { return 1.0 }; return $t * $t * (3.0 - 2.0 * $t) }

function New-FromSource([string]$srcPath, [double]$cropBias) {
  $img = [System.Drawing.Image]::FromFile($srcPath)
  $sw = $img.Width; $sh = $img.Height
  $side = [Math]::Min($sw, $sh)
  $maxTop = $sh - $side
  $top = [int]($maxTop * $cropBias)
  if ($top -lt 0) { $top = 0 }
  $left = [int](($sw - $side) / 2)
  $out = New-Object System.Drawing.Bitmap(192, 192)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($img, (New-Object System.Drawing.Rectangle(0, 0, 192, 192)), $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $img.Dispose()
  return @{ Bmp = $out; Left = $left; Top = $top; Side = $side; SrcW = $sw; SrcH = $sh }
}

function Invoke-Grade([System.Drawing.Bitmap]$bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  # pass 1: tonal curve on a per-pixel table (fast, deterministic, no floating drift)
  $lutR = [double[]]::new(256); $lutG = [double[]]::new(256); $lutB = [double[]]::new(256)
  $span = $WhiteIn - $BlackIn
  for ($i = 0; $i -lt 256; $i++) {
    $x = (($i - $BlackIn) / $span) * 255.0
    $x = Clamp255 $x
    # piecewise-linear S around the pivot: 1.0 gain below, Contrast above, blended smoothly
    $s = ($x / 255.0)
    $s = [Math]::Pow($s, 1.0 / 1.02)            # micro gamma: lift mid shadows a hair
    $x2 = $s * 255.0
    $x2 = $Pivot + ($x2 - $Pivot) * $Contrast
    $x2 = Clamp255 $x2
    # soft shoulder so highlights roll off instead of clipping
    if ($x2 -gt 244.0) { $x2 = 244.0 + ($x2 - 244.0) * 0.62 }
    $lutR[$i] = Clamp255 $x2
    $lutG[$i] = Clamp255 $x2
    $lutB[$i] = Clamp255 $x2
  }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $nr = $lutR[$c.R]; $ng = $lutG[$c.G]; $nb = $lutB[$c.B]
      # pass 2: elliptical vignette
      $dx = ($x - $EllCx) / $EllRx
      $dy = ($y - $EllCy) / $EllRy
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      $t = ($r - $VigInner) / ($VigOuter - $VigInner)
      $st = SmoothStep $t
      $mul = 1.0 + ($VigFloor - 1.0) * $st
      # vignette is a luminance operation: scale RGB together so hue survives (no colour cast)
      $nr = Clamp255 ($nr * $mul); $ng = Clamp255 ($ng * $mul); $nb = Clamp255 ($nb * $mul)
      # pass 3: background neutralisation, on its OWN (wider) mask.
      # The approved set sits at bgSat 0.189; a real photograph's room sits near 0.39, which is the
      # remaining "press photo dropped into a render set" tell. SKIN IS PROTECTED explicitly: a
      # desaturated face would be a repaint, which this tool must never do.
      $dbx = ($x - $EllCx) / ($EllRx * 1.35)
      $dby = ($y - $EllCy) / ($EllRy * 1.35)
      $dr = [Math]::Sqrt($dbx * $dbx + $dby * $dby)
      $dt = ($dr - $BgInner) / ($BgOuter - $BgInner)
      $dst = SmoothStep $dt
      if ($dst -gt 0.0) {
        # skin guard: warm, moderately saturated pixels keep their colour
        $mxv = [Math]::Max($nr, [Math]::Max($ng, $nb)); $mnv = [Math]::Min($nr, [Math]::Min($ng, $nb))
        $satv = if ($mxv -le 0) { 0.0 } else { ($mxv - $mnv) / $mxv }
        $isSkin = ($nr -gt 88 -and $nr -ge $ng -and $ng -ge $nb -and ($nr - $nb) -gt 16 -and ($nr - $nb) -lt 120 -and $satv -gt 0.13 -and $satv -lt 0.66)
        if (-not $isSkin) {
          $lumv = 0.2126 * $nr + 0.7152 * $ng + 0.0722 * $nb
          $k = 1.0 - (1.0 - $Desat) * $dst
          $nr = Clamp255 ($lumv + ($nr - $lumv) * $k)
          $ng = Clamp255 ($lumv + ($ng - $lumv) * $k)
          $nb = Clamp255 ($lumv + ($nb - $lumv) * $k)
        }
      }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int][Math]::Round($nr), [int][Math]::Round($ng), [int][Math]::Round($nb)))
    }
  }
  return $bmp
}

function Invoke-Sharpen([System.Drawing.Bitmap]$bmp, [double]$amount) {
  $w = $bmp.Width; $h = $bmp.Height
  $src = [int[]]::new($w * $h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $src[$y * $w + $x] = $bmp.GetPixel($x, $y).ToArgb() } }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $c = [System.Drawing.Color]::FromArgb($src[$i])
      $x0 = if ($x -gt 0) { $x - 1 } else { $x }
      $x1 = if ($x -lt ($w - 1)) { $x + 1 } else { $x }
      $y0 = if ($y -gt 0) { $y - 1 } else { $y }
      $y1 = if ($y -lt ($h - 1)) { $y + 1 } else { $y }
      $rl = 0.0; $gl = 0.0; $bl = 0.0
      foreach ($p in @(@($x0,$y),@($x1,$y),@($x,$y0),@($x,$y1))) {
        $cc = [System.Drawing.Color]::FromArgb($src[$p[1] * $w + $p[0]])
        $rl += $cc.R; $gl += $cc.G; $bl += $cc.B
      }
      $rl = $rl / 4.0; $gl = $gl / 4.0; $bl = $bl / 4.0
      $nr = Clamp255 ($c.R + ($c.R - $rl) * $amount)
      $ng = Clamp255 ($c.G + ($c.G - $gl) * $amount)
      $nb = Clamp255 ($c.B + ($c.B - $bl) * $amount)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int][Math]::Round($nr), [int][Math]::Round($ng), [int][Math]::Round($nb)))
    }
  }
  return $bmp
}

function New-PaddedCanvas([System.Drawing.Bitmap]$art, [int]$canvas) {
  # art (square, side <= canvas) goes at 0,0; the pad is EDGE-CLAMPED so the join is seamless
  $w = $art.Width
  $out = New-Object System.Drawing.Bitmap($canvas, $canvas)
  for ($y = 0; $y -lt $canvas; $y++) {
    for ($x = 0; $x -lt $canvas; $x++) {
      $sx = if ($x -lt $w) { $x } else { $w - 1 }
      $sy = if ($y -lt $w) { $y } else { $w - 1 }
      $out.SetPixel($x, $y, $art.GetPixel($sx, $sy))
    }
  }
  return $out
}

function Save-Tga32([System.Drawing.Bitmap]$bmp, [string]$path) {
  $w = $bmp.Width; $h = $bmp.Height
  $hdr = [byte[]]::new(18)
  $hdr[2] = 2
  $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
  $hdr[16] = 32; $hdr[17] = 0x08
  $data = [byte[]]::new(18 + $w * $h * 4)
  [System.Array]::Copy($hdr, 0, $data, 0, 18)
  $i = 18
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = $h - 1 - $fy                    # bottom-up
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $ty)
      $data[$i] = [byte]$c.B; $data[$i + 1] = [byte]$c.G; $data[$i + 2] = [byte]$c.R; $data[$i + 3] = [byte]255
      $i += 4
    }
  }
  [System.IO.File]::WriteAllBytes($path, $data)
  return $data.Length
}

function Read-Tga32([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
    }
  }
  return $bmp
}

# ------------------------------------------------------------------ corner / centre measurement
function Measure-Annulus([System.Drawing.Bitmap]$bmp, [int]$size) {
  # background annulus at r 0.75..0.98 of a centred ellipse. Measured from the APPROVED set:
  # Hrom 31.6 / Melnyk 43.4. This is the number that decides whether a plate looks like a lit
  # press photograph dropped into a render set, so it is a checked invariant, not an opinion.
  $cx = $size / 2.0; $cy = $size / 2.0
  $s = 0.0; $n = 0; $mx = 0.0
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $dx = ($x - $cx) / $cx; $dy = ($y - $cy) / $cy
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      if ($r -ge 0.75 -and $r -le 0.98) {
        $v = Get-Lum $bmp.GetPixel($x, $y)
        $s += $v; $n++; if ($v -gt $mx) { $mx = $v }
      }
    }
  }
  return @{ Mean = ($s / $n); Max = $mx }
}

function Measure-Bg([System.Drawing.Bitmap]$bmp, [int]$size) {
  # background saturation outside r=0.86 of the centred ellipse. The APPROVED set measures
  # Hrom 0.189 / Melnyk 0.189. A real photograph's room measures ~0.39, i.e. twice as colourful,
  # which is exactly the "press photo dropped into a render set" tell at 48 px. Checked, not assumed.
  $cx = $size / 2.0; $cy = $size / 2.0
  $ss = 0.0; $sl = 0.0; $n = 0
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $dx = ($x - $cx) / $cx; $dy = ($y - $cy) / $cy
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      if ($r -lt 0.86) { continue }
      $c = $bmp.GetPixel($x, $y)
      $mx = [Math]::Max([int]$c.R, [Math]::Max([int]$c.G, [int]$c.B))
      $mn = [Math]::Min([int]$c.R, [Math]::Min([int]$c.G, [int]$c.B))
      if ($mx -gt 0) { $ss += ($mx - $mn) / [double]$mx }
      $sl += Get-Lum $c
      $n++
    }
  }
  return @{ Sat = ($ss / $n); Lum = ($sl / $n) }
}

function Measure-Set([System.Drawing.Bitmap]$bmp, [int]$size, [int]$patch) {
  $pts = @(@{ n = 'TL'; x = 0; y = 0 }, @{ n = 'TR'; x = ($size - $patch); y = 0 }, @{ n = 'BL'; x = 0; y = ($size - $patch) }, @{ n = 'BR'; x = ($size - $patch); y = ($size - $patch) })
  $lums = @()
  $rows = @()
  foreach ($p in $pts) {
    $s = 0.0; $n = 0; $rs = 0.0; $gs = 0.0; $bs = 0.0
    for ($y = $p.y; $y -lt ($p.y + $patch); $y++) {
      for ($x = $p.x; $x -lt ($p.x + $patch); $x++) {
        $px = $bmp.GetPixel($x, $y)
        $s += (Get-Lum $px); $rs += $px.R; $gs += $px.G; $bs += $px.B; $n++
      }
    }
    $lv = $s / $n
    $lums += $lv
    $rows += ("  {0} lum={1,6:N2} rgb=({2:N0},{3:N0},{4:N0})" -f $p.n, $lv, ($rs / $n), ($gs / $n), ($bs / $n))
  }
  $mn = ($lums | Measure-Object -Minimum).Minimum
  $mx = ($lums | Measure-Object -Maximum).Maximum
  $cs = 0.0; $cn = 0
  $c0 = [int]($size * 0.35); $c1 = [int]($size * 0.65)
  for ($y = $c0; $y -lt $c1; $y++) { for ($x = $c0; $x -lt $c1; $x++) { $cs += (Get-Lum $bmp.GetPixel($x, $y)); $cn++ } }
  return @{ Rows = $rows; Avg = (($lums | Measure-Object -Average).Average); Spread = ($mx - $mn); Centre = ($cs / $cn); Max = $mx; Min = $mn }
}

# =========================================================== SWEEP
# Find the vignette floor that puts the plate on the same set as Hrom (31.57) and Melnyk (43.42).
# Everything except VigFloor is held constant, so no face pixel moves for any reason other than a
# global luminance multiply in the background. Writes nothing.
if ($Sweep) {
  '=== SWEEP: vignette floor vs background annulus (crop and grade fixed) ==='
  '   target band: 20 (floor) .. 55 (ceiling); set reality Hrom 31.57 / Melnyk 43.42'
  '{0,10} {1,10} {2,10} {3,10} {4,10}' -f 'VigFloor', 'annulus', 'cornerAvg', 'spread', 'centre'
  $base = New-FromSource $Src 0.0
  foreach ($vf in @(0.075, 0.30, 0.45, 0.55, 0.65, 0.75, 0.85, 1.00)) {
    $v = $vf
    $work = New-Object System.Drawing.Bitmap($base.Bmp)
    $w = $work.Width; $h = $work.Height
    $span = $WhiteIn - $BlackIn
    for ($y = 0; $y -lt $h; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        $c = $work.GetPixel($x, $y)
        $dx = ($x - $EllCx) / $EllRx
        $dy = ($y - $EllCy) / $EllRy
        $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
        $t = ($r - $VigInner) / ($VigOuter - $VigInner)
        $st = SmoothStep $t
        $mul = 1.0 + ($v - 1.0) * $st
        $nr = Clamp255 ($c.R * $mul); $ng = Clamp255 ($c.G * $mul); $nb = Clamp255 ($c.B * $mul)
        $work.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int][Math]::Round($nr), [int][Math]::Round($ng), [int][Math]::Round($nb)))
      }
    }
    $m = Measure-Set $work 192 16
    $an = (Measure-Annulus $work 192).Mean
    '{0,10:N3} {1,10:N2} {2,10:N2} {3,10:N2} {4,10:N2}' -f $vf, $an, $m.Avg, $m.Spread, $m.Centre
    $work.Dispose()
  }
  $base.Bmp.Dispose()
  'note: "centre" is the 35..65% box, which the vignette barely reaches - it must stay ~104'
  exit 0
}

# =========================================================== SELF-TEST
if ($SelfTest) {
  "=== SELF-TEST: the corner-consistency rule must FIRE on a bad plate and PASS on a good one ==="
  # bad: a synthetic plate with a bright orange corner (what a desert capture looks like)
  $bad = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $bad.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 210, 160, 90)) } }
  $mb = Measure-Set $bad 192 16
  "  bright plate : cornerAvg={0,6:N1} spread={1,6:N1} -> fires={2}" -f $mb.Avg, $mb.Spread, ($mb.Avg -gt 25)
  # good: flat charcoal
  $good = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $good.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 14, 15, 18)) } }
  $mg = Measure-Set $good 192 16
  "  charcoal plate: cornerAvg={0,6:N1} spread={1,6:N1} -> fires={2}" -f $mg.Avg, $mg.Spread, ($mg.Avg -gt 25)
  # roundtrip: the TGA encoder must be byte-faithful
  $tmp = Join-Path $env:TEMP 'ad-zel-selftest.tga'
  $n = Save-Tga32 $good $tmp
  $back = Read-Tga32 $tmp
  $same = $true
  for ($y = 0; $y -lt 192; $y += 17) { for ($x = 0; $x -lt 192; $x += 13) { if ($back.GetPixel($x, $y).ToArgb() -ne $good.GetPixel($x, $y).ToArgb()) { $same = $false } } }
  "  TGA roundtrip: identical={0} bytes={1}" -f $same, $n
  # edge-clamp pad must be seamless
  $pad = New-PaddedCanvas $bad 256
  $seam = [Math]::Abs((Get-Lum $pad.GetPixel(191, 100)) - (Get-Lum $pad.GetPixel(192, 100)))
  "  edge-clamp seam delta at x=191->192: {0:N3} (0 = seamless)" -f $seam
  $bad.Dispose(); $good.Dispose(); $back.Dispose(); $pad.Dispose()
  $okTest = (($mb.Avg -gt 25) -and (-not ($mg.Avg -gt 25)) -and $same -and ($seam -lt 0.01))
  "RESULT: " + $(if ($okTest) { 'PASS' } else { 'FAIL' })
  exit $(if ($okTest) { 0 } else { 1 })
}

# =========================================================== BUILD
'=== AD-ZelenskyPhoto ==='
if (-not (Test-Path $Src)) { 'ABORT: source photograph not found: ' + $Src; exit 1 }
$srcBytes = (Get-Item $Src).Length
"   source: {0}  ({1:N0} B)" -f $Src, $srcBytes

$built = New-FromSource $Src 0.0
"   crop: side={0} left={1} top={2} of {3}x{4}" -f $built.Side, $built.Left, $built.Top, $built.SrcW, $built.SrcH
$art192 = $built.Bmp

$before = Measure-Set $art192 192 16
"   ungraded corners: avg={0:N2} spread={1:N2} centre={2:N2} annulus={3:N2}" -f $before.Avg, $before.Spread, $before.Centre, (Measure-Annulus $art192 192).Mean

$art192 = Invoke-Grade $art192
$after = Measure-Set $art192 192 16
$ann = Measure-Annulus $art192 192
$bgm = Measure-Bg $art192 192
"   graded   corners: avg={0:N2} spread={1:N2} centre={2:N2} annulus={3:N2} bgSat={4:N3}" -f $after.Avg, $after.Spread, $after.Centre, $ann.Mean, $bgm.Sat

# 48 px from the graded 192 (single source of truth)
$art48 = New-Object System.Drawing.Bitmap(48, 48)
$g48 = [System.Drawing.Graphics]::FromImage($art48)
$g48.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g48.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g48.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g48.DrawImage($art192, (New-Object System.Drawing.Rectangle(0, 0, 48, 48)))
$g48.Dispose()
$art48 = Invoke-Sharpen $art48 0.55
$m48 = Measure-Set $art48 48 8
"   graded 48 corners: avg={0:N2} spread={1:N2} centre={2:N2}" -f $m48.Avg, $m48.Spread, $m48.Centre

# canvases: 192 -> 256, 48 -> 64 (the convention AD-Round6-Apply already established)
$cv192 = New-PaddedCanvas $art192 256
$cv48 = New-PaddedCanvas $art48 64

if (-not $DryRun) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  New-Item -ItemType Directory -Force $PreviewDir | Out-Null
  $b192 = Save-Tga32 $cv192 (Join-Path $OutDir 'ZelenskyPortrait_192.tga')
  $b48 = Save-Tga32 $cv48 (Join-Path $OutDir 'ZelenskyPortrait_48.tga')
  # the original 48x48 native file stays in sync so no orphan can disagree
  $b48n = Save-Tga32 $art48 (Join-Path $OutDir 'ZelenskyPortrait.tga')
  "   wrote ZelenskyPortrait_192.tga  256x256  {0:N0} B" -f $b192
  "   wrote ZelenskyPortrait_48.tga    64x64   {0:N0} B" -f $b48
  "   wrote ZelenskyPortrait.tga       48x48   {0:N0} B" -f $b48n
  $art192.Save((Join-Path $PreviewDir 'zelensky-real-192.png'), [System.Drawing.Imaging.ImageFormat]::Png)
  $art48.Save((Join-Path $PreviewDir 'zelensky-real-48.png'), [System.Drawing.Imaging.ImageFormat]::Png)
  "   previews -> {0}" -f $PreviewDir
} else {
  '   DRY RUN - nothing written'
}

# ---- invariants ----
$fail = @()
if ($after.Spread -gt 18) { $fail += ('corner spread {0:N2} > 18' -f $after.Spread) }
if ($after.Avg -gt 22) { $fail += ('corner avg {0:N2} > 22' -f $after.Avg) }
if ($m48.Spread -gt 26) { $fail += ('48px corner spread {0:N2} > 26' -f $m48.Spread) }
if ($after.Centre -lt 45) { $fail += ('centre too dark {0:N2} - vignette ate the subject' -f $after.Centre) }
if ($after.Centre -gt 130) { $fail += ('centre too bright {0:N2} - grade not applied' -f $after.Centre) }
# the set-match band, measured from Hrom (31.6) and Melnyk (43.4): the plate must sit BETWEEN them
# and not below, or it reads as a studio cut-out instead of the same set.
if ($ann.Mean -lt 20) { $fail += ('annulus {0:N2} below the set floor 20 (Hrom 31.6 / Melnyk 43.4) - too dark, reads as a cut-out' -f $ann.Mean) }
if ($ann.Mean -gt 55) { $fail += ('annulus {0:N2} above the set ceiling 55 - background still reads as a lit room' -f $ann.Mean) }
# background saturation must land near the approved set (0.189), not at a photograph's ~0.39
if ($bgm.Sat -gt 0.26) { $fail += ('bgSat {0:N3} above 0.26 - backdrop is still as colourful as a photograph (set = 0.189)' -f $bgm.Sat) }
# alpha must never be all-zero (L5)
if (-not $DryRun) {
  $chk = [System.IO.File]::ReadAllBytes((Join-Path $OutDir 'ZelenskyPortrait_192.tga'))
  $anyA = $false
  for ($i = 21; $i -lt $chk.Length; $i += 4) { if ($chk[$i] -ne 0) { $anyA = $true; break } }
  if (-not $anyA) { $fail += 'alpha is all zero - model would render invisible (L5)' }
}
''
if ($fail.Count -gt 0) {
  foreach ($f in $fail) { '   FAIL: ' + $f }
  'RESULT: FAIL'
  exit 1
}
"   invariants: corner avg {0:N2} (<=22), spread {1:N2} (<=18), centre {2:N2} (45..130), alpha nonzero" -f $after.Avg, $after.Spread, $after.Centre
'RESULT: OK'
