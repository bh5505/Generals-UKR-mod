# R04-TopChunks.ps1 - list the TOP-LEVEL chunk ids of a w3d (no recursion), to find where
# ANIMATION actually lives in the tree.
param([Parameter(Mandatory=$true)][string]$Model)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
$b = [IO.File]::ReadAllBytes($Model)
$pos = 0
$n = 0
while (($pos + 8) -le $b.Length) {
  $cid = U32 $b $pos
  $raw = U32 $b ($pos + 4)
  $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
  $size = $raw -band 0x7FFFFFFFL
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { Write-Host ('OVERRUN at ' + $pos); break }
  Write-Host ('  top#{0,-3} id=0x{1:X} size={2,-8} hasSub={3}' -f $n, $cid, $size, $hasKids)
  $pos = $cend
  $n++
}
Write-Host ('top-level chunks: ' + $n)
