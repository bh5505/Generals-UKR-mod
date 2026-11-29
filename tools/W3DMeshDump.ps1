# W3DMeshDump.ps1 - deep dump of every 0x00 MESH chunk in a w3d: header fields + all sub-chunks,
# sample vertices/triangles/texcoords, vertex material + shader bytes, texture names.
# Read-only diagnostic used to reverse-engineer the exact chunk layout (do not guess offsets).
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$MaxMeshes = 3,
  [int]$SampleVerts = 6
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$script:meshNo = 0
function ChunkName([int]$cid) {
  switch ($cid) {
    0x00 {'MESH'} 0x02 {'VERTICES'} 0x03 {'VERTEX_NORMALS'} 0x20 {'TRIANGLES'}
    0x22 {'SHADEINDICES'} 0x28 {'MATERIAL_INFO'} 0x29 {'SHADERS'} 0x2A {'VERTEX_MATERIALS'}
    0x2B {'VERTEX_MATERIAL'} 0x2C {'VMAT_NAME'} 0x2D {'VMAT_INFO'} 0x2E {'MAPPER_ARGS0'}
    0x2F {'MAPPER_ARGS1'} 0x30 {'TEXTURES'} 0x31 {'TEXTURE'} 0x32 {'TEXTURE_NAME'}
    0x38 {'MATERIAL_PASS'} 0x39 {'VERTEX_MATERIAL_IDS'} 0x3A {'SHADER_IDS'} 0x3B {'DCG'}
    0x48 {'TEXTURE_STAGE'} 0x49 {'TEXTURE_IDS'} 0x4A {'STAGE_TEXCOORDS'} 0x90 {'AABTREE'}
    0x1F {'MESH_HEADER3'}
    default { ('0x{0:X8}' -f $cid) }
  }
}

