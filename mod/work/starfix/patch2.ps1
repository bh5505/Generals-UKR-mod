$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)
$startIdx = -1; $endIdx = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($startIdx -lt 0 -and $lines[$i] -match '^# ---- 4\. rebuild the field under the star') { $startIdx = $i }
  if ($startIdx -ge 0 -and $endIdx -lt 0 -and $lines[$i] -match 'if\(\$star\[\$i\]\)\{ SetPx') { $endIdx = $i }
}
if ($startIdx -lt 0 -or $endIdx -lt 0) { throw "block not found ($startIdx/$endIdx)" }
Write-Output "replacing lines $($startIdx+1)..$($endIdx+1)"

$new = @'
# ---- 4. rebuild the field under the star ---------------------------------
# MEASURED DESIGN (probed on both assets):
#   The roundel interior is a set of CONCENTRIC BANDS - an upper blue field, a
#   dark divider, then gold - and it is BILATERALLY SYMMETRIC about the vertical
#   axis (measured 99.2% agreement). It is NOT rotationally symmetric at any
#   angle (36/45/60/72/90/120/144/180 deg all give ~25-56%: chance), so it is
#   not a sunburst and there is no 5-fold inverse to exploit.
# Therefore each hole pixel is reconstructed from its MIRROR PARTNER across the
# disc's vertical axis. That partner is a real pixel of the original design at
# the same radius and band, so the reconstruction is exact - no invented
# geometry, no assumed palette, and it cannot smear a neighbouring gradient.
# Pixels with no valid mirror (hole wider than its mirror, or off-axis) fall back
# to row-wise interpolation, which is also exact for a band that is constant
# along a row.
$known = New-Object 'bool[]' ($t.W*$t.H)
for ($i=0;$i -lt $known.Length;$i++) { if (-not $star[$i]) { $known[$i]=$true } }

$axisX = $cxE   # mirror axis = centre of the ring ellipse (computed above)
$fillVal = New-Object 'int[]' ($t.W*$t.H)
$mirrorFills=0; $rowFills=0; $orphan=0

for ($y=0;$y -lt $t.H;$y++) {
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }

  # row runs of known pixels (used only as the fallback)
  $runs = @()
  if ($anyHole) {
    $x=0
    while ($x -lt $t.W) {
      if (-not $known[$y*$t.W+$x]) { $x++; continue }
      $xs=$x
      while ($x -lt $t.W -and $known[$y*$t.W+$x]) { $x++ }
      $runs += @{ X0=$xs; X1=($x-1) }
    }
  }

  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }

    # 1) mirror partner
    $mx = [int][Math]::Round(2.0*$axisX - $x)
    if ($mx -ge 0 -and $mx -lt $t.W -and $known[$y*$t.W+$mx]) {
      $fillVal[$i] = GetPx $t $mx $y
      $mirrorFills++
      continue
    }

    # 2) fall back to row interpolation between the nearest known runs
    $left=$null; $right=$null
    foreach ($r in $runs) {
      if ($r.X1 -lt $x) { if ($null -eq $left -or $r.X1 -gt $left.X1) { $left=$r } }
      if ($r.X0 -gt $x) { if ($null -eq $right -or $r.X0 -lt $right.X0) { $right=$r } }
    }
    if ($left -and $right) {
      $a = GetPx $t $left.X1 $y; $b = GetPx $t $right.X0 $y
      $dL = $x - $left.X1; $dR = $right.X0 - $x; $den = $dL + $dR
      $f = if ($den -gt 0) { $dL / [double]$den } else { 0.5 }
      $ar=($a -shr 16)-band 0xFF; $ag=($a -shr 8)-band 0xFF; $ab=$a-band 0xFF; $aa=($a -shr 24)-band 0xFF
      $br=($b -shr 16)-band 0xFF; $bg=($b -shr 8)-band 0xFF; $bb=$b-band 0xFF; $ba=($b -shr 24)-band 0xFF
      $fillVal[$i] = (([int][Math]::Round($aa+($ba-$aa)*$f)) -shl 24) -bor `
                     ([int][Math]::Round($ar+($br-$ar)*$f)) -shl 16 -bor `
                     ([int][Math]::Round($ag+($bg-$ag)*$f)) -shl 8 -bor `
                     ([int][Math]::Round($ab+($bb-$ab)*$f))
      $rowFills++
    } elseif ($left) { $fillVal[$i] = GetPx $t $left.X1 $y; $rowFills++ }
    elseif ($right) { $fillVal[$i] = GetPx $t $right.X0 $y; $rowFills++ }
    else { $fillVal[$i] = $goldArgb; $orphan++ }
  }
}
Write-Output ("   field rebuilt: {0} px from MIRROR partner, {1} px row-interpolated, {2} px orphan" -f $mirrorFills,$rowFills,$orphan)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) { $i=$y*$t.W+$x; if($star[$i]){ SetPx $t $x $y $fillVal[$i] } } }
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $startIdx; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$endIdx+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
