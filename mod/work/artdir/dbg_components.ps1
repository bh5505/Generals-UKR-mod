# dbg_components.ps1 - replicate the detector's components and print the harmonic verdict
# for every blob >= 80 px, so the rejection reason is visible instead of guessed.
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga'
$b=[IO.File]::ReadAllBytes($p)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)

function IsDevicePixel([int]$r,[int]$g,[int]$bb){
  $mx=[Math]::Max($r,[Math]::Max($g,$bb)); $mn=[Math]::Min($r,[Math]::Min($g,$bb))
  if($mx -ge 145 -and ($mx-$mn) -le 46){ return $true }
  if($r -ge 105 -and $g -ge 78 -and $bb -le 145 -and ($r-$bb) -ge 38 -and $g -ge ($bb-6)){ return $true }
  return $false
}

$mask=New-Object 'bool[]' ($W*$H)
for($y=0;$y -lt $H;$y++){
  $row=if($top){$y}else{$H-1-$y}
  $ro=$off+$row*$W*4
  for($x=0;$x -lt $W;$x++){
    $o=$ro+$x*4
    if([int]$b[$o+3] -lt 40){continue}
    if(IsDevicePixel ([int]$b[$o+2]) ([int]$b[$o+1]) ([int]$b[$o])){ $mask[$y*$W+$x]=$true }
  }
}
$lab=New-Object 'int[]' ($W*$H); $nc=0; $comps=New-Object System.Collections.ArrayList
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){continue}
  $nc++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
  $c=0;$X0=$W;$X1=-1;$Y0=$H;$Y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue(); $c++
    $yy=[int][Math]::Floor($i/$W); $xx=$i-$yy*$W
    if($xx -lt $X0){$X0=$xx};if($xx -gt $X1){$X1=$xx};if($yy -lt $Y0){$Y0=$yy};if($yy -gt $Y1){$Y1=$yy}
    if($xx -gt 0    -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($xx -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($yy -gt 0    -and $mask[$i-$W]-and $lab[$i-$W]-eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($yy -lt $H-1 -and $mask[$i+$W]-and $lab[$i+$W]-eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  if($c -ge 80){ [void]$comps.Add([PSCustomObject]@{Id=$nc;Px=$c;X0=$X0;Y0=$Y0;RW=($X1-$X0+1);RH=($Y1-$Y0+1)}) }
}
"components >= 80 px: $($comps.Count)"
"components in the General row (y 60..100):"
$comps | Where-Object { $_.Y0 -ge 60 -and $_.Y0 -le 100 } | Sort-Object X0 | Format-Table Id,Px,X0,Y0,RW,RH -AutoSize

function Score($comp){
  $N=144
  $cx=0.0;$cy=0.0;$n=0
  for($y=$comp.Y0;$y -lt $comp.Y0+$comp.RH;$y++){for($x=$comp.X0;$x -lt $comp.X0+$comp.RW;$x++){
    if($mask[$y*$W+$x]){$cx+=$x;$cy+=$y;$n++} }}
  if($n -eq 0){return $null}
  $cx=$cx/$n;$cy=$cy/$n
  $prof=New-Object 'double[]' $N
  $maxR=[Math]::Sqrt([double]$comp.RW*$comp.RW+[double]$comp.RH*$comp.RH)+2.0
  for($i=0;$i -lt $N;$i++){
    $th=2.0*[Math]::PI*$i/$N
    $cs=[Math]::Cos($th);$sn=[Math]::Sin($th)
    $far=0.0
    for($rr=0.5;$rr -le $maxR;$rr+=0.45){
      $px=[int][Math]::Round($cx+$cs*$rr); $py=[int][Math]::Round($cy+$sn*$rr)
      if($px -lt 0 -or $px -ge $W -or $py -lt 0 -or $py -ge $H){break}
      if($mask[$py*$W+$px]){$far=$rr}
    }
    $prof[$i]=$far
  }
  $meanR=($prof|Measure-Object -Average).Average
  $harm=@{}
  for($k=2;$k -le 12;$k++){
    $re=0.0;$im=0.0
    for($i=0;$i -lt $N;$i++){ $a=2.0*[Math]::PI*$k*$i/$N; $re+=$prof[$i]*[Math]::Cos($a); $im+=$prof[$i]*[Math]::Sin($a) }
    $harm[$k]=([Math]::Sqrt($re*$re+$im*$im))/$N
  }
  $best=2;$bestV=-1.0
  foreach($k in 2..12){ if($harm[$k] -gt $bestV){$bestV=$harm[$k];$best=$k} }
  [PSCustomObject]@{ MeanR=[Math]::Round($meanR,2); H5=[Math]::Round($harm[5],2); Best=$best
                     Ratio=[Math]::Round($harm[5]/$meanR,3) }
}

"--- harmonic verdict for General-row components ---"
foreach($comp in ($comps | Where-Object { $_.Y0 -ge 60 -and $_.Y0 -le 100 } | Sort-Object X0)){
  $sc=Score $comp
  "  blob ($($comp.X0),$($comp.Y0)) $($comp.RW)x$($comp.RH) px=$($comp.Px)  meanR=$($sc.MeanR) h5=$($sc.H5) best=k$($sc.Best) ratio=$($sc.Ratio)"
}
