$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H

# star component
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
$starC = $comps | Where-Object { $_.Px -gt 200 -and (($_.X1-$_.X0) -lt 80) } | Sort-Object Px -Descending | Select-Object -First 1
Write-Output "star: $($starC.Px)px bbox $($starC.X0),$($starC.Y0)-$($starC.X1),$($starC.Y1)"

# ring component = biggest bbox
$ring = $comps | Sort-Object @{Expression={($_.X1-$_.X0)*($_.Y1-$_.Y0)}} -Descending | Select-Object -First 1

# colours at increasing distance OUTSIDE the star, excluding ring & other gold
Write-Output ""
Write-Output "=== neighbour colours by Chebyshev distance outside the star (excluding ALL gold) ==="
for ($d=1; $d -le 6; $d++) {
  $h=@{}
  for ($y=$starC.Y0-$d; $y -le $starC.Y1+$d; $y++) {
    for ($x=$starC.X0-$d; $x -le $starC.X1+$d; $x++) {
      if ($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH) { continue }
      $i=$y*$IW+$x
      if ($lab[$i] -eq $starC.Id) { continue }
      if ($mask[$i]) { continue }
      # only pixels that touch (or are near) the star silhouette
      $p=$o.Px[$i]
      $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
      $k="{0},{1},{2}" -f $r,$g,$b
      if($h.ContainsKey($k)){$h[$k]++}else{$h[$k]=1}
    }
  }
  $top = $h.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 3
  Write-Output ("d=$d : " + (($top | ForEach-Object { "$($_.Key)x$($_.Value)" }) -join '  '))
}

# what is the colour IMMEDIATELY adjacent to the star (1px ring)? separate by side
Write-Output ""
Write-Output "=== the 1px ring immediately around the star, top-10 colours ==="
$h1=@{}
for ($y=$starC.Y0-1; $y -le $starC.Y1+1; $y++) {
  for ($x=$starC.X0-1; $x -le $starC.X1+1; $x++) {
    if ($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH) { continue }
    $i=$y*$IW+$x
    if ($lab[$i] -eq $starC.Id) { continue }
    # is it 8-adjacent to a star pixel?
    $adj=$false
    foreach($dy in -1,0,1){ foreach($dx in -1,0,1){
      $xx=$x+$dx; $yy=$y+$dy
      if($xx -lt 0 -or $xx -ge $IW -or $yy -lt 0 -or $yy -ge $IH){continue}
      if($lab[$yy*$IW+$xx] -eq $starC.Id){$adj=$true}
    }}
    if(-not $adj){continue}
    $p=$o.Px[$i]
    $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
    $k="{0},{1},{2}" -f $r,$g,$b
    if($h1.ContainsKey($k)){$h1[$k]++}else{$h1[$k]=1}
  }
}
$h1.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 10 | ForEach-Object { "{0,-14} {1,5}" -f $_.Key,$_.Value }
