param(
  [Parameter(Mandatory=$true)][string]$In,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [int]$Parts = 4
)
$ErrorActionPreference = 'Stop'
if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
New-Item -ItemType Directory -Path $OutDir | Out-Null
$t = Get-Content $In

# collect block start line numbers (0-based): lines matching ^Object\s (incl. ObjectReskin)
$startIdx = @()
for ($i = 0; $i -lt $t.Count; $i++) {
  if ($t[$i] -match '^(Object|ObjectReskin)\s') { $startIdx += $i }
}
# block boundaries: each block runs from its start to the next start - 1 (file ends with last End)
$n = $startIdx.Count
$per = [Math]::Ceiling($n / $Parts)
for ($p = 0; $p -lt $Parts; $p++) {
  $lo = $p * $per
  $hi = [Math]::Min($n - 1, $lo + $per - 1)
  if ($lo -ge $n) { break }
  $from = $startIdx[$lo]
  # header (first 3 lines) + blocks
  $out = @()
  if ($p -eq 0) { $out += $t[0..([Math]::Min(2, $from - 1))] }
  for ($b = $lo; $b -le $hi; $b++) {
    $s = $startIdx[$b]
    $e = if ($b + 1 -lt $n) { $startIdx[$b + 1] - 1 } else { $t.Count - 1 }
    $out += $t[$s..$e]
    $out += ''
  }
  $fn = Join-Path $OutDir ("part{0}.ini" -f ($p + 1))
  Set-Content -Path $fn -Value $out -Encoding ASCII
  "part{0}: {1} blocks -> {2} lines" -f ($p + 1), ($hi - $lo + 1), $out.Count
}