function DumpChildren([int]$start, [int]$end, [int]$indent) {
  $pad = ' ' * $indent
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    $cend = $data + $size
    if ($size -le 0 -or $cend -gt $end) { break }
    $sub = [bool]($raw -band 0x80000000)
    '{0}+ {1,-20} id=0x{2:X2} size={3} {4}' -f $pad, (ChunkName $cid), $cid, $size, $(if ($sub) { 'SUB' } else { '' })
    if ($cid -eq 0x1F -and $size -ge 108) {
      $h = $data
      '{0}   Version=0x{1:X8} Attr=0x{2:X8} Mesh=[{3}] Container=[{4}]' -f $pad, (U32 $b $h), (U32 $b ($h+4)), (Str $b ($h+8) 16), (Str $b ($h+24) 16)
      '{0}   Tris={1} Verts={2} Mats={3} DmgStages={4} SortLevel={5} PrelitV={6} Future={7} VChan=0x{8:X} FChan=0x{9:X}' -f $pad, (U32 $b ($h+40)), (U32 $b ($h+44)), (U32 $b ($h+48)), (U32 $b ($h+52)), (U32 $b ($h+56)), (U32 $b ($h+60)), (U32 $b ($h+64)), (U32 $b ($h+68)), (U32 $b ($h+72))
      '{0}   Min=({1:0.###},{2:0.###},{3:0.###}) Max=({4:0.###},{5:0.###},{6:0.###}) SphC=({7:0.###},{8:0.###},{9:0.###}) SphR={10:0.###}' -f $pad, (F32 $b ($h+76)), (F32 $b ($h+80)), (F32 $b ($h+84)), (F32 $b ($h+88)), (F32 $b ($h+92)), (F32 $b ($h+96)), (F32 $b ($h+100)), (F32 $b ($h+104)), (F32 $b ($h+108)), (F32 $b ($h+112))
    }
    elseif ($cid -eq 0x02 -and $size -ge 12) {
      for ($i = 0; $i -lt [Math]::Min($SampleVerts, [int]($size/12)); $i++) {
        $o = $data + $i * 12
        '{0}     v[{1}] ({2:0.####}, {3:0.####}, {4:0.####})' -f $pad, $i, (F32 $b $o), (F32 $b ($o+4)), (F32 $b ($o+8))
      }
    }
    elseif ($cid -eq 0x03 -and $size -ge 9) {
      for ($i = 0; $i -lt [Math]::Min(3, [int]($size/12)); $i++) {
        $o = $data + $i * 12
        '{0}     n[{1}] ({2:0.###}, {3:0.###}, {4:0.###})' -f $pad, $i, (F32 $b $o), (F32 $b ($o+4)), (F32 $b ($o+8))
      }
    }
    elseif ($cid -eq 0x20 -and $size -ge 32) {
      # W3dTriStruct = Vindex[3] u32, Attributes u32, Normal 3xf32, Dist f32 = 32 bytes
      for ($i = 0; $i -lt [Math]::Min(6, [int]($size/32)); $i++) {
        $o = $data + $i * 32
        '{0}     t[{1}] idx=({2},{3},{4}) attrs=0x{5:X6} n=({6:0.###},{7:0.###},{8:0.###}) d={9:0.###}' -f $pad, $i, (U32 $b $o), (U32 $b ($o+4)), (U32 $b ($o+8)), (U32 $b ($o+12)), (F32 $b ($o+16)), (F32 $b ($o+20)), (F32 $b ($o+24)), (F32 $b ($o+28))
      }
    }
    elseif ($cid -eq 0x4A -and $size -ge 8) {
      for ($i = 0; $i -lt [Math]::Min(5, [int]($size/8)); $i++) {
        $o = $data + $i * 8
        '{0}     uv[{1}] ({2:0.####}, {3:0.####})' -f $pad, $i, (F32 $b $o), (F32 $b ($o+4))
      }
    }
    elseif ($cid -eq 0x2D -and $size -ge 32) {
      '{0}     VMAT attr=0x{1:X8} amb=({2},{3},{4}) dif=({5},{6},{7}) spc=({8},{9},{10}) emi=({11},{12},{13}) shin={14:0.###} op={15:0.###} tr={16:0.###}' -f $pad, `
        (U32 $b $data), $b[$data+4], $b[$data+5], $b[$data+6], $b[$data+8], $b[$data+9], $b[$data+10], $b[$data+12], $b[$data+13], $b[$data+14], $b[$data+16], $b[$data+17], $b[$data+18], (F32 $b ($data+20)), (F32 $b ($data+24)), (F32 $b ($data+28))
    }
    elseif ($cid -eq 0x29) {
      for ($i = 0; $i -lt [Math]::Min(3, [int]($size/16)); $i++) {
        $o = $data + $i * 16
        '{0}     shader[{1}] dc={2} dm={3} cm={4} db={5} fog={6} pg={7} sg={8} sb={9} tex={10} dcf={11} daf={12} preset={13} at={14} pdcf={15} pdaf={16} pad={17}' -f $pad, $i, $b[$o], $b[$o+1], $b[$o+2], $b[$o+3], $b[$o+4], $b[$o+5], $b[$o+6], $b[$o+7], $b[$o+8], $b[$o+9], $b[$o+10], $b[$o+11], $b[$o+12], $b[$o+13], $b[$o+14], $b[$o+15]
      }
    }
    elseif ($cid -eq 0x28 -and $size -ge 16) {
      '{0}     PASSES={1} VMATS={2} SHADERS={3} TEXTURES={4}' -f $pad, (U32 $b $data), (U32 $b ($data+4)), (U32 $b ($data+8)), (U32 $b ($data+12))
    }
    elseif ($cid -eq 0x32) { '{0}     TEXTURE = [{1}]' -f $pad, (Str $b $data ([Math]::Min($size,64))) }
    elseif ($cid -eq 0x2C) { '{0}     VMATNAME = [{1}]' -f $pad, (Str $b $data ([Math]::Min($size,64))) }
    elseif ($cid -eq 0x2E -or $cid -eq 0x2F) { '{0}     ARGS = [{1}]' -f $pad, (Str $b $data ([Math]::Min($size,200))) }
    elseif ($cid -eq 0x39 -or $cid -eq 0x3A -or $cid -eq 0x49) {
      '{0}     ids = [{1}]' -f $pad, ((0..([Math]::Min(3,[int]($size/4))-1) | ForEach-Object { U32 $b ($data + $_*4) }) -join ',')
    }
    if ($sub) { DumpChildren $data $cend ($indent + 2) }
    $p = $cend
  }
}

$script:meshNo = 0
$p = 0
while ($p + 8 -le $b.Length) {
  $cid = U32 $b $p
  $raw = U32 $b ($p + 4)
  $size = $raw -band 0x7FFFFFFF
  $data = $p + 8
  $cend = $data + $size
  if ($size -le 0 -or $cend -gt $b.Length) { break }
  if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
    $script:meshNo++
    ''
    '=== MESH chunk #{0} @0x{1:X}  size=0x{2:X} ({2})' -f $script:meshNo, $p, $size
    DumpChildren $data $cend 0
    if ($script:meshNo -ge $MaxMeshes) { break }
  }
  elseif ($raw -band 0x80000000) {
    # nested containers at top level: scan for mesh chunks one level deep
    $q = $data
    while ($q + 8 -le $cend) {
      $c2 = U32 $b $q
      $r2 = U32 $b ($q + 4)
      $s2 = $r2 -band 0x7FFFFFFF
      $d2 = $q + 8
      if ($s2 -le 0 -or ($d2 + $s2) -gt $cend) { break }
      if ($c2 -eq 0x00 -and ($r2 -band 0x80000000)) {
        $script:meshNo++
        ''
        '=== MESH chunk #{0} @0x{1:X} (nested)  size=0x{2:X} ({2})' -f $script:meshNo, $q, $s2
        DumpChildren $d2 ($d2 + $s2) 0
        if ($script:meshNo -ge $MaxMeshes) { break }
      }
      $q = $d2 + $s2
    }
  }
  $p = $cend
}
