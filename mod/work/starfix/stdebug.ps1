$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

# rebuild the same synthetic star the self-test makes, then dissect why it is missed
$sw=128;$sh=128
$pxa=New-Object 'int[]' ($sw*$sh)
$gold=([int]255 -shl 24)-bor(0xDD -shl 16)-bor(0xAE -shl 8)-bor 0x25
$bg=([int]255 -shl 24)-bor(0x22 -shl 16)-bor(0x3B -shl 8)-bor 0x63
for($i=0;$i -lt $pxa.Length;$i++){ $pxa[$i]=$bg }
$cx=64.0;$cy=64.0;$R=40.0;$r2=16.0
$pts=@()
for($k=0;$k -lt 10;$k++){
  $ang=-[Math]::PI/2 + $k*[Math]::PI/5
  $rr= if($k % 2 -eq 0){$R}else{$r2}
  $pts += @{X=$cx+$rr*[Math]::Cos($ang); Y=$cy+$rr*[Math]::Sin($ang)}
}
for($y=0;$y -lt $sh;$y++){ for($x=0;$x -lt $sw;$x++){
  $inside=$false;$j=$pts.Count-1
  for($i=0;$i -lt $pts.Count;$i++){
    $xi=$pts[$i].X;$yi=$pts[$i].Y;$xj=$pts[$j].X;$yj=$pts[$j].Y
    if((($yi -gt $y) -ne ($yj -gt $y)) -and ($x -lt ($xj-$xi)*($y-$yi)/($yj-$yi)+$xi)){ $inside = -not $inside }
    $j=$i
  }
  if($inside){ $pxa[$y*$sw+$x]=$gold }
}}
$tmp = Join-Path $ROOT 'mod\work\starfix\st.tga'
WriteTga32 $tmp $sw $sh $pxa | Out-Null

$img = ReadTga $tmp
$W=$img.W;$H=$img.H
$mask=New-Object 'bool[]' ($W*$H)
for($i=0;$i -lt $img.Px.Length;$i++){
  $p=$img.Px[$i];$r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  if(($r -gt 110)-and($g -gt 80)-and($b -lt 150)-and(($r-$b) -gt 50)-and($r -ge $g)){ $mask[$i]=$true }
}
$n=0;$sx=0.0;$sy=0.0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
for($y=0;$y -lt $H;$y++){for($x=0;$x -lt $W;$x++){ if($mask[$y*$W+$x]){ $n++;$sx+=$x;$sy+=$y
  if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y} } }}
$cx2=$sx/$n;$cy2=$sy/$n
$rw=$x1-$x0+1;$rh=$y1-$y0+1
Write-Output ("star: {0}px bbox {1}x{2} fill {3:N2} aspect {4:N2} centroid ({5:N2},{6:N2})" -f $n,$rw,$rh,($n/[double]($rw*$rh)),($rw/[double]$rh),$cx2,$cy2)

$maxR=[int][math]::Ceiling([math]::Sqrt($rw*$rw+$rh*$rh))+2
$NG=360
$rad=New-Object 'double[]' $NG
for($k=0;$k -lt $NG;$k++){
  $th=$k*[math]::PI/180.0;$hit=0
  for($r=$maxR;$r -ge 1;$r--){
    $x=[int][math]::Round($cx2+$r*[math]::Sin($th));$y=[int][math]::Round($cy2-$r*[math]::Cos($th))
    if($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H){continue}
    if($mask[$y*$W+$x]){$hit=$r;break}
  }
  $rad[$k]=$hit
}
$mx=($rad|Measure-Object -Maximum).Maximum;$mn=($rad|Measure-Object -Minimum).Minimum
Write-Output ("radial: max={0} min={1} ratio={2:N2}" -f $mx,$mn,($mx/$mn))
$thresh=$mn+0.55*($mx-$mn)
$peaks=@()
for($k=0;$k -lt $NG;$k++){
  $pm=$rad[($k-1+$NG)%$NG];$cm=$rad[$k];$nm=$rad[($k+1)%$NG]
  if($cm -ge $pm -and $cm -gt $nm -and $cm -gt $thresh){ $peaks += $k }
}
Write-Output ("peaks at deg: {0}  count={1}" -f ($peaks -join ','),$peaks.Count)

function RotCorr($arr,[int]$shift){
  $N=$arr.Count;$a=New-Object 'double[]' $N;$b=New-Object 'double[]' $N
  for($i=0;$i -lt $N;$i++){ $a[$i]=$arr[$i]; $b[$i]=$arr[($i+$shift)%$N] }
  $ma=0.0;$mb=0.0
  for($i=0;$i -lt $N;$i++){ $ma+=$a[$i];$mb+=$b[$i] }
  $ma/=$N;$mb/=$N
  $num=0.0;$da=0.0;$db=0.0
  for($i=0;$i -lt $N;$i++){ $x=$a[$i]-$ma;$y=$b[$i]-$mb;$num+=$x*$y;$da+=$x*$x;$db+=$y*$y }
  if($da -le 0 -or $db -le 0){ return 0.0 }
  return $num/[math]::Sqrt($da*$db)
}
Write-Output ("corr 72deg = {0:N3}" -f (RotCorr $rad 72))
Write-Output ("corr 144deg = {0:N3}" -f (RotCorr $rad 144))
