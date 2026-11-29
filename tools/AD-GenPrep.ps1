# AD-GenPrep.ps1 - generated raster (JPEG/PNG, any size) -> exact-size Generals TGA.
#
# WHY THIS EXISTS (2026-11-29):
#   generate_image returns 1136x912 JPEG. The tree needs exact cell sizes (120x96, 60x48,
#   192x192) as 32-bit BOTTOM-UP TGAs (descriptor 0x08). This does the whole path in one place:
#     decode (WIC, never GDI+ for decode - GDI+ silently drops alpha) -> aspect crop ->
#     two-pass HighQualityBicubic downscale -> force opaque alpha -> pad onto a POWER-OF-TWO
#     canvas by edge replication -> WriteTga32 (DdsOps.ps1, the one proven flip).
#
#   POT padding matters: every 120x96 cameo currently lives inside a 1024x1024 sheet. A standalone
#   120x96 TGA is non-power-of-two in BOTH axes and the engine generates mips for TGA files.
#   So the cell is written into a 128x128 (or 64x64) canvas and the MappedImage Coords name only
#   the 120x96 window at 0,0. Edge replication = zero visible seam if a mip bleeds.
#
# ASCII only (PS 5.1). No '+' inside @() or call args.
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$Dst,
  [Parameter(Mandatory=$true)][int]$W,
  [Parameter(Mandatory=$true)][int]$H,
  [int]$CanvasW = 0,          # 0 = next power of two >= W
  [string]$Preview = '',      # optional PNG of the final cell (native size)
  [switch]$NoCrop
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

function Next-Pot([int]$v) {
  $p = 1
  while ($p -lt $v) { $p = $p * 2 }
  return $p
}

# ---------------------------------------------------------------- 1. decode with WIC
$fs = [System.IO.File]::Open($Src, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read)
try {
  $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create(
      $fs,
      [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,
      [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
  $frame = $dec.Frames[0]
  $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap(
      $frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
  $sw = $conv.PixelWidth; $sh = $conv.PixelHeight
  $stride = $sw * 4
  $raw = New-Object byte[] ($stride * $sh)
  $conv.CopyPixels($raw, $stride, 0)
} finally { $fs.Dispose() }

# ---------------------------------------------------------------- 2. source rect (aspect crop)
if ($NoCrop) {
  $cw = $sw; $ch = $sh
} else {
  $tarAR = $W / $H
  $srcAR = $sw / $sh
  if ($srcAR -gt $tarAR) { $ch = $sh; $cw = [int][Math]::Round($sh * $tarAR) }
  else                   { $cw = $sw; $ch = [int][Math]::Round($sw / $tarAR) }
  if ($cw -gt $sw) { $cw = $sw }
  if ($ch -gt $sh) { $ch = $sh }
}
$cx = [int](($sw - $cw) / 2)
$cy = [int](($sh - $ch) / 2)

# ---------------------------------------------------------------- 3. two-pass downscale
$srcBmp = New-Object System.Drawing.Bitmap($sw, $sh, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rectAll = New-Object System.Drawing.Rectangle(0, 0, $sw, $sh)
$bd = $srcBmp.LockBits($rectAll, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
[System.Runtime.InteropServices.Marshal]::Copy($raw, 0, $bd.Scan0, $raw.Length)
$srcBmp.UnlockBits($bd)

$srcRect = New-Object System.Drawing.Rectangle($cx, $cy, $cw, $ch)
$half = New-Object System.Drawing.Bitmap([int]($W * 2), [int]($H * 2), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g1 = [System.Drawing.Graphics]::FromImage($half)
$g1.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g1.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g1.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
$g1.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$dstHalf = New-Object System.Drawing.Rectangle(0, 0, [int]($W * 2), [int]($H * 2))
$g1.DrawImage($srcBmp, $dstHalf, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
$g1.Dispose()

$fin = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g2 = [System.Drawing.Graphics]::FromImage($fin)
$g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g2.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
$g2.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$dstFin = New-Object System.Drawing.Rectangle(0, 0, $W, $H)
$g2.DrawImage($half, $dstFin, $dstHalf, [System.Drawing.GraphicsUnit]::Pixel)
$g2.Dispose()

$rectFin = New-Object System.Drawing.Rectangle(0, 0, $W, $H)
$bd2 = $fin.LockBits($rectFin, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$cellStride = $bd2.Stride
$cellBuf = New-Object byte[] ($cellStride * $H)
[System.Runtime.InteropServices.Marshal]::Copy($bd2.Scan0, $cellBuf, 0, $cellBuf.Length)
$fin.UnlockBits($bd2)

# ---------------------------------------------------------------- 4. cell pixels, alpha forced opaque
$cellPx = New-Object 'int[]' ($W * $H)
for ($y = 0; $y -lt $H; $y++) {
  $row = $y * $cellStride
  for ($x = 0; $x -lt $W; $x++) {
    $o = $row + $x * 4
    $b = [int]$cellBuf[$o]; $g = [int]$cellBuf[$o + 1]; $r = [int]$cellBuf[$o + 2]
    $cellPx[$y * $W + $x] = (255 -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  }
}

if ($Preview) {
  $fin.Save($Preview, [System.Drawing.Imaging.ImageFormat]::Png)
}

# ---------------------------------------------------------------- 5. POT canvas by edge replication
if ($CanvasW -le 0) { $CanvasW = Next-Pot $W }
$CanvasH = Next-Pot $H
if ($CanvasW -lt $W) { $CanvasW = (Next-Pot $W) }
$canvasPx = New-Object 'int[]' ($CanvasW * $CanvasH)
for ($y = 0; $y -lt $CanvasH; $y++) {
  $sy = $y; if ($sy -ge $H) { $sy = $H - 1 }
  for ($x = 0; $x -lt $CanvasW; $x++) {
    $sx = $x; if ($sx -ge $W) { $sx = $W - 1 }
    $canvasPx[$y * $CanvasW + $x] = $cellPx[$sy * $W + $sx]
  }
}

$bytes = WriteTga32 $Dst $CanvasW $CanvasH $canvasPx
$fin.Dispose(); $half.Dispose(); $srcBmp.Dispose()

$colours = New-Object 'System.Collections.Generic.HashSet[int]'
$lumMin = 255; $lumMax = 0
for ($i = 0; $i -lt $cellPx.Length; $i++) {
  $v = $cellPx[$i]
  [void]$colours.Add(($v -band 0x00FFFFFF))
  $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
  $l = [int](0.299 * $r + 0.587 * $g + 0.114 * $b)
  if ($l -lt $lumMin) { $lumMin = $l }
  if ($l -gt $lumMax) { $lumMax = $l }
}
$md5c = [System.Security.Cryptography.MD5]::Create()
$md5 = ([System.BitConverter]::ToString($md5c.ComputeHash([System.IO.File]::ReadAllBytes($Dst)))).Replace('-','')

[pscustomobject]@{
  Dst       = Split-Path $Dst -Leaf
  Canvas    = "$CanvasW x $CanvasH"
  Cell      = "$W x $H"
  Bytes     = $bytes
  Colours   = $colours.Count
  LumRange  = "$lumMin-$lumMax"
  Md5       = $md5
} | Format-List
