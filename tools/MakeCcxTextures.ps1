# MakeCcxTextures.ps1 - textures for the UKRCCX* standalone add-on geometry (new Ukrainian structures).
#
# Produces (256x256, 32-bit bottom-up TGA via DdsOps.WriteTga32):
#   ukr_ccxchapel.tga  - Carpathian chapel atlas: shingle roof / blue fascia / whitewashed
#                        wall with arched window / blue plinth / stone footing / dark timber
#   ukr_ccxtower.tga   - weathered timber lattice tower (for donor-merged towers)
#   ukr_ccxflag.tga    - blue-yellow banner (for a flag mast / flag quad)
#   ukr_ccxsandbag.tga - sandbag / HESCO bay canvas
#
# ATLAS LOGIC (must match mod\work\ccx\chapel-recipe.json):
#   V is measured DOWN the image (V=0 -> first row of the top-down pixel array),
#   which is what the recipe's vTop (smaller) / vBottom (larger) values assume.
#
#   V 0.00-0.08  dark timber eave board
#   V 0.08-0.34  shingle roofing, 6 staggered courses
#   V 0.34-0.41  blue-painted fascia / trim board
#   V 0.41-0.78  whitewashed wall: blue corner boards, arched window, blue shutters
#   V 0.78-0.87  blue plinth band
#   V 0.87-1.00  stone footing
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
New-Item -ItemType Directory -Force $OutDir | Out-Null

$W = 256; $H = 256

# palette (official flag colours, then deliberately desaturated building tones)
$BLUE      = [System.Drawing.Color]::FromArgb(0x00, 0x57, 0xB7)
$BLUE_DK   = [System.Drawing.Color]::FromArgb(0x00, 0x3D, 0x82)
$YELLOW    = [System.Drawing.Color]::FromArgb(0xFF, 0xD7, 0x00)
$WHITEWASH = [System.Drawing.Color]::FromArgb(0xEC, 0xEA, 0xE2)
$WHITEWASH2= [System.Drawing.Color]::FromArgb(0xDD, 0xDB, 0xD2)
$SHINGLE   = [System.Drawing.Color]::FromArgb(0x6E, 0x62, 0x55)
$SHINGLE2  = [System.Drawing.Color]::FromArgb(0x5B, 0x50, 0x45)
$SHINGLE3  = [System.Drawing.Color]::FromArgb(0x82, 0x76, 0x67)
$TIMBER    = [System.Drawing.Color]::FromArgb(0x4A, 0x3C, 0x30)
$TIMBER2   = [System.Drawing.Color]::FromArgb(0x3A, 0x2E, 0x25)
$STONE     = [System.Drawing.Color]::FromArgb(0x8A, 0x86, 0x7C)
$STONE2    = [System.Drawing.Color]::FromArgb(0x74, 0x70, 0x68)
$GLASS     = [System.Drawing.Color]::FromArgb(0x1E, 0x26, 0x30)

function Save-BitmapAsTga([System.Drawing.Bitmap]$bmp, [string]$path) {
  $rect = New-Object System.Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $stride = $data.Stride
  $raw = New-Object 'byte[]' ($stride * $bmp.Height)
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $raw, 0, $raw.Length)
  $bmp.UnlockBits($data)
  $px = New-Object 'int[]' ($bmp.Width * $bmp.Height)
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $o = $y * $stride + $x * 4
      $bb = [int]$raw[$o]; $gg = [int]$raw[$o+1]; $rr = [int]$raw[$o+2]; $aa = [int]$raw[$o+3]
      $px[$y * $bmp.Width + $x] = ($aa -shl 24) -bor ($rr -shl 16) -bor ($gg -shl 8) -bor $bb
    }
  }
  return (WriteTga32 $path $bmp.Width $bmp.Height $px)
}

