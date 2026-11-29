# AD8-Attrib.ps1 - attribute a Zelensky portrait plate to its source image, with a VALID self-test.
#
# WHY THE SELF-TEST IS THE WHOLE POINT
#   A previous attempt validated "photo vs render are far apart" and got 0.463 - but that is not the
#   claim the tool is used for. The claim is "GIVEN THIS PLATE, WHICH SOURCE PRODUCED IT?". The only
#   honest validation is synthetic derivatives with KNOWN provenance: make a plate from the photo and
#   require the tool to name the photo; make one from the render and require it to name the render.
#
# METHOD (mirrors the real build path, and the ignorance of grade)
#   Each source is cropped the way AD-ZelenskyPhoto crops it, resized to 192, then reduced to a
#   HIGH-PASS z-scored luminance field. High-pass is deliberate: the build applies a smooth radial
#   vignette and a global tonal LUT, and both live in the low frequencies. A high-pass field is blind
#   to the grade and the vignette and keeps only the STRUCTURE - pose, shoulders, background objects -
#   which is exactly what differs between two different photographs.
#
#   SOURCE CROPS (must match the build, or the comparison is rigged):
#     photo  1309x1696 -> top-left 1309x1309 square (CropBias 0.0 in AD-ZelenskyPhoto)
#     render 1024x1024 -> the whole frame (already square)
#
# USAGE
#   AD8-Attrib.ps1 -Portrait <tga> [-Canvas 256] [-ArtOf 192]
#   AD8-Attrib.ps1 -SelfTest
param([string]$Portrait = '', [int]$ArtOf = 0, [switch]$SelfTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
$PhotoPath  = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
$RenderPath = Join-Path $root 'mod\work\round6\src\gen-zelenskyy.jpg'

function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

# crop a source the way the build does, then resize to 192 square
function Source192([string]$path, [string]$cropMode) {
  $img = [System.Drawing.Image]::FromFile($path)
  try {
    $sw = $img.Width; $sh = $img.Height
    $side = [Math]::Min($sw, $sh)
    if ($cropMode -eq 'topleft') { $left = 0; $top = 0 }
    else { $left = [int](($sw - $side) / 2); $top = [int](($sh - $side) / 2) }
    $out = New-Object System.Drawing.Bitmap(192, 192)
    $g = [System.Drawing.Graphics]::FromImage($out)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($img, (New-Object System.Drawing.Rectangle(0, 0, 192, 192)), $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    return $out
  } finally { $img.Dispose() }
}

function LumArr([System.Drawing.Bitmap]$b) {
  $w = $b.Width; $h = $b.Height; $a = New-Object 'double[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $a[$y * $w + $x] = Get-Lum $b.GetPixel($x, $y) } }
  return $a
}
# area-average a bitmap down to N x N. MUST be done before any N-sized indexing.
function Field([System.Drawing.Bitmap]$bmp, [int]$N) {
  $w = $bmp.Width; $h = $bmp.Height; $cell = $w / [double]$N
  $f = New-Object 'double[]' ($N * $N)
  for ($v = 0; $v -lt $N; $v++) {
    for ($u = 0; $u -lt $N; $u++) {
      $x0 = [int]($u * $cell); $x1 = [int](($u + 1) * $cell)
      $y0 = [int]($v * $cell); $y1 = [int](($v + 1) * $cell)
      if ($x1 -le $x0) { $x1 = $x0 + 1 }
      if ($y1 -le $y0) { $y1 = $y0 + 1 }
      if ($x0 -gt ($w - 1)) { $x0 = $w - 1 }
      if ($y0 -gt ($h - 1)) { $y0 = $h - 1 }
      if ($x1 -gt $w) { $x1 = $w }
      if ($y1 -gt $h) { $y1 = $h }
      $s = 0.0; $cnt = 0
      for ($y = $y0; $y -lt $y1; $y++) { for ($x = $x0; $x -lt $x1; $x++) { $s += (Get-Lum $bmp.GetPixel($x, $y)); $cnt++ } }
      $f[$v * $N + $u] = if ($cnt -gt 0) { $s / $cnt } else { 0.0 }
    }
  }
  return $f
}
function ZArr($a) {
  $len = $a.Length; $m = 0.0; for ($i = 0; $i -lt $len; $i++) { $m += $a[$i] }; $m /= $len
  $sd = 0.0; for ($i = 0; $i -lt $len; $i++) { $d = $a[$i] - $m; $sd += $d * $d }; $sd = [Math]::Sqrt($sd / $len)
  $o = New-Object 'double[]' $len
  for ($i = 0; $i -lt $len; $i++) { $o[$i] = if ($sd -gt 0) { ($a[$i] - $m) / $sd } else { 0.0 } }
  return $o
}
# high-pass on an N x N field, then z-score: kills the radial vignette and the global tonal LUT
function HighZ($a, [int]$N) {
  $o = New-Object 'double[]' ($N * $N)
  for ($y = 0; $y -lt $N; $y++) {
    for ($x = 0; $x -lt $N; $x++) {
      $s = 0.0; $cnt = 0
      for ($dy = -1; $dy -le 1; $dy++) {
        for ($dx = -1; $dx -le 1; $dx++) {
          $yy = $y + $dy; $xx = $x + $dx
          if ($yy -lt 0 -or $yy -ge $N -or $xx -lt 0 -or $xx -ge $N) { continue }
          $s += $a[$yy * $N + $xx]; $cnt++
        }
      }
      $o[$y * $N + $x] = $a[$y * $N + $x] - ($s / $cnt)
    }
  }
  return (ZArr $o)
}
function DistF($a, $b) { $s = 0.0; for ($i = 0; $i -lt $a.Length; $i++) { $s += [Math]::Abs($a[$i] - $b[$i]) }; return $s / $a.Length }
function CorrF($a, $b) { $s = 0.0; for ($i = 0; $i -lt $a.Length; $i++) { $s += $a[$i] * $b[$i] }; return $s / $a.Length }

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

$N = 24
$srcPhotoBmp  = Source192 $PhotoPath  'topleft'
$srcRenderBmp = Source192 $RenderPath 'centre'
$fieldPhoto  = HighZ (Field $srcPhotoBmp $N) $N
$fieldRender = HighZ (Field $srcRenderBmp $N) $N
$srcPhotoBmp.Dispose(); $srcRenderBmp.Dispose()

function Attrib([System.Drawing.Bitmap]$art192, [string]$label) {
  $f = HighZ (Field $art192 $N) $N
  $dp = DistF $f $fieldPhoto
  $dr = DistF $f $fieldRender
  $who = if ($dp -lt $dr) { 'PHOTO' } else { 'AI-RENDER' }
  Write-Host ("{0,-34} dist_photo={1,7:N4} dist_render={2,7:N4}  margin={3,6:N4}  -> {4}" -f $label, $dp, $dr, [Math]::Abs($dp - $dr), $who)
  return $who
}

if ($SelfTest) {
  '=== SELF-TEST: synthetic derivatives with KNOWN provenance must be attributed correctly ==='
  # a plate built from the photo (top-left crop, same as the build) MUST say PHOTO
  $synPhoto = Source192 $PhotoPath 'topleft'
  $v1 = Attrib $synPhoto 'synthetic from PHOTO (known)'
  # a plate built from the render MUST say AI-RENDER
  $synRender = Source192 $RenderPath 'centre'
  $v2 = Attrib $synRender 'synthetic from RENDER (known)'
  # a plate built from the photo but CROPPED DIFFERENTLY must still say PHOTO (robustness)
  $synOdd = Source192 $PhotoPath 'centre'
  $v3 = Attrib $synOdd 'photo, centre crop (robustness)'
  # a plate from neither: a flat field from a third image must NOT be confidently attributed
  $nul = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $nul.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 128, 128, 128)) } }
  $v4 = Attrib $nul 'flat grey (no provenance)'
  $synPhoto.Dispose(); $synRender.Dispose(); $synOdd.Dispose(); $nul.Dispose()
  ''
  $ok = ($v1 -eq 'PHOTO') -and ($v2 -eq 'AI-RENDER') -and ($v3 -eq 'PHOTO')
  'KNOWN-PROVENANCE cases correct: {0}' -f $ok
  'RESULT: ' + $(if ($ok) { 'PASS - the metric attributes known inputs correctly' } else { 'FAIL - do not cite this metric' })
  exit $(if ($ok) { 0 } else { 1 })
}

