# StencilFromSvg.ps1 - rasterise one of the project's reference SVGs to a cell buffer.
# The references are 96x96 with a 96-box design grid; our cell is 60x48 (cameo) and 120x96
# (portrait). We keep the whole 96-box square and letterbox it into the cell so the frame +
# crosshairs + subject all survive.
param(
  [Parameter(Mandatory=$true)][string]$Svg,
  [int]$CellW = 60, [int]$CellH = 48,
  [switch]$DropCaptions,
  [string]$OutPng = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore, WindowsBase

$txt = [IO.File]::ReadAllText($Svg)

# The reference files are a fixed, simple subset: rect / circle / ellipse / path / g / text.
# We parse attribute-wise and render with the same palette; captions are dropped for icons.
$xdoc = New-Object System.Xml.XmlDocument
$xdoc.PreserveWhitespace = $true
$xdoc.LoadXml($txt)
$root = $xdoc.DocumentElement
$vb = $root.GetAttribute('viewBox')
$vbParts = $vb -split '[\s,]+'
$vbW = [double]$vbParts[2]; $vbH = [double]$vbParts[3]

# scale: fit the design box into the cell (contain), centred
$scale = [Math]::Min($CellW / $vbW, $CellH / $vbH)
$offX = ($CellW - $vbW * $scale) / 2.0
$offY = ($CellH - $vbH * $scale) / 2.0

$ss = 8
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($CellW * $ss), ($CellH * $ss)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.Clear([System.Drawing.Color]::FromArgb(255, 20, 22, 15))
$g.ScaleTransform([float]$ss, [float]$ss)
$g.TranslateTransform([float]$offX, [float]$offY)
$g.ScaleTransform([float]$scale, [float]$scale)

function P([string]$hex) {
  if (-not $hex -or $hex -eq 'none') { return [System.Drawing.Color]::Empty }
  if ($hex.StartsWith('url(')) { return [System.Drawing.Color]::FromArgb(255, 58, 64, 52) }
  $h = $hex.TrimStart('#')
  if ($h.Length -eq 3) { $h = '' + $h[0] + $h[0] + $h[1] + $h[1] + $h[2] + $h[2] }
  return [System.Drawing.Color]::FromArgb(255, [Convert]::ToInt32($h.Substring(0,2),16), [Convert]::ToInt32($h.Substring(2,2),16), [Convert]::ToInt32($h.Substring(4,2),16))
}
function F($fill) { if ($fill -and $fill -ne 'none') { return New-Object System.Drawing.SolidBrush -ArgumentList (P $fill) } return $null }
function PN($stroke, [double]$sw) { if ($stroke -and $stroke -ne 'none') { $p = New-Object System.Drawing.Pen -ArgumentList (P $stroke), ([float]$sw); $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round; $p.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $p.EndCap = [System.Drawing.Drawing2D.LineCap]::Round; return $p } return $null }

$dashMap = @{}
foreach ($d in $xdoc.SelectNodes('//*[local-name()="linearGradient"]')) {
  # crude: first stop colour (the references use a 2-stop dark gradient; the first is fine)
  $st = $d.SelectSingleNode('.//*[local-name()="stop"]')
  if ($st) { $dashMap[$d.GetAttribute('id')] = $st.GetAttribute('stop-color') }
}

function Draw-Node($n, $g) {
  $tag = $n.LocalName
  switch ($tag) {
    'svg' { }
    'defs' { return }
    'text' { return }        # captions are not part of the in-game icon
    'g' {
      $tf = $n.GetAttribute('transform')
      $st = $g.Save()
      if ($tf) { Apply-Transform $g $tf }
      foreach ($c in $n.ChildNodes) { if ($c.NodeType -eq 'Element') { Draw-Node $c $g } }
      $g.Restore($st)
      return
    }
    'rect' {
      $x = [double]($n.GetAttribute('x') -as [double]); $y = [double]($n.GetAttribute('y') -as [double])
      $w = [double]($n.GetAttribute('width') -as [double]); $h = [double]($n.GetAttribute('height') -as [double])
      $fill = $n.GetAttribute('fill'); $stroke = $n.GetAttribute('stroke')
      $sw = if ($n.GetAttribute('stroke-width')) { [double]$n.GetAttribute('stroke-width') } else { 1 }
      $rx = if ($n.GetAttribute('rx')) { [double]$n.GetAttribute('rx') } else { 0 }
      $br = F $fill; $pe = PN $stroke $sw
      if ($rx -gt 0) {
        $pth = New-Object System.Drawing.Drawing2D.GraphicsPath
        $dd = $rx * 2
        $pth.AddArc([float]$x, [float]$y, [float]$dd, [float]$dd, 180, 90)
        $pth.AddArc([float]($x+$w-$dd), [float]$y, [float]$dd, [float]$dd, 270, 90)
        $pth.AddArc([float]($x+$w-$dd), [float]($y+$h-$dd), [float]$dd, [float]$dd, 0, 90)
        $pth.AddArc([float]$x, [float]($y+$h-$dd), [float]$dd, [float]$dd, 90, 90)
        $pth.CloseFigure()
        if ($br) { $g.FillPath($br, $pth) }; if ($pe) { $g.DrawPath($pe, $pth) }
        $pth.Dispose()
      } else {
        if ($br) { $g.FillRectangle($br, [float]$x, [float]$y, [float]$w, [float]$h) }
        if ($pe) { $g.DrawRectangle($pe, [float]$x, [float]$y, [float]$w, [float]$h) }
      }
      if ($br) { $br.Dispose() }; if ($pe) { $pe.Dispose() }
      return
    }
    'circle' {
      $cx = [double]$n.GetAttribute('cx'); $cy = [double]$n.GetAttribute('cy'); $r = [double]$n.GetAttribute('r')
      $fill = $n.GetAttribute('fill'); $stroke = $n.GetAttribute('stroke')
      $sw = if ($n.GetAttribute('stroke-width')) { [double]$n.GetAttribute('stroke-width') } else { 1 }
      $br = F $fill; $pe = PN $stroke $sw
      if ($n.GetAttribute('stroke-dasharray')) { if ($pe) { $pe.DashPattern = [float[]]@(4,3) } }
      if ($br) { $g.FillEllipse($br, [float]($cx-$r), [float]($cy-$r), [float]($r*2), [float]($r*2)) }
      if ($pe) { $g.DrawEllipse($pe, [float]($cx-$r), [float]($cy-$r), [float]($r*2), [float]($r*2)) }
      if ($br) { $br.Dispose() }; if ($pe) { $pe.Dispose() }
      return
    }
    'ellipse' {
      $cx = [double]$n.GetAttribute('cx'); $cy = [double]$n.GetAttribute('cy')
      $rx = [double]$n.GetAttribute('rx'); $ry = [double]$n.GetAttribute('ry')
      $fill = $n.GetAttribute('fill'); $stroke = $n.GetAttribute('stroke')
      $sw = if ($n.GetAttribute('stroke-width')) { [double]$n.GetAttribute('stroke-width') } else { 1 }
      $br = F $fill; $pe = PN $stroke $sw
      if ($br) { $g.FillEllipse($br, [float]($cx-$rx), [float]($cy-$ry), [float]($rx*2), [float]($ry*2)) }
      if ($pe) { $g.DrawEllipse($pe, [float]($cx-$rx), [float]($cy-$ry), [float]($rx*2), [float]($ry*2)) }
      if ($br) { $br.Dispose() }; if ($pe) { $pe.Dispose() }
      return
    }
    'path' {
      $d = $n.GetAttribute('d')
      if (-not $d) { return }
      $fill = $n.GetAttribute('fill'); $stroke = $n.GetAttribute('stroke')
      $sw = if ($n.GetAttribute('stroke-width')) { [double]$n.GetAttribute('stroke-width') } else { 1 }
      # stroke-only path (M...h/v/l commands appear in the crosshairs) - flatten via WPF
      if (-not $fill -or $fill -eq 'none') {
        $pe = PN $stroke $sw
        if (-not $pe) { return }
        $geo = [System.Windows.Media.Geometry]::Parse($d)
        $flat = $geo.GetFlattenedPathGeometry()
        foreach ($fig in $flat.Figures) {
          $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
          [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$fig.StartPoint.X), ([float]$fig.StartPoint.Y)))
          foreach ($seg in $fig.Segments) {
            if ($seg -is [System.Windows.Media.PolyLineSegment]) { foreach ($p in $seg.Points) { [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$p.X), ([float]$p.Y))) } }
            elseif ($seg -is [System.Windows.Media.LineSegment]) { [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$seg.Point.X), ([float]$seg.Point.Y))) }
          }
          if ($pts.Count -gt 1) { $g.DrawLines($pe, $pts.ToArray()) }
        }
        $pe.Dispose()
        return
      }
      $geo2 = [System.Windows.Media.Geometry]::Parse($d)
      $flat2 = $geo2.GetFlattenedPathGeometry()
      $br = F $fill; $pe2 = PN $stroke $sw
      foreach ($fig in $flat2.Figures) {
        $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
        [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$fig.StartPoint.X), ([float]$fig.StartPoint.Y)))
        foreach ($seg in $fig.Segments) {
          if ($seg -is [System.Windows.Media.PolyLineSegment]) { foreach ($p in $seg.Points) { [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$p.X), ([float]$p.Y))) } }
          elseif ($seg -is [System.Windows.Media.LineSegment]) { [void]$pts.Add((New-Object System.Drawing.PointF -ArgumentList ([float]$seg.Point.X), ([float]$seg.Point.Y))) }
        }
        if ($pts.Count -gt 2) {
          $arr = $pts.ToArray()
          if ($br) { $g.FillPolygon($br, $arr) }
          if ($pe2) { $g.DrawPolygon($pe2, $arr) }
        } elseif ($pts.Count -gt 1 -and $pe2) { $g.DrawLines($pe2, $pts.ToArray()) }
      }
      if ($br) { $br.Dispose() }; if ($pe2) { $pe2.Dispose() }
      return
    }
  }
}

