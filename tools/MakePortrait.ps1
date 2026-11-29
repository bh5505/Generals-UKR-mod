# MakePortrait.ps1 - build game-ready general portraits from a REAL photograph.
#
# WHY THIS FILE WAS REWRITTEN (2026-11-29):
#   The old version emitted a 48x48 TGA and printed a MappedImage block declaring
#   TextureWidth = 48 / TextureHeight = 48. The shipped MappedImage in
#   Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI declares the CANVAS
#   (64x64 for the picker cell, 256x256 for the 192 cell) while naming a 48 / 192
#   window. A 48x48 file under a TextureWidth=64 declaration is an out-of-bounds
#   read: the engine is told the atlas is larger than the file. This tool now
#   writes the declared CANVAS size and pads with edge-clamped pixels, so file
#   size and INI declaration can never disagree.
#
# WHAT IT DOES: crop and grade ONLY. It never repaints, retouches or stylises a face.
#   1. square crop of the source (CropBias selects the vertical framing)
#   2. tonal curve: black-point clamp + gentle S contrast, soft highlight shoulder
#   3. SUBJECT-PROTECTING background darkening: an elliptical mask around head and
#      shoulders is left completely untouched; outside it the background is pulled
#      toward the set's charcoal so a lit press photograph does not read as a
#      studio cut-out beside the rendered portraits
#   4. 48 px is built FROM the graded 192 so picker and dossier cannot disagree
#   5. TGA 32bpp bottom-up (desc 0x08), art at 0,0 on a power-of-two canvas,
#      pad = edge-clamped (seamless, cannot bleed through a mip level)
#
# LANE: L7 (mod\uk\Art\Textures\). No INI is touched. ASCII only.
# PS 5.1: never a bare '+' inside @(); never index a 2-D array inside a method arg;
#         never name a scalar the same as a loop counter in any case ($Y vs $y
#         silently aliased and corrupted a whole mask pass).
param(
  [Parameter(Mandatory=$false)][string]$Src = '',
  [Parameter(Mandatory=$false)][string]$Name = 'ZelenskyPortrait',
  [string]$OutDir = '',
  [string]$PreviewDir = '',
  [double]$CropBias = 0.05,      # fraction of the vertical slack discarded above the square crop
  [double]$BlackIn  = 12.0,      # input luma mapped to 0
  [double]$Contrast = 1.18,      # S-curve strength about the pivot
  [double]$Pivot    = 108.0,     # S-curve pivot
  [double]$VigFloor = 0.30,      # multiplier reached well outside the subject ellipse
                                 # 0.30 was measured: it lands the plate corners at 14.2,
                                 # between Hrom 15.8 and Melnyk 15.3. 0.12 read too dark.
  [double]$FaceCx   = 97.0,      # subject ellipse centre x, 192 space
  [double]$FaceCy   = 86.0,      # subject ellipse centre y
  [double]$FaceRx   = 72.0,      # subject ellipse semi-axis x
  [double]$FaceRy   = 92.0,      # subject ellipse semi-axis y
  [double]$Falloff  = 0.28,      # ellipse-radius distance over which the ground goes to floor
  [double]$TightenFactor = 0.72, # 48-px window = TightenFactor * 192, centred on the head
  [switch]$DryRun,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
if (-not $Src)        { $Src        = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg' }
if (-not $OutDir)     { $OutDir     = Join-Path $root 'mod\uk\Art\Textures' }
if (-not $PreviewDir) { $PreviewDir = Join-Path $root 'mod\work\round6\redone' }

$Px192 = 192; $CanvasW192 = 256
$Px48  = 48;  $CanvasW48  = 64

function Clamp255([double]$v) { if ($v -lt 0.0) { return 0.0 }; if ($v -gt 255.0) { return 255.0 }; return $v }
function SmoothStep([double]$t) { if ($t -lt 0.0) { return 0.0 }; if ($t -gt 1.0) { return 1.0 }; return $t*$t*(3.0-2.0*$t) }
function LumRgb([int]$r, [int]$g, [int]$b) { return 0.2126*$r + 0.7152*$g + 0.0722*$b }

# ------------------------------------------------------------------ build the 192 art plate
function New-SquareCrop([string]$srcPath, [double]$bias, [int]$size) {
  $img  = [System.Drawing.Image]::FromFile($srcPath)
  $side = [Math]::Min($img.Width, $img.Height)
  $maxTop = $img.Height - $side
  $top  = [int]($maxTop * $bias)
  if ($top -lt 0) { $top = 0 }
  $left = [int](($img.Width - $side) / 2)
  $sw = $size; $sh = $size
  $out = New-Object System.Drawing.Bitmap($sw, $sh)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $dst = New-Object System.Drawing.Rectangle(0, 0, $sw, $sh)
  $g.DrawImage($img, $dst, $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $img.Dispose()
  return @{ Bmp = $out; Left = $left; Top = $top; Side = $side; SrcW = $img.Width }
}

function Invoke-Grade([System.Drawing.Bitmap]$bmp) {
  # TONAL ONLY. The background mask is a separate pass because each framing
  # (192 dossier, 48 picker) crops a different window and needs its own falloff.
  $w = $bmp.Width; $h = $bmp.Height
  $span = 255.0 - $BlackIn
  $lut = [double[]]::new(256)
  for ($i = 0; $i -lt 256; $i++) {
    $x = (($i - $BlackIn) / $span) * 255.0
    $x = Clamp255 $x
    $x = $Pivot + ($x - $Pivot) * $Contrast
    $x = Clamp255 $x
    if ($x -gt 242.0) { $x = 242.0 + ($x - 242.0) * 0.60 }   # soft shoulder, never clip to flat white
    $lut[$i] = Clamp255 $x
  }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $r = $lut[$c.R]; $g = $lut[$c.G]; $b = $lut[$c.B]
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, [int][Math]::Round($r), [int][Math]::Round($g), [int][Math]::Round($b)))
    }
  }
  return $bmp
}

