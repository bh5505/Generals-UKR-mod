$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$img = ReadTga (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_rank_badges.tga')
Write-Output "rank_badges $($img.W)x$($img.H)"

# find every gold blob >150px, print each bbox and an ascii of each (max 12)
$IW=$img.W;$IH=$img.H;$px=$img.Px
$m = New-Object 'bool[]' ($IW*$IH)
for ($i=0;$i -lt $px.Length;$i++){
  $p=$px[$i]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $m[$i]=$true }
}
$lab = New-Object 'int[]' ($IW*$IH); $n=0; $comps=@()
for ($s=0;$s -lt $m.Length;$s++){
  if (-not $m[$s] -or $lab[$s] -ne 0){continue}
  $n++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n
  $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue(); $c++; $y=[int][math]::Floor($i/$IW); $x=$i-$y*$IW
    if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
    if($x -gt 0   -and $m[$i-1]   -and $lab[$i-1] -eq 0){$lab[$i-1]=$n; $q.Enqueue($i-1)}
    if($x -lt $IW-1 -and $m[$i+1]  -and $lab[$i+1] -eq 0){$lab[$i+1]=$n; $q.Enqueue($i+1)}
    if($y -gt 0   -and $m[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$n; $q.Enqueue($i-$IW)}
    if($y -lt $IH-1 -and $m[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$n; $q.Enqueue($i+$IW)}
  }
  if ($c -ge 150) { $comps += [PSCustomObject]@{Id=$n;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)} }
}
Write-Output "gold blobs >=150px: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 20 | Format-Table -AutoSize | Out-String -Width 200

$show = $comps | Sort-Object Px -Descending | Select-Object -First 6
foreach ($c in $show) {
  Write-Output ("--- blob {0}px bbox {1}x{2} at ({3},{4}) ---" -f $c.Px,$c.RW,$c.RH,$c.X0,$c.Y0)
  for ($y=$c.Y0; $y -le $c.Y1; $y++) {
    $sb=New-Object System.Text.StringBuilder
    for ($x=$c.X0; $x -le $c.X1; $x++) {
      if ($lab[$y*$IW+$x] -eq $c.Id) { [void]$sb.Append('#') } else { [void]$sb.Append('.') }
    }
    Write-Output $sb.ToString()
  }
  Write-Output ""
}
