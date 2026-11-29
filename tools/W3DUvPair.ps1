# W3DUvPair.ps1 - dump matching (vertex XYZ, UV) pairs for the first mesh of a w3d.
param([Parameter(Mandatory=$true)][string]$Path, [int]$MeshIndex = 1)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
$mi = 0
function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
      $script:mi++
      if ($script:mi -eq $MeshIndex) { Dump $data ($data + $size); return }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
function Dump([int]$s, [int]$e) {
  $verts = $null; $vc = 0; $uvs = $null; $uc = 0
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x02) { $verts = $data; $vc = [int]($size/12) }
    if ($raw -band 0x80000000) {
      # search nested for 0x4A
      $q = $data
      while ($q + 8 -le ($data + $size)) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
        if ($s2 -le 0 -or ($d2 + $s2) -gt ($data + $size)) { break }
        if ($c2 -eq 0x4A -and -not $uvs) { $uvs = $d2; $uc = [int]($s2/8) }
        if ($r2 -band 0x80000000) {
          $q2 = $d2
          while ($q2 + 8 -le ($d2 + $s2)) {
            $c3 = U32 $b $q2; $r3 = U32 $b ($q2 + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q2 + 8
            if ($s3 -le 0 -or ($d3 + $s3) -gt ($d2 + $s2)) { break }
            if ($c3 -eq 0x4A -and -not $uvs) { $uvs = $d3; $uc = [int]($s3/8) }
            $q2 = $d3 + $s3
          }
        }
        $q = $d2 + $s2
      }
    }
    $p = $data + $size
  }
  "verts=$vc uvs=$uc"
  $n = [Math]::Min($vc, $uc)
  ' idx        X        Y        Z        U        V'
  for ($i = 0; $i -lt $n; $i++) {
    '{0,4} {1,8:0.00} {2,8:0.00} {3,8:0.00} {4,8:0.000} {5,8:0.000}' -f $i, `
      (F32 $b ($verts+$i*12)), (F32 $b ($verts+$i*12+4)), (F32 $b ($verts+$i*12+8)), `
      (F32 $b ($uvs+$i*8)), (F32 $b ($uvs+$i*8+4))
  }
}
Walk 0 $b.Length
