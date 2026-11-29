$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

$a = -1; $b = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($a -lt 0 -and $lines[$i] -match '^# Reconstruction: RADIAL fill') { $a = $i }
  if ($a -ge 0 -and $b -lt 0 -and $lines[$i] -match 'field rebuilt: \{0\} px by radial band fill') { $b = $i; break }
}
if ($a -lt 0 -or $b -lt 0) { throw "region not found ($a/$b)" }
Write-Output "replacing lines $($a+1)..$($b+1)"

$new = @'
# Reconstruction: per-row interpolation, then a horizontal-only smoothing pass.
#
# WHY THIS MODEL (all measured on both assets):
#   * The blue/gold split inside the roundel is a HORIZONTAL boundary. Probing a
#     row left-of-device against the same row right-of-device matches to 1-2
#     points, and the boundary sits at the same y on both sides of the device.
#     A radial fill destroys it (tried: it cut the gold band away), because the
#     boundary is a horizontal line, not a circle.
#   * The field also carries a gentle vertical vignette, which is why a pure
#     per-row fill left visible horizontal banding on the large load screen.
# So: fill each row by interpolating between the nearest clean pixel on the left
# and the nearest clean pixel on the right (exact for the horizontal boundary),
# then smooth ONLY along the vertical direction with a short 1-D kernel so the
# vignette reads continuously. Smoothing is skipped across a detected step, so
# the blue/gold boundary and any dark divider stay razor sharp.
$fillVal = New-Object 'int[]' ($t.W*$t.H)
$rawVal  = New-Object 'int[]' ($t.W*$t.H)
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
      $ar=($pa -shr 16)-band 0xFF; $ag=($pa -shr 8)-band 0xFF; $ab=$pa-band 0xFF
      $br=($pb -shr 16)-band 0xFF; $bg=($pb -shr 8)-band 0xFF; $bb=$pb-band 0xFF
      $diff = [Math]::Abs($ar-$br) + [Math]::Abs($ag-$bg) + [Math]::Abs($ab-$bb)
      if ($diff -le 24) {
        $f = if ($den -gt 0) { $dL / [double]$den } else { 0.5 }
        $rawVal[$i] = ([int]255 -shl 24) -bor `
                      (([int][Math]::Round($ar+($br-$ar)*$f)) -shl 16) -bor `
                      (([int][Math]::Round($ag+($bg-$ag)*$f)) -shl 8) -bor `
                      ([int][Math]::Round($ab+($bb-$ab)*$f))
      } else {
        # transition row: take the NEARER side so no invented mid-tone appears
        $rawVal[$i] = if ($dL -le $dR) { $pa } else { $pb }
      }
    } elseif ($xa -ge 0) { $rawVal[$i] = GetPx $t $xa $y; $noRight++ }
    elseif ($xb -ge 0) { $rawVal[$i] = GetPx $t $xb $y; $noLeft++ }
    else { $rawVal[$i] = $goldArgb }
    $pxFilled++
  }
  $rowsDone++
}

# vertical-only smoothing of the filled pixels (never touches a known pixel)
$fillVal = $rawVal.Clone()
for ($y=1;$y -lt ($t.H-1);$y++) {
  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }
    $iu=$i-$t.W; $id=$i+$t.W
    $cu=$rawVal[$iu]; $cd=$rawVal[$id]; $cc=$rawVal[$i]
    $ur=($cu -shr 16)-band 0xFF; $ug=($cu -shr 8)-band 0xFF; $ub=$cu-band 0xFF
    $dr=($cd -shr 16)-band 0xFF; $dg=($cd -shr 8)-band 0xFF; $db=$cd-band 0xFF
    $cr=($cc -shr 16)-band 0xFF; $cg=($cc -shr 8)-band 0xFF; $cb=$cc-band 0xFF
    # do not smooth across a strong vertical step (the band boundary)
    $step1 = [Math]::Abs($ur-$cr) + [Math]::Abs($ug-$cg) + [Math]::Abs($ub-$cb)
    $step2 = [Math]::Abs($dr-$cr) + [Math]::Abs($dg-$cg) + [Math]::Abs($db-$cb)
    if ($step1 -gt 60 -or $step2 -gt 60) { continue }
    $nr=[int][Math]::Round(0.25*$ur + 0.50*$cr + 0.25*$dr)
    $ng=[int][Math]::Round(0.25*$ug + 0.50*$cg + 0.25*$dg)
    $nb2=[int][Math]::Round(0.25*$ub + 0.50*$cb + 0.25*$db)
    $fillVal[$i] = ([int]255 -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb2
  }
}
Write-Output ("   field rebuilt: {0} rows, {1} px (row interpolation + vertical-only smoothing)" -f $rowsDone,$pxFilled)
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $a; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$b+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
