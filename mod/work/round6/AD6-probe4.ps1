# AD6-probe4.ps1 - is the shipped 48x48 the real photo or the round-6 generated face?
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

function Corners($bmp, [int]$size, [int]$patch) {
  $pts = @(@{n='TL';x=0;y=0},@{n='TR';x=($size-$patch);y=0},@{n='BL';x=0;y=($size-$patch)},@{n='BR';x=($size-$patch);y=($size-$patch)})
  $lums=@(); $o=@()
  foreach ($p in $pts) {
    $s=0.0;$n=0;$rs=0.0;$gs=0.0;$bs=0.0
    for ($y=$p.y; $y -lt ($p.y+$patch); $y++){ for($x=$p.x;$x -lt ($p.x+$patch);$x++){ $px=$bmp.GetPixel($x,$y); $s+=(Lum $px); $rs+=$px.R;$gs+=$px.G;$bs+=$px.B;$n++ } }
    $L=$s/$n; $lums+=$L
    $o += ("   {0} lum={1,6:N2} rgb=({2:N0},{3:N0},{4:N0})" -f $p.n,$L,($rs/$n),($gs/$n),($bs/$n))
  }
  $mn=($lums|Measure-Object -Minimum).Minimum; $mx=($lums|Measure-Object -Maximum).Maximum
  $o += ("   avg={0:N2} spread={1:N2}" -f (($lums|Measure-Object -Average).Average), ($mx-$mn))
  return $o
}

function FineGrid($bmp, [int]$size, [int]$g) {
  $o = @()
  for ($gy=0; $gy -lt $g; $gy++) {
    $line=''
    for ($gx=0; $gx -lt $g; $gx++) {
      $x0=[int]($gx*$size/$g); $x1=[int](($gx+1)*$size/$g)-1
      $y0=[int]($gy*$size/$g); $y1=[int](($gy+1)*$size/$g)-1
      if($x1 -lt $x0){$x1=$x0}; if($y1 -lt $y0){$y1=$y0}
      $s=0.0;$n=0
      for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){ $s+=(Lum $bmp.GetPixel($x,$y)); $n++ } }
      $line += '{0,4:N0}' -f ($s/$n)
    }
    $o += $line
  }
  return $o
}

$pairs = @(
  @{ a='mod\uk\Art\Textures\ZelenskyPortrait_48.tga'; b='mod\work\portraits\prev_ZelenskyPortrait_48.png'; label='SHIPPED 48 vs prev real-photo 48' },
  @{ a='mod\uk\Art\Textures\HromPortrait_48.tga'; b='mod\work\portraits\prev_HromPortrait_48.png'; label='SHIPPED Hrom48 vs prev hrom 48' },
  @{ a='mod\uk\Art\Textures\MelnykPortrait_48.tga'; b='mod\work\portraits\prev_MelnykPortrait_48.png'; label='SHIPPED Melnyk48 vs prev melnyk 48' }
)
foreach ($pr in $pairs) {
  "===== $($pr.label) ====="
  $pa = Join-Path $root $pr.a; $pb = Join-Path $root $pr.b
  $bmpA = ReadTgaTopDown $pa
  $bmpB = if ($pr.b -match '\.tga$') { ReadTgaTopDown $pb } else { New-Object System.Drawing.Bitmap($pb) }
  "  A canvas=$($bmpA.Width)x$($bmpA.Height)  B canvas=$($bmpB.Width)x$($bmpB.Height)"
  (Corners $bmpA 48 8) | ForEach-Object { "  A$_" }
  (Corners $bmpB 48 8) | ForEach-Object { "  B$_" }
  # coarse fingerprint: 8x8 mean luminance grid, max abs delta
  $ga = FineGrid $bmpA 48 8
  $gb = FineGrid $bmpB 48 8
  $maxd = 0.0; $sumd = 0.0; $cnt=0
  for ($i=0;$i -lt $ga.Count;$i++) {
    $va = $ga[$i] -split ' +' | Where-Object { $_ -ne '' }
    $vb = $gb[$i] -split ' +' | Where-Object { $_ -ne '' }
    for ($j=0;$j -lt $va.Count;$j++) {
      $d = [Math]::Abs([double]$va[$j] - [double]$vb[$j])
      $sumd += $d; $cnt++; if ($d -gt $maxd) { $maxd = $d }
    }
  }
  "  8x8 grid: meanAbsDelta={0:N2} maxAbsDelta={1:N2}" -f ($sumd/$cnt), $maxd
  if ($maxd -lt 3) { "  VERDICT: identical (same source photo)" } else { "  VERDICT: DIFFERENT" }
  $bmpA.Dispose(); $bmpB.Dispose()
  ''
}
