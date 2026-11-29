# AD7-face.ps1 - locate the head via YCbCr skin detection (robust, no ML needed).
# Prints a skin mask map + the skin centroid/bbox so the crop can be re-centred numerically.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$cab = Join-Path $root 'mod\work\round6\AD7-out'
New-Item -ItemType Directory -Force $cab | Out-Null

function LoadCrop([string]$p, [double]$bias, [int]$size) {
  $img = [System.Drawing.Image]::FromFile($p)
  $side = [Math]::Min($img.Width, $img.Height)
  $top = [int](($img.Height - $side) * $bias)
  $left = [int](($img.Width - $side) / 2)
  $sw = $size; $sh = $size
  $out = New-Object System.Drawing.Bitmap($sw, $sh)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $dst = New-Object System.Drawing.Rectangle(0, 0, $sw, $sh)
  $g.DrawImage($img, $dst, $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $img.Dispose()
  return $out
}

$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
foreach ($bias in @(0.0, 0.05, 0.10, 0.15)) {
  $bmp = LoadCrop $src $bias 192
  "=== crop bias {0:N2} : skin mask (1 char = 8x8 px) ===" -f $bias
  $sumX = 0.0; $sumY = 0.0; $n = 0
  $mnX = 999; $mxX = -1; $mnY = 999; $mxY = -1
  $grid = New-Object 'int[,]' 24,24
  for ($by = 0; $by -lt 24; $by++) {
    for ($bx = 0; $bx -lt 24; $bx++) {
      $cnt = 0
      for ($y = $by*8; $y -lt ($by*8+8); $y++) {
        for ($x = $bx*8; $x -lt ($bx*8+8); $x++) {
          $c = $bmp.GetPixel($x, $y)
          $Yl =  0.299*$c.R + 0.587*$c.G + 0.114*$c.B
          $Cb = -0.168736*$c.R - 0.331264*$c.G + 0.5*$c.B + 128.0
          $Cr =  0.5*$c.R - 0.418688*$c.G - 0.081312*$c.B + 128.0
          if ($Cb -ge 77 -and $Cb -le 130 -and $Cr -ge 133 -and $Cr -le 176 -and $Yl -ge 45) {
            $cnt++; $sumX += $x; $sumY += $y; $n++
            if ($x -lt $mnX) { $mnX = $x }
            if ($x -gt $mxX) { $mxX = $x }
            if ($y -lt $mnY) { $mnY = $y }
            if ($y -gt $mxY) { $mxY = $y }
          }
        }
      }
      $grid[$by,$bx] = $cnt
    }
  }
  for ($by = 0; $by -lt 24; $by++) {
    $line = ''
    for ($bx = 0; $bx -lt 24; $bx++) {
      $v = $grid[$by,$bx]
      $ch = ' '
      if ($v -ge 56) { $ch = '@' } elseif ($v -ge 40) { $ch = '#' } elseif ($v -ge 24) { $ch = '*' } elseif ($v -ge 12) { $ch = '+' } elseif ($v -ge 4) { $ch = '.' }
      $line += $ch
    }
    '{0,3} |{1}|' -f ($by*8), $line
  }
  if ($n -gt 0) {
    "  skin px={0} ({1:N2}%) bbox x{2}..{3} y{4}..{5} centroid=({6:N1},{7:N1})" -f `
      $n, (100.0*$n/36864.0), $mnX, $mxX, $mnY, $mxY, ($sumX/$n), ($sumY/$n)
    "  centre (95.5,95.5) -> offset ({0:N1},{1:N1})" -f (($sumX/$n)-95.5), (($sumY/$n)-95.5)
  } else {
    '  NO SKIN FOUND'
  }
  $bmp.Dispose()
  ''
}

