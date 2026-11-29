$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)

$oldStart = -1; $oldEnd = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($oldStart -lt 0 -and $lines[$i] -match '^# clean sampling columns: inside the disc') { $oldStart = $i }
  if ($oldStart -ge 0 -and $oldEnd -lt 0 -and $lines[$i] -match '^  if \(\$fieldColour -eq 0\) \{') { $oldEnd = $i - 1; break }
}
Write-Output "replacing lines $($oldStart+1)..$($oldEnd+1)"

$new = @'
# clean sampling: computed PER ROW inside the disc ellipse and outside the
# device outline. A fixed x-range runs onto the gold ring near the top and
# bottom of the disc, which is what painted gold bars across blue rows.
$padX = [int][Math]::Max(5, [Math]::Round($device.RW * 0.14))
Write-Output ("   row-field sampling: ellipse-clipped, device width {0}px, pad {1}px" -f $device.RW,$padX)

$fillVal = New-Object 'int[]' ($t.W*$t.H)
$rowsFlat=0; $rowsFallback=0; $pxFilled=0; $goldRows=0
for ($y=0;$y -lt $t.H;$y++) {
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }

  $dyN = ($y - $cyE) / $ryE
  $hw = 0.0
  if ([Math]::Abs($dyN) -lt 1.0) { $hw = $rxE * [Math]::Sqrt(1.0 - $dyN*$dyN) }
  $inner = [int][Math]::Floor($hw * 0.93)
  $sL0 = [int][Math]::Max($cxE - $inner, 0)
  $sL1 = [int][Math]::Min($cxE - ($device.RW/2.0) - $padX, $t.W-1)
  $sR0 = [int][Math]::Max($cxE + ($device.RW/2.0) + $padX, 0)
  $sR1 = [int][Math]::Min($cxE + $inner, $t.W-1)

  $hist=@{}
  $pixByKey=@{}
  foreach ($rng in @(@($sL0,$sL1), @($sR0,$sR1))) {
    $a=[int]$rng[0]; $b2=[int]$rng[1]
    for ($x=$a; $x -le $b2; $x++) {
      if ($x -lt 0 -or $x -ge $t.W) { continue }
      $i=$y*$t.W+$x
      if (-not $known[$i]) { continue }
      $p = GetPx $t $x $y
      $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $bb=$p -band 0xFF
      $k = [string]([int]($r/12)) + ',' + [string]([int]($g/12)) + ',' + [string]([int]($bb/12))
      if ($hist.ContainsKey($k)) { $hist[$k] = $hist[$k] + 1 } else { $hist[$k] = 1 }
      if (-not $pixByKey.ContainsKey($k)) { $pixByKey[$k] = New-Object 'System.Collections.ArrayList' }
      [void]$pixByKey[$k].Add($p)
    }
  }

  $fieldColour = 0
  if ($hist.Count -gt 0) {
    $best = $hist.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1
    $arr = $pixByKey[$best.Key]
    $sr2=0;$sg2=0;$sb2=0
    foreach ($p in $arr) { $sr2 += (($p -shr 16)-band 0xFF); $sg2 += (($p -shr 8)-band 0xFF); $sb2 += ($p -band 0xFF) }
    $n2 = $arr.Count
    if ($n2 -gt 0) { $fieldColour = ([int]255 -shl 24) -bor ([int]($sr2/$n2) -shl 16) -bor ([int]($sg2/$n2) -shl 8) -bor [int]($sb2/$n2) }
    $rowsFlat++
  } else {
    $rowsFallback++
  }
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $oldStart; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$oldEnd+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
