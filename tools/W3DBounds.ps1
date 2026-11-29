# W3DBounds.ps1 - union bounding box of every mesh in a w3d (header Min/Max fields).
# Used to work out where a standalone add-on model must sit relative to a building origin.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$minX = 1e30; $minY = 1e30; $minZ = 1e30; $maxX = -1e30; $maxY = -1e30; $maxZ = -1e30
$n = 0
function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x1F -and $size -ge 116) {
      $script:n++
      $mn = @((F32 $b ($data+76)), (F32 $b ($data+80)), (F32 $b ($data+84)))
      $mx = @((F32 $b ($data+88)), (F32 $b ($data+92)), (F32 $b ($data+96)))
      $nm = Str $b ($data+8) 16
      '  mesh {0,-18} min=({1:0.##},{2:0.##},{3:0.##}) max=({4:0.##},{5:0.##},{6:0.##})' -f $nm, $mn[0], $mn[1], $mn[2], $mx[0], $mx[1], $mx[2]
      if ($mn[0] -lt $script:minX) { $script:minX = $mn[0] }
      if ($mn[1] -lt $script:minY) { $script:minY = $mn[1] }
      if ($mn[2] -lt $script:minZ) { $script:minZ = $mn[2] }
      if ($mx[0] -gt $script:maxX) { $script:maxX = $mx[0] }
      if ($mx[1] -gt $script:maxY) { $script:maxY = $mx[1] }
      if ($mx[2] -gt $script:maxZ) { $script:maxZ = $mx[2] }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
'FILE ' + (Split-Path $Path -Leaf)
Walk 0 $b.Length
''
'UNION over {0} meshes: X [{1:0.##} .. {2:0.##}]  Y [{3:0.##} .. {4:0.##}]  Z [{5:0.##} .. {6:0.##}]' -f $n, $minX, $maxX, $minY, $maxY, $minZ, $maxZ
'size: {0:0.##} x {1:0.##} x {2:0.##}' -f ($maxX-$minX), ($maxY-$minY), ($maxZ-$minZ)
