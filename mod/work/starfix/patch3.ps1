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
#   * The roundel interior is FLAT ALONG A ROW. Probed left-of-device vs
#     right-of-device row percentages match to within 1-2 points at every row,
#     and the structure is concentric bands (gold ring / dark / blue / dark /
#     gold), which are horizontal where they cross the device.
#   * It is NOT rotationally symmetric (36..180 deg all give 25-56% = chance),
#     so there is no sunburst and no 5-fold inverse to exploit.
#   * The dark shapes around the star are the star's own OUTLINE (symmetric
#     about the star's axis, ~2-3px), not rays and not an offset shadow.
# Therefore the correct reconstruction of a hole pixel is the MODAL COLOUR OF
# ITS OWN ROW, sampled only from clean field columns on both sides of the
# device. That is exact for a design that is flat along a row: it cannot smear a
# gradient, cannot invent geometry, and cannot leave a shadow remnant behind.
$known = New-Object 'bool[]' ($t.W*$t.H)
for ($i=0;$i -lt $known.Length;$i++) { if (-not $star[$i]) { $known[$i]=$true } }

# clean sampling columns: inside the disc, clear of the device AND its outline
$padX = [int][Math]::Max(6, [Math]::Round($device.RW * 0.16))
$sampL0 = $ring.X0 + 3;                 $sampL1 = $device.X0 - $padX
$sampR0 = $device.X1 + $padX;           $sampR1 = $ring.X1 - 3
Write-Output ("   row-field sampling columns: left {0}..{1}, right {2}..{3}" -f $sampL0,$sampL1,$sampR0,$sampR1)

$fillVal = New-Object 'int[]' ($t.W*$t.H)
$rowsFlat=0; $rowsFallback=0; $pxFilled=0
for ($y=0;$y -lt $t.H;$y++) {
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }

  # histogram the clean field columns on this row (12-level quantisation so that
  # paint grain does not split one flat colour into many buckets)
  $hist=@{}
  for ($x=$sampL0;$x -le $sampL1;$x++) {
    if ($x -lt 0 -or $x -ge $t.W) { continue }
    $i=$y*$t.W+$x
    if (-not $known[$i]) { continue }
    $p = GetPx $t $x $y
    $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
    $k = [string]([int]($r/12)) + ',' + [string]([int]($g/12)) + ',' + [string]([int]($b/12))
    if ($hist.ContainsKey($k)) { $hist[$k] = $hist[$k] + 1 } else { $hist[$k] = 1 }
  }
  for ($x=$sampR0;$x -le $sampR1;$x++) {
    if ($x -lt 0 -or $x -ge $t.W) { continue }
    $i=$y*$t.W+$x
    if (-not $known[$i]) { continue }
    $p = GetPx $t $x $y
    $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
    $k = [string]([int]($r/12)) + ',' + [string]([int]($g/12)) + ',' + [string]([int]($b/12))
    if ($hist.ContainsKey($k)) { $hist[$k] = $hist[$k] + 1 } else { $hist[$k] = 1 }
  }

  $fieldColour = 0
  if ($hist.Count -gt 0) {
    $best = $hist.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1
    $parts = $best.Key -split ','
    # average the ACTUAL pixels in the winning bucket for a clean representative
    $sr2=0;$sg2=0;$sb2=0;$sn=0
    for ($x=$sampL0;$x -le $sampR1;$x++) {
      if ($x -lt 0 -or $x -ge $t.W) { continue }
      if ($x -gt $sampL1 -and $x -lt $sampR0) { continue }
      $i=$y*$t.W+$x
      if (-not $known[$i]) { continue }
      $p = GetPx $t $x $y
      $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
      $k = [string]([int]($r/12)) + ',' + [string]([int]($g/12)) + ',' + [string]([int]($b/12))
      if ($k -ne $best.Key) { continue }
      $sr2+=$r; $sg2+=$g; $sb2+=$b; $sn++
    }
    if ($sn -gt 0) { $fieldColour = ([int]255 -shl 24) -bor ([int]($sr2/$sn) -shl 16) -bor ([int]($sg2/$sn) -shl 8) -bor [int]($sb2/$sn) }
    $rowsFlat++
  } else {
    $rowsFallback++
  }

  if ($fieldColour -eq 0) {
    # no clean sample (disc too narrow here): mirror/neighbour fallback
    for ($x=0;$x -lt $t.W;$x++) {
      $i=$y*$t.W+$x
      if ($known[$i]) { continue }
      $mx=[int][Math]::Round(2.0*$cxE - $x)
      if ($mx -ge 0 -and $mx -lt $t.W -and $known[$y*$t.W+$mx]) { $fillVal[$i]=GetPx $t $mx $y }
      else {
        $got=$false
        for ($d=1;$d -lt 24 -and -not $got;$d++) {
          if (($x-$d) -ge 0 -and $known[$y*$t.W+($x-$d)]) { $fillVal[$i]=GetPx $t ($x-$d) $y; $got=$true }
          elseif (($x+$d) -lt $t.W -and $known[$y*$t.W+($x+$d)]) { $fillVal[$i]=GetPx $t ($x+$d) $y; $got=$true }
        }
        if (-not $got) { $fillVal[$i]=$goldArgb }
      }
      $pxFilled++
    }
    continue
  }

  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }
    $fillVal[$i]=$fieldColour
    $pxFilled++
  }
}
Write-Output ("   field rebuilt: {0} rows by flat row-colour, {1} rows by neighbour fallback, {2} px total" -f $rowsFlat,$rowsFallback,$pxFilled)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) { $i=$y*$t.W+$x; if($star[$i]){ SetPx $t $x $y $fillVal[$i] } } }
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $startIdx; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$endIdx+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
