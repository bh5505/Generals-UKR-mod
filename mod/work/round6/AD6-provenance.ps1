# AD6-provenance.ps1 - face-region provenance only (vignette cannot reach the face)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) { $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Fp($bmp,[int]$x0,[int]$y0,[int]$size,[int]$g){
  $v=[double[]]::new($g*$g)
  for($gy=0;$gy -lt $g;$gy++){for($gx=0;$gx -lt $g;$gx++){
    $ax=[int][Math]::Floor($x0+$gx*$size/$g);$bx=[int][Math]::Floor($x0+($gx+1)*$size/$g)-1
    $ay=[int][Math]::Floor($y0+$gy*$size/$g);$by=[int][Math]::Floor($y0+($gy+1)*$size/$g)-1
    if($bx -lt $ax){$bx=$ax};if($by -lt $ay){$by=$ay}
    $s=0.0;$n=0
    for($y=$ay;$y -le $by;$y++){for($x=$ax;$x -le $bx;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
    $v[$gy*$g+$gx]=$s/$n}}
  $mean=($v|Measure-Object -Average).Average
  $var=0.0;foreach($t in $v){$var+=($t-$mean)*($t-$mean)}
  $sd=[Math]::Sqrt($var/$v.Count);if($sd -lt 1e-6){$sd=1e-6}
  for($i=0;$i -lt $v.Count;$i++){$v[$i]=($v[$i]-$mean)/$sd}
  return ,$v
}
function Corr($a,$b){$s=0.0;for($i=0;$i -lt $a.Count;$i++){$s+=$a[$i]*$b[$i]};return $s/$a.Count}

$photo  = LoadAny (Join-Path $root 'mod\work\portraits\prev_zel_192.png')
$klanky = LoadAny (Join-Path $root 'mod\work\round6\out\zelenskyy.png')
$new    = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
$backupR6 = LoadAny (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga')

# face box: skin centroid was (113,64) in 192 space; head spans roughly x 60..165, y 12..120
'face-region provenance (box x 60..165, y 12..120 in 192 space) - the vignette does not reach here'
"{0,-34} {1,8}" -f 'comparison','r'
"{0,-34} {1,8:N3}" -f 'NEW vs REAL photograph', (Corr (Fp $new 60 12 105 14) (Fp $photo 60 12 105 14))
"{0,-34} {1,8:N3}" -f 'NEW vs GENERATED face',   (Corr (Fp $new 60 12 105 14) (Fp $klanky 60 12 105 14))
"{0,-34} {1,8:N3}" -f 'PRE-PHOTO (generated) vs photo', (Corr (Fp $backupR6 60 12 105 14) (Fp $photo 60 12 105 14))
"{0,-34} {1,8:N3}" -f 'PRE-PHOTO vs generated face',    (Corr (Fp $backupR6 60 12 105 14) (Fp $klanky 60 12 105 14))
''
"latest photo-crop to compare against: prev_zel_192.png at crop bias 0.00 (approved framing)"
$new48 = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')
"{0,-34} {1,8:N3}" -f 'NEW 48 vs NEW 192 (face box)', (Corr (Fp $new48 15 3 26 14) (Fp $new 60 12 105 14))
$photo.Dispose();$klanky.Dispose();$new.Dispose();$backupR6.Dispose();$new48.Dispose()
