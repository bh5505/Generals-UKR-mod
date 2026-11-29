# ART-StarAnalyse.ps1 - geometry + symmetry forensics for the star roundel.
# Determines: ring bbox, device (star) bbox/centroid/reach, shadow extent, and whether the
# roundel interior is BILATERALLY SYMMETRIC outside the device (if it is, mirror-fill of the
# device hole is an exact reconstruction, not an invention).
param(
  [Parameter(Mandatory=$true)][string]$File,
  [int]$Dilate = 2
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8))
$H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]
$originTop = [bool]([int]$b[17] -band 0x20)

function GetRGB([int]$x,[int]$y) {
  $row = if ($originTop) { $y } else { $H - 1 - $y }
  $o = $off + ($row * $W + $x) * 4
  return @([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o],[int]$b[$o+3])   # R,G,B,A
}
function IsGold([int[]]$c) {
  $r=$c[0];$g=$c[1];$bl=$c[2]
  return (($r -gt 130) -and ($g -gt 100) -and ($bl -lt 140) -and (($r-$bl) -gt 55))
}

# ---- gold connected components
$mask = New-Object 'bool[]' ($W*$H)
for ($y=0;$y -lt $H;$y++){ for ($x=0;$x -lt $W;$x++){ if ($c=(GetRGB $x $y)) { } } }
for ($y=0;$y -lt $H;$y++){ for ($x=0;$x -lt $W;$x++){
  $c = GetRGB $x $y
  if ($c[3] -lt 24) { continue }
  $mask[$y*$W+$x] = IsGold $c
}}
$lab = New-Object 'int[]' ($W*$H); $nc=0; $comps=@()
for ($s=0;$s -lt $mask.Length;$s++){
  if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
  $nc++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
  $cnt=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1;$sx=0.0;$sy=0.0
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $cnt++; $yy=[int][math]::Floor($i/$W); $xx=$i-$yy*$W; $sx+=$xx; $sy+=$yy
    if($xx -lt $x0){$x0=$xx}; if($xx -gt $x1){$x1=$xx}; if($yy -lt $y0){$y0=$yy}; if($yy -gt $y1){$y1=$yy}
    if($xx -gt 0     -and $mask[$i-1]    -and $lab[$i-1]   -eq 0){$lab[$i-1]=$nc;   $q.Enqueue($i-1)}
    if($xx -lt $W-1  -and $mask[$i+1]    -and $lab[$i+1]   -eq 0){$lab[$i+1]=$nc;   $q.Enqueue($i+1)}
    if($yy -gt 0     -and $mask[$i-$W]   -and $lab[$i-$W]  -eq 0){$lab[$i-$W]=$nc;  $q.Enqueue($i-$W)}
    if($yy -lt $H-1  -and $mask[$i+$W]   -and $lab[$i+$W]  -eq 0){$lab[$i+$W]=$nc;  $q.Enqueue($i+$W)}
  }
  $comps += [PSCustomObject]@{Id=$nc;Px=$cnt;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1);CX=$sx/$cnt;CY=$sy/$cnt}
}
"FILE $([System.IO.Path]::GetFileName($File))  ${W}x${H}  originTop=$originTop  gold components=$nc"
"  top 6 by px:"
$comps | Sort-Object Px -Descending | Select-Object -First 6 | ForEach-Object {
  "    id={0,3} px={1,6} bbox=({2},{3}) {4}x{5} centroid=({6:N1},{7:N1})" -f $_.Id,$_.Px,$_.X0,$_.Y0,$_.RW,$_.RH,$_.CX,$_.CY
}
$ring = $comps | Sort-Object @{Expression={$_.RW*$_.RH}} -Descending | Select-Object -First 1
"  RING  id=$($ring.Id) bbox=($($ring.X0),$($ring.Y0))..($($ring.X1),$($ring.Y1))  $($ring.RW)x$($ring.RH)  centre=($([Math]::Round(($ring.X0+$ring.X1)/2.0,1)),$([Math]::Round(($ring.Y0+$ring.Y1)/2.0,1)))"
$inner = $comps | Where-Object { $_.Id -ne $ring.Id -and $_.X0 -gt $ring.X0 -and $_.X1 -lt $ring.X1 -and $_.Y0 -gt $ring.Y0 -and $_.Y1 -lt $ring.Y1 }
"  inner components: $($inner.Count)"
$inner | Sort-Object Px -Descending | ForEach-Object {
  "    id={0,3} px={1,6} bbox=({2},{3}) {4}x{5} centroid=({6:N1},{7:N1})" -f $_.Id,$_.Px,$_.X0,$_.Y0,$_.RW,$_.RH,$_.CX,$_.CY
}
$device = $inner | Sort-Object Px -Descending | Select-Object -First 1
if (-not $device) { throw 'no inner gold device' }
"  DEVICE id=$($device.Id) px=$($device.Px) bbox=($($device.X0),$($device.Y0))..($($device.X1),$($device.Y1))  $($device.RW)x$($device.RH) centroid=($([Math]::Round($device.CX,2)),$([Math]::Round($device.CY,2)))"

