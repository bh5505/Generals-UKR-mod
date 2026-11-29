# BigDiff.ps1 - compare the entry NAME SETS of two .big archives.
#
# WHY: if two archives built from the "same" tree boot differently, the difference must be
# in the archive. This prints entry counts, the symmetric difference of names, and per-file
# size deltas, so a boot difference can be traced to a concrete file.
param(
  [Parameter(Mandatory=$true)][string]$A,
  [Parameter(Mandatory=$true)][string]$B
)
$ErrorActionPreference = 'Stop'

function Get-BigEntries([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  if ([Text.Encoding]::ASCII.GetString($b, 0, 4) -ne 'BIGF') { throw "not a BIG: $path" }
  $list = New-Object System.Collections.ArrayList
  # index entries: [uint32 BE dataOffset][uint32 BE size][NUL-terminated ASCII path]
  $cnt = ([int]$b[8] -shl 24) -bor (([int]$b[9] -shl 16) -band 0xFFFFFF) -bor (([int]$b[10] -shl 8) -band 0xFFFF) -bor ([int]$b[11] -band 0xFF)
  $p = 16
  for ($i = 0; $i -lt $cnt; $i++) {
    $sz = ([int]$b[$p+4] -shl 24) -bor (([int]$b[$p+5] -shl 16) -band 0xFFFFFF) -bor (([int]$b[$p+6] -shl 8) -band 0xFFFF) -bor ([int]$b[$p+7] -band 0xFF)
    $sp = $p + 8
    $e = $sp
    while ($b[$e] -ne 0) { $e++ }
    $name = [Text.Encoding]::ASCII.GetString($b, $sp, $e - $sp)
    [void]$list.Add([pscustomobject]@{ Name = $name; Size = $sz })
    $p = $e + 1
  }
  return [pscustomobject]@{ Count = $cnt; Entries = $list }
}

$ra = Get-BigEntries $A
$rb = Get-BigEntries $B
"$([IO.Path]::GetFileName($A)): $($ra.Count) entries"
"$([IO.Path]::GetFileName($B)): $($rb.Count) entries"

$na = @($ra.Entries | ForEach-Object { $_.Name })
$nb = @($rb.Entries | ForEach-Object { $_.Name })
$cmp = Compare-Object -ReferenceObject $na -DifferenceObject $nb -CaseSensitive:$false

$onlyA = @($cmp | Where-Object { $_.SideIndicator -eq '<=' } | ForEach-Object { $_.InputObject })
$onlyB = @($cmp | Where-Object { $_.SideIndicator -eq '=>' } | ForEach-Object { $_.InputObject })
"only in A: $($onlyA.Count)"
$onlyA | Select-Object -First 40 | ForEach-Object { "   A-only: $_" }
"only in B: $($onlyB.Count)"
$onlyB | Select-Object -First 40 | ForEach-Object { "   B-only: $_" }

$ha = @{}
foreach ($e in $ra.Entries) { $ha[$e.Name.ToLowerInvariant()] = $e.Size }
$diffs = @(
  foreach ($e in $rb.Entries) {
    $k = $e.Name.ToLowerInvariant()
    if ($ha.ContainsKey($k) -and $ha[$k] -ne $e.Size) {
      [pscustomobject]@{ Name = $e.Name; A = $ha[$k]; B = $e.Size; Delta = ($e.Size - $ha[$k]) }
    }
  }
)
$diffs = @($diffs | Sort-Object { [math]::Abs($_.Delta) } -Descending)
"size differs: $($diffs.Count)"
$diffs | Select-Object -First 30 | ForEach-Object { "   {0}  A={1} B={2} d={3}" -f $_.Name, $_.A, $_.B, $_.Delta }