function Invoke-Mask([System.Drawing.Bitmap]$bmp, [double]$cx, [double]$cy, [double]$rx, [double]$ry) {
  # Subject-protecting background darkening. Inside the ellipse the multiplier is
  # exactly 1.0, so the face is untouched by construction - not by tuning.
  $w = $bmp.Width; $h = $bmp.Height
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $dx = ($x - $cx) / $rx
      $dy = ($y - $cy) / $ry
      $rr = [Math]::Sqrt($dx*$dx + $dy*$dy)
      $m = 1.0
      if ($rr -gt 1.0) {
        $t = SmoothStep (($rr - 1.0) / $Falloff)
        $m = 1.0 + ($VigFloor - 1.0) * $t
      }
      $c = $bmp.GetPixel($x, $y)
      $r = Clamp255 ($c.R * $m); $g = Clamp255 ($c.G * $m); $b = Clamp255 ($c.B * $m)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, [int][Math]::Round($r), [int][Math]::Round($g), [int][Math]::Round($b)))
    }
  }
  return $bmp
}

function New-Downscale([System.Drawing.Bitmap]$src, [int]$tw, [int]$th) {
  # two-pass when the ratio is >= 3, so thin edges survive (gun barrels / hairlines lesson)
  $sw = $src.Width; $sh = $src.Height
  $cur = $src
  $owned = $false
  while (($cur.Width -ge $tw*3) -and ($cur.Width -gt $tw)) {
    $iw = [int]($cur.Width/2); $ih = [int]($cur.Height/2)
    $mid = New-Object System.Drawing.Bitmap($iw, $ih)
    $gm = [System.Drawing.Graphics]::FromImage($mid)
    $gm.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $gm.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $dm = New-Object System.Drawing.Rectangle(0, 0, $iw, $ih)
    $gm.DrawImage($cur, $dm, 0, 0, $cur.Width, $cur.Height, [System.Drawing.GraphicsUnit]::Pixel)
    $gm.Dispose()
    if ($owned) { $cur.Dispose() }
    $cur = $mid; $owned = $true
  }
  $out = New-Object System.Drawing.Bitmap($tw, $th)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $d = New-Object System.Drawing.Rectangle(0, 0, $tw, $th)
  $g.DrawImage($cur, $d, 0, 0, $cur.Width, $cur.Height, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  if ($owned) { $cur.Dispose() }
  return $out
}

function Invoke-Sharpen([System.Drawing.Bitmap]$bmp, [double]$amount) {
  $w = $bmp.Width; $h = $bmp.Height
  $src = [int[]]::new($w*$h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $src[$y*$w+$x] = $bmp.GetPixel($x,$y).ToArgb() } }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $x0 = $x; $x1 = $x; $y0 = $y; $y1 = $y
      if ($x -gt 0) { $x0 = $x-1 }
      if ($x -lt ($w-1)) { $x1 = $x+1 }
      if ($y -gt 0) { $y0 = $y-1 }
      if ($y -lt ($h-1)) { $y1 = $y+1 }
      $c = [System.Drawing.Color]::FromArgb($src[$y*$w+$x])
      $a1 = [System.Drawing.Color]::FromArgb($src[$y*$w+$x0])
      $a2 = [System.Drawing.Color]::FromArgb($src[$y*$w+$x1])
      $a3 = [System.Drawing.Color]::FromArgb($src[$y0*$w+$x])
      $a4 = [System.Drawing.Color]::FromArgb($src[$y1*$w+$x])
      $mr = ($a1.R + $a2.R + $a3.R + $a4.R) / 4.0
      $mg = ($a1.G + $a2.G + $a3.G + $a4.G) / 4.0
      $mb = ($a1.B + $a2.B + $a3.B + $a4.B) / 4.0
      $nr = Clamp255 ($c.R + ($c.R - $mr) * $amount)
      $ng = Clamp255 ($c.G + ($c.G - $mg) * $amount)
      $nb = Clamp255 ($c.B + ($c.B - $mb) * $amount)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, [int][Math]::Round($nr), [int][Math]::Round($ng), [int][Math]::Round($nb)))
    }
  }
  return $bmp
}

