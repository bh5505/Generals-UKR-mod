# AD7-provenance.ps1 - is the shipped Zelenskyy 192 derived from the PHOTOGRAPH?
# Tests the actual claim: crop the source photo the same way, grade it the same way,
# and compare against the SHIPPED file. A derived file must match its own pipeline
# far better than it matches an independently generated face.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
  $div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18
  if($b[0] -ne 0){$off += [int]$b[0]}
  $rgb=New-Object byte[] ($w*$h*3)
  for($y=0;$y -lt $h;$y++){ $sy= if($top){$y}else{$h-1-$y}
    $srow=$off+$sy*$w*$div; $drow=$y*$w*3
    for($x=0;$x -lt $w;$x++){ $i=$srow+$x*$div
      $rgb[$drow+$x*3]=$b[$i+2]; $rgb[$drow+$x*3+1]=$b[$i+1]; $rgb[$drow+$x*3+2]=$b[$i] } }
  return [pscustomobject]@{W=$w;H=$h;RGB=$rgb}
}
function Tgl($t,$x,$y){ $i=($y*$t.W+$x)*3; return 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }

# a straight block-mean luminance fingerprint, 12x12, sampled inside the 192 art window
function FpTga($t,$size,$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){ for($gx=0;$gx -lt $g;$gx++){
    $s=0.0;$n=0
    $y0=[int][Math]::Floor($gy*$size/$g); $y1=[int][Math]::Floor(($gy+1)*$size/$g)
    $x0=[int][Math]::Floor($gx*$size/$g); $x1=[int][Math]::Floor(($gx+1)*$size/$g)
    for($y=$y0;$y -lt $y1;$y++){ for($x=$x0;$x -lt $x1;$x++){ $s += (Tgl $t $x $y); $n++ } }
    $v[$gy*$g+$gx]=$s/$n } }
  return ,$v
}
function FpBmp($bmp,$size,$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){ for($gx=0;$gx -lt $g;$gx++){
    $s=0.0;$n=0
    $y0=[int][Math]::Floor($gy*$size/$g); $y1=[int][Math]::Floor(($gy+1)*$size/$g)
    $x0=[int][Math]::Floor($gx*$size/$g); $x1=[int][Math]::Floor(($gx+1)*$size/$g)
    for($y=$y0;$y -lt $y1;$y++){ for($x=$x0;$x -lt $x1;$x++){ $c=$bmp.GetPixel($x,$y); $s += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n++ } }
    $v[$gy*$g+$gx]=$s/$n } }
  return ,$v
}
function Corr($a,$b){ $s=0.0; for($i=0;$i -lt $a.Count;$i++){ $s+=$a[$i]*$b[$i] }; return $s/$a.Count }
function Norm($v){
  $m=($v|Measure-Object -Average).Average
  $var=0.0; foreach($t in $v){ $var+=($t-$m)*($t-$m) }
  $sd=[Math]::Sqrt($var/$v.Count); if($sd -lt 1e-6){$sd=1e-6}
  $o=[double[]]::new($v.Count); for($i=0;$i -lt $v.Count;$i++){ $o[$i]=($v[$i]-$m)/$sd }
  return ,$o
}

$ship = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')

# candidate A: the source photograph, cropped the same way (bias 0.05), at 192, raw
$img=[System.Drawing.Image]::FromFile((Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'))
$side=[Math]::Min($img.Width,$img.Height)
$top=[int](($img.Height-$side)*0.05); $left=[int](($img.Width-$side)/2)
$sw=192;$sh=192
$raw=New-Object System.Drawing.Bitmap($sw,$sh)
$g=[System.Drawing.Graphics]::FromImage($raw)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$dst=New-Object System.Drawing.Rectangle(0,0,$sw,$sh)
$g.DrawImage($img,$dst,$left,$top,$side,$side,[System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()

# candidate B: the previous APPROVED photo plate (same crop, ungraded)
$prev=New-Object System.Drawing.Bitmap((Join-Path $root 'mod\work\portraits\prev_zel_192.png'))
# candidate C: the AI-generated face that was rejected as a source
$gen=New-Object System.Drawing.Bitmap((Join-Path $root 'mod\work\round6\out\zelenskyy.png'))

$G=12
$fpShip = FpTga $ship 192 $G
$fpRaw  = Norm (FpBmp $raw 192 $G)
$fpPrev = Norm (FpBmp $prev 192 $G)
$fpGen  = Norm (FpBmp $gen 192 $G)

'=== PROVENANCE (aligned, same crop, same fingerprint) ==='
'   correlation against the SHIPPED ZelenskyPortrait_192.tga'
'     vs source photo, same crop          r = {0,6:N3}' -f (Corr $fpShip $fpRaw)
'     vs approved photo plate prev_zel_192 r = {0,6:N3}' -f (Corr $fpShip $fpPrev)
'     vs AI-GENERATED zelenskyy.png        r = {0,6:N3}' -f (Corr $fpShip $fpGen)
''
'   the generated face and the photo are themselves compared:'
'     photo vs generated                   r = {0,6:N3}   (how alike two different faces are here)' -f (Corr $fpRaw $fpGen)
''

# The decisive test: MEAN ABSOLUTE LUMINANCE DIFFERENCE, which the ruling itself used.
# A grade cannot move an image by 40 luma; a different face can.
function MeanAbsLum($a,$b,$size,$g){
  # resample both to a g x g grid of block means, then mean |difference|
  $va = FpTga $a $size $g
  if($b -is [System.Drawing.Bitmap]) { $vb = FpBmp $b $size $g } else { $vb = FpTga $b $size $g }
  $s=0.0; for($i=0;$i -lt $va.Count;$i++){ $s += [Math]::Abs($va[$i]-$vb[$i]) }
  return $s/$va.Count
}
'=== MEAN ABSOLUTE LUMINANCE DIFFERENCE (the metric the ruling used) ==='
'     shipped vs source photo, same crop   |dL| = {0,6:N1}' -f (MeanAbsLum $ship $raw 192 24)
'     shipped vs approved photo plate      |dL| = {0,6:N1}' -f (MeanAbsLum $ship $prev 192 24)
'     shipped vs AI-GENERATED face         |dL| = {0,6:N1}' -f (MeanAbsLum $ship $gen 192 24)
''
'   the rejected build measured 2.4 vs the AI render and 47.3 vs the photo.'
'   A pass means: shipped-vs-photo is SMALL and shipped-vs-generated is LARGE.'
$raw.Dispose(); $prev.Dispose(); $gen.Dispose()
