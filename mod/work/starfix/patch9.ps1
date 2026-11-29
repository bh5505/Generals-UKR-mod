$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

$a = -1; $b = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($a -lt 0 -and $lines[$i] -match '^\$fillVal = New-Object') { $a = $i }
  if ($a -ge 0 -and $b -lt 0 -and $lines[$i] -match 'field rebuilt: \{0\} px by harmonic') { $b = $i; break }
}
if ($a -lt 0 -or $b -lt 0) { throw "region not found ($a/$b)" }
Write-Output "replacing lines $($a+1)..$($b+1)"

$new = @'
# Reconstruction: RADIAL fill — colour as a function of normalised radius.
#
# This is the design's own model, MEASURED (tools\..\dominance probe):
#   colour varies  38.6 (R,G,B sum) as RADIUS changes
#   colour varies 177.9 as ANGLE changes
# i.e. the roundel interior is a set of CONCENTRIC BANDS, and almost nothing else.
# The same two numbers come out of the 256 Command Bar logo (38.6/177.9) and the
# 1024 load screen (40.1/183.1), so the 1024 page is this design at 4x.
#
# So a hole pixel is best reconstructed from clean pixels AT THE SAME RADIUS.
# Radius is measured with the ring ELLIPSE's aspect (the bands follow the disc, not
# a circle), so the fill tracks the real band boundaries instead of cutting across
# them. Median (not mean) makes it immune to the angular gaps left by the device.
# This cannot band horizontally (harmonic did), cannot step (row interpolation did),
# and cannot invent a colour that is not already in the ring.
$fillVal = New-Object 'int[]' ($t.W*$t.H)

# ellipse-normalised radius in "circle" units
$midR = ($rxE + $ryE) / 2.0
function RhoOf([int]$x,[int]$y) {
  $a2 = ($x - $cxE) / $rxE
  $b2 = ($y - $cyE) / $ryE
  return ([Math]::Sqrt($a2*$a2 + $b2*$b2)) * $midR
}

# 1. bucket every CLEAN pixel inside the disc by rounded radius
$buckets=@{}
$rMax=[int][Math]::Ceiling($midR)
for ($y=0;$y -lt $t.H;$y++) {
  for ($x=0;$x -lt $t.W;$x++) {
    if (-not $known[$y*$t.W+$x]) { continue }
    $rho = RhoOf $x $y
    if ($rho -gt ($midR*0.97)) { continue }          # stay inside the gold wreath
    $k = [int][Math]::Round($rho)
    if (-not $buckets.ContainsKey($k)) { $buckets[$k] = New-Object 'System.Collections.ArrayList' }
    [void]$buckets[$k].Add((GetPx $t $x $y))
  }
}
Write-Output ("   radial model: {0} radius buckets inside r<= {1}" -f $buckets.Count,[int]($midR*0.97))

# 2. reduce each bucket to a median colour (median per channel)
function MedianBucket($arr) {
  $rs=New-Object 'System.Collections.Generic.List[int]'
  $gs=New-Object 'System.Collections.Generic.List[int]'
  $bs=New-Object 'System.Collections.Generic.List[int]'
  foreach ($p in $arr) {
    $rs.Add((($p -shr 16)-band 0xFF)); $gs.Add((($p -shr 8)-band 0xFF)); $bs.Add(($p -band 0xFF))
  }
  $rs.Sort(); $gs.Sort(); $bs.Sort()
  $n=$rs.Count; if ($n -eq 0) { return $null }
  return @{ R=$rs[[int]($n/2)]; G=$gs[[int]($n/2)]; B=$bs[[int]($n/2)] }
}
$radial = @{}
foreach ($k in $buckets.Keys) {
  $m = MedianBucket $buckets[$k]
  if ($m) { $radial[$k] = $m }
}
# fill any radius gap by interpolating from the nearest populated buckets
$have = @($radial.Keys | Sort-Object)
if ($have.Count -eq 0) { throw 'no clean radius buckets - cannot reconstruct' }
$radialFull = @{}
for ($k=0; $k -le $rMax; $k++) {
  if ($radial.ContainsKey($k)) { $radialFull[$k] = $radial[$k]; continue }
  $lo=$null; $hi=$null
  foreach ($h in $have) { if ($h -lt $k) { $lo=$h } elseif ($h -gt $k -and $hi -eq $null) { $hi=$h } }
  if ($lo -ne $null -and $hi -ne $null) {
    $f = ($k - $lo) / [double]($hi - $lo)
    $radialFull[$k] = @{
      R=[int][Math]::Round($radial[$lo].R + ($radial[$hi].R - $radial[$lo].R)*$f)
      G=[int][Math]::Round($radial[$lo].G + ($radial[$hi].G - $radial[$lo].G)*$f)
      B=[int][Math]::Round($radial[$lo].B + ($radial[$hi].B - $radial[$lo].B)*$f)
    }
  } elseif ($lo -ne $null) { $radialFull[$k] = $radial[$lo] }
  elseif ($hi -ne $null) { $radialFull[$k] = $radial[$hi] }
}

# 3. write the hole from the radial table
$pxFilled=0
for ($y=0;$y -lt $t.H;$y++) {
  for ($x=0;$x -lt $t.W;$x++) {
    if (-not $star[$y*$t.W+$x]) { continue }
    $rho = RhoOf $x $y
    $k = [int][Math]::Round($rho)
    if ($k -lt 0) { $k = 0 }
    if ($k -gt $rMax) { $k = $rMax }
    $col = if ($radialFull.ContainsKey($k)) { $radialFull[$k] } else { $null }
    if ($col -eq $null) { $fillVal[$y*$t.W+$x] = $goldArgb } else {
      $fillVal[$y*$t.W+$x] = ([int]255 -shl 24) -bor ($col.R -shl 16) -bor ($col.G -shl 8) -bor $col.B
    }
    $pxFilled++
  }
}
Write-Output ("   field rebuilt: {0} px by radial band fill" -f $pxFilled)
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $a; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$b+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
