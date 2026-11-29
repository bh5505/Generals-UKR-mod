# AD6-probe.ps1 - measure TGA headers + background corners of the generals set
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaInfo([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  return @{ W = $w; H = $h; Bpp = [int]$b[16]; Desc = [int]$b[17]; Len = $b.Length }
}

function LoadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y      # file is bottom-up
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $c = [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i])
      $bmp.SetPixel($x, $y, $c)
    }
  }
  return $bmp
}

function Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

$files = @(
  'mod\uk\Art\Textures\ZelenskyPortrait_192.tga',
  'mod\uk\Art\Textures\HromPortrait_192.tga',
  'mod\uk\Art\Textures\MelnykPortrait_192.tga',
  'mod\work\portraits\prev_zel_192.png'
)

foreach ($f in $files) {
  $full = Join-Path 'C:\Users\libby\Default Project' $f
  if (-not (Test-Path $full)) { "MISSING $f"; continue }
  if ($f -match '\.tga$') {
    $info = ReadTgaInfo $full
    $bmp = LoadTgaTopDown $full
    "$f  W=$($info.W) H=$($info.H) bpp=$($info.Bpp) desc=0x$('{0:X2}' -f $info.Desc) bytes=$($info.Len)"
  } else {
    $bmp = New-Object System.Drawing.Bitmap($full)
    "$f  W=$($bmp.Width) H=$($bmp.Height) (PNG)"
  }
  $w = $bmp.Width; $h = $bmp.Height
  # 24x24 corner patches
  $patch = 24
  $corners = @(
    @{ n = 'TL'; x0 = 0; y0 = 0 },
    @{ n = 'TR'; x0 = ($w - $patch); y0 = 0 },
    @{ n = 'BL'; x0 = 0; y0 = ($h - $patch) },
    @{ n = 'BR'; x0 = ($w - $patch); y0 = ($h - $patch) }
  )
  $lums = @()
  foreach ($c in $corners) {
    $sum = 0.0; $n = 0; $rs = 0.0; $gs = 0.0; $bs = 0.0
    for ($y = $c.y0; $y -lt ($c.y0 + $patch); $y++) {
      for ($x = $c.x0; $x -lt ($c.x0 + $patch); $x++) {
        $px = $bmp.GetPixel($x, $y)
        $sum += (Lum $px); $rs += $px.R; $gs += $px.G; $bs += $px.B; $n++
      }
    }
    $L = $sum / $n
    $lums += $L
    "   $($c.n) lum={0,6:N2}  rgb=({1:N0},{2:N0},{3:N0})" -f $L, ($rs / $n), ($gs / $n), ($bs / $n)
  }
  $mn = ($lums | Measure-Object -Minimum).Minimum
  $mx = ($lums | Measure-Object -Maximum).Maximum
  "   corner avg={0:N2} spread={1:N2}" -f ((($lums | Measure-Object -Average).Average)), ($mx - $mn)
  # whole-image stats
  $tot = 0.0; $cnt = 0; $mnl = 255.0; $mxl = 0.0
  for ($y = 0; $y -lt $h; $y += 2) {
    for ($x = 0; $x -lt $w; $x += 2) {
      $L = Lum $bmp.GetPixel($x, $y)
      $tot += $L; $cnt++
      if ($L -lt $mnl) { $mnl = $L }
      if ($L -gt $mxl) { $mxl = $L }
    }
  }
  "   whole mean={0:N2} min={1:N1} max={2:N1}" -f ($tot / $cnt), $mnl, $mxl
  $bmp.Dispose()
  ''
}
