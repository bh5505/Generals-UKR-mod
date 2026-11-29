# AD6-probe2.ps1 - precise region stats: art region corners (not padding), 48s, source dims
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i]))
    }
  }
  return $bmp
}
function LoadAny([string]$p) {
  if ($p -match '\.tga$') { return ReadTgaTopDown $p }
  return (New-Object System.Drawing.Bitmap($p))
}
function Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

function RegionCorners($bmp, [int]$ax, [int]$ay, [int]$size, [int]$patch) {
  $pts = @(
    @{ n = 'TL'; x = $ax; y = $ay },
    @{ n = 'TR'; x = ($ax + $size - $patch); y = $ay },
    @{ n = 'BL'; x = $ax; y = ($ay + $size - $patch) },
    @{ n = 'BR'; x = ($ax + $size - $patch); y = ($ay + $size - $patch) }
  )
  $lums = @()
  $out = @()
  foreach ($p in $pts) {
    $s = 0.0; $n = 0; $rs = 0.0; $gs = 0.0; $bs = 0.0
    for ($y = $p.y; $y -lt ($p.y + $patch); $y++) {
      for ($x = $p.x; $x -lt ($p.x + $patch); $x++) {
        $px = $bmp.GetPixel($x, $y)
        $s += (Lum $px); $rs += $px.R; $gs += $px.G; $bs += $px.B; $n++
      }
    }
    $L = $s / $n
    $lums += $L
    $out += ("   {0} lum={1,6:N2} rgb=({2:N0},{3:N0},{4:N0})" -f $p.n, $L, ($rs / $n), ($gs / $n), ($bs / $n))
  }
  $mn = ($lums | Measure-Object -Minimum).Minimum
  $mx = ($lums | Measure-Object -Maximum).Maximum
  $out += ("   corner avg={0:N2} spread={1:N2}" -f (($lums | Measure-Object -Average).Average), ($mx - $mn))
  return $out
}

$root = 'C:\Users\libby\Default Project'
$items = @(
  @{ f = 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga'; size = 192; ax = 0; ay = 0 },
  @{ f = 'mod\uk\Art\Textures\HromPortrait_192.tga'; size = 192; ax = 0; ay = 0 },
  @{ f = 'mod\uk\Art\Textures\MelnykPortrait_192.tga'; size = 192; ax = 0; ay = 0 },
  @{ f = 'mod\work\portraits\prev_zel_192.png'; size = 192; ax = 0; ay = 0 },
  @{ f = 'mod\uk\Art\Textures\ZelenskyPortrait.tga'; size = 48; ax = 0; ay = 0 },
  @{ f = 'mod\uk\Art\Textures\HromPortrait.tga'; size = 48; ax = 0; ay = 0 },
  @{ f = 'mod\uk\Art\Textures\MelnykPortrait.tga'; size = 48; ax = 0; ay = 0 },
  @{ f = 'mod\work\portraits\prev_ZelenskyPortrait_48.png'; size = 48; ax = 0; ay = 0 }
)
foreach ($it in $items) {
  $p = Join-Path $root $it.f
  if (-not (Test-Path $p)) { "MISSING $($it.f)"; continue }
  $bmp = LoadAny $p
  "$($it.f)  canvas=$($bmp.Width)x$($bmp.Height)  art=$($it.size)"
  # padding check: is the band outside the art region black?
  if ($bmp.Width -gt $it.size) {
    $bandMaxL = 0.0
    for ($y = 0; $y -lt $bmp.Height; $y += 3) {
      for ($x = $it.size; $x -lt $bmp.Width; $x += 3) {
        $L = Lum $bmp.GetPixel($x, $y); if ($L -gt $bandMaxL) { $bandMaxL = $L }
      }
    }
    $bandMaxB = 0.0
    for ($y = $it.size; $y -lt $bmp.Height; $y += 3) {
      for ($x = 0; $x -lt $it.size; $x += 3) {
        $L = Lum $bmp.GetPixel($x, $y); if ($L -gt $bandMaxB) { $bandMaxB = $L }
      }
    }
    "   pad-right band maxL={0:N1}   pad-bottom band maxL={1:N1}" -f $bandMaxL, $bandMaxB
  }
  (RegionCorners $bmp $it.ax $it.ay $it.size 16) | ForEach-Object { $_ }
  # centre region mean (the subject)
  $cs = 0.0; $cn = 0
  $c0 = [int]($it.size * 0.35); $c1 = [int]($it.size * 0.65)
  for ($y = $c0; $y -lt $c1; $y++) { for ($x = $c0; $x -lt $c1; $x++) { $cs += (Lum $bmp.GetPixel($x, $y)); $cn++ } }
  "   centre16 mean={0:N2}" -f ($cs / $cn)
  $bmp.Dispose()
  ''
}

"=== source photo dims ==="
$srcs = @('mod\artwork\portraits\zelensky_source.jpg', 'mod\work\round6\src\gen-zelenskyy.jpg')
foreach ($s in $srcs) {
  $p = Join-Path $root $s
  if (Test-Path $p) {
    $im = [System.Drawing.Image]::FromFile($p)
    "$s  $($im.Width)x$($im.Height)  bytes=$((Get-Item $p).Length)"
    $im.Dispose()
  } else { "MISSING $s" }
}
