# StencilLib.ps1 - shared drawing library for the project's STENCIL icon language.
#
# Language extracted from proposal\art\*.svg (the definitive reference):
#   background plate   #14160f  (near-black olive)
#   inner frame        #4a5240  stroke 2 (in a 96-box) -> 2.5 in our 120x96 box
#   corner crosshairs  #8fa476  arms 8 in a 96-box   -> 10 in our box
#   2-3 tone bodies    #6b7a5a (light) #5d6b4e / #59614d (mid) #4a5240 (shade) #3d4338 #39422f (dark)
#   outline ink        #20241c  stroke 1.5 in a 96-box -> ~1.9
#   accents            #FFD500 (yellow)  #c0392b (red)  #9fb4d8 (steel)  #c9a227 (gold)
#   label ink          #cfd4c4  (not used: in-game icons carry no captions)
#
# Design box is 120 x 96 units - exactly the portrait size, and exactly 2x the cameo size,
# so one drawing serves both at native resolution.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore, WindowsBase

# ---------- palette ----------
$script:SC = @{
  bg     = '#14160f'
  frame  = '#4a5240'
  cross  = '#8fa476'
  ink    = '#20241c'
  body1  = '#59614d'
  body2  = '#5d6b4e'
  body3  = '#6b7a5a'
  body4  = '#4a5240'
  body5  = '#3d4338'
  body6  = '#39422f'
  yellow = '#FFD500'
  red    = '#c0392b'
  steel  = '#9fb4d8'
  gold   = '#c9a227'
  label  = '#cfd4c4'
  plate  = '#1c1f18'
}

function Pal([string]$key) { return $script:SC[$key] }

function C([string]$hex, [int]$alpha = 255) {
  $h = $hex.TrimStart('#')
  if ($h.Length -eq 3) { $h = '' + $h[0] + $h[0] + $h[1] + $h[1] + $h[2] + $h[2] }
  $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
  $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
  $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
  return [System.Drawing.Color]::FromArgb($alpha, $r, $g, $b)
}

# ---------- SVG path parsing (WPF gives us the full mini-language) ----------
function Get-PathPolys([string]$d) {
  # returns an array of Point[] (one per subpath) flattened from SVG/WPF path data
  $geo = [System.Windows.Media.Geometry]::Parse($d)
  $flat = $geo.GetFlattenedPathGeometry()
  $out = New-Object System.Collections.ArrayList
  foreach ($fig in $flat.Figures) {
    $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
    $start = $fig.StartPoint
    [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$start.X), ([float]$start.Y)))
    foreach ($seg in $fig.Segments) {
      if ($seg -is [System.Windows.Media.PolyLineSegment]) {
        foreach ($p in $seg.Points) { [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$p.X), ([float]$p.Y))) }
      } elseif ($seg -is [System.Windows.Media.LineSegment]) {
        [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$seg.Point.X), ([float]$seg.Point.Y)))
      }
    }
    if ($pts.Count -gt 1) { [void]$out.Add($pts.ToArray()) }
  }
  return $out
}

# ---------- canvas ----------
function New-StencilCanvas([int]$w = 120, [int]$h = 96, [int]$ss = 4) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList ($w * $ss), ($h * $ss)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.ScaleTransform($ss, $ss)
  return @{ bmp = $bmp; g = $g; w = $w; h = $h; ss = $ss }
}

function Set-StencilFrame($cv) {
  $g = $cv.g
  $g.Clear((C (Pal 'bg')))
  # inner frame
  $pen = New-Object System.Drawing.Pen -ArgumentList (C (Pal 'frame')), 1.9
  $g.DrawRectangle($pen, 1.2, 1.2, ($cv.w - 2.4), ($cv.h - 2.4))
  $pen.Dispose()
  # corner crosshairs (arms 8 -> 10 in our box), inset like the references
  $cp = New-Object System.Drawing.Pen -ArgumentList (C (Pal 'cross')), 1.9
  $cx = @(13, ($cv.w - 13))
  $cy = @(11, ($cv.h - 11))
  foreach ($x in $cx) { foreach ($y in $cy) { $g.DrawLine($cp, $x - 5, $y, $x + 5, $y); $g.DrawLine($cp, $x, $y - 5, $x, $y + 5) } }
  $cp.Dispose()
}

