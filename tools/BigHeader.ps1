param([string]$BigPath)
$b = [System.IO.File]::ReadAllBytes($BigPath)
function BE32($i) {
  [uint32](([uint32]$b[$i] -shl 24) -bor (([uint32]$b[$i+1] -shl 16) -band 0xFFFFFF) -bor (([uint32]$b[$i+2] -shl 8) -band 0xFFFF) -bor ([uint32]$b[$i+3]))
}
$sizeLe = [uint32](([uint32]$b[4]) -bor (([uint32]$b[5] -shl 8)) -bor (([uint32]$b[6] -shl 16) -band 0xFFFFFF) -bor (([uint32]$b[7] -shl 24)))
$n = BE32 8
$dataStartField = BE32 12
$i = 16
$firstOff = $null
for ($k = 0; $k -lt $n; $k++) {
  $off = BE32 $i; $sz = BE32 ($i + 4); if ($k -eq 0) { $firstOff = $off }
  $i += 8; $j = $i
  while ($b[$j] -ne 0) { $j++ }
  $i = $j + 1
}
$compactEnd = $i
$fname = [System.IO.Path]::GetFileName($BigPath)
"{0,-22} n={1,-6} sizeLe={2,-11} filesize={3,-11} dataStartField={4,-7} compactIdxEnd={5,-7} firstOff={6,-8} delta_field-compact={7}" -f $fname, $n, $sizeLe, $b.Length, $dataStartField, $compactEnd, $firstOff, ($dataStartField - $compactEnd)
