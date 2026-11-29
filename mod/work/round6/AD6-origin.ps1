# AD6-origin.ps1 - what does Coords Left:0 Top:0 Right:192 Bottom:192 actually show on a 256 canvas?
# Test: is the 256x256 canvas (a) the 192 art stretched with the coords cropping the top-left 192,
# or (b) the 192 art at 0,0 with a padded band?
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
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
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Fp($bmp, [int]$x0, [int]$y0, [int]$size, [int]$g) {
  $v = [double[]]::new($g*$g)
  for ($gy=0; $gy -lt $g; $gy++) { for ($gx=0; $gx -lt $g; $gx++) {
      $ax=[int][Math]::Floor($x0 + $gx*$size/$g); $bx=[int][Math]::Floor($x0 + ($gx+1)*$size/$g)-1
      $ay=[int][Math]::Floor($y0 + $gy*$size/$g); $by=[int][Math]::Floor($y0 + ($gy+1)*$size/$g)-1
      if ($bx -lt $ax) { $bx = $ax }; if ($by -lt $ay) { $by = $ay }
      $s=0.0;$n=0
      for($y=$ay;$y -le $by;$y++){for($x=$ax;$x -le $bx;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $v[$gy*$g+$gx] = $s/$n } }
  $mean = ($v | Measure-Object -Average).Average
  $var = 0.0; foreach ($t in $v) { $var += ($t-$mean)*($t-$mean) }
  $sd = [Math]::Sqrt($var/$v.Count); if ($sd -lt 1e-6) { $sd = 1e-6 }
  for ($i=0;$i -lt $v.Count;$i++) { $v[$i] = ($v[$i]-$mean)/$sd }
  return ,$v
}
function Corr($a,$b){ $s=0.0; for($i=0;$i -lt $a.Count;$i++){$s+=$a[$i]*$b[$i]}; return $s/$a.Count }

$src = New-Object System.Drawing.Bitmap((Join-Path $root 'mod\work\round6\out\zelenskyy.png'))
$fpFull = Fp $src 0 0 192 16

$tex = ReadTgaTopDown (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
"{0,-46} {1,8}" -f 'region of the 256 canvas vs the full 192 source','r'
$fpTL = Fp $tex 0 0 192 16
"  top-left 192x192                              {0,8:N3}" -f (Corr $fpTL $fpFull)
$fpWhole = Fp $tex 0 0 256 16
"  whole 256x256 (stretched)                      {0,8:N3}" -f (Corr $fpWhole $fpFull)
# also check a scaled 192->256 resample of the source for the stretch hypothesis
$up = New-Object System.Drawing.Bitmap(256,256)
$gg = [System.Drawing.Graphics]::FromImage($up)
$gg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$gg.DrawImage($src, (New-Object System.Drawing.Rectangle(0,0,256,256)))
$gg.Dispose()
$fpUp = Fp $up 0 0 256 16
"  stretched 192->256 of the source, whole         {0,8:N3}" -f (Corr $fpUp $fpWhole)

""
"pixel-exact check (is the canvas a pure resample?)"
$maxd = 0.0; $sum=0.0; $n=0
for ($y=0;$y -lt 256;$y++){ for($x=0;$x -lt 256;$x++){
  $a = Lum $tex.GetPixel($x,$y); $b = Lum $up.GetPixel($x,$y)
  $d = [Math]::Abs($a-$b); $sum+=$d; $n++; if ($d -gt $maxd) { $maxd = $d } } }
"  256 canvas vs stretched-source: meanAbsDelta={0:N3} maxAbsDelta={1:N1}" -f ($sum/$n), $maxd
$src.Dispose(); $tex.Dispose(); $up.Dispose()
