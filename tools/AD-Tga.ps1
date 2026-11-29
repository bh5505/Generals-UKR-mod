# AD-Tga.ps1 - correct TGA reader for this project. Dot-source it; do not copy-paste readers.
#
# THE TRAP (cost 30 minutes today): the UI sheets are NOT the same convention as the livery TGAs.
#   Art\Textures\ukr_ui_*.tga : 32bpp desc 0x20 (TOP-DOWN)  -- 3 sheets
#   Art\Textures\ukr_ui_cameos.tga : 24bpp desc 0x20 (TOP-DOWN) -- note 24, not 32!
#   Art\Textures\ukr_port_*.tga    : 32bpp desc 0x08 (bottom-up)
#   ZelenskyPortrait*.tga          : 32bpp desc 0x08 (bottom-up)
# A reader that assumes "32bpp bottom-up" returns flipped rows for the sci60/portraits sheets and
# reads 33% too far into 24bpp pixel data. Both mistakes look like "the sheet is black".
#
# Read-Tga returns a Bitmap in TOP-DOWN image order regardless of the file's origin bit.

function Read-Tga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = [int]$b[0]
  $cmapType = [int]$b[1]
  $imgType = [int]$b[2]
  $cmapLen = [int]$b[5] -bor ([int]$b[6] -shl 8)
  $cmapDepth = [int]$b[7]
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]
  $desc = [int]$b[17]
  $topDown = (($desc -shr 5) -band 1) -eq 1

  if ($imgType -ne 2) { throw ("Read-Tga only handles uncompressed truecolour (type 2); got type $imgType in $path") }
  if ($bpp -ne 32 -and $bpp -ne 24) { throw ("Read-Tga only handles 24/32 bpp; got $bpp in $path") }

  $dataOff = 18 + $idLen
  if ($cmapType -ne 0) { $dataOff += [int][Math]::Ceiling($cmapLen * $cmapDepth / 8.0) }
  $stride = [int]($bpp / 8)

  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $buf = New-Object byte[] ($data.Stride * $h)
    for ($y = 0; $y -lt $h; $y++) {
      # image row y (top-down). file row = y if topDown, else h-1-y
      $fileRow = if ($topDown) { $y } else { $h - 1 - $y }
      $srcBase = $dataOff + $fileRow * $w * $stride
      $dstBase = $y * $data.Stride
      if ($stride -eq 4) {
        for ($x = 0; $x -lt $w; $x++) {
          $s = $srcBase + $x * 4
          $d = $dstBase + $x * 4
          $buf[$d] = $b[$s]; $buf[$d + 1] = $b[$s + 1]; $buf[$d + 2] = $b[$s + 2]; $buf[$d + 3] = $b[$s + 3]
        }
      } else {
        for ($x = 0; $x -lt $w; $x++) {
          $s = $srcBase + $x * 3
          $d = $dstBase + $x * 4
          $buf[$d] = $b[$s]; $buf[$d + 1] = $b[$s + 1]; $buf[$d + 2] = $b[$s + 2]; $buf[$d + 3] = 255
        }
      }
    }
    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $buf.Length)
  } finally {
    $bmp.UnlockBits($data)
  }
  return $bmp
}

function Write-Tga32([System.Drawing.Bitmap]$bmp, [string]$path, [switch]$TopDown) {
  $w = $bmp.Width; $h = $bmp.Height
  $desc = if ($TopDown) { 0x20 } else { 0x08 }
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
  $hdr[16] = 32; $hdr[17] = [byte]$desc
  $out = New-Object System.Collections.Generic.List[byte]
  $out.AddRange($hdr)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = if ($TopDown) { $fy } else { $h - 1 - $fy }
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $ty)
      $out.Add([byte]$c.B); $out.Add([byte]$c.G); $out.Add([byte]$c.R); $out.Add([byte]$c.A)
    }
  }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
  return $out.Count
}
