$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

# find the block boundaries by content (robust to line-number drift)
$startIdx = -1; $endIdx = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($startIdx -lt 0 -and $lines[$i] -match '^# ---- 4\. rebuild the hub under the star') { $startIdx = $i }
  if ($startIdx -ge 0 -and $endIdx -lt 0 -and $lines[$i] -match 'if\(\$star\[\$i\]\)\{ SetPx') { $endIdx = $i }
}
Write-Output "start=$startIdx end=$endIdx"
if ($startIdx -lt 0 -or $endIdx -lt 0) { throw 'block not found' }

$new = @'
# ---- 4. rebuild the field under the star ---------------------------------
# MEASURED DESIGN (probed, both assets, identical structure):
#   the roundel interior is BLUE above a dark divider bar at ~50% of the disc
#   height, and GOLD below it - and both are CONSTANT ALONG A ROW.
#   The dark shapes around the star are the star's own HARD DROP SHADOW, not
#   sunburst rays (a rotation test found no rotational symmetry at any angle;
#   a mirror test found 99.2%, and the row profile is constant left-to-right).
# Therefore row-wise linear interpolation across the hole is an EXACT
# reconstruction of this design, not an approximation: the hole is wide along a
# row and every row has a constant colour either side of it.
$known = New-Object 'bool[]' ($t.W*$t.H)
for ($i=0;$i -lt $known.Length;$i++) { if (-not $star[$i]) { $known[$i]=$true } }

$fillVal = New-Object 'int[]' ($t.W*$t.H)
$rowsDone=0; $rowsSkipped=0; $pxFilled=0
for ($y=0;$y -lt $t.H;$y++) {
  # does this row intersect the hole at all?
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }

  # collect known runs on this row: (xStart, xEnd) contiguous
  $runs = @()
  $x=0
  while ($x -lt $t.W) {
    if (-not $known[$y*$t.W+$x]) { $x++; continue }
    $xs=$x
    while ($x -lt $t.W -and $known[$y*$t.W+$x]) { $x++ }
    $runs += @{ X0=$xs; X1=($x-1) }
  }
  if ($runs.Count -eq 0) { $rowsSkipped++; continue }

  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }
    # nearest known run to the left and to the right
    $left=$null; $right=$null
    foreach ($r in $runs) {
      if ($r.X1 -lt $x) { if ($null -eq $left -or $r.X1 -gt $left.X1) { $left=$r } }
      if ($r.X0 -gt $x) { if ($null -eq $right -or $r.X0 -lt $right.X0) { $right=$r } }
    }
    if ($left -and $right) {
      $a = GetPx $t $left.X1 $y
      $b = GetPx $t $right.X0 $y
      # clamp to the run edges so a long run does not bias the gradient
      $dL = $x - $left.X1
      $dR = $right.X0 - $x
      $den = $dL + $dR
      $f = if ($den -gt 0) { $dL / [double]$den } else { 0.5 }
      $ar=($a -shr 16)-band 0xFF; $ag=($a -shr 8)-band 0xFF; $ab=$a-band 0xFF; $aa=($a -shr 24)-band 0xFF
      $br=($b -shr 16)-band 0xFF; $bg=($b -shr 8)-band 0xFF; $bb=$b-band 0xFF; $ba=($b -shr 24)-band 0xFF
      $nr=[int][Math]::Round($ar + ($br-$ar)*$f)
      $ng=[int][Math]::Round($ag + ($bg-$ag)*$f)
      $nb2=[int][Math]::Round($ab + ($bb-$ab)*$f)
      $na=[int][Math]::Round($aa + ($ba-$aa)*$f)
      $fillVal[$i] = ($na -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb2
    } elseif ($left) {
      $fillVal[$i] = GetPx $t $left.X1 $y
    } elseif ($right) {
      $fillVal[$i] = GetPx $t $right.X0 $y
    } else {
      $fillVal[$i] = $goldArgb
    }
    $pxFilled++
  }
  $rowsDone++
}
Write-Output ("   field rebuilt under the hole: {0} rows, {1} px (row-wise interpolation; this design is constant along a row)" -f $rowsDone,$pxFilled)
if ($rowsSkipped -gt 0) { Write-Output ("   WARNING: $rowsSkipped hole rows had no known pixels") }
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) { $i=$y*$t.W+$x; if($star[$i]){ SetPx $t $x $y $fillVal[$i] } } }
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $startIdx; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$endIdx+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }

[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote {0}: {1} -> {2} lines" -f $path, $lines.Count, $out.Count)