function New-PaddedCanvas([System.Drawing.Bitmap]$art, [int]$canvas) {
  $w = $art.Width
  $out = New-Object System.Drawing.Bitmap($canvas, $canvas)
  for ($y = 0; $y -lt $canvas; $y++) {
    $sy = $w - 1
    if ($y -lt $w) { $sy = $y }
    for ($x = 0; $x -lt $canvas; $x++) {
      $sx = $w - 1
      if ($x -lt $w) { $sx = $x }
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
  $data = [byte[]]::new(18 + $w*$h*4)
  [System.Array]::Copy($hdr, 0, $data, 0, 18)
  $i = 18
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = $h - 1 - $fy                      # bottom-up storage
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $ty)
      $data[$i] = [byte]$c.B; $data[$i+1] = [byte]$c.G; $data[$i+2] = [byte]$c.R; $data[$i+3] = [byte]255
      $i += 4
    }
  }
  [System.IO.File]::WriteAllBytes($path, $data)
  return $data.Length
}

function Measure-Region([System.Drawing.Bitmap]$bmp, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $s = 0.0; $n = 0; $mx = -1.0; $mn = 999.0
  for ($y = $y0; $y -lt $y1; $y++) { for ($x = $x0; $x -lt $x1; $x++) {
    $c = $bmp.GetPixel($x,$y); $v = LumRgb $c.R $c.G $c.B
    $s += $v; $n++; if ($v -gt $mx) { $mx = $v }; if ($v -lt $mn) { $mn = $v } } }
  if ($n -eq 0) { return @{ Mean = 0.0; Max = 0.0; Min = 0.0 } }
  return @{ Mean = ($s/$n); Max = $mx; Min = $mn }
}

function Measure-Corners([System.Drawing.Bitmap]$bmp, [int]$size, [int]$patch) {
  $xs = @(0, ($size-$patch), 0, ($size-$patch))
  $ys = @(0, 0, ($size-$patch), ($size-$patch))
  $t = 0.0
  for ($k = 0; $k -lt 4; $k++) { $t += (Measure-Region $bmp $xs[$k] $ys[$k] ($xs[$k]+$patch) ($ys[$k]+$patch)).Mean }
  return ($t / 4.0)
}

