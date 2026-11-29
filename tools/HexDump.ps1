param([string]$Path, [int]$Count = 160)
$b = [System.IO.File]::ReadAllBytes($Path)
$n = [Math]::Min($Count, $b.Length)
for ($i = 0; $i -lt $n; $i += 16) {
  $hex = ''
  $asc = ''
  for ($j = 0; $j -lt 16 -and $i + $j -lt $n; $j++) {
    $hex += ('{0:X2} ' -f $b[$i + $j])
    if ($b[$i + $j] -ge 32 -and $b[$i + $j] -le 126) { $asc += [char]$b[$i + $j] } else { $asc += '.' }
  }
  '{0,6}: {1,-48} {2}' -f $i, $hex, $asc
}
