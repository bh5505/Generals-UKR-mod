# MakeTrident.ps1 - render a CORRECT Ukrainian tryzub (small state arms), replacing the square,
# hollow-free glyph in DdsOps.DrawTrident().
#
# Reference proportions (official 1992 small state arms):
#   * aspect w/h = 0.609  -> clearly TALLER than wide (old glyph was 0.884, near square)
#   * nine enclosed counters (cut-outs)
#   * three prongs (central sword-like element + two lateral), crescent base
#
# Output: $out (32-bit PNG for review) + a .tga for the game.
param(
  [int]$Size = 256,
  [string]$Out = 'C:\Users\libby\Default Project\mod\artwork\emblems\tryzub.png',
  [string]$Tga = 'C:\Users\libby\Default Project\mod\artwork\emblems\tryzub.tga',
  [string]$Emblem = '#FFD700',
  [string]$Field  = '#0057B7'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Hex([string]$h) {
  $h = $h.TrimStart('#')
  return [System.Drawing.Color]::FromArgb(255,
    [Convert]::ToInt32($h.Substring(0,2),16),
    [Convert]::ToInt32($h.Substring(2,2),16),
    [Convert]::ToInt32($h.Substring(4,2),16))
}

# work in a 610 x 1000 design space, then scale
$DW = 610; $DH = 1000
$bmp = New-Object System.Drawing.Bitmap($DW, $DH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::Transparent)

$brush = New-Object System.Drawing.SolidBrush((Hex $Emblem))
$clear = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Transparent)
$comp = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy

function Poly([System.Drawing.PointF[]]$pts) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $p.AddPolygon($pts)
  return $p
}

# ---------------- base crescent (the "boat") ----------------
$pen = New-Object System.Drawing.Pen((Hex $Emblem), 62)
$pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Flat
$pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Flat
$arc = New-Object System.Drawing.Drawing2D.GraphicsPath
$arc.AddArc(150, 700, 310, 190, 15, 150)
$g.DrawPath($pen, $arc)

# ---------------- central element: crown + shaft + point ----------------
$crown = Poly @(
  (New-Object System.Drawing.PointF(305, 105)),
  (New-Object System.Drawing.PointF(372, 250)),
  (New-Object System.Drawing.PointF(238, 250))
)
$g.FillPath($brush, $crown)
$g.FillRectangle($brush, 262, 240, 86, 470)          # shaft
$point = Poly @(
  (New-Object System.Drawing.PointF(262, 700)),
  (New-Object System.Drawing.PointF(348, 700)),
  (New-Object System.Drawing.PointF(305, 800))
)
$g.FillPath($brush, $point)

# ---------------- lateral prongs: pointed tips up-and-out ----------------
$left = Poly @(
  (New-Object System.Drawing.PointF(268, 320)),   # shoulder at shaft
  (New-Object System.Drawing.PointF( 92, 196)),   # upper-left POINT
  (New-Object System.Drawing.PointF(120, 372)),   # outer lower
  (New-Object System.Drawing.PointF(190, 470)),   # lower
  (New-Object System.Drawing.PointF(258, 452))    # inner, back to shaft
)
$g.FillPath($brush, $left)

$right = Poly @(
  (New-Object System.Drawing.PointF(342, 320)),
  (New-Object System.Drawing.PointF(518, 196)),
  (New-Object System.Drawing.PointF(490, 372)),
  (New-Object System.Drawing.PointF(420, 470)),
  (New-Object System.Drawing.PointF(352, 452))
)
$g.FillPath($brush, $right)

# ---------------- counters (negative space) ----------------
$g.CompositingMode = $comp
function Diamond([int]$cx, [int]$cy, [int]$halfW, [int]$halfH) {
  $d = Poly @(
    (New-Object System.Drawing.PointF($cx, ($cy - $halfH))),
    (New-Object System.Drawing.PointF(($cx + $halfW), $cy)),
    (New-Object System.Drawing.PointF($cx, ($cy + $halfH))),
    (New-Object System.Drawing.PointF(($cx - $halfW), $cy))
  )
  $g.FillPath($clear, $d)
  $d.Dispose()
}
Diamond 305 172 20 34          # crown
Diamond 305 330 18 40          # shaft upper
Diamond 305 470 18 40          # shaft mid
Diamond 305 600 16 34          # shaft lower
Diamond 168 320 22 46          # left prong upper
Diamond 168 420 16 30          # left prong lower
Diamond 442 320 22 46          # right prong upper
Diamond 442 420 16 30          # right prong lower
$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
$g.Dispose()

# ---------------- scale to requested size, on the blue field ----------------
$final = New-Object System.Drawing.Bitmap($Size, $Size)
$fg = [System.Drawing.Graphics]::FromImage($final)
$fg.Clear([System.Drawing.Color]::Transparent)
$fg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
# fit the glyph to ~86% of the canvas height, preserving the 0.61 aspect
$targetH = [int]($Size * 0.88)
$targetW = [int]($targetH * 0.609)
$offX = [int](($Size - $targetW) / 2)
$offY = [int](($Size - $targetH) / 2)
$fg.DrawImage($bmp, (New-Object System.Drawing.Rectangle($offX, $offY, $targetW, $targetH)))
$fg.Dispose()
$bmp.Dispose()

New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$final.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)

# ---------------- write a 32-bit bottom-up TGA ----------------
$w = $final.Width; $h = $final.Height
$hdr = New-Object byte[] 18
$hdr[2] = 2
$hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte]($w -shr 8)
$hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte]($h -shr 8)
$hdr[16] = 32; $hdr[17] = 0x08
$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write($hdr)
for ($fy = 0; $fy -lt $h; $fy++) {
  $ty = $h - 1 - $fy
  for ($x = 0; $x -lt $w; $x++) {
    $c = $final.GetPixel($x, $ty)
    $bw.Write([byte]$c.B); $bw.Write([byte]$c.G); $bw.Write([byte]$c.R); $bw.Write([byte]$c.A)
  }
}
$bw.Flush(); [System.IO.File]::WriteAllBytes($Tga, $ms.ToArray()); $bw.Dispose(); $ms.Dispose()
$final.Dispose()

"png: $Out"
"tga: $Tga  (${w}x${h}, $((Get-Item $Tga).Length) bytes)"
