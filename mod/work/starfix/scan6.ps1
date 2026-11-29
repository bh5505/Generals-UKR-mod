$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_ui_factionpage.tga"
$W = $img.W; $H = $img.H; $px = $img.Px
Write-Output "factionpage $W x $H"

$aMin=255;$aMax=0;$sum=0;$az=0
for ($i=0;$i -lt $px.Length;$i++){ $a=($px[$i] -shr 24) -band 0xFF; if($a -lt $aMin){$aMin=$a}; if($a -gt $aMax){$aMax=$a}; if($a -eq 0){$az++}; $sum+=$a }
Write-Output ("alpha min=$aMin max=$aMax mean={0:N1} zero=$az" -f ($sum/$px.Length))

$mask = New-Object 'bool[]' ($W*$H)
$gc = 0
for ($i=0;$i -lt $px.Length;$i++) {
  $p=$px[$i]; $r=($p -shr 16) -band 0xFF; $g=($p -shr 8) -band 0xFF; $b=$p -band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $mask[$i]=$true; $gc++ }
}
Write-Output "gold pixels: $gc"

# label components
$lab = New-Object 'int[]' ($W*$H); $n=0
$comps = New-Object System.Collections.ArrayList
for ($s=0;$s -lt $mask.Length;$s++) {
  if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
  $n++
  $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n
  $cnt=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $cnt++; $y=[int][math]::Floor($i/$W); $x=$i-$y*$W
    if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
    if($x -gt 0   -and $mask[$i-1]  -and $lab[$i-1]  -eq 0){$lab[$i-1]=$n;  $q.Enqueue($i-1)}
    if($x -lt $W-1 -and $mask[$i+1]  -and $lab[$i+1]  -eq 0){$lab[$i+1]=$n;  $q.Enqueue($i+1)}
    if($y -gt 0   -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$n; $q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$n; $q.Enqueue($i+$W)}
  }
  [void]$comps.Add([PSCustomObject]@{Id=$n;Px=$cnt;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)})
}
Write-Output "gold components: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 10 | Format-Table -AutoSize

