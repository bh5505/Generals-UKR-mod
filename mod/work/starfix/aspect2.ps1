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

$N=48
function IdealStar([int]$n){
  $g=New-Object 'double[]' ($n*$n)
  $R=1.0
  $w=2*$R*[math]::Sin(72*[math]::PI/180)
  $sc=($n-1)/$w
  $cx=($n-1)/2.0; $cy=($n-1)/2.0
  $inner=$R*[math]::Sin(18*[math]::PI/180)/[math]::Sin(126*[math]::PI/180)
  $vx=New-Object 'double[]' 10; $vy=New-Object 'double[]' 10
  for($k=0;$k -lt 10;$k++){
    $ang=-[math]::PI/2 + $k*[math]::PI/5
    $rr= if($k % 2 -eq 0){$R}else{$inner}
    $vx[$k]=$cx+$rr*[math]::Cos($ang)*$sc
    $vy[$k]=$cy+$rr*[math]::Sin($ang)*$sc
  }
  for($y=0;$y -lt $n;$y++){ for($x=0;$x -lt $n;$x++){
    $in=$false;$j=9
    for($i=0;$i -lt 10;$i++){
      if((($vy[$i] -gt $y) -ne ($vy[$j] -gt $y)) -and ($x -lt ($vx[$j]-$vx[$i])*($y-$vy[$i])/($vy[$j]-$vy[$i])+$vx[$i])){ $in = -not $in }
      $j=$i
    }
    if($in){ $g[$y*$n+$x]=1.0 }
  }}
  return $g
}
$tpl=IdealStar $N

# normalise a component's silhouette into NxN, PRESERVING its own aspect:
# place it in a virtual grid whose cell size is the SAME in x and y, so a round
# star is not stretched into an oval (the previous version stretched, which is
# why the real star only reached 0.65).
function NormaliseAspect($lab,$st,$W,$H,[int]$n){
  $rw=$st.X1-$st.X0+1; $rh=$st.Y1-$st.Y0+1
  $span=[math]::Max($rw,$rh)
  $v=New-Object 'double[]' ($n*$n)
  $ox0=$st.X0 + ($rw-$span)/2.0
  $oy0=$st.Y0 + ($rh-$span)/2.0
  $sc=$span/[double]$n
  for($oy=0;$oy -lt $n;$oy++){
    for($ox=0;$ox -lt $n;$ox++){
      $x0=[int][math]::Floor($ox0+$ox*$sc); $x1=[int][math]::Ceiling($ox0+($ox+1)*$sc)
      $y0=[int][math]::Floor($oy0+$oy*$sc); $y1=[int][math]::Ceiling($oy0+($oy+1)*$sc)
      if($x1 -le $x0){$x1=$x0+1}; if($y1 -le $y0){$y1=$y0+1}
      $hit=0;$tot=0
      for($yy=$y0;$yy -lt $y1;$yy++){
        if($yy -lt 0 -or $yy -ge $H){ $tot += ($x1-$x0); continue }
        for($xx=$x0;$xx -lt $x1;$xx++){
          $tot++
          if($xx -lt 0 -or $xx -ge $W){continue}
          if($lab[$yy*$W+$xx] -eq $st.Id){$hit++}
        }
      }
      $v[$oy*$n+$ox]= if($tot -gt 0){ $hit/[double]$tot } else { 0.0 }
    }
  }
  return $v
}

function Analyse($file,$label,$minPx,$maxDim){
  $img=ReadTga $file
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
    $stats[$nc]=@{Id=$nc;Px=$cnt;SX=$sx;SY=$sy;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
  }
  $best=-1.0;$bestInfo=$null
  foreach($id in $stats.Keys){
    $st=$stats[$id]
    $rw=$st.X1-$st.X0+1;$rh=$st.Y1-$st.Y0+1
    if($st.Px -lt $minPx){continue}
    if($rw -lt 14 -or $rh -lt 14){continue}
    if($rw -gt $maxDim -or $rh -gt $maxDim){continue}
    if(($st.Px/[double]($rw*$rh)) -lt 0.16){continue}
    $asp=$rw/[double]$rh
    if($asp -lt 0.6 -or $asp -gt 1.7){continue}
    $v=NormaliseAspect $lab $st $W $H $N
    $c=Corr $v $tpl
    if($c -gt $best){ $best=$c; $bestInfo=("{0}x{1} {2}px" -f $rw,$rh,$st.Px) }
  }
  Write-Output ("{0,-34} bestCorr={1:N3}  ({2})" -f $label,$best,$bestInfo)
  return $best
}

Analyse (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 'ukr_cb_logo (HAS star)' 120 200
Analyse (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 'ukr_ui_factionpage (HAS star)' 120 400
Analyse (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_faction_emblem.tga') 'ukr_faction_emblem (tryzub)' 60 60
Analyse (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_rank_badges.tga') 'ukr_rank_badges' 120 400
Analyse (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ccxflag.tga') 'ukr_ccxflag' 120 400
Analyse (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_uvlitetank.tga') 'ukr_uvlitetank' 120 400
