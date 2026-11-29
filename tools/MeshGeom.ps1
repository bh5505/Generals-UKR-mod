# MeshGeom.ps1 - verify each mesh chunk actually carries vertices/triangles.
# A mesh with 0 vertices or 0 triangles renders as nothing (invisible building)
# even though names, hierarchy and textures all resolve.
param([string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D')
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$totalMeshes = 0; $emptyMeshes = 0; $filesBad = 0
foreach ($f in (Get-ChildItem $Dir -Filter '*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $stats = New-Object System.Collections.Generic.List[object]
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x1F -and $size -ge 116) {
        # MESH_HEADER3: Name[16] @+8, ..., NumVertices @+56? -> read attributes defensively below
        $nm = Str $b ($data + 8) 16
        # NumVertices / NumTris live in the mesh header; offsets per W3dMeshHeader3Struct:
        #   NumTris u32, NumVertices u32 at payload +0x20 / +0x24 (after version/attrs/name/container...)
        # Fall back: count VERTEX chunks and TRI chunks inside this mesh.
        $nv = 0; $nt = 0
        function CountKids([int]$cs, [int]$ce) {
          $q = $cs
          while ($q + 8 -le $ce) {
            $kid = U32 $b $q
            $kraw = U32 $b ($q + 4)
            $ksz = $kraw -band 0x7FFFFFFF
            $kd = $q + 8
            if ($ksz -le 0) { break }
            if (($kd + $ksz) -gt $ce) { break }
            if ($kid -eq 0x2) { $script:nv++ }
            elseif ($kid -eq 0x20) { $script:nt++ }
            elseif ($kraw -band 0x80000000) { CountKids $kd ($kd + $ksz) }
            $q = $kd + $ksz
          }
        }
        $script:nv = 0; $script:nt = 0
        CountKids $data ($data + $size)
        $stats.Add([pscustomobject]@{ Name = $nm; Vert = $script:nv; Tri = $script:nt })
      }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  Walk 0 $b.Length
  $empty = @($stats | Where-Object { $_.Vert -eq 0 -or $_.Tri -eq 0 })
  $totalMeshes += $stats.Count
  if ($empty.Count -gt 0) {
    $emptyMeshes += $empty.Count
    $filesBad++
    '{0,-22} meshes={1,3}  EMPTY/NO-GEOMETRY={2}' -f $f.Name, $stats.Count, $empty.Count
    $empty | Select-Object -First 5 | ForEach-Object { '      ! ' + $_.Name + '  verts=' + $_.Vert + ' tris=' + $_.Tri }
  } else {
    '{0,-22} meshes={1,3}  all have geometry' -f $f.Name, $stats.Count
  }
}
''
"meshes total: $totalMeshes  empty: $emptyMeshes  files affected: $filesBad"
