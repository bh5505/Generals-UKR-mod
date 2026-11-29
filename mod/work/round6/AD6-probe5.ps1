# AD6-probe5.ps1 - provenance of the LIVE 48x48 general portraits (built 02:53)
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
function Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }
$root = 'C:\Users\libby\Default Project'

# fingerprint: 8x8 mean-lum grid of the 48x48 top-left region
function Grid($bmp, [int]$size) {
  $r = @()
  for ($gy=0; $gy -lt 8; $gy++) {
    for ($gx=0; $gx -lt 8; $gx++) {
      $x0=[int]($gx*$size/8); $x1=[int](($gx+1)*$size/8)-1
      $y0=[int]($gy*$size/8); $y1=[int](($gy+1)*$size/8)-1
      $s=0.0;$n=0
      for($y=$y0;$y -le $y1;$y++){for($x=$x0;$x -le $x1;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $r += ($s/$n)
    }
  }
  return ,$r
}
function DownsampleTo48($bmp) {
  $d = New-Object System.Drawing.Bitmap(48,48)
  $g = [System.Drawing.Graphics]::FromImage($d)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0,0,48,48)))
  $g.Dispose()
  return $d
}

$cands = @(
  @{ n='LIVE Zel_48';        p='mod\uk\Art\Textures\ZelenskyPortrait_48.tga' },
  @{ n='LIVE Hrom_48';       p='mod\uk\Art\Textures\HromPortrait_48.tga' },
  @{ n='LIVE Melnyk_48';     p='mod\uk\Art\Textures\MelnykPortrait_48.tga' },
  @{ n='R6 gen zel 192';     p='mod\work\round6\out\zelenskyy.png' },
  @{ n='R6 gen hrom 192';    p='mod\work\round6\out\hrom.png' },
  @{ n='R6 gen melnyk 192';  p='mod\work\round6\out\melnyk.png' },
  @{ n='REAL zel prev192';   p='mod\work\portraits\prev_zel_192.png' },
  @{ n='REAL zel src';       p='mod\artwork\portraits\zelensky_source.jpg' }
)
foreach ($c in $cands) {
  $p = Join-Path $root $c.p
  if (-not (Test-Path $p)) { "MISSING $($c.n)"; continue }
  if ($c.p -match '\.tga$') { $b = ReadTgaTopDown $p } else { $b = New-Object System.Drawing.Bitmap($p) }
  $d48 = DownsampleTo48 $b
  $script:fp = Grid $d48 48
  # corner background of the 48
  $cs=0.0;$cn=0
  foreach ($pt in @(@(0,0),@(40,0),@(0,40),@(40,40))) {
    for ($y=$pt[1];$y -lt ($pt[1]+8);$y++){for($x=$pt[0];$x -lt ($pt[0]+8);$x++){$cs+=(Lum $d48.GetPixel($x,$y));$cn++}}
  }
  "{0,-18} canvas={1,4}x{2,-4} bg48avg={3,6:N2}" -f $c.n, $b.Width, $b.Height, ($cs/$cn)
  $d48.Dispose(); $b.Dispose()
}

""
"=== pairwise distance between 8x8 fingerprints of the 48-normalised images ==="
$fps = @{}
foreach ($c in $cands) {
  $p = Join-Path $root $c.p
  if (-not (Test-Path $p)) { continue }
  if ($c.p -match '\.tga$') { $b = ReadTgaTopDown $p } else { $b = New-Object System.Drawing.Bitmap($p) }
  $d48 = DownsampleTo48 $b
  $fps[$c.n] = Grid $d48 48
  $d48.Dispose(); $b.Dispose()
}
$names = @($fps.Keys)
foreach ($a in $names) {
  foreach ($bb in $names) {
    if ($a -ge $bb) { continue }
    $va = $fps[$a]; $vb = $fps[$bb]
    $s=0.0; $mx=0.0
    for ($i=0;$i -lt $va.Count;$i++) { $d=[Math]::Abs($va[$i]-$vb[$i]); $s+=$d; if($d -gt $mx){$mx=$d} }
    $mean = $s/$va.Count
    $tag = if ($mean -lt 8) { '<-- SAME SOURCE' } else { '' }
    "{0,-18} vs {1,-18} mean={2,6:N2} max={3,6:N1} {4}" -f $a, $bb, $mean, $mx, $tag
  }
}
