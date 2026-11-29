# AD7-provenance2.ps1 - is the shipped Zelenskyy derived from the PHOTOGRAPH?
#
# The reference for "the AI plate" is mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga,
# whose MD5 (F98CF7BA...) is the value reported for the generated 192 in the round-6 report.
# That is a 256-canvas / 192-art plate, so it compares apples-to-apples with what I shipped.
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

# block-mean luminance grid over a named rect of any TGA
function Grid($t,$x0,$y0,$size,$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){ for($gx=0;$gx -lt $g;$gx++){
    $s=0.0;$n=0
    $ya=$y0+[int][Math]::Floor($gy*$size/$g); $yb=$y0+[int][Math]::Floor(($gy+1)*$size/$g)
    $xa=$x0+[int][Math]::Floor($gx*$size/$g); $xb=$x0+[int][Math]::Floor(($gx+1)*$size/$g)
    for($y=$ya;$y -lt $yb;$y++){ for($x=$xa;$x -lt $xb;$x++){ $s += (Tgl $t $x $y); $n++ } }
    $v[$gy*$g+$gx]=$s/$n } }
  return ,$v
}
function GridBmp($bmp,$size,$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){ for($gx=0;$gx -lt $g;$gx++){
    $s=0.0;$n=0
    $ya=[int][Math]::Floor($gy*$size/$g); $yb=[int][Math]::Floor(($gy+1)*$size/$g)
    $xa=[int][Math]::Floor($gx*$size/$g); $xb=[int][Math]::Floor(($gx+1)*$size/$g)
    for($y=$ya;$y -lt $yb;$y++){ for($x=$xa;$x -lt $xb;$x++){ $c=$bmp.GetPixel($x,$y); $s += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n++ } }
    $v[$gy*$g+$gx]=$s/$n } }
  return ,$v
}
# normalised cross-correlation: invariant to any affine luminance change (i.e. to a grade)
function Ncc($a,$b){
  $ma=($a|Measure-Object -Average).Average; $mb=($b|Measure-Object -Average).Average
  $sa=0.0;$sb=0.0;$sab=0.0
  for($i=0;$i -lt $a.Count;$i++){ $da=$a[$i]-$ma; $db=$b[$i]-$mb; $sa+=$da*$da; $sb+=$db*$db; $sab+=$da*$db }
  if($sa -lt 1e-9 -or $sb -lt 1e-9){ return 0.0 }
  return $sab / [Math]::Sqrt($sa*$sb)
}
function Mad($a,$b){ $s=0.0; for($i=0;$i -lt $a.Count;$i++){ $s += [Math]::Abs($a[$i]-$b[$i]) }; return $s/$a.Count }

$ship  = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
$aiPl  = ReadTgaTop (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga')

# the source photograph, cropped exactly as the tool crops it (bias 0.05)
$img=[System.Drawing.Image]::FromFile((Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'))
$side=[Math]::Min($img.Width,$img.Height)
$top=[int](($img.Height-$side)*0.05); $left=[int](($img.Width-$side)/2)
$sw=192;$sh=192
$photo=New-Object System.Drawing.Bitmap($sw,$sh)
$g=[System.Drawing.Graphics]::FromImage($photo)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$dst=New-Object System.Drawing.Rectangle(0,0,$sw,$sh)
$g.DrawImage($img,$dst,$left,$top,$side,$side,[System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()

$G=16
$gShip  = Grid $ship 0 0 192 $G
$gAI    = Grid $aiPl 0 0 192 $G
$gPhoto = GridBmp $photo 192 $G

'=== WHOLE-PLATE (192x192 art window, 16x16 block grid) ==='
'   normalised cross-correlation (grade-invariant):'
'     shipped vs SOURCE PHOTO        NCC = {0,7:N3}' -f (Ncc $gShip $gPhoto)
'     shipped vs AI PLATE (PRE-PHOTO) NCC = {0,7:N3}' -f (Ncc $gShip $gAI)
'     photo   vs AI PLATE (baseline)  NCC = {0,7:N3}' -f (Ncc $gPhoto $gAI)
''
'   mean absolute luminance difference:'
'     shipped vs SOURCE PHOTO         |dL| = {0,6:N1}' -f (Mad $gShip $gPhoto)
'     shipped vs AI PLATE             |dL| = {0,6:N1}' -f (Mad $gShip $gAI)
''
'=== FACE-ONLY (the region the mask leaves at exactly 1.0, so the grade is just a curve) ==='
'   rows 38..150, cols 46..150 of the 192 plate, 12x12 grid'
$fx=46; $fy=38; $fs=104
$gfShip  = Grid $ship $fx $fy $fs 12
$gfAI    = Grid $aiPl $fx $fy $fs 12
$gp=[double[]]::new(144)
for($gy=0;$gy -lt 12;$gy++){ for($gx=0;$gx -lt 12;$gx++){
  $s=0.0;$n=0
  $ya=$fy+[int][Math]::Floor($gy*$fs/12); $yb=$fy+[int][Math]::Floor(($gy+1)*$fs/12)
  $xa=$fx+[int][Math]::Floor($gx*$fs/12); $xb=$fx+[int][Math]::Floor(($gx+1)*$fs/12)
  for($y=$ya;$y -lt $yb;$y++){ for($x=$xa;$x -lt $xb;$x++){ $c=$photo.GetPixel($x,$y); $s += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n++ } }
  $gp[$gy*12+$gx]=$s/$n } }
'     shipped face vs PHOTO face        NCC = {0,7:N3}' -f (Ncc $gfShip $gp)
'     shipped face vs AI face           NCC = {0,7:N3}' -f (Ncc $gfShip $gfAI)
'     photo   face vs AI face (baseline) NCC = {0,7:N3}' -f (Ncc $gp $gfAI)
''
$verdict = 'INCONCLUSIVE'
if ((Ncc $gShip $gPhoto) -gt (Ncc $gShip $gAI) + 0.15) { $verdict = 'PASS - shipped plate follows the photograph' }
elseif ((Ncc $gShip $gAI) -gt (Ncc $gShip $gPhoto)) { $verdict = 'FAIL - shipped plate follows the AI render' }
'VERDICT: ' + $verdict
$photo.Dispose()
