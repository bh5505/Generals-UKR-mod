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
  $path = [System.Text.Encoding]::ASCII.GetString($b, $i, $j - $i)
  $i = $j + 1
  $names.Add($path)
}
# base models only: strip damage/directional suffixes, keep unique names
$base = New-Object System.Collections.Generic.List[string]
$seen = @{}
foreach ($p in $names) {
  if (-not ($p -match '\.W3D$')) { continue }
  $f = [System.IO.Path]::GetFileNameWithoutExtension($p)
  $f = $f -replace '_(D|DN|DNS|DS|EN|ENS|ES|NS|N|S|E|W)$', ''
  if (-not $seen.ContainsKey($f)) { $seen[$f] = 1; $base.Add($f) }
}
$base | Sort-Object | Set-Content -Path $OutTxt -Encoding ASCII
"Base model names: $($base.Count) -> $OutTxt"
