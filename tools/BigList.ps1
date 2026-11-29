param([string]$BigPath)
$b = [System.IO.File]::ReadAllBytes($BigPath)
function BE32($i) {
  $x=[uint32]$b[$i]; $y=[uint32]$b[$i+1]; $z=[uint32]$b[$i+2]; $w=[uint32]$b[$i+3]
  [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor $w)
}
$n = BE32 8
$i = 16
for ($k = 0; $k -lt [Math]::Min($n, 25); $k++) {
  $off = BE32 $i; $sz = BE32 ($i + 4); $i += 8
  $j = $i
  while ($b[$j] -ne 0) { $j++ }
  $path = [System.Text.Encoding]::ASCII.GetString($b, $i, $j - $i)
  $i = $j + 1
  $hex = ($b[$j] )  # byte after path null
  "{0,-3} off={1,-8} sz={2,-8} [{3}]  postNull={4:X2}" -f $k, $off, $sz, $path, $hex
}
