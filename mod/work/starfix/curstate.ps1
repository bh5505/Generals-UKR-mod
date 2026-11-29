$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$img=ReadTga (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga')
$W=$img.W;$H=$img.H
Write-Output "CURRENT shipped ukr_cb_logo.tga : ${W}x${H}"
$m=New-Object 'bool[]' ($W*$H)
for($i=0;$i -lt $img.Px.Length;$i++){
  $p=$img.Px[$i];$r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  if($r -gt 130 -and $g -gt 100 -and $b -lt 135 -and ($r-$b) -gt 60){ $m[$i]=$true }
}
$lab=New-Object 'int[]' ($W*$H);$nc=0;$st=@{}
$q=New-Object System.Collections.Generic.Queue[int]
for($s=0;$s -lt $m.Length;$s++){
  if(-not $m[$s] -or $lab[$s] -ne 0){continue}
  $nc++;$q.Clear();$q.Enqueue($s);$lab[$s]=$nc
  $c=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$c++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $m[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $W-1 -and $m[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $m[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $m[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  $st[$nc]=@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)}
}
Write-Output "components: $nc"
$st.Values | Sort-Object Px -Descending | Format-Table Id,Px,RW,RH,X0,Y0 -AutoSize | Out-String -Width 120
Write-Output "=== ascii of each component >100px, 1char=1px ==="
foreach($c in ($st.Values | Where-Object { $_.Px -gt 100 } | Sort-Object Px -Descending | Select-Object -First 4)){
  Write-Output ("--- id={0} {1}px bbox {2}x{3} at ({4},{5}) ---" -f $c.Id,$c.Px,$c.RW,$c.RH,$c.X0,$c.Y0)
  $sx=[math]::Max(1,[int]($c.RW/78))
  for($y=$c.Y0;$y -le $c.Y1;$y+=$sx){
    $s=''
    for($x=$c.X0;$x -le $c.X1;$x+=$sx){ $s += if($lab[$y*$W+$x] -eq $c.Id){'#'}else{'.'} }
    Write-Output $s
  }
}
