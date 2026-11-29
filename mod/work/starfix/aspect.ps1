$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function Corr($a,$b){
  $n=$a.Count;$ma=0.0;$mb=0.0
  for($i=0;$i -lt $n;$i++){ $ma+=$a[$i];$mb+=$b[$i] }
  $ma/=$n;$mb/=$n
  $num=0.0;$da=0.0;$db=0.0
  for($i=0;$i -lt $n;$i++){ $x=$a[$i]-$ma;$y=$b[$i]-$mb;$num+=$x*$y;$da+=$x*$x;$db+=$y*$y }
  if($da -le 0 -or $db -le 0){ return 0.0 }
  return $num/[math]::Sqrt($da*$db)
}

# ideal star packed into the unit square, ASPECT PRESERVED (width 1.902R, height 1.809R)
function IdealStarAspect([int]$N){
  $g=New-Object 'double[]' ($N*$N)
  $R=1.0
  $w=2*$R*[math]::Sin(72*[math]::PI/180)   # 1.9021
  $h=$R*(1+[math]::Cos(36*[math]::PI/180)) # 1.8090
  # scale so the WIDTH fills the grid; height then occupies h/w of it, centred
  $sc=($N-1)/$w
  $cx=($N-1)/2.0
  $cy=($N-1)/2.0
  $inner=$R*[math]::Sin(18*[math]::PI/180)/[math]::Sin(126*[math]::PI/180)
  $vx=New-Object 'double[]' 10; $vy=New-Object 'double[]' 10
  for($k=0;$k -lt 10;$k++){
    $ang=-[math]::PI/2 + $k*[math]::PI/5
    $rr= if($k % 2 -eq 0){$R}else{$inner}
    $vx[$k]=$cx+$rr*[math]::Cos($ang)*$sc
    $vy[$k]=$cy+$rr*[math]::Sin($ang)*$sc
  }
  for($y=0;$y -lt $N;$y++){ for($x=0;$x -lt $N;$x++){
    $in=$false;$j=9
    for($i=0;$i -lt 10;$i++){
      if((($vy[$i] -gt $y) -ne ($vy[$j] -gt $y)) -and ($x -lt ($vx[$j]-$vx[$i])*($y-$vy[$i])/($vy[$j]-$vy[$i])+$vx[$i])){ $in = -not $in }
      $j=$i
    }
    if($in){ $g[$y*$N+$x]=1.0 }
  }}
  return @{G=$g;W=$w;H=$h}
}

$N=48
$tpl=IdealStarAspect $N
$cnt=0; for($i=0;$i -lt $tpl.G.Length;$i++){ if($tpl.G[$i] -gt 0.5){$cnt++} }
Write-Output ("aspect-preserving ideal star: {0} cells filled, aspect {1:N3}" -f $cnt,($tpl.W/$tpl.H))
for($y=0;$y -lt $N;$y++){
  $s=''
  for($x=0;$x -lt $N;$x++){ $s += if($tpl.G[$y*$N+$x] -gt 0.5){'#'}else{'.'} }
  Write-Output $s
}