function Apply-Transform($g, [string]$tf) {
  # supports translate(x y) / scale(s) / rotate(a cx cy) chains as used in the references
  foreach ($m in [regex]::Matches($tf, '(\w+)\s*\(([^)]*)\)')) {
    $fn = $m.Groups[1].Value
    $args = $m.Groups[2].Value -split '[\s,]+' | Where-Object { $_ -ne '' }
    switch ($fn) {
      'translate' { if ($args.Count -ge 2) { $g.TranslateTransform([float]$args[0], [float]$args[1]) } else { $g.TranslateTransform([float]$args[0], 0) } }
      'scale' { if ($args.Count -ge 2) { $g.ScaleTransform([float]$args[0], [float]$args[1]) } else { $g.ScaleTransform([float]$args[0], [float]$args[0]) } }
      'rotate' { if ($args.Count -ge 3) { $g.TranslateTransform([float]$args[1], [float]$args[2]); $g.RotateTransform([float]$args[0]); $g.TranslateTransform([float](-$args[1]), [float](-$args[2])) } else { $g.RotateTransform([float]$args[0]) } }
    }
  }
}

foreach ($c in $root.ChildNodes) { if ($c.NodeType -eq 'Element') { Draw-Node $c $g } }
$g.Dispose()

# downsample to the cell
$src = New-Object byte[] ($bmp.Width * $bmp.Height * 4)
$rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $bmp.Width, $bmp.Height
$data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $src, 0, $src.Length)
$bmp.UnlockBits($data)
$bw = $bmp.Width; $bh = $bmp.Height
$bmp.Dispose()

