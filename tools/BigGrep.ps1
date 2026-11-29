# BigGrep.ps1 - list entries in a .big matching a regex (case-insensitive).
# Traversal identical to BigExtract.ps1: header (16 B) then contiguous
# [u32 BE off][u32 BE size][NUL-terminated path] entries.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [Parameter(Mandatory=$true)][string]$Pattern
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Big)
function U32BE([byte[]]$b, [int]$o) {
  [int]$b[$o] -shl 24 -bor (([int]$b[$o+1] -shl 16) -band 0xFFFFFF) -bor (([int]$b[$o+2] -shl 8) -band 0xFFFF) -bor ([int]$b[$o+3] -band 0xFF)
}
$numFiles = U32BE $b 8
$rx = [regex]::new($Pattern, 'IgnoreCase')
$p = 16
$shown = 0
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = U32BE $b $p
  $sz  = U32BE $b ($p + 4)
  $sp = $p + 8
  $end = $sp
  while ($b[$end] -ne 0) { $end++ }
  $name = [System.Text.Encoding]::ASCII.GetString($b, $sp, $end - $sp)
  if ($rx.IsMatch($name)) {
    '{0,-60} off={1,9} size={2,9}' -f $name, $off, $sz
    $shown++
  }
  $p = $end + 1
}
"matched $shown of $numFiles entries"
