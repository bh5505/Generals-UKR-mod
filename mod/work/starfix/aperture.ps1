$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H;$N=$IW*$IH
$mask=New-Object 'bool[]' $N
for($i=0;$i -lt $N;$i++){ $mask[$i]=IsGold $o.Px[$i] }

# component labelling
$lab=New-Object 'int[]' $N; $nc=0; $comps=@()
for($s=0;$s -lt $N;$s++){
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
  $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
$ring=$comps | Sort-Object @{Expression={($_.X1-$_.X0)*($_.Y1-$_.Y0)}} -Descending | Select-Object -First 1
Write-Output "ring comp = $($ring.Px)px bbox $($ring.X0),$($ring.Y0)-$($ring.X1),$($ring.Y1)"
$W=New-Object 'bool[]' $N
for($i=0;$i -lt $N;$i++){ if($lab[$i] -eq $ring.Id){$W[$i]=$true} }

Write-Output ""
Write-Output "=== TRUE wreath runs per row (device component excluded) ==="
Write-Output "y   : wreath gold runs (x-ranges)          | interior aperture"
for($y=14;$y -le 96;$y+=2){
  $runs=@(); $cur=-1
  for($x=0;$x -lt $IW;$x++){
    if($W[$y*$IW+$x]){ if($cur -lt 0){$cur=$x} }
    else { if($cur -ge 0){ $runs += "$cur-$($x-1)"; $cur=-1 } }
  }
  if($cur -ge 0){ $runs += "$cur-$($IW-1)" }
  # aperture = between the innermost gold on the left and the innermost gold on the right
  $leftEdge = -1; $rightEdge = -1
  foreach($r in $runs){ $p=$r -split '-'; if($leftEdge -lt 0){$leftEdge=[int]$p[1]} }
  if($runs.Count -gt 1){ $p=($runs[$runs.Count-1] -split '-'); $rightEdge=[int]$p[0] }
  $ap = if($leftEdge -ge 0 -and $rightEdge -gt 0 -and $rightEdge -gt $leftEdge){ $rightEdge-$leftEdge-1 } else { 0 }
  Write-Output ([string]::Format("{0,3} : {1,-36} | {2}", $y, (($runs -join ' ')), $ap))
}
