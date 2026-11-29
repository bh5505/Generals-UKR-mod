# CCXPassDump.ps1 - which texture covers which part of a mesh?
# For every top-level MESH in a w3d, for every MATERIAL_PASS (0x38):
#   texture id (0x49) -> texture name (TEXTURES list order), per-face or single,
#   polygon count, and the bounding box + z-profile of the triangles that pass draws.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0 -and ($raw -band 0x80000000)) {
    $name = ''; $tris = 0; $verts = 0
    $texs = New-Object System.Collections.Generic.List[string]
    $vx = New-Object System.Collections.Generic.List[object]
    $triIdx = New-Object System.Collections.Generic.List[object]
    $passInfo = New-Object System.Collections.Generic.List[object]
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p; $raw2 = U32 $b ($p + 4); $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) {
        $name = StrA $b ($d2 + 8) 16; $tris = U32 $b ($d2 + 40); $verts = U32 $b ($d2 + 44)
      }
      elseif ($cid2 -eq 0x02) {
        $nv = [int]($size2 / 12)
        for ($i = 0; $i -lt $nv; $i++) {
          $o = $d2 + $i * 12
          $vx.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) })
        }
      }
      elseif ($cid2 -eq 0x20) {
        $nt = [int]($size2 / 32)
        for ($i = 0; $i -lt $nt; $i++) {
          $o = $d2 + $i * 32
          $triIdx.Add([pscustomobject]@{ A = (U32 $b $o); B = (U32 $b ($o + 4)); C = (U32 $b ($o + 8)) })
        }
      }
      elseif ($cid2 -eq 0x30) {
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x31) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x32) { $texs.Add((StrA $b $d4 $s4)) }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      elseif ($cid2 -eq 0x38) {
        $q = $d2; $texId = $null; $texIds = $null; $shaderIds = $null
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x48) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x49) {
                if ($s4 -eq 4) { $texId = U32 $b $d4 }
                else { $texIds = New-Object System.Collections.Generic.List[int]; $n4 = [int]($s4 / 4); for ($k = 0; $k -lt $n4; $k++) { $texIds.Add((U32 $b ($d4 + $k * 4))) } }
              }
              $r = $d4 + $s4
            }
          }
          elseif ($c3 -eq 0x3A) {
            if ($s3 -eq 4) { $shaderIds = 'single' } else { $shaderIds = 'per-face(' + [int]($s3 / 4) + ')' }
          }
          $q = $d3 + $s3
        }
        $passInfo.Add([pscustomobject]@{ TexId = $texId; TexIds = $texIds; Shader = $shaderIds })
      }
      $p = $e2
    }

    "MESH [$name]  tris=$tris verts=$verts  passes=$($passInfo.Count)  textures=$($texs.Count)"
    $ti = 0
    foreach ($pi in $passInfo) {
      $set = New-Object System.Collections.Generic.List[object]
      if ($null -ne $pi.TexIds) {
        for ($i = 0; $i -lt $triIdx.Count -and $i -lt $pi.TexIds.Count; $i++) {
          if ($pi.TexIds[$i] -eq 0) { $set.Add($triIdx[$i]) }
        }
        $label = 'per-face, faces with texid 0'
      } else {
        $take = 0
        if ($pi.TexId -eq 0) { $take = $triIdx.Count }
        for ($i = 0; $i -lt $take; $i++) { $set.Add($triIdx[$i]) }
        $label = 'all faces'
      }
      $tname = if ($null -ne $pi.TexId -and $pi.TexId -lt $texs.Count) { $texs[$pi.TexId] } else { '(none)' }
      $minx = 1e9; $maxx = -1e9; $miny = 1e9; $maxy = -1e9; $minz = 1e9; $maxz = -1e9
      foreach ($t in $set) {
        foreach ($ix in @($t.A, $t.B, $t.C)) {
          if ($ix -ge $vx.Count) { continue }
          $v = $vx[$ix]
          if ($v.X -lt $minx) { $minx = $v.X }; if ($v.X -gt $maxx) { $maxx = $v.X }
          if ($v.Y -lt $miny) { $miny = $v.Y }; if ($v.Y -gt $maxy) { $maxy = $v.Y }
          if ($v.Z -lt $minz) { $minz = $v.Z }; if ($v.Z -gt $maxz) { $maxz = $v.Z }
        }
      }
      '  pass{0} texid={1} ({2}) faces={3} X[{4,7:N1},{5,7:N1}] Y[{6,7:N1},{7,7:N1}] Z[{8,6:N1},{9,6:N1}] shader={10}' -f `
        $ti, $pi.TexId, $tname, $set.Count, $minx, $maxx, $miny, $maxy, $minz, $maxz, $pi.Shader
      $ti++
    }
    '  texture table:'
    for ($i = 0; $i -lt $texs.Count; $i++) { '    [{0,2}] {1}' -f $i, $texs[$i] }
    ''
  }
  $pos = $cend
}
