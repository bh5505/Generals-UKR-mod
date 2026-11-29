# W3DRebuild.ps1 - generic .w3d chunk-tree parse/serialize with TEXTURE_NAME (0x32) remap.
# Round-trips byte-identically when no remap is given (verified).
# Chunk layout: [u32 id LE][u32 size LE (MSB = has subchunks, low31 = byte size)][payload][children...]
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$Dst,
  [hashtable]$TextureMap = @{},
  [string]$MapFile,
  [switch]$VerifyRoundtripOnly
)
$ErrorActionPreference = 'Stop'
if ($MapFile) {
  foreach ($l in (Get-Content $MapFile)) {
    if ($l -and $l -notmatch '^\s*#') {
      $parts = $l -split "`t"
      if ($parts.Count -eq 2) { $TextureMap[$parts[0]] = $parts[1] }
    }
  }
}
$b = [System.IO.File]::ReadAllBytes($Src)

function GetU32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}

# ---- parse ----
$script:texRenamed = 0
function Parse([int]$pos, [int]$end) {
  $nodes = New-Object System.Collections.Generic.List[object]
  while (($pos + 8) -le $end) {
    $cid = GetU32 $b $pos
    $raw = GetU32 $b ($pos + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) { throw "chunk overflow at $pos (id=0x{0:X8})" -f $cid }
    $payload = New-Object byte[] $size
    [Array]::Copy($b, $data, $payload, 0, $size)
    $children = $null
    if ($raw -band 0x80000000) {
      # pre-scan: sum child chunk extents to find the payload length (bytes before first child)
      $cp = $data; $csum = 0
      while (($cp + 8) -le $cend) {
        $csz = (GetU32 $b ($cp + 4)) -band 0x7FFFFFFF
        $cp += 8 + $csz
        $csum += 8 + $csz
      }
      $plen = $size - $csum
      if ($plen -lt 0) { throw "child overflow at $pos (id=0x{0:X8})" -f $cid }
      if ($plen -eq 0) { $payload = New-Object byte[] 0 } else { $np2 = New-Object byte[] $plen; [Array]::Copy($b, $data, $np2, 0, $plen); $payload = $np2 }
      $children = Parse ($data + $plen) $cend
    }
    if ($cid -eq 0x32 -and $size -gt 0 -and $script:TextureMap.Count -gt 0) {
      $e = 0
      while ($e -lt $size -and $payload[$e] -ne 0) { $e++ }
      $nm = [System.Text.Encoding]::ASCII.GetString($payload, 0, $e)
      $hit = $script:TextureMap[$nm]
      if ($null -ne $hit) {
        $nb = [System.Text.Encoding]::ASCII.GetBytes($hit)
        $np = New-Object byte[] ($nb.Length + 1)
        [Array]::Copy($nb, 0, $np, 0, $nb.Length)
        $payload = $np
        $script:texRenamed++
      }
    }
    $nodes.Add(@{ Id = $cid; Raw = $raw; Data = $payload; Children = $children })
    $pos = $cend
  }
  return $nodes
}

$root = Parse 0 $b.Length

# ---- serialize ----
function NodeSize($node) {
  $s = $node.Data.Length
  if ($node.Children) { foreach ($c in $node.Children) { $s += 8 + (NodeSize $c) } }
  return $s
}
$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
function Emit($node) {
  $size = NodeSize $node
  $hasKids = $null -ne $node.Children
  $raw = $size
  if ($hasKids) { $raw = $raw -bor 0x80000000 }
  $bw.Write([byte]($node.Id -band 0xFF)); $bw.Write([byte](($node.Id -shr 8) -band 0xFF)); $bw.Write([byte](($node.Id -shr 16) -band 0xFF)); $bw.Write([byte](($node.Id -shr 24) -band 0xFF))
  $bw.Write([byte]($raw -band 0xFF)); $bw.Write([byte](($raw -shr 8) -band 0xFF)); $bw.Write([byte](($raw -shr 16) -band 0xFF)); $bw.Write([byte](($raw -shr 24) -band 0xFF))
  $bw.Write($node.Data)
  if ($hasKids) { foreach ($c in $node.Children) { Emit $c } }
}
foreach ($n in $root) { Emit $n }
$bw.Flush()
$out = New-Object byte[] ([int]$ms.Length)
$ms.Position = 0
$ms.Read($out, 0, $out.Length) | Out-Null

if ($VerifyRoundtripOnly) {
  $a = (Get-FileHash $Src -Algorithm SHA1).Hash
  $tmp = 'C:\Users\libby\Default Project\mod\work\_roundtrip.tmp.w3d'
  [System.IO.File]::WriteAllBytes($tmp, $out)
  $z = (Get-FileHash $tmp -Algorithm SHA1).Hash
  "roundtrip src=$($b.Length)B out=$($out.Length)B sha_src=$a sha_out=$z identical=$($a -eq $z)"
  return
}

[System.IO.File]::WriteAllBytes($Dst, $out)
"rebuilt {0} -> {1}  (textures renamed: {2}, {3} bytes)" -f (Split-Path $Src -Leaf), (Split-Path $Dst -Leaf), $script:texRenamed, $out.Length
