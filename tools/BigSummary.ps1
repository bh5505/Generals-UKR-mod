param([string]$BigPath)
$b = [System.IO.File]::ReadAllBytes($BigPath)
function BE32($i) {
  [uint32](([uint32]$b[$i] -shl 24) -bor (([uint32]$b[$i+1] -shl 16) -band 0xFFFFFF) -bor (([uint32]$b[$i+2] -shl 8) -band 0xFFFF) -bor ([uint32]$b[$i+3]))
}
$n = BE32 8
$i = 16
$exts = @{}
$names = New-Object System.Collections.Generic.List[string]
for ($k = 0; $k -lt $n; $k++) {
  $i += 8
  $j = $i
  while ($b[$j] -ne 0) { $j++ }
  $path = [System.Text.Encoding]::ASCII.GetString($b, $i, $j - $i)
  $i = $j + 1
  $names.Add($path)
  $ext = [System.IO.Path]::GetExtension($path)
  if (-not $exts.ContainsKey($ext)) { $exts[$ext] = 0 }
  $exts[$ext]++
}
"TOTAL: $n entries"
$exts.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { "{0,6}  {1}" -f $_.Value, $_.Key }
if ($names.Count -le 60) { $names | ForEach-Object { "  $_" } }
else { $names | Select-Object -First 40 | ForEach-Object { "  $_" } }
