# A19-BigFind.ps1 - find an ASCII string in a .big archive's file names AND payloads (bounded).
param([string]$BigPath, [string]$Needle, [int]$MaxHits = 6)
$ErrorActionPreference = 'Stop'
$bytes = [System.IO.File]::ReadAllBytes($BigPath)
$needle = [System.Text.Encoding]::ASCII.GetBytes($Needle)
$n = [System.BitConverter]::ToUInt32($bytes, 8)
$pos = 16
$hits = 0
for ($i = 0; $i -lt $n -and $hits -lt $MaxHits; $i++) {
  $off = [System.BitConverter]::ToUInt32($bytes, $pos)
  $sz = [System.BitConverter]::ToUInt32($bytes, $pos + 4)
  $e = $pos + 8
  while ($bytes[$e] -ne 0) { $e++ }
  $name = [System.Text.Encoding]::ASCII.GetString($bytes, $pos + 8, $e - $pos - 8)
  $pos = $e + 1
  if ($name -like ('*' + $Needle + '*')) { Write-Host ('NAME HIT: ' + $name); $hits++; continue }
  if ($sz -gt 200000) { continue }
  $found = $false
  $end = [Math]::Min($off + $sz, $bytes.Length) - $needle.Length
  for ($j = $off; $j -le $end; $j += 1) {
    if ($bytes[$j] -eq $needle[0]) {
      $ok = $true
      for ($k = 1; $k -lt $needle.Length; $k++) { if ($bytes[$j+$k] -ne $needle[$k]) { $ok = $false; break } }
      if ($ok) { $found = $true; break }
    }
  }
  if ($found) { Write-Host ('PAYLOAD HIT: ' + $name); $hits++ }
}
Write-Host ('done, ' + $hits + ' hits')
