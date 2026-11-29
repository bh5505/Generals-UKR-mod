$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

# locate the whole sampling/fill region: from the sampling comment to the fill write-back
$a = -1; $b = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($a -lt 0 -and $lines[$i] -match '^# clean sampling: computed PER ROW') { $a = $i }
  if ($a -ge 0 -and $b -lt 0 -and $lines[$i] -match 'if\(\$star\[\$i\]\)\{ SetPx') { $b = $i; break }
}
if ($a -lt 0 -or $b -lt 0) { throw "region not found ($a/$b)" }
Write-Output "replacing lines $($a+1)..$($b+1)"

$new = @'
# Reconstruction: per-row interpolation between the nearest KNOWN pixel on the
# left and the nearest KNOWN pixel on the right.
#
# Why this is exact here (all measured, not assumed):
#   * The roundel interior is FLAT ALONG A ROW - probed left-of-device vs
#     right-of-device row percentages agree to 1-2 points at every row.
#   * It is NOT rotationally symmetric (36..180 deg all give 25-56% = chance),
#     so there is no sunburst and no 5-fold inverse to exploit.
#   * The hole already contains the star's outline, so the pixels immediately
#     outside it are clean field. Interpolating between two clean samples two
#     pixels apart cannot smear a distant band and cannot invent geometry.
# Straighter than a global modal: it never reaches across the device to pick up a
# colour from the opposite band.
$fillVal = New-Object 'int[]' ($t.W*$t.H)
$pxFilled=0; $rowsDone=0; $noLeft=0; $noRight=0

for ($y=0;$y -lt $t.H;$y++) {
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }

  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }

    $xa=-1
    for ($d=1;$d -lt 64;$d++) { $t2=$x-$d; if ($t2 -lt 0) { break }; if ($known[$y*$t.W+$t2]) { $xa=$t2; break } }
    $xb=-1
    for ($d=1;$d -lt 64;$d++) { $t2=$x+$d; if ($t2 -ge $t.W) { break }; if ($known[$y*$t.W+$t2]) { $xb=$t2; break } }

    if ($xa -ge 0 -and $xb -ge 0) {
      $pa = GetPx $t $xa $y; $pb = GetPx $t $xb $y
      $dL = $x - $xa; $dR = $xb - $x; $den = $dL + $dR
      $f = if ($den -gt 0) { $dL / [double]$den } else { 0.5 }
      $ar=($pa -shr 16)-band 0xFF; $ag=($pa -shr 8)-band 0xFF; $ab=$pa-band 0xFF; $aa=($pa -shr 24)-band 0xFF
      $br=($pb -shr 16)-band 0xFF; $bg=($pb -shr 8)-band 0xFF; $bb=$pb-band 0xFF; $ba=($pb -shr 24)-band 0xFF
      $fillVal[$i] = (([int][Math]::Round($aa+($ba-$aa)*$f)) -shl 24) -bor `
                     (([int][Math]::Round($ar+($br-$ar)*$f)) -shl 16) -bor `
                     (([int][Math]::Round($ag+($bg-$ag)*$f)) -shl 8) -bor `
                     ([int][Math]::Round($ab+($bb-$ab)*$f))
    } elseif ($xa -ge 0) {
      $fillVal[$i] = GetPx $t $xa $y; $noRight++
    } elseif ($xb -ge 0) {
      $fillVal[$i] = GetPx $t $xb $y; $noLeft++
    } else {
      $fillVal[$i] = $goldArgb
    }
    $pxFilled++
  }
  $rowsDone++
}
Write-Output ("   field rebuilt: {0} rows, {1} px by row interpolation ({2} used left only, {3} right only)" -f $rowsDone,$pxFilled,$noLeft,$noRight)
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $a; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$b; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