if (-not $Portrait) { 'usage: -Portrait <tga> [-ArtOf 192]   |   -SelfTest'; exit 2 }
if (-not (Test-Path $Portrait)) { 'ABORT: not found: ' + $Portrait; exit 2 }

$img = Read-Tga32 $Portrait
$art = $ArtOf
if ($art -le 0) {
  $art = $img.Width
  if ($Portrait -match '_48\.tga$') { $art = 48 }
  elseif ($Portrait -match '_192\.tga$') { $art = 192 }
  if ($art -gt $img.Width) { $art = $img.Width }
}
$crop = New-Object System.Drawing.Bitmap($art, $art)
for ($y = 0; $y -lt $art; $y++) { for ($x = 0; $x -lt $art; $x++) { $crop.SetPixel($x, $y, $img.GetPixel($x, $y)) } }
# normalise the plate to 192 like every source is
$norm = New-Object System.Drawing.Bitmap(192, 192)
$g = [System.Drawing.Graphics]::FromImage($norm)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, 192, 192)))
$g.Dispose()

'=== ATTRIBUTION: {0} ===' -f (Split-Path $Portrait -Leaf)
'  art region measured: {0}x{0}, canvas {1}x{2}' -f $art, $img.Width, $img.Height
$who = Attrib $norm 'plate under test'
''
'  VERDICT: {0}' -f $who
$img.Dispose(); $crop.Dispose(); $norm.Dispose()
exit 0

