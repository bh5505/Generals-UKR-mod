$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$img = ReadTga (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga')
$IW=$img.W

function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}

# star bbox from the component analysis
$SX0=46; $SX1=94; $SY0=35; $SY1=72
$cx=70.0; $cy=54.0

Write-Output "=== NON-GOLD pixel colours inside the star bbox (bg behind/inside the star) ==="
$h=@{}
for ($y=$SY0; $y -le $SY1; $y++) {
  for ($x=$SX0; $x -le $SX1; $x++) {
    $p=$img.Px[$y*$IW+$x]
    if (IsGold $p) { continue }
    $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
    $k="{0},{1},{2}" -f $r,$g,$b
    if ($h.ContainsKey($k)) { $h[$k]++ } else { $h[$k]=1 }
  }
}
$tot = ($h.Values | Measure-Object -Sum).Sum
Write-Output "non-gold px in star box: $tot"
$h.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 14 | ForEach-Object {
  "{0,-14} {1,6}  {2,6:P2}" -f $_.Key, $_.Value, ($_.Value/$tot)
}

Write-Output ""
Write-Output "=== radial field profile (non-gold median colour by radius from roundel centre) ==="
# roundel centre approx = centre of the whole circle; find from gold bbox of the ring
$mg = New-Object 'bool[]' ($IW*$img.H)
for ($i=0; $i -lt $img.Px.Length; $i++) { $mg[$i] = IsGold $img.Px[$i] }
$gx0=$IW;$gx1=-1;$gy0=$img.H;$gy1=-1
for ($y=0;$y -lt $img.H;$y++){ for($x=0;$x -lt $IW;$x++){ if($mg[$y*$IW+$x]){ if($x -lt $gx0){$gx0=$x};if($x -gt $gx1){$gx1=$x};if($y -lt $gy0){$gy0=$y};if($y -gt $gy1){$gy1=$y} } } }
$rcx = ($gx0+$gx1)/2.0; $rcy = ($gy0+$gy1)/2.0
Write-Output ("roundel bbox gold x[$gx0..$gx1] y[$gy0..$gy1] -> centre ({0:N1},{1:N1})" -f $rcx,$rcy)

for ($rr=0; $rr -le 44; $rr+=4) {
  $rs=0;$gs=0;$bs=0;$n=0
  for ($y=0;$y -lt $img.H;$y++){ for($x=0;$x -lt $IW;$x++){
    if ($mg[$y*$IW+$x]) { continue }
    $d=[math]::Sqrt([math]::Pow($x-$rcx,2)+[math]::Pow($y-$rcy,2))
    if ($d -ge $rr -and $d -lt $rr+4) { $p=$img.Px[$y*$IW+$x]; $rs+=(($p -shr 16)-band 0xFF); $gs+=(($p -shr 8)-band 0xFF); $bs+=($p -band 0xFF); $n++ }
  }}
  if ($n -gt 0) { Write-Output ("r {0,2}-{1,2}: mean #{2:X2}{3:X2}{4:X2}  n={5}" -f $rr,($rr+3),([int]($rs/$n)),([int]($gs/$n)),([int]($bs/$n)),$n) }
}