function New-Cv([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  return @{ Bmp = $bmp; G = $g }
}

function SolidBrush([System.Drawing.Color]$c) { return (New-Object System.Drawing.SolidBrush $c) }
function PenOf([System.Drawing.Color]$c, [double]$w) { return (New-Object System.Drawing.Pen($c, [single]$w)) }

# --------------------------------------------------------------------------
# 1) CHAPEL ATLAS
# --------------------------------------------------------------------------
$cv = New-Cv $W $H
$g = $cv.G

function BandY([double]$a, [double]$b) { return @([int]($a * $H), [int](($b - $a) * $H)) }

# --- stone footing  V 0.87-1.00 ---
$r = BandY 0.87 1.00
$b = SolidBrush $STONE; $g.FillRectangle($b, 0, $r[0], $W, $r[1]); $b.Dispose()
$p = PenOf $STONE2 2.0
for ($y = $r[0]; $y -lt ($r[0] + $r[1]); $y += 18) {
  $g.DrawLine($p, 0, $y, $W, $y)
  $off = if ((($y - $r[0]) / 18) % 2 -eq 0) { 0 } else { 30 }
  for ($x = $off; $x -lt $W; $x += 60) { $g.DrawLine($p, $x, $y, $x, [Math]::Min($y + 18, $r[0] + $r[1])) }
}
$p.Dispose()

# --- blue plinth band  V 0.78-0.87 ---
$r = BandY 0.78 0.87
$b = SolidBrush $BLUE; $g.FillRectangle($b, 0, $r[0], $W, $r[1]); $b.Dispose()
$p = PenOf $BLUE_DK 3.0
$g.DrawLine($p, 0, $r[0] + 1, $W, $r[0] + 1)
$g.DrawLine($p, 0, $r[0] + $r[1] - 2, $W, $r[0] + $r[1] - 2)
$p.Dispose()

# --- whitewashed wall  V 0.41-0.78 ---
$r = BandY 0.41 0.78
$wallTop = $r[0]; $wallH = $r[1]
$b = SolidBrush $WHITEWASH; $g.FillRectangle($b, 0, $wallTop, $W, $wallH); $b.Dispose()
# subtle plaster mottling (deterministic, no RNG so the texture is reproducible)
for ($i = 0; $i -lt 260; $i++) {
  $xx = ($i * 97 + 13) % $W
  $yy = $wallTop + (($i * 53 + 7) % $wallH)
  $rad = 2 + (($i * 7) % 5)
  $c = if (($i % 3) -eq 0) { $WHITEWASH2 } else { [System.Drawing.Color]::FromArgb(0xF4, 0xF2, 0xEA) }
  $b = SolidBrush $c; $g.FillEllipse($b, ($xx - $rad), ($yy - $rad), (2*$rad), (2*$rad)); $b.Dispose()
}

# blue corner boards at both ends of the face (U 0..1 wraps around the box)
$b = SolidBrush $BLUE; $g.FillRectangle($b, 0, $wallTop, 14, $wallH); $g.FillRectangle($b, ($W-14), $wallTop, 14, $wallH); $b.Dispose()
$p = PenOf $BLUE_DK 2.0
$g.DrawLine($p, 14, $wallTop, 14, ($wallTop + $wallH))
$g.DrawLine($p, ($W-14), $wallTop, ($W-14), ($wallTop + $wallH))
$p.Dispose()

# arched window, centred
$winW = 62; $winH = 74
$winX = [int](($W - $winW) / 2)
$winY = $wallTop + [int]($wallH * 0.18)
# blue window frame
$b = SolidBrush $BLUE
$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$path.AddArc($winX - 7, $winY - 7, ($winW + 14), ($winW + 14), 180, 180)
$path.AddLine(($winX + $winW + 7), ($winY + ($winW + 14)/2), ($winX + $winW + 7), ($winY + $winH + 7))
$path.AddLine(($winX + $winW + 7), ($winY + $winH + 7), ($winX - 7), ($winY + $winH + 7))
$path.AddLine(($winX - 7), ($winY + $winH + 7), ($winX - 7), ($winY + ($winW + 14)/2))
$path.CloseFigure()
$g.FillPath($b, $path); $b.Dispose()
# glass
$b = SolidBrush $GLASS
$path2 = New-Object System.Drawing.Drawing2D.GraphicsPath
$path2.AddArc($winX, $winY, $winW, $winW, 180, 180)
$path2.AddLine(($winX + $winW), ($winY + $winW/2), ($winX + $winW), ($winY + $winH))
$path2.AddLine(($winX + $winW), ($winY + $winH), $winX, ($winY + $winH))
$path2.AddLine($winX, ($winY + $winH), $winX, ($winY + $winW/2))
$path2.CloseFigure()
$g.FillPath($b, $path2); $b.Dispose()
# muntins
$p = PenOf $BLUE 3.0
$g.DrawLine($p, ($winX + $winW/2), ($winY + 6), ($winX + $winW/2), ($winY + $winH))
$g.DrawLine($p, $winX, ($winY + $winW/2 + 14), ($winX + $winW), ($winY + $winW/2 + 14))
$p.Dispose()
# arched soffit shadow above the window
$p = PenOf ([System.Drawing.Color]::FromArgb(0x9A, 0x9A, 0x92)) 3.0
$g.DrawArc($p, $winX, $winY, $winW, $winW, 180, 180)
$p.Dispose()

# --- blue fascia board  V 0.34-0.41 ---
$r = BandY 0.34 0.41
$b = SolidBrush $BLUE; $g.FillRectangle($b, 0, $r[0], $W, $r[1]); $b.Dispose()
$p = PenOf $YELLOW 4.0
$g.DrawLine($p, 0, ($r[0] + [int]($r[1] * 0.62)), $W, ($r[0] + [int]($r[1] * 0.62)))
$p.Dispose()

# --- shingle roofing  V 0.08-0.34 ---
$r = BandY 0.08 0.34
$shTop = $r[0]; $shH = $r[1]
$b = SolidBrush $SHINGLE2; $g.FillRectangle($b, 0, $shTop, $W, $shH); $b.Dispose()
$courseH = 13
$course = 0
for ($y = $shTop; $y -lt ($shTop + $shH); $y += $courseH) {
  $off = if (($course % 2) -eq 0) { 0 } else { 16 }
  for ($x = -16 + $off; $x -lt $W; $x += 32) {
    # individual shingle: slightly varied tone, rounded bottom
    $tone = ($x * 31 + $y * 17) % 3
    $c = switch ($tone) { 0 { $SHINGLE } 1 { $SHINGLE2 } default { $SHINGLE3 } }
    $b = SolidBrush $c
    $g.FillRectangle($b, $x, $y, 30, ([Math]::Min($courseH, ($shTop + $shH) - $y)))
    $b.Dispose()
    $p = PenOf ([System.Drawing.Color]::FromArgb(0x33, 0x2B, 0x24)) 1.0
    $g.DrawRectangle($p, $x, $y, 30, ([Math]::Min($courseH, ($shTop + $shH) - $y)) - 1)
    $p.Dispose()
  }
  # shadow line at the bottom of each course
  $p = PenOf ([System.Drawing.Color]::FromArgb(0x2E, 0x26, 0x1F)) 2.0
  $g.DrawLine($p, 0, ($y + $courseH - 1), $W, ($y + $courseH - 1))
  $p.Dispose()
  $course++
}

# --- dark timber eave  V 0.00-0.08 ---
$r = BandY 0.00 0.08
$b = SolidBrush $TIMBER; $g.FillRectangle($b, 0, $r[0], $W, $r[1]); $b.Dispose()
$p = PenOf $TIMBER2 2.0
for ($x = 0; $x -lt $W; $x += 21) { $g.DrawLine($p, $x, $r[0], $x, ($r[0] + $r[1])) }
$g.DrawLine($p, 0, ($r[0] + $r[1] - 1), $W, ($r[0] + $r[1] - 1))
$p.Dispose()

$g.Dispose()
$sz = Save-BitmapAsTga $cv.Bmp (Join-Path $OutDir 'ukr_ccxchapel.tga')
$cv.Bmp.Dispose()
"ukr_ccxchapel.tga  ${W}x${H}  $sz bytes"

# --------------------------------------------------------------------------
# 2) TIMBER TOWER texture (donor-merged towers / watchtowers)
# --------------------------------------------------------------------------
$cv = New-Cv $W $H
$g = $cv.G
$b = SolidBrush $TIMBER; $g.FillRectangle($b, 0, 0, $W, $H); $b.Dispose()
for ($i = 0; $i -lt 400; $i++) {
  $xx = ($i * 89 + 5) % $W; $yy = ($i * 61 + 11) % $H
  $c = if (($i % 2) -eq 0) { $TIMBER2 } else { [System.Drawing.Color]::FromArgb(0x5A, 0x4A, 0x3B) }
  $b = SolidBrush $c; $g.FillRectangle($b, $xx, $yy, 14, 3); $b.Dispose()
}
# vertical planks
$p = PenOf ([System.Drawing.Color]::FromArgb(0x2A, 0x20, 0x19)) 2.0
for ($x = 0; $x -lt $W; $x += 32) { $g.DrawLine($p, $x, 0, $x, $H) }
# horizontal banding + a blue trim stripe
$p.Dispose()
$b = SolidBrush $BLUE; $g.FillRectangle($b, 0, 108, $W, 16); $b.Dispose()
$p = PenOf $YELLOW 4.0; $g.DrawLine($p, 0, 132, $W, 132); $p.Dispose()
$g.Dispose()
$sz = Save-BitmapAsTga $cv.Bmp (Join-Path $OutDir 'ukr_ccxtower.tga')
$cv.Bmp.Dispose()
"ukr_ccxtower.tga   ${W}x${H}  $sz bytes"

# --------------------------------------------------------------------------
# 3) FLAG banner (blue over yellow, slight wind fold shading)
# --------------------------------------------------------------------------
$cv = New-Cv $W $H
$g = $cv.G
$b = SolidBrush $BLUE; $g.FillRectangle($b, 0, 0, $W, ($H/2)); $b.Dispose()
$b = SolidBrush $YELLOW; $g.FillRectangle($b, 0, ($H/2), $W, ($H/2)); $b.Dispose()
# fold shading: vertical bands of light/dark
for ($x = 0; $x -lt $W; $x++) {
  $s = [Math]::Sin($x / 22.0)
  if ($s -lt -0.25) {
    $a = [int](60 * (-$s))
    $b = SolidBrush ([System.Drawing.Color]::FromArgb($a, 0, 0, 0))
    $g.FillRectangle($b, $x, 0, 1, $H); $b.Dispose()
  } elseif ($s -gt 0.25) {
    $a = [int](45 * $s)
    $b = SolidBrush ([System.Drawing.Color]::FromArgb($a, 255, 255, 255))
    $g.FillRectangle($b, $x, 0, 1, $H); $b.Dispose()
  }
}
# small trident block in the blue field
$b = SolidBrush $YELLOW
$cx = $W / 2; $cy = $H / 4
$g.FillRectangle($b, ($cx - 4), ($cy - 26), 8, 52)
$g.FillRectangle($b, ($cx - 24), ($cy - 6), 48, 8)
$b.Dispose()
$g.Dispose()
$sz = Save-BitmapAsTga $cv.Bmp (Join-Path $OutDir 'ukr_ccxflag.tga')
$cv.Bmp.Dispose()
"ukr_ccxflag.tga    ${W}x${H}  $sz bytes"

# --------------------------------------------------------------------------
# 4) SANDBAG / HESCO canvas
# --------------------------------------------------------------------------
$cv = New-Cv $W $H
$g = $cv.G
$b = SolidBrush ([System.Drawing.Color]::FromArgb(0x9A, 0x8B, 0x62)); $g.FillRectangle($b, 0, 0, $W, $H); $b.Dispose()
# stitched rows of bag bulges
$rowH = 32
for ($y = 0; $y -lt $H; $y += $rowH) {
  $off = if ((($y / $rowH) % 2) -eq 0) { 0 } else { 26 }
  for ($x = -26 + $off; $x -lt $W; $x += 52) {
    $c = [System.Drawing.Color]::FromArgb(0xA8, 0x99, 0x6E)
    $b = SolidBrush $c
    $g.FillEllipse($b, $x, ($y + 1), 50, ($rowH - 4))
    $b.Dispose()
  }
  $p = PenOf ([System.Drawing.Color]::FromArgb(0x6E, 0x62, 0x45)) 2.0
  $g.DrawLine($p, 0, ($y + $rowH - 1), $W, ($y + $rowH - 1))
  $p.Dispose()
}
$g.Dispose()
$sz = Save-BitmapAsTga $cv.Bmp (Join-Path $OutDir 'ukr_ccxsandbag.tga')
$cv.Bmp.Dispose()
"ukr_ccxsandbag.tga ${W}x${H}  $sz bytes"
'done: 4 textures'
