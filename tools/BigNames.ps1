param([string]$BigPath, [string]$OutTxt)
$b = [System.IO.File]::ReadAllBytes($BigPath)
function BE32($i) {
  [uint32](([uint32]$b[$i] -shl 24) -bor (([uint32]$b[$i+1] -shl 16) -band 0xFFFFFF) -bor (([uint32]$b[$i+2] -shl 8) -band 0xFFFF) -bor ([uint32]$b[$i+3]))
}
$n = BE32 8
$i = 16
$names = New-Object System.Collections.Generic.List[string]
for ($k = 0; $k -lt $n; $k++) {
  $i += 8
  $j = $i
  while ($b[$j] -ne 0) { $j++ }
  $names.Add([System.Text.Encoding]::ASCII.GetString($b, $i, $j - $i))
  $i = $j + 1
}
$names | Set-Content -Path $OutTxt -Encoding ASCII
"names: $($names.Count)"
