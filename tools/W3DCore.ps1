# W3D-CORE.ps1 - shared, loader-faithful W3D reader.
#
# W3D on-disk chunk header (WWLib/chunkio.h ChunkHeader, Core/Libraries/Source/WWVegas/WWLib/chunkio.h:73-92):
#     [uint32 ChunkType][uint32 ChunkSize]      both LITTLE-ENDIAN
#     top bit of ChunkSize (0x80000000) = "this chunk contains sub-chunks", NOT part of the size
#     Get_Size() returns ChunkSize & 0x7FFFFFFF
# A "size" is the PAYLOAD size; the 8-byte header is NOT included.
#
# NOTE: tools\CheckBigIntegrity.ps1 and tools\FixPhantomSubObjects.ps1 both read this header as
# big-endian [size][id]. That is wrong and is the origin of the "first chunk length is 65536"
# finding: bytes 00 01 00 00 are the LE id 0x100 (HIERARCHY), which read as a BE length is 65536.
# FixPhantomSubObjects' `$id -eq 0x7` test (meaning "HLOD") matches nothing, so it silently does
# no work - verified: it reports "no 0x704 found, skipped" on a model with 28 of them.

# Real W3D never nests deeper than HLOD(700) > LOD array(702) > sub-object(704) = 3, or
# mesh(0) > prelit(23) > material_pass(38) > texture_stage(48) = 4. Cap well above that so a
# corrupt HasSub bit cannot recurse forever.
$Script:W3D_MAX_DEPTH = 8

function W3D-U32([byte[]]$d, [int]$o) {
  if ($o -lt 0 -or ($o + 3) -ge $d.Length) { return [uint32]0 }
  return ([uint32]$d[$o]) -bor ([uint32]$d[$o+1] -shl 8) -bor ([uint32]$d[$o+2] -shl 16) -bor ([uint32]$d[$o+3] -shl 24)
}
function W3D-F32([byte[]]$d, [int]$o) {
  if ($o -lt 0 -or ($o + 3) -ge $d.Length) { return [single]0 }
  return [BitConverter]::ToSingle($d, $o)
}
function W3D-StrN([byte[]]$d, [int]$o, [int]$n) {
  if ($o -lt 0 -or $o -ge $d.Length -or $n -le 0) { return '' }
  $lim = [Math]::Min($o + $n, $d.Length)
  $e = $o
  while ($e -lt $lim -and $d[$e] -ne 0) { $e++ }
  if ($e -le $o) { return '' }
  return [Text.Encoding]::ASCII.GetString($d, $o, $e - $o)
}
function W3D-HasNul([byte[]]$d, [int]$o, [int]$n) {
  if ($o -lt 0 -or $o -ge $d.Length) { return $false }
  $lim = [Math]::Min($o + $n, $d.Length)
  for ($i = $o; $i -lt $lim; $i++) { if ($d[$i] -eq 0) { return $true } }
  return $false
}

# Enumerate the immediate children of a chunk payload.
# Returns a List of: Id, HeaderOff, PayloadOff, Size, HasSub, End.
# Stops at the first child that does not fit entirely inside [$start,$end) - a caller that cares
# about framing compares the last End against $end.
function W3D-Children([byte[]]$d, [int]$start, [int]$end) {
  $list = New-Object System.Collections.Generic.List[object]
  if ($start -lt 0) { $start = 0 }
  if ($end -gt $d.Length) { $end = $d.Length }
  $guard = 0
  $p = $start
  while ($p + 8 -le $end) {
    if ($guard++ -gt 100000) { break }
    $id  = W3D-U32 $d $p
    $raw = W3D-U32 $d ($p + 4)
    $sz  = [int64]($raw -band 0x7FFFFFFF)
    $sub = [bool]($raw -band 0x80000000)
    $po  = $p + 8
    $ce  = $po + $sz
    if ($ce -gt $end -or $ce -le $p) {
      # overruns the parent (or is degenerate): report it and stop, do not walk into it
      $list.Add([pscustomobject]@{ Id = [int64]$id; HeaderOff = $p; PayloadOff = $po; Size = [int64]$sz; HasSub = $sub; End = $ce; Overrun = $true })
      break
    }
    $list.Add([pscustomobject]@{ Id = [int64]$id; HeaderOff = $p; PayloadOff = $po; Size = [int64]$sz; HasSub = $sub; End = $ce; Overrun = $false })
    $p = $ce
  }
  return ,$list
}

# Walk a whole file tree, calling $visit for each chunk. Depth-bounded.
function W3D-Walk([byte[]]$d, [scriptblock]$visit) {
  $stack = New-Object System.Collections.Generic.Stack[object]
  foreach ($c in (W3D-Children $d 0 $d.Length)) { $stack.Push(@($c, 0)) }
  $guard = 0
  while ($stack.Count -gt 0) {
    if ($guard++ -gt 200000) { break }
    $item = $stack.Pop()
    $node = $item[0]; $depth = [int]$item[1]
    & $visit $node $depth
    if ($node.HasSub -and -not $node.Overrun -and $node.Size -gt 0 -and $depth -lt $Script:W3D_MAX_DEPTH) {
      foreach ($k in (W3D-Children $d $node.PayloadOff $node.End)) { $stack.Push(@($k, ($depth + 1))) }
    }
  }
}
