# W3DChunkPeek.ps1 - dump raw hex of one sub-chunk inside the first mesh of a w3d.
# Usage: W3DChunkPeek.ps1 -Path x.w3d -ChunkId 0x22 -MaxBytes 64
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$ChunkId,
  [int]$MaxBytes = 64,
  [int]$Skip = 0
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
$want = [Convert]::ToInt32($ChunkId.Replace('0x',''), 16)
$hits = 0
function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq $want) {
      $script:hits++
      if ($script:hits -gt $Skip) {
        'CHUNK 0x{0:X2} at 0x{1:X} size={2}' -f $cid, $p, $size
        $n = [Math]::Min($MaxBytes, $size)
        $line = ''
        for ($i = 0; $i -lt $n; $i++) {
          $line += ('{0:X2} ' -f $b[$data + $i])
          if ((($i + 1) % 16) -eq 0) { $line += "`n" }
        }
        $line
        # also interpret as u32 where possible
        $u = @()
        for ($i = 0; $i + 4 -le $n; $i += 4) { $u += (U32 $b ($data + $i)) }
        'u32: ' + ($u -join ',')
        return
      }
    }
    if ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
Walk 0 $b.Length
if ($hits -eq 0) { "no chunk $ChunkId found" }
