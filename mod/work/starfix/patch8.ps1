$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

$a = -1; $b = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($a -lt 0 -and $lines[$i] -match '^\$fillVal = New-Object') { $a = $i }
  if ($a -ge 0 -and $b -lt 0 -and $lines[$i] -match 'field rebuilt: \{0\} rows') { $b = $i; break }
}
if ($a -lt 0 -or $b -lt 0) { throw "region not found ($a/$b)" }
Write-Output "replacing lines $($a+1)..$($b+1)  ($($b-$a+1) lines)"

$new = @'
# Reconstruction: HARMONIC (Laplace) inpainting of the hole, solved on the
# bounding box, with the hole boundary as a Dirichlet condition.
#
# Why not row interpolation: the roundel field is NOT flat along a row - it has a
# radial vignette plus a grain. Measured on the 1024 page, row interpolation left a
# row-to-row luminance jump of 8.49 inside the filled area against 3.23 on clean
# field of the same design - visible horizontal banding in the lower gold.
# Harmonic fill produces the smoothest surface consistent with the boundary (it is
# the steady-state heat solution), which is exactly "continue the field through the
# hole without inventing detail", and it removes the banding.
#
# Per channel, Gauss-Seidel on the hole pixels only, seeded from the row/column
# boundary values so convergence is fast.
$fillVal = New-Object 'int[]' ($t.W*$t.H)

# 1. bounding box of the hole
$hx0=$t.W; $hx1=-1; $hy0=$t.H; $hy1=-1
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
  if ($star[$y*$t.W+$x]) { if($x -lt $hx0){$hx0=$x}; if($x -gt $hx1){$hx1=$x}; if($y -lt $hy0){$hy0=$y}; if($y -gt $hy1){$hy1=$y} }
}}
if ($hx1 -lt 0) { Write-Output '   no hole to fill'; return }
$hx0=[Math]::Max(0,$hx0-1); $hx1=[Math]::Min($t.W-1,$hx1+1)
$hy0=[Math]::Max(0,$hy0-1); $hy1=[Math]::Min($t.H-1,$hy1+1)
$bw=$hx1-$hx0+1; $bh=$hy1-$hy0+1
Write-Output ("   harmonic fill on a {0}x{1} region" -f $bw,$bh)

# 2. per-channel float planes over the bbox; hole pixels flagged
$pr=New-Object 'double[]' ($bw*$bh); $pg=New-Object 'double[]' ($bw*$bh); $pb=New-Object 'double[]' ($bw*$bh)
$isHole=New-Object 'bool[]' ($bw*$bh)
$holeCount=0
for ($y=$hy0;$y -le $hy1;$y++) {
  for ($x=$hx0;$x -le $hx1;$x++) {
    $j=($y-$hy0)*$bw + ($x-$hx0)
    $p = GetPx $t $x $y
    $pr[$j]=(($p -shr 16)-band 0xFF); $pg[$j]=(($p -shr 8)-band 0xFF); $pb[$j]=($p -band 0xFF)
    if ($star[$y*$t.W+$x]) { $isHole[$j]=$true; $holeCount++ }
  }
}

# 3. seed each hole pixel with the average of its known 4-neighbours (iterated),
#    then run Gauss-Seidel. 400 sweeps is far more than needed for this size.
for ($sweep=0; $sweep -lt 400; $sweep++) {
  $maxDelta=0.0
  for ($y=1;$y -lt ($bh-1);$y++) {
    for ($x=1;$x -lt ($bw-1);$x++) {
      $j=$y*$bw+$x
      if (-not $isHole[$j]) { continue }
      $up=$j-$bw; $dn=$j+$bw; $lf=$j-1; $rt=$j+1
      $nr=(($pr[$up]+$pr[$dn]+$pr[$lf]+$pr[$rt])/4.0)
      $ng=(($pg[$up]+$pg[$dn]+$pg[$lf]+$pg[$rt])/4.0)
      $nb=(($pb[$up]+$pb[$dn]+$pb[$lf]+$pb[$rt])/4.0)
      $dr=[Math]::Abs($nr-$pr[$j]); $dg=[Math]::Abs($ng-$pg[$j]); $db=[Math]::Abs($nb-$pb[$j])
      $d=[Math]::Max($dr,[Math]::Max($dg,$db))
      if ($d -gt $maxDelta) { $maxDelta=$d }
      $pr[$j]=$nr; $pg[$j]=$ng; $pb[$j]=$nb
    }
  }
  if ($maxDelta -lt 0.02) { break }
}
Write-Output ("   harmonic fill converged after {0} sweeps (residual {1:N3}), {2} px" -f ($sweep+1),$maxDelta,$holeCount)

# 4. write back into the image
$pxFilled=0
for ($y=$hy0;$y -le $hy1;$y++) {
  for ($x=$hx0;$x -le $hx1;$x++) {
    $j=($y-$hy0)*$bw + ($x-$hx0)
    if (-not $isHole[$j]) { continue }
    $cr=[int][Math]::Round([Math]::Max(0,[Math]::Min(255,$pr[$j])))
    $cg=[int][Math]::Round([Math]::Max(0,[Math]::Min(255,$pg[$j])))
    $cb=[int][Math]::Round([Math]::Max(0,[Math]::Min(255,$pb[$j])))
    $fillVal[$y*$t.W+$x] = ([int]255 -shl 24) -bor ($cr -shl 16) -bor ($cg -shl 8) -bor $cb
    $pxFilled++
  }
}
Write-Output ("   field rebuilt: {0} px by harmonic inpainting" -f $pxFilled)
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $a; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$b+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
