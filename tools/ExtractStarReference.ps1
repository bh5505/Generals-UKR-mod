$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

# Extract the star device from the ORIGINAL (pre-fix) Command Bar logo and save it
# as the reference signature. This is the symbol that must never come back.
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
  $cnt=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$cnt++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $m[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $W-1 -and $m[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $m[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $m[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  $stats[$nc]=@{Id=$nc;Px=$cnt;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
# the device = compact component inside the wreath
$cand = $stats.Keys | Where-Object { $stats[$_].Px -gt 200 -and ($stats[$_].X1-$stats[$_].X0) -lt 80 }
$id = $cand | Select-Object -First 1
$st=$stats[$id]
$rw=$st.X1-$st.X0+1;$rh=$st.Y1-$st.Y0+1
Write-Output ("reference star: {0}px bbox {1}x{2}" -f $st.Px,$rw,$rh)

# normalise to 32x32 (bbox-stretched, exactly as the working sweep did)
$N=32
$v=New-Object 'double[]' ($N*$N)
for($oy=0;$oy -lt $N;$oy++){
  $sy0=$st.Y0+[int][math]::Floor($oy*$rh/[double]$N); $sy1=$st.Y0+[int][math]::Ceiling(($oy+1)*$rh/[double]$N)
  if($sy1 -le $sy0){$sy1=$sy0+1}
  for($ox=0;$ox -lt $N;$ox++){
    $sx0=$st.X0+[int][math]::Floor($ox*$rw/[double]$N); $sx1=$st.X0+[int][math]::Ceiling(($ox+1)*$rw/[double]$N)
    if($sx1 -le $sx0){$sx1=$sx0+1}
    $hit=0;$tot=0
    for($yy=$sy0;$yy -lt $sy1;$yy++){ for($xx=$sx0;$xx -lt $sx1;$xx++){ $tot++; if($lab[$yy*$W+$xx] -eq $id){$hit++} } }
    $v[$oy*$N+$ox]= if($tot -gt 0){ $hit/[double]$tot } else { 0.0 }
  }
}
# write as a CSV of 0..255 bytes
$out = Join-Path $ROOT 'mod\work\starfix\star-reference-32x32.csv'
$lines = @()
for($y=0;$y -lt $N;$y++){
  $row=@()
  for($x=0;$x -lt $N;$x++){ $row += [string][int][math]::Round($v[$y*$N+$x]*255) }
  $lines += ($row -join ',')
}
[System.IO.File]::WriteAllLines($out,$lines,(New-Object System.Text.UTF8Encoding($false)))
Write-Output ("wrote $out  ({0} bytes)" -f (Get-Item $out).Length)
Write-Output "reference mask:"
for($y=0;$y -lt $N;$y++){
  $s=''
  for($x=0;$x -lt $N;$x++){ $s += if($v[$y*$N+$x] -gt 0.5){'#'}else{'.'} }
  Write-Output $s
}
