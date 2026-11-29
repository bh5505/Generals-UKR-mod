# scanuv.ps1 - brute-force scan for 0x4A (vertex-texcoords) chunks and report the raw floats.
# Ignores tree structure: finds [50 00 00 00][size LE] headers at any offset, keeps the ones
# whose payload parses as a plausible uv pair array.
param([Parameter(Mandatory=$true)][string]$Path)
$b = [IO.File]::ReadAllBytes($Path)
Write-Host ("=== " + [IO.Path]::GetFileName($Path) + "  " + $b.Length + " B")
$found = 0
for ($i = 0; $i -lt ($b.Length - 8); $i++) {
  if ($b[$i] -ne 0x4A -or $b[$i+1] -ne 0 -or $b[$i+2] -ne 0 -or $b[$i+3] -ne 0) { continue }
  $raw = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
  $sz = $raw -band 0x7FFFFFFF
  if ($sz -le 0 -or $sz -gt 400000) { continue }
  if (($i + 8 + $sz) -gt $b.Length) { continue }
  if (($sz % 8) -ne 0) { continue }
  # sanity: all floats finite and in a sane range
  $cnt = [int]($sz / 8)
  if ($cnt -lt 3) { continue }
  $ok = $true
  $minU = 1e30; $maxU = -1e30; $minV = 1e30; $maxV = -1e30
  for ($q = 0; $q -lt $cnt; $q++) {
    $o = $i + 8 + $q * 8
    $u = [BitConverter]::ToSingle($b, $o); $v = [BitConverter]::ToSingle($b, $o + 4)
    if ([double]::IsNaN($u) -or [double]::IsNaN($v) -or [double]::IsInfinity($u) -or [double]::IsInfinity($v)) { $ok = $false; break }
    if ([Math]::Abs($u) -gt 1e4 -or [Math]::Abs($v) -gt 1e4) { $ok = $false; break }
    if ($u -lt $minU) { $minU = $u }; if ($u -gt $maxU) { $maxU = $u }
    if ($v -lt $minV) { $minV = $v }; if ($v -gt $maxV) { $maxV = $v }
  }
  if (-not $ok) { continue }
  $found++
  Write-Host ("0x4A at {0,7}  size {1,6}  n={2,5}  u[{3:N3}..{4:N3}]  v[{5:N3}..{6:N3}]" -f $i, $sz, $cnt, $minU, $maxU, $minV, $maxV)
  $show = [Math]::Min($cnt, 4)
  for ($q = 0; $q -lt $show; $q++) {
    $o = $i + 8 + $q * 8
    Write-Host ("     [{0}] u={1:N4} v={2:N4}" -f $q, [BitConverter]::ToSingle($b,$o), [BitConverter]::ToSingle($b,$o+4))
  }
  if ($found -ge 8) { Write-Host "  ... (stopping after 8)"; break }
}
if ($found -eq 0) { Write-Host "NO 0x4A chunk found with 8-byte records" }
