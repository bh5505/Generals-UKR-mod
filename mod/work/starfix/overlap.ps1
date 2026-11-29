$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\out\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H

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
  $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
$ring=$comps | Sort-Object @{Expression={($_.X1-$_.X0)*($_.Y1-$_.Y0)}} -Descending | Select-Object -First 1
$wreath=New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $wreath.Length;$i++){ if($lab[$i] -eq $ring.Id){$wreath[$i]=$true} }
$glyph=New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $glyph.Length;$i++){ if(($o.Px[$i] -ne $n.Px[$i]) -and (IsGold $n.Px[$i])){$glyph[$i]=$true} }

# overlap density per row
Write-Output "row : overlaps  (and where)"
for($y=0;$y -lt $IH;$y++){
  $xs=@()
  for($x=0;$x -lt $IW;$x++){ $i=$y*$IW+$x; if($glyph[$i] -and $wreath[$i]){ $xs+=$x } }
  if($xs.Count -gt 0){ Write-Output ("{0,3} : {1,3}  x={2}" -f $y,$xs.Count,(($xs|Select-Object -First 8) -join ',')) }
}
