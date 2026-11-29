$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H

$CX=70.0; $CY=54.5
# star component mask (recompute)
$mask=New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $mask.Length;$i++){ $mask[$i]=IsGold $o.Px[$i] }
$lab=New-Object 'int[]' ($IW*$IH);$nc=0;$comps=@()
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){continue}
  $nc++;$q=New-Object System.Collections.Generic.Queue[int];$q.Enqueue($s);$lab[$s]=$nc
  $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$c++;$y=[int][math]::Floor($i/$IW);$x=$i-$y*$IW
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $IW-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $mask[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$nc;$q.Enqueue($i-$IW)}
    if($y -lt $IH-1 -and $mask[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$nc;$q.Enqueue($i+$IW)}
  }
  $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;CX=(($x0+$x1)/2.0);CY=(($y0+$y1)/2.0)}
}
$starC = $comps | Where-Object { $_.X0 -gt 22 -and $_.X1 -lt 118 -and $_.Px -gt 200 -and (($_.X1-$_.X0) -lt 80) } | Sort-Object Px -Descending | Select-Object -First 1
Write-Output "star comp: $($starC.Px)px bbox $($starC.X0),$($starC.Y0)-$($starC.X1),$($starC.Y1)"

# ---- radial symmetry test: for pixels NOT in the star, compare class at angle t vs t+180
Write-Output ""
Write-Output "=== radial symmetry: agreement between (r,theta) and (r,theta+180) outside the star ==="
for ($rr=4; $rr -le 46; $rr+=3) {
  $same=0; $tot=0
  for ($deg=0; $deg -lt 180; $deg+=3) {
    $r1=$deg*[math]::PI/180.0; $r2=$r1+[math]::PI
    $x1=[int][math]::Round($CX+$rr*[math]::Sin($r1)); $y1=[int][math]::Round($CY-$rr*[math]::Cos($r1))
    $x2=[int][math]::Round($CX+$rr*[math]::Sin($r2)); $y2=[int][math]::Round($CY-$rr*[math]::Cos($r2))
    if($x1 -lt 0 -or $x1 -ge $IW -or $y1 -lt 0 -or $y1 -ge $IH){continue}
    if($x2 -lt 0 -or $x2 -ge $IW -or $y2 -lt 0 -or $y2 -ge $IH){continue}
    $i1=$y1*$IW+$x1; $i2=$y2*$IW+$x2
    if($lab[$i1] -eq $starC.Id -or $lab[$i2] -eq $starC.Id){continue}
    $g1=IsGold $o.Px[$i1]; $g2=IsGold $o.Px[$i2]
    $tot++; if($g1 -eq $g2){$same++}
  }
  if($tot -gt 0){ Write-Output ("r={0,2}: agreement {1,3}/{2,3} = {3,5:P1}" -f $rr,$same,$tot,($same/$tot)) }
}

# ---- how many gold rays at radius 30? (angular histogram) ----
Write-Output ""
Write-Output "=== gold angular profile at several radii (1 char per 3 deg, '#'=gold) ==="
foreach ($rr in @(20,26,32,38,44)) {
  $line=''
  for ($deg=0; $deg -lt 360; $deg+=3) {
    $rad=$deg*[math]::PI/180.0
    $x=[int][math]::Round($CX+$rr*[math]::Sin($rad)); $y=[int][math]::Round($CY-$rr*[math]::Cos($rad))
    if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){ $line+=' '; continue }
    $i=$y*$IW+$x
    if($lab[$i] -eq $starC.Id){ $line+='S' }
    elseif(IsGold $o.Px[$i]){ $line+='#' }
    else { $line+='.' }
  }
  Write-Output ("r={0,2} {1}" -f $rr,$line)
}
