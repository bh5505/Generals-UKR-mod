# AD7-subject.ps1 - find the head/shoulders geometrically (no eyes on image).
# Two channels: luminance map and saturation map, at 1 char per 8x8 block of the 192 crop.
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
function BmpSubject([string]$p){
  $img=[System.Drawing.Image]::FromFile($p)
  $side=[Math]::Min($img.Width,$img.Height)
  $top=[int](($img.Height-$side)*0.05); $left=[int](($img.Width-$side)/2)
  $out=New-Object System.Drawing.Bitmap(192,192)
  $g=[System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($img,(New-Object System.Drawing.Rectangle(0,0,192,192)),$left,$top,$side,$side,[System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $img.Dispose(); return $out
}

$bmp = BmpSubject (Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg')
$rampL = ' .:-=+*#%@'
'=== LUMINANCE 24x24 blocks (1 char = 8x8 px of the 192 crop) ==='
$blockL = New-Object 'double[,]' 24,24
$blockS = New-Object 'double[,]' 24,24
for($by=0;$by -lt 24;$by++){
  for($bx=0;$bx -lt 24;$bx++){
    $sl=0.0;$ss=0.0;$n=0
    for($y=$by*8;$y -lt ($by*8+8);$y++){ for($x=$bx*8;$x -lt ($bx*8+8);$x++){
      $c=$bmp.GetPixel($x,$y)
      $mx=[Math]::Max($c.R,[Math]::Max($c.G,$c.B)); $mn=[Math]::Min($c.R,[Math]::Min($c.G,$c.B))
      $sat= if($mx -gt 0){ 255.0*($mx-$mn)/$mx } else { 0.0 }
      $sl += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $ss += $sat; $n++ } }
    $blockL[$by,$bx]=$sl/$n; $blockS[$by,$bx]=$ss/$n
  }
}
for($by=0;$by -lt 24;$by++){
  $line=''
  for($bx=0;$bx -lt 24;$bx++){
    $v=$blockL[$by,$bx]
    $idx=[int][Math]::Floor($v/255.0*($rampL.Length-1))
    if($idx -lt 0){$idx=0}; if($idx -ge $rampL.Length){$idx=$rampL.Length-1}
    $line += $rampL[$idx] }
  '{0,2} |{1}|' -f ($by*8), $line
}
''
'=== SATURATION 24x24 (skin/foliage = high, neutral concrete/wall = low). # = sat>60 ==='
for($by=0;$by -lt 24;$by++){
  $line=''
  for($bx=0;$bx -lt 24;$bx++){
    $v=$blockS[$by,$bx]
    $ch = if($v -ge 90){'@'} elseif($v -ge 75){'#'} elseif($v -ge 60){'*'} elseif($v -ge 45){'+'} elseif($v -ge 30){'-'} elseif($v -ge 18){':'} elseif($v -ge 9){'.'} else {' '}
    $line += $ch }
  '{0,2} |{1}|' -f ($by*8), $line
}
''
'=== saturation column profile / row profile (mean sat per block line) ==='
$line='col: '
for($bx=0;$bx -lt 24;$bx++){ $s=0.0; for($by=0;$by -lt 24;$by++){$s+=$blockS[$by,$bx]}; $line += ('{0,4}' -f [int]($s/24)) }
$line
$line='row: '
for($by=0;$by -lt 24;$by++){ $s=0.0; for($bx=0;$bx -lt 24;$bx++){$s+=$blockS[$by,$bx]}; $line += ('{0,4}' -f [int]($s/24)) }
$line
$bmp.Dispose()