# ---------- primitives ----------
function S-Poly($cv, [object[]]$xy, [string]$fill, [string]$stroke = '', [double]$sw = 1.9, [int]$alpha = 255) {
  if ($null -eq $xy -or $xy.Count -lt 6) { return }
  $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
  for ($i = 0; $i + 1 -lt $xy.Count; $i += 2) {
    $xv = [double]$xy[$i]; $yv = [double]$xy[$i + 1]
    if ([double]::IsNaN($xv) -or [double]::IsInfinity($xv) -or [double]::IsNaN($yv) -or [double]::IsInfinity($yv)) { continue }
    [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$xv), ([float]$yv)))
  }
  if ($pts.Count -lt 3) { return }
  $arr = $pts.ToArray()
  if ($fill) {
    $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill $alpha)
    $cv.g.FillPolygon($br, $arr); $br.Dispose()
  }
  if ($stroke) {
    $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw)
    $pn.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $cv.g.DrawPolygon($pn, $arr); $pn.Dispose()
  }
}

function S-Rect($cv, [double]$x, [double]$y, [double]$w, [double]$h, [string]$fill, [string]$stroke = '', [double]$sw = 1.9, [double]$r = 0) {
  if ($r -gt 0) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $p.AddArc([float]$x, [float]$y, [float]$d, [float]$d, 180, 90)
    $p.AddArc([float]($x + $w - $d), [float]$y, [float]$d, [float]$d, 270, 90)
    $p.AddArc([float]($x + $w - $d), [float]($y + $h - $d), [float]$d, [float]$d, 0, 90)
    $p.AddArc([float]$x, [float]($y + $h - $d), [float]$d, [float]$d, 90, 90)
    $p.CloseFigure()
    if ($fill) { $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill); $cv.g.FillPath($br, $p); $br.Dispose() }
    if ($stroke) { $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw); $cv.g.DrawPath($pn, $p); $pn.Dispose() }
    $p.Dispose()
    return
  }
  if ($fill) { $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill); $cv.g.FillRectangle($br, [float]$x, [float]$y, [float]$w, [float]$h); $br.Dispose() }
  if ($stroke) { $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw); $cv.g.DrawRectangle($pn, [float]$x, [float]$y, [float]$w, [float]$h); $pn.Dispose() }
}

function S-Circle($cv, [double]$cx, [double]$cy, [double]$r, [string]$fill, [string]$stroke = '', [double]$sw = 1.9, [string]$dash = '', [int]$alpha = 255) {
  if ($fill) { $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill $alpha); $cv.g.FillEllipse($br, [float]($cx - $r), [float]($cy - $r), [float]($r * 2), [float]($r * 2)); $br.Dispose() }
  if ($stroke) {
    $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw)
    if ($dash) { $parts = $dash -split '\s+'; $pn.DashPattern = [float[]]@([float]$parts[0], [float]$parts[1]) }
    $cv.g.DrawEllipse($pn, [float]($cx - $r), [float]($cy - $r), [float]($r * 2), [float]($r * 2)); $pn.Dispose()
  }
}

function S-Ellipse($cv, [double]$cx, [double]$cy, [double]$rx, [double]$ry, [string]$fill, [string]$stroke = '', [double]$sw = 1.9) {
  if ($fill) { $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill); $cv.g.FillEllipse($br, [float]($cx - $rx), [float]($cy - $ry), [float]($rx * 2), [float]($ry * 2)); $br.Dispose() }
  if ($stroke) { $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw); $cv.g.DrawEllipse($pn, [float]($cx - $rx), [float]($cy - $ry), [float]($rx * 2), [float]($ry * 2)); $pn.Dispose() }
}

function S-Line($cv, [double]$x1, [double]$y1, [double]$x2, [double]$y2, [string]$stroke, [double]$sw = 1.9, [string]$dash = '') {
  $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw)
  $pn.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pn.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  if ($dash) { $parts = $dash -split '\s+'; $pn.DashPattern = [float[]]@([float]$parts[0], [float]$parts[1]) }
  $cv.g.DrawLine($pn, [float]$x1, [float]$y1, [float]$x2, [float]$y2)
  $pn.Dispose()
}

# SVG path data -> filled/stroked on the canvas (path coords are in the 120x96 design box)
function S-Path($cv, [string]$d, [string]$fill, [string]$stroke = '', [double]$sw = 1.9) {
  $polys = Get-PathPolys $d
  foreach ($poly in $polys) {
    if ($null -eq $poly -or $poly.Count -lt 2) { continue }
    if ($fill) { $br = New-Object System.Drawing.SolidBrush -ArgumentList (C $fill); $cv.g.FillPolygon($br, $poly); $br.Dispose() }
    if ($stroke) {
      $pn = New-Object System.Drawing.Pen -ArgumentList (C $stroke), ([float]$sw)
      $pn.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
      $cv.g.DrawPolygon($pn, $poly); $pn.Dispose()
    }
  }
}