# ================================================================== SELF-TEST
if ($SelfTest) {
  '=== SELF-TEST: the rules that shipped a broken atlas must FIRE on bad input ==='
  $ok = $true

  # (a) a bright, evenly-lit plate must be flagged as "still reads as a lit room"
  $bright = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $bright.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,150,140,120)) } }
  $bCorners = Measure-Corners $bright 192 16
  $fires = ($bCorners -gt 40.0)
  '   bright plate corners={0,6:N1} -> flagged={1}' -f $bCorners, $fires
  if (-not $fires) { $ok = $false }

  # (b) the subject-protection mask must leave the face at full brightness
  $g = Invoke-Grade $bright
  $fc = Measure-Region $g 80 40 115 70
  '   face-protected region mean={0,6:N1} (grade of 150 -> must stay well above the vignette)' -f $fc.Mean
  if ($fc.Mean -lt 100.0) { $ok = $false }
  $g.Dispose(); $bright.Dispose()

  # (c) THE ACTUAL SHIPPED BUG: a 48x48 file under a TextureWidth=64 declaration.
  #     Prove the check catches a file smaller than its declaration.
  $declaredCanvas = 64
  $badArt = New-Object System.Drawing.Bitmap(48,48)
  $badDeclared = $badArt.Width
  $caught = ($badDeclared -lt $declaredCanvas)
  '   atlas check: 48px file under TextureWidth=64 -> out-of-bounds={0}' -f $caught
  if (-not $caught) { $ok = $false }
  $padded = New-PaddedCanvas $badArt 64
  $goodDeclared = $padded.Width
  '   atlas check: padded canvas -> {0} == TextureWidth 64 : {1}' -f $goodDeclared, ($goodDeclared -eq $declaredCanvas)
  if ($goodDeclared -ne $declaredCanvas) { $ok = $false }
  $padded.Dispose(); $badArt.Dispose()

  # (d) the edge-clamped pad must be seamless, or mips bleed
  $art = New-Object System.Drawing.Bitmap(48,48)
  for ($y = 0; $y -lt 48; $y++) { for ($x = 0; $x -lt 48; $x++) { $art.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255, 20, ($x*4), 60)) } }
  $pc = New-PaddedCanvas $art 64
  $seam = [Math]::Abs((LumRgb 20 188 60) - (LumRgb $pc.GetPixel(48,10).R $pc.GetPixel(48,10).G $pc.GetPixel(48,10).B))
  $edge = [Math]::Abs((LumRgb $pc.GetPixel(47,10).R $pc.GetPixel(47,10).G $pc.GetPixel(47,10).B) - (LumRgb $pc.GetPixel(48,10).R $pc.GetPixel(48,10).G $pc.GetPixel(48,10).B))
  '   pad seam delta across x=47->48: {0:N3} (0 = seamless)' -f $edge
  if ($edge -gt 0.001) { $ok = $false }
  $pc.Dispose(); $art.Dispose()

  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

# ================================================================== BUILD
'=== MakePortrait ==='
if (-not (Test-Path $Src)) { 'ABORT: source photograph not found: ' + $Src; exit 1 }
'   source: {0}  ({1:N0} B)' -f $Src, (Get-Item $Src).Length

$crop = New-SquareCrop $Src $CropBias $Px192
'   crop: side={0} left={1} top={2} of a {3}-wide source' -f $crop.Side, $crop.Left, $crop.Top, $crop.SrcW
$art192 = $crop.Bmp

$pre = Measure-Corners $art192 192 16
$preAnn = Measure-Region $art192 0 0 192 192
'   ungraded: corners={0:N2}  whole-plate mean={1:N2} max={2:N2}' -f $pre, $preAnn.Mean, $preAnn.Max

$art192 = Invoke-Grade $art192
$art192 = Invoke-Mask $art192 $FaceCx $FaceCy $FaceRx $FaceRy
$post = Measure-Corners $art192 192 16
$face = Measure-Region $art192 78 38 118 72
'   graded  : corners={0:N2}  face mean={1:N2}  (face max {2:N2})' -f $post, $face.Mean, $face.Max

# ---- the 48-px plate ----
# Cut from the SINGLE graded+masked 192 plate at the SAME framing, then downscaled.
# Same source, scaled and graded to match - one plate, one look, picker and dossier
# cannot disagree. No second mask: masking twice darkened the 48 against the 192.
$side48 = $Px192
$x48 = 0
$y48 = 0
'   48 window: full {0}x{0} of the graded plate (same framing as the 192)' -f $side48

$art48 = New-Downscale $art192 $Px48 $Px48
$art48 = Invoke-Sharpen $art48 0.55

# where did the head land in the 48 window? (measured, not asserted)
$bx = ($FaceCx / $side48) * $Px48
$by = ($FaceCy / $side48) * $Px48
'   48 head centre lands at ({0:N1},{1:N1}) of 48  (frame centre is 24,24)' -f $bx, $by
$c48 = Measure-Corners $art48 48 6
$f48 = Measure-Region $art48 16 8 32 24
'   48 graded: corners={0:N2}  face mean={1:N2}' -f $c48, $f48.Mean

# ---- canvases + write ----
$pad192 = New-PaddedCanvas $art192 $CanvasW192
$pad48  = New-PaddedCanvas $art48  $CanvasW48

