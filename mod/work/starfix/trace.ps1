$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
Push-Location $ROOT
# dot-source the guard's helpers by loading it with -SelfTest suppressed is awkward;
# instead re-implement the exact same gate sequence for the known component.
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGoldPx([int]$p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 110)-and($g -gt 80)-and($b -lt 150)-and(($r-$b) -gt 50)-and($r -ge $g)) }

$img=ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$W=$img.W;$H=$img.H
$mask=New-Object 'bool[]' ($W*$H)
for($i=0;$i -lt $img.Px.Length;$i++){ $mask[$i]=IsGoldPx $img.Px[$i] }
$lab=New-Object 'int[]' ($W*$H);$nc=0;$stats=@{}
$q=New-Object System.Collections.Generic.Queue[int]
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){continue}
  $nc++;$q.Clear();$q.Enqueue($s);$lab[$s]=$nc
  $cnt=0;$sx=0.0;$sy=0.0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$cnt++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
    $sx+=$x;$sy+=$y
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  $stats[$nc]=@{Px=$cnt;SX=$sx;SY=$sy;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
Write-Output "components: $nc"

# which one is the star? largest bbox interior to the ring
$best=$null;$bestA=0
foreach($id in $stats.Keys){
  $st=$stats[$id]
  $rw=$st.X1-$st.X0+1;$rh=$st.Y1-$st.Y0+1
  if($rw -gt 80 -or $rh -gt 80){continue}
  $a=$rw*$rh
  if($a -gt $bestA){$bestA=$a;$best=$id}
}
$st=$stats[$best]
$rw=$st.X1-$st.X0+1;$rh=$st.Y1-$st.Y0+1
Write-Output ("star candidate id={0} {1}px bbox {2}x{3}" -f $best,$st.Px,$rw,$rh)
Write-Output ("  fill = {0:N3}  (gate 0.16 -> {1})" -f ($st.Px/[double]($rw*$rh)), $(if(($st.Px/[double]($rw*$rh)) -ge 0.16){'PASS'}else{'FAIL'}))
$aspect=$rw/[double]$rh
Write-Output ("  aspect = {0:N2}  (gate 0.55..1.85 -> {1})" -f $aspect, $(if($aspect -ge 0.55 -and $aspect -le 1.85){'PASS'}else{'FAIL'}))

# radial profile
$cx=$st.SX/$st.Px;$cy=$st.SY/$st.Px
$maxR=[int][math]::Ceiling([math]::Sqrt($rw*$rw+$rh*$rh))+2
$NG=360
$rad=New-Object 'double[]' $NG
for($k=0;$k -lt $NG;$k++){
  $th=$k*[math]::PI/180.0;$hit=0
  for($r=$maxR;$r -ge 1;$r--){
    $x=[int][math]::Round($cx+$r*[math]::Sin($th));$y=[int][math]::Round($cy-$r*[math]::Cos($th))
    if($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H){continue}
    if($lab[$y*$W+$x] -eq $best){$hit=$r;break}
  }
  $rad[$k]=$hit
}
$mx=($rad|Measure-Object -Maximum).Maximum;$mn=($rad|Measure-Object -Minimum).Minimum
Write-Output ("  radial max={0} min={1} ratio={2:N2}" -f $mx,$mn,($mx/[double]$mn))

function RotCorr($arr,[int]$shift){
  $N=$arr.Count;$a=New-Object 'double[]' $N;$b=New-Object 'double[]' $N
  for($i=0;$i -lt $N;$i++){ $a[$i]=$arr[$i];$b[$i]=$arr[($i+$shift)%$N] }
  $ma=0.0;$mb=0.0
  for($i=0;$i -lt $N;$i++){ $ma+=$a[$i];$mb+=$b[$i] }
  $ma/=$N;$mb/=$N
  $num=0.0;$da=0.0;$db=0.0
  for($i=0;$i -lt $N;$i++){ $x=$a[$i]-$ma;$y=$b[$i]-$mb;$num+=$x*$y;$da+=$x*$x;$db+=$y*$y }
  if($da -le 0 -or $db -le 0){ return 0.0 }
  return $num/[math]::Sqrt($da*$db)
}
Write-Output ("  corr72 = {0:N3}  (gate 0.90 -> {1})" -f (RotCorr $rad 72), $(if((RotCorr $rad 72) -ge 0.90){'PASS'}else{'FAIL'}))
Write-Output ("  corr144= {0:N3}  (gate 0.80 -> {1})" -f (RotCorr $rad 144), $(if((RotCorr $rad 144) -ge 0.80){'PASS'}else{'FAIL'}))
Pop-Location
