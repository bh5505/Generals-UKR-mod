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

function MakeStar([int]$N,[double]$innerRat,[double]$counterRat){
  $g=New-Object 'double[]' ($N*$N)
  $cx=($N-1)/2.0;$cy=($N-1)/2.0
  $outer=$N*0.50; $inner=$N*$innerRat
  $vx=New-Object 'double[]' 10; $vy=New-Object 'double[]' 10
  for($k=0;$k -lt 10;$k++){
    $ang=-[math]::PI/2 + $k*[math]::PI/5
    $rr= if($k % 2 -eq 0){$outer}else{$inner}
    $vx[$k]=$cx+$rr*[math]::Cos($ang); $vy[$k]=$cy+$rr*[math]::Sin($ang)
  }
  # inner pentagon counter, also point-up
  $pcx=New-Object 'double[]' 5; $pcy=New-Object 'double[]' 5
  for($k=0;$k -lt 5;$k++){
    $ang=-[math]::PI/2 + $k*2*[math]::PI/5
    $pcx[$k]=$cx+$N*$counterRat*[math]::Cos($ang); $pcy[$k]=$cy+$N*$counterRat*[math]::Sin($ang)
  }
  for($y=0;$y -lt $N;$y++){ for($x=0;$x -lt $N;$x++){
    $in=$false;$j=9
    for($i=0;$i -lt 10;$i++){
      if((($vy[$i] -gt $y) -ne ($vy[$j] -gt $y)) -and ($x -lt ($vx[$j]-$vx[$i])*($y-$vy[$i])/($vy[$j]-$vy[$i])+$vx[$i])){ $in = -not $in }
      $j=$i
    }
    if($in){
      $cin=$false;$j2=4
      for($i=0;$i -lt 5;$i++){
        if((($pcy[$i] -gt $y) -ne ($pcy[$j2] -gt $y)) -and ($x -lt ($pcx[$j2]-$pcx[$i])*($y-$pcy[$i])/($pcy[$j2]-$pcy[$i])+$pcx[$i])){ $cin = -not $cin }
        $j2=$i
      }
      if(-not $cin -or $counterRat -le 0){ $g[$y*$N+$x]=1.0 }
    }
  }}
  return $g
}

# real star silhouette from the shipped logo
$N=40
$img=ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$W=$img.W;$H=$img.H
$m=New-Object 'bool[]' ($W*$H)
for($i=0;$i -lt $img.Px.Length;$i++){
  $p=$img.Px[$i];$r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  if($r -gt 110 -and $g -gt 80 -and $b -lt 155 -and ($r-$b) -gt 50 -and $r -ge $g){ $m[$i]=$true }
}
$lab=New-Object 'int[]' ($W*$H);$nc=0;$stats=@{}
$q=New-Object System.Collections.Generic.Queue[int]
for($s=0;$s -lt $m.Length;$s++){
  if(-not $m[$s] -or $lab[$s] -ne 0){continue}
  $nc++;$q.Clear();$q.Enqueue($s);$lab[$s]=$nc
  $cnt=0;$sx=0.0;$sy=0.0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$cnt++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
    $sx+=$x;$sy+=$y
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $m[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $W-1 -and $m[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $m[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $m[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  $stats[$nc]=@{Px=$cnt;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
$sid = ($stats.Keys | Where-Object { $stats[$_].X1 -lt 100 -and $stats[$_].Px -gt 400 } | Select-Object -First 1)
$st=$stats[$sid]
$rw=$st.X1-$st.X0+1;$rh=$st.Y1-$st.Y0+1
$v=New-Object 'double[]' ($N*$N)
for($oy=0;$oy -lt $N;$oy++){
  $sy0=$st.Y0+[int][math]::Floor($oy*$rh/[double]$N); $sy1=$st.Y0+[int][math]::Ceiling(($oy+1)*$rh/[double]$N)
  if($sy1 -le $sy0){$sy1=$sy0+1}
  for($ox=0;$ox -lt $N;$ox++){
    $sx0=$st.X0+[int][math]::Floor($ox*$rw/[double]$N); $sx1=$st.X0+[int][math]::Ceiling(($ox+1)*$rw/[double]$N)
    if($sx1 -le $sx0){$sx1=$sx0+1}
    $hit=0;$tot=0
    for($yy=$sy0;$yy -lt $sy1;$yy++){ for($xx=$sx0;$xx -lt $sx1;$xx++){ $tot++; if($lab[$yy*$W+$xx] -eq $sid){$hit++} } }
    $v[$oy*$N+$ox]= if($tot -gt 0){ $hit/[double]$tot } else { 0.0 }
  }
}
Write-Output "sweeping template shape against the real shipped star:"
Write-Output "innerRatio counterRatio  corr"
foreach($ir in 0.20,0.24,0.28){
  foreach($cr in 0.0,0.16,0.20,0.24,0.28,0.32){
    $t=MakeStar $N $ir $cr
    $c=Corr $v $t
    Write-Output ("{0,9} {1,11}  {2:N3}" -f $ir,$cr,$c)
  }
}
