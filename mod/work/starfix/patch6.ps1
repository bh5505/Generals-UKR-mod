$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

# 1) record the per-row colour instead of filling immediately
$s = -1
for ($i=0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\$rowsFlat=0; \$rowsFallback=0') { $s = $i; break } }
if ($s -lt 0) { throw 'marker not found' }

# insert the rowColour array declaration right before the loop counters
$lines[$s] = $lines[$s] + "`r`n" + '$rowColour = New-Object ' + "'int[]'" + ' $t.H'

[System.IO.File]::WriteAllLines($path, $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Output "added \$rowColour declaration after line $($s+1)"

# 2) replace the tail of the row loop: store the colour, then fill in a second pass
$lines = [System.IO.File]::ReadAllLines($path)
$a = -1; $b = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($a -lt 0 -and $lines[$i] -match '^\s+if \(\$fieldColour -eq 0\) \{') { $a = $i }
  if ($a -ge 0 -and $b -lt 0 -and $lines[$i] -match '^for \(\$y=0;\$y -lt \$t\.H;\$y\+\+\) \{ for \(\$x=0;\$x -lt \$t\.W;\$x\+\+\) \{ \$i=\$y\*\$t\.W\+\$x; if\(\$star') { $b = $i - 1; break }
}
if ($a -lt 0 -or $b -lt 0) { throw "tail not found ($a/$b)" }
Write-Output "replacing tail lines $($a+1)..$($b+1)"

$new = @'
  $rowColour[$y] = $fieldColour
}

# Rows where the disc is too narrow to sample (above/below the device the layer
# bands pinch out) inherit the colour of the NEAREST VALID ROW. That is exact for
# this design: the bands are horizontal, so a pinch-out row continues the band of
# its neighbour rather than inventing a vertical gradient.
$validRows = New-Object 'System.Collections.ArrayList'
for ($y=0;$y -lt $t.H;$y++) { if ($rowColour[$y] -ne 0) { [void]$validRows.Add($y) } }
if ($validRows.Count -eq 0) { throw 'no row had a clean field sample' }
$inherited=0
for ($y=0;$y -lt $t.H;$y++) {
  if ($rowColour[$y] -ne 0) { continue }
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }
  $bestRow = -1; $bestD = 999999
  foreach ($vr in $validRows) { $d = [Math]::Abs($vr - $y); if ($d -lt $bestD) { $bestD = $d; $bestRow = $vr } }
  if ($bestRow -ge 0) { $rowColour[$y] = $rowColour[$bestRow]; $inherited++ }
}

$pxFilled = 0
for ($y=0;$y -lt $t.H;$y++) {
  $c = $rowColour[$y]
  if ($c -eq 0) { $c = $goldArgb }
  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }
    $fillVal[$i] = $c
    $pxFilled++
  }
}
Write-Output ("   field rebuilt: {0} rows sampled, {1} rows inherited from the nearest valid row, {2} px total" -f $rowsFlat,$inherited,$pxFilled)
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $a; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$b+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
