$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'
$lines = [System.IO.File]::ReadAllLines($path)
$s = -1; $e = -1
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($s -lt 0 -and $lines[$i] -match '^\s+\$hist=\@\{\}') { $s = $i }
  if ($s -ge 0 -and $e -lt 0 -and $lines[$i] -match '^\s+\$rowsFallback\+\+$') { $e = $i + 1; break }
}
Write-Output "replacing lines $($s+1)..$($e+1)"
for($i=$s;$i -le $e;$i++){ Write-Output ("  OLD {0}: {1}" -f ($i+1), $lines[$i]) }

$new = @'
  # accumulate per-bucket SUM and COUNT. Storing pixel lists was fragile in
  # PS 5.1 (a one-element ArrayList collapses to a scalar, so .Count went to 0
  # and the average divided by zero).
  $sumR=@{}; $sumG=@{}; $sumB=@{}; $cnt=@{}
  foreach ($rng in @(@($sL0,$sL1), @($sR0,$sR1))) {
    $a=[int]$rng[0]; $b2=[int]$rng[1]
    for ($x=$a; $x -le $b2; $x++) {
      if ($x -lt 0 -or $x -ge $t.W) { continue }
      $i=$y*$t.W+$x
      if (-not $known[$i]) { continue }
      $p = GetPx $t $x $y
      $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $bb=$p -band 0xFF
      $k = [string]([int]($r/12)) + ',' + [string]([int]($g/12)) + ',' + [string]([int]($bb/12))
      if ($cnt.ContainsKey($k)) {
        $cnt[$k] = [int]$cnt[$k] + 1
        $sumR[$k] = [int]$sumR[$k] + $r
        $sumG[$k] = [int]$sumG[$k] + $g
        $sumB[$k] = [int]$sumB[$k] + $bb
      } else {
        $cnt[$k] = 1; $sumR[$k] = $r; $sumG[$k] = $g; $sumB[$k] = $bb
      }
    }
  }

  $fieldColour = 0
  if ($cnt.Count -gt 0) {
    $bestKey = $null; $bestN = -1
    foreach ($k in $cnt.Keys) { if ([int]$cnt[$k] -gt $bestN) { $bestN = [int]$cnt[$k]; $bestKey = $k } }
    if ($bestKey -ne $null -and $bestN -gt 0) {
      $fieldColour = ([int]255 -shl 24) -bor `
                     ([int]([int]$sumR[$bestKey] / $bestN) -shl 16) -bor `
                     ([int]([int]$sumG[$bestKey] / $bestN) -shl 8) -bor `
                     [int]([int]$sumB[$bestKey] / $bestN)
    }
    $rowsFlat++
  } else {
    $rowsFallback++
  }
'@

$out = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $s; $i++) { $out.Add($lines[$i]) }
foreach ($l in ($new -split "`r?`n")) { $out.Add($l) }
for ($i=$e+1; $i -lt $lines.Count; $i++) { $out.Add($lines[$i]) }
[System.IO.File]::WriteAllLines($path, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("rewrote: {0} -> {1} lines" -f $lines.Count, $out.Count)