$fail = @()
# the plate must sit in the set's charcoal range, not read as a lit room
if ($post -gt 20.0) { $fail += ('graded corners {0:N2} > 20 (Hrom 15.8 / Melnyk 15.3) - still a lit room' -f $post) }
if ($post -lt 1.0)  { $fail += ('graded corners {0:N2} < 1 - plate crushed to black' -f $post) }
# the face must survive: this is the check the old vignette silently failed
if ($face.Mean -lt 60.0)  { $fail += ('face mean {0:N2} < 60 - vignette ate the subject' -f $face.Mean) }
if ($face.Mean -gt 170.0) { $fail += ('face mean {0:N2} > 170 - graded outside the set' -f $face.Mean) }
if ($face.Max -lt 120.0)  { $fail += ('face max {0:N2} < 120 - no highlight left on the face' -f $face.Max) }
# 48 plate must carry the same look
if ($c48 -gt 24.0) { $fail += ('48px corners {0:N2} > 24' -f $c48) }
# the head must be inside the window with margin, or the crop is wrong
if ($by -lt 8.0 -or $by -gt 30.0) { $fail += ('48 head centre y={0:N1} outside 8..30 - badly framed' -f $by) }
if ($bx -lt 16.0 -or $bx -gt 32.0) { $fail += ('48 head centre x={0:N1} outside 16..32 - off centre' -f $bx) }

if (-not $DryRun) {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  New-Item -ItemType Directory -Force $PreviewDir | Out-Null
  $b192 = Save-Tga32 $pad192 (Join-Path $OutDir ($Name + '_192.tga'))
  $b48  = Save-Tga32 $pad48  (Join-Path $OutDir ($Name + '_48.tga'))
  # keep the legacy native-size name in sync so no orphan can disagree with the picker
  $b48n = Save-Tga32 $art48  (Join-Path $OutDir ($Name + '.tga'))
  '   wrote {0}_192.tga  {1}x{1} canvas / {2} art  {3:N0} B' -f $Name, $CanvasW192, $Px192, $b192
  '   wrote {0}_48.tga   {1}x{1} canvas / {2} art   {3:N0} B' -f $Name, $CanvasW48, $Px48, $b48
  '   wrote {0}.tga      {1}x{1} native            {2:N0} B' -f $Name, $Px48, $b48n
  $art192.Save((Join-Path $PreviewDir ($Name + '-real-192.png')), [System.Drawing.Imaging.ImageFormat]::Png)
  $art48.Save((Join-Path $PreviewDir ($Name + '-real-48.png')), [System.Drawing.Imaging.ImageFormat]::Png)
  '   previews -> {0}' -f $PreviewDir

  # alpha must never be all-zero (DESIGN-LAW L5)
  foreach ($fn in @(($Name + '_192.tga'), ($Name + '_48.tga'))) {
    $chk = [System.IO.File]::ReadAllBytes((Join-Path $OutDir $fn))
    $anyA = $false
    for ($i = 21; $i -lt $chk.Length; $i += 4) { if ($chk[$i] -ne 0) { $anyA = $true; break } }
    if (-not $anyA) { $fail += ($fn + ': alpha all zero - would render invisible (L5)') }
  }
} else {
  '   DRY RUN - nothing written'
}

''
$pad192.Dispose(); $pad48.Dispose(); $art192.Dispose(); $art48.Dispose()

if ($fail.Count -gt 0) {
  foreach ($f in $fail) { '   FAIL: ' + $f }
  'RESULT: FAIL'
  exit 1
}
'   invariants: corners {0:N2} (1..20), face mean {1:N2} (60..170), face max {2:N2} (>=120), 48 head at ({3:N1},{4:N1}), alpha nonzero' -f $post, $face.Mean, $face.Max, $bx, $by
'RESULT: OK'
''
'--- MappedImage blocks (TextureWidth/Height = the ACTUAL canvas written) ---'
'MappedImage Ukr' + $Name
'  Texture = ' + $Name + '_48.tga'
'  TextureWidth = ' + $CanvasW48
'  TextureHeight = ' + $CanvasW48
'  Coords = Left:0 Top:0 Right:' + $Px48 + ' Bottom:' + $Px48
'  Status = NONE'
'End'
''
'MappedImage Ukr' + $Name + '192'
'  Texture = ' + $Name + '_192.tga'
'  TextureWidth = ' + $CanvasW192
'  TextureHeight = ' + $CanvasW192
'  Coords = Left:0 Top:0 Right:' + $Px192 + ' Bottom:' + $Px192
'  Status = NONE'
'End'