# rotation helper: draw into a rotated frame
function S-Rotated($cv, [double]$deg, [double]$cx, [double]$cy, [scriptblock]$body) {
  $st = $cv.g.Save()
  $cv.g.TranslateTransform([float]$cx, [float]$cy)
  $cv.g.RotateTransform([float]$deg)
  $cv.g.TranslateTransform([float](-$cx), [float](-$cy))
  & $body
  $cv.g.Restore($st)
}

# ---------- output ----------
function Get-StencilBuffer($cv) {
  # returns @{px=RGBA top-down; w; h} at the FULL supersampled size
  $bmp = $cv.bmp
  $w = $bmp.Width; $h = $bmp.Height
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $raw = New-Object byte[] ($w * $h * 4)
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $raw, 0, $raw.Length)
  $bmp.UnlockBits($data)
  # BGRA -> RGBA
  $px = New-Object byte[] ($w * $h * 4)
  for ($i = 0; $i -lt $w * $h; $i++) {
    $o = $i * 4
    $px[$o] = $raw[$o + 2]; $px[$o + 1] = $raw[$o + 1]; $px[$o + 2] = $raw[$o]; $px[$o + 3] = 255
  }
  return @{ px = $px; w = $w; h = $h }
}

function Resize-Rgba($buf, [int]$tw, [int]$th) {
  # area-average resize (downsample) with bilinear fallback for upscale
  $w = $buf.w; $h = $buf.h; $src = $buf.px
  $out = New-Object byte[] ($tw * $th * 4)
  $sx = $w / [double]$tw; $sy = $h / [double]$th
  for ($y = 0; $y -lt $th; $y++) {
    for ($x = 0; $x -lt $tw; $x++) {
      $x0 = [int][Math]::Floor($x * $sx); $x1 = [int][Math]::Ceiling(($x + 1) * $sx) - 1
      $y0 = [int][Math]::Floor($y * $sy); $y1 = [int][Math]::Ceiling(($y + 1) * $sy) - 1
      if ($x1 -lt $x0) { $x1 = $x0 }; if ($y1 -lt $y0) { $y1 = $y0 }
      if ($x0 -lt 0) { $x0 = 0 }; if ($y0 -lt 0) { $y0 = 0 }
      if ($x1 -ge $w) { $x1 = $w - 1 }; if ($y1 -ge $h) { $y1 = $h - 1 }
      $r = 0; $g = 0; $b = 0; $n = 0
      for ($yy = $y0; $yy -le $y1; $yy++) {
        $row = $yy * $w
        for ($xx = $x0; $xx -le $x1; $xx++) {
          $o = ($row + $xx) * 4
          $r += $src[$o]; $g += $src[$o + 1]; $b += $src[$o + 2]; $n++
        }
      }
      $d = ($y * $tw + $x) * 4
      if ($n -gt 0) { $out[$d] = [byte][Math]::Round($r / $n); $out[$d + 1] = [byte][Math]::Round($g / $n); $out[$d + 2] = [byte][Math]::Round($b / $n) } else { $out[$d] = 0; $out[$d + 1] = 0; $out[$d + 2] = 0 }
      $out[$d + 3] = 255
    }
  }
  return @{ px = $out; w = $tw; h = $th }
}

function Write-Tga32([string]$path, $buf) {
  $w = $buf.w; $h = $buf.h; $px = $buf.px
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
  $hdr[16] = 32; $hdr[17] = 0x08
  $outb = New-Object byte[] (18 + $w * $h * 4)
  [Array]::Copy($hdr, $outb, 18)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $s = ($iy * $w + $x) * 4
      $d = 18 + ($fy * $w + $x) * 4
      $outb[$d] = $px[$s + 2]; $outb[$d + 1] = $px[$s + 1]; $outb[$d + 2] = $px[$s]; $outb[$d + 3] = 255
    }
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
  [IO.File]::WriteAllBytes($path, $outb)
}

function Write-Png($buf, [string]$path, [int]$scale = 1) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $buf.w, $buf.h
  for ($y = 0; $y -lt $buf.h; $y++) {
    for ($x = 0; $x -lt $buf.w; $x++) {
      $o = ($y * $buf.w + $x) * 4
      [void]$bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $buf.px[$o], $buf.px[$o + 1], $buf.px[$o + 2]))
    }
  }
  if ($scale -gt 1) {
    $big = New-Object System.Drawing.Bitmap -ArgumentList ($buf.w * $scale), ($buf.h * $scale)
    $g = [System.Drawing.Graphics]::FromImage($big)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.DrawImage($bmp, 0, 0, $buf.w * $scale, $buf.h * $scale)
    $g.Dispose(); $bmp.Dispose(); $bmp = $big
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
