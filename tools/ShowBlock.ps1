param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$Pattern,
  [int]$Before = 0,
  [int]$After = 40
)
$t = Get-Content $Path
$hit = ($t | Select-String -Pattern $Pattern | Select-Object -First 1)
if (-not $hit) { "NOT FOUND: $Pattern in $Path"; exit 0 }
$s = [int]$hit.LineNumber - 1
$lo = [Math]::Max(0, $s - $Before)
$hi = [Math]::Min($t.Count - 1, $s + $After)
for ($i = $lo; $i -le $hi; $i++) { "{0,5}: {1}" -f ($i + 1), $t[$i] }
