# dbg_harm.ps1 - verify the DFT machinery on a synthetic star before trusting it.
$ErrorActionPreference='Stop'
$N=180
$sw=40;$sh=40
$m=New-Object 'bool[]' ($sw*$sh)
for($y=0;$y -lt $sh;$y++){ for($x=0;$x -lt $sw;$x++){
  $dx=$x-20.0;$dy=$y-20.0
  $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
  $th=[Math]::Atan2($dy,$dx)
  $rr=11.0+5.0*[Math]::Cos(5.0*$th)
  if($r -le $rr){ $m[$y*$sw+$x]=$true }
}}
# centroid
$cx=0.0;$cy=0.0;$n=0
for($y=0;$y -lt $sh;$y++){for($x=0;$x -lt $sw;$x++){ if($m[$y*$sw+$x]){$cx+=$x;$cy+=$y;$n++} }}
$cx=$cx/$n;$cy=$cy/$n
"centroid $([Math]::Round($cx,2)),$([Math]::Round($cy,2))  n=$n"

$prof=New-Object 'double[]' $N
$maxR=60.0
for($i=0;$i -lt $N;$i++){
  $th=2.0*[Math]::PI*$i/$N
  $cs=[Math]::Cos($th);$sn=[Math]::Sin($th)
  $far=0.0
  for($rr=0.5;$rr -le $maxR;$rr+=0.4){
    $px=[int][Math]::Round($cx+$cs*$rr)
    $py=[int][Math]::Round($cy+$sn*$rr)
    if($px -lt 0 -or $px -ge $sw -or $py -lt 0 -or $py -ge $sh){break}
    if($m[$py*$sw+$px]){ $far=$rr }
  }
  $prof[$i]=$far
}
"profile min/max/avg: " + ($prof|Measure-Object -Minimum).Minimum + " / " + ($prof|Measure-Object -Maximum).Maximum + " / " + [Math]::Round((($prof|Measure-Object -Average).Average),2)
"first 20 samples:"
$s=''
for($i=0;$i -lt 20;$i++){ $s += ("{0:N1} " -f $prof[$i]) }
$s
"harmonics:"
for($k=2;$k -le 12;$k++){
  $re=0.0;$im=0.0
  for($i=0;$i -lt $N;$i++){
    $a=2.0*[Math]::PI*$k*$i/$N
    $re += $prof[$i]*[Math]::Cos($a)
    $im += $prof[$i]*[Math]::Sin($a)
  }
  "  k=$k  mag=" + [Math]::Round(([Math]::Sqrt($re*$re+$im*$im))/$N,3)
}