$out = New-Object byte[] ($CellW * $CellH * 4)
$sx = $bw / [double]$CellW; $sy = $bh / [double]$CellH
for ($y = 0; $y -lt $CellH; $y++) {
  for ($x = 0; $x -lt $CellW; $x++) {
    $x0 = [int][Math]::Floor($x * $sx); $x1 = [int][Math]::Ceiling(($x + 1) * $sx) - 1
    $y0 = [int][Math]::Floor($y * $sy); $y1 = [int][Math]::Ceiling(($y + 1) * $sy) - 1
    if ($x1 -lt $x0) { $x1 = $x0 }; if ($y1 -lt $y0) { $y1 = $y0 }
    $r = 0; $g2 = 0; $b = 0; $n = 0
    for ($yy = $y0; $yy -le $y1; $yy++) {
      for ($xx = $x0; $xx -le $x1; $xx++) {
        $o = ($yy * $bw + $xx) * 4
        $r += $src[$o + 2]; $g2 += $src[$o + 1]; $b += $src[$o]; $n++
      }
    }
    $d = ($y * $CellW + $x) * 4
    $out[$d] = [byte][Math]::Round($r / $n); $out[$d + 1] = [byte][Math]::Round($g2 / $n); $out[$d + 2] = [byte][Math]::Round($b / $n); $out[$d + 3] = 255
  }
}

$buf = @{ px = $out; w = $CellW; h = $CellH }
if ($OutPng) {
  $pb = New-Object System.Drawing.Bitmap -ArgumentList $CellW, $CellH
  for ($y = 0; $y -lt $CellH; $y++) { for ($x = 0; $x -lt $CellW; $x++) { $o = ($y*$CellW+$x)*4; [void]$pb.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$out[$o],$out[$o+1],$out[$o+2])) } }
  $big = New-Object System.Drawing.Bitmap -ArgumentList ($CellW*6), ($CellH*6)
  $gg = [System.Drawing.Graphics]::FromImage($big)
  $gg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $gg.DrawImage($pb, 0, 0, $CellW*6, $CellH*6); $gg.Dispose(); $pb.Dispose()
  $big.Save($OutPng, [System.Drawing.Imaging.ImageFormat]::Png); $big.Dispose()
  Write-Host ('png -> ' + $OutPng)
}
return $buf