# ---- star reach (max distance from device centroid)
$reach=0.0
for ($y=$device.Y0;$y -le $device.Y1;$y++){ for($x=$device.X0;$x -le $device.X1;$x++){
  if ($lab[$y*$W+$x] -ne $device.Id) { continue }
  $d=[Math]::Sqrt([Math]::Pow($x-$device.CX,2)+[Math]::Pow($y-$device.CY,2))
  if ($d -gt $reach) { $reach=$d }
}}
"  device max reach from centroid = $([Math]::Round($reach,2)) px"

# ---- star hole mask: device + dark attached shadow, bounded
$hole = New-Object 'bool[]' ($W*$H)
for ($i=0;$i -lt $hole.Length;$i++){ if ($lab[$i] -eq $device.Id) { $hole[$i]=$true } }
$growR = $reach + 10.0
for ($pass=0;$pass -lt 80;$pass++){
  $added=0
  for ($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){
    $i=$y*$W+$x; if ($hole[$i]) { continue }
    $c = GetRGB $x $y
    $lum = 0.299*$c[0] + 0.587*$c[1] + 0.114*$c[2]
    if ($lum -ge 150) { continue }
    if (($c[2]-$c[0]) -gt 22 -and $c[2] -gt 55) { continue }
    $d=[Math]::Sqrt([Math]::Pow($x-$device.CX,2)+[Math]::Pow($y-$device.CY,2))
    if ($d -gt $growR) { continue }
    $adj=$false
    if ($x -gt 0    -and $hole[$i-1]) { $adj=$true }
    if ($x -lt $W-1 -and $hole[$i+1]) { $adj=$true }
    if ($y -gt 0    -and $hole[$i-$W]) { $adj=$true }
    if ($y -lt $H-1 -and $hole[$i+$W]) { $adj=$true }
    if ($adj) { $hole[$i]=$true; $added++ }
  }}
  if ($added -eq 0) { break }
}
if ($Dilate -gt 0) {
  $cur = $hole
  for ($k=0;$k -lt $Dilate;$k++){
    $nx = $cur.Clone()
    for ($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){
      $i=$y*$W+$x; if ($nx[$i]) { continue }
      if (($x -gt 0 -and $cur[$i-1]) -or ($x -lt $W-1 -and $cur[$i+1]) -or ($y -gt 0 -and $cur[$i-$W]) -or ($y -lt $H-1 -and $cur[$i+$W])) { $nx[$i]=$true }
    }}
    $cur = $nx
  }
  $hole = $cur
}
$hc=0; $hx0=$W; $hx1=-1; $hy0=$H; $hy1=-1
for ($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){ if($hole[$y*$W+$x]){ $hc++; if($x -lt $hx0){$hx0=$x}; if($x -gt $hx1){$hx1=$x}; if($y -lt $hy0){$hy0=$y}; if($y -gt $hy1){$hy1=$y} } } }
"  HOLE (device+dark shadow, dilate $Dilate): $hc px bbox=($hx0,$hy0)..($hx1,$hy1)  $($hx1-$hx0+1)x$($hy1-$hy0+1)"

# ---- bilateral symmetry test about the ring's vertical axis, EXCLUDING the hole
$axisX = ($ring.X0 + $ring.X1) / 2.0
"  symmetry axis (ring bbox centre x) = $axisX"
$tot=0; $ok=0; $rows=@()
for ($y=$ring.Y0;$y -le $ring.Y1;$y++){
  $rt=0;$rok=0
  for ($x=$ring.X0;$x -le $ring.X1;$x++){
    $i=$y*$W+$x
    if ($hole[$i]) { continue }
    $mx = [int][Math]::Round(2.0*$axisX - $x)
    if ($mx -lt 0 -or $mx -ge $W) { continue }
    if ($hole[$y*$W+$mx]) { continue }
    $a = GetRGB $x $y; $bb = GetRGB $mx $y
    $rt++; $tot++
    $d = [Math]::Abs($a[0]-$bb[0]) + [Math]::Abs($a[1]-$bb[1]) + [Math]::Abs($a[2]-$bb[2])
    if ($d -le 30) { $ok++; $rok++ }
  }
  if ($rt -gt 0) { $rows += [PSCustomObject]@{ Y=$y; Tot=$rt; Ok=$rok; Pct=$rok/[double]$rt } }
}
"  mirror agreement outside hole (tol<=30 summed RGB): $ok / $tot = $([Math]::Round(100.0*$ok/$tot,2))%"
# per-band
$bands = 8; $step = [int][Math]::Ceiling($rows.Count / $bands)
for ($k=0;$k -lt $bands;$k++){
  $chunk = $rows | Select-Object -Skip ($k*$step) -First $step
  if (-not $chunk) { continue }
  $t = ($chunk | Measure-Object Tot -Sum).Sum; $o = ($chunk | Measure-Object Ok -Sum).Sum
  "    band {0} y {1}..{2}: {3}%" -f $k, $chunk[0].Y, $chunk[-1].Y, [Math]::Round(100.0*$o/$t,2)
}
# ---- worst rows (where symmetry fails = residual defect of the device)
$rows | Sort-Object Pct | Select-Object -First 8 | ForEach-Object {
  "    worst row y={0} {1}% ({2}/{3})" -f $_.Y, [Math]::Round(100.0*$_.Pct,1), $_.Ok, $_.Tot
}
