# A19-ListMaps.ps1 - list skirmish map directory names from MapsZH.big (fast .NET pass).
$big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\MapsZH.big'
$b = [System.IO.File]::ReadAllBytes($big)
$n = [System.BitConverter]::ToUInt32($b, 8)
$pos = 16
$seen = @{}
for ($i = 0; $i -lt $n -and ($pos + 9) -lt $b.Length; $i++) {
  $off = [System.BitConverter]::ToUInt32($b, $pos)
  $sz = [System.BitConverter]::ToUInt32($b, $pos + 4)
  $e = $pos + 8
  while ($e -lt $b.Length -and $b[$e] -ne 0) { $e++ }
  if ($e -ge $b.Length) { break }
  $name = [System.Text.Encoding]::ASCII.GetString($b, $pos + 8, $e - $pos - 8)
  if ($name.EndsWith('.map', [System.StringComparison]::OrdinalIgnoreCase)) {
    $parts = $name -split '\\'
    if ($parts.Count -ge 2) { $seen[$parts[1]] = 1 }
  }
  $pos = $e + 1
}
$seen.Keys | Sort-Object
