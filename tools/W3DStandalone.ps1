# =============================================================================
#  W3DStandalone.ps1  -  build a COMPLETE, valid .w3d from scratch.
# =============================================================================
#  Purpose
#  -------
#  Add NEW GEOMETRY to the UkraineMod without touching the verified building
#  models.  A standalone model is rendered by adding ONE extra
#      Draw = W3DModelDraw ModuleTag_<something>
#  module to the building object (exactly how Ukr_GLACommandCenter already
#  renders its OfficersClub flag beside UkrCmdHQ - four Draw modules at once).
#
#  What it emits (all chunk sizes exact, verified against real retail files):
#
#      HIERARCHY  0x100 SUB          <- required, HLodClass dereferences the tree
#        HIERARCHY_HEADER 0x101  (Version, Name[16], NumPivots, Center)
#        PIVOTS           0x102  (Name[16], ParentIdx, T, E, Quat) x NumPivots
#      MESH       0x00  SUB  (one per render part)
#        MESH_HEADER3     0x1F   (W3dMeshHeader3Struct, 116 bytes)
#        VERTICES         0x02
#        VERTEX_NORMALS   0x03
#        TRIANGLES        0x20   (W3dTriStruct, 32 bytes each)
#        SHADEINDICES     0x22
#        MATERIAL_INFO    0x28
#        VERTEX_MATERIALS 0x2A SUB -> VERTEX_MATERIAL 0x2B SUB -> 0x2C, 0x2D
#        SHADERS          0x29
#        TEXTURES         0x30 SUB -> TEXTURE 0x31 SUB -> TEXTURE_NAME 0x32
#        MATERIAL_PASS    0x38 SUB -> 0x39, 0x3A, TEXTURE_STAGE 0x48 SUB -> 0x49, 0x4A
#      HLOD       0x700 SUB
#        HLOD_HEADER      0x701  (Version, LodCount, Name[16], HierarchyName[16])
#        HLOD_LOD_ARRAY   0x702 SUB
#          HLOD_ARRAY_HEADER 0x703 (ModelCount, MaxScreenSize)
#          HLOD_SUB_OBJECT   0x704 (BoneIndex, Name[32])  x ModelCount
#
#  HARD RULES baked in (each one has already cost this project a bug):
#   * every HLOD sub-object name is dotted "<MODEL>.<MESH>" (bare names never
#     resolve -> invisible building, and HideSubObject on them hard-crashes)
#   * mesh ContainerName = model name, so the mesh registers as "<MODEL>.<MESH>"
#   * hierarchy name == model name and is unique (HTreeManager rejects dupes)
#   * every mesh name <= 15 chars, sub-object <= 31 chars
#   * Min/Max/SphCenter/SphRadius computed from the real vertices (bad bounds
#     make the engine cull the geometry away)
#
#  Two ways to get geometry
#  ------------------------
#   -Mode Primitives  (A) build geometry from an ASCII/JSON recipe of prisms,
#                         boxes and quads with explicit UVs.  Full control of
#                         silhouette, scale and placement.  This is the mode
#                         that produces genuinely NEW structures.
#   -Mode Donor       (B) transplant one or more ready-made 0x1F mesh chunk
#                         trees out of an existing .w3d, rename them, remap
#                         their 0x32 texture names, optionally scale/offset,
#                         and re-emit them inside a fresh standalone file.
#                         Gives defect-free real geometry (correct verts,
#                         shaders, materials) with zero vertex authoring.
#
#  Usage (examples)
#  ----------------
#    # 1. procedural model from a JSON recipe
#    powershell -NoProfile -ExecutionPolicy Bypass -File tools\W3DStandalone.ps1 `
#        -Mode Primitives -Spec mod\work\ccx\chapel-recipe.json `
#        -OutFile mod\uk\Art\W3D\UKRCCXCHURCH.w3d
#
#    # 2. donor merge: lift the tower mesh out of CBTalTower.W3D, retag + retint it
#    powershell -NoProfile -ExecutionPolicy Bypass -File tools\W3DStandalone.ps1 `
#        -Mode Donor -DonorPath mod\work\baseart\Art\W3D\CBTalTower.W3D `
#        -OutFile mod\uk\Art\W3D\UKRCCXTOWER.w3d -MeshName TOWER `
#        -Scale 0.55 -OffsetX -44 -OffsetY -68 -OffsetZ 0 `
#        -TextureMap 'PMTalTower.tga=ukr_ccxtower.tga'
#
#    # 3. same, but take a specific mesh index out of a multi-mesh file
#    ... -DonorPath X.w3d -DonorMeshIndex 3
#
#  Every run re-reads its own output and asserts the chunk tree is exactly
#  self-consistent before returning (see -SkipSelfCheck to bypass).
# =============================================================================
param(
  [ValidateSet('Primitives','Donor')]
  [string]$Mode = 'Primitives',

  # common
  [Parameter(Mandatory=$true)][string]$OutFile,
  [string]$ModelName = '',              # default: OutFile stem, upper-cased
  [switch]$SkipSelfCheck,

  # --- Primitives mode ---
  [string]$Spec = '',                   # JSON recipe (required for Primitives)

  # --- Donor mode ---
  [string]$DonorPath = '',
  [int]$DonorMeshIndex = 1,             # 1-based, order of 0x00 MESH chunks in file
  [string]$DonorMeshName = '',          # alternative: pick by mesh name
  [string]$MeshName = '',               # name to give the transplanted mesh
  [double]$Scale = 1.0,
  [double]$OffsetX = 0.0,
  [double]$OffsetY = 0.0,
  [double]$OffsetZ = 0.0,
  [double]$RotZDeg = 0.0,               # yaw applied before scale/offset
  [string[]]$TextureMap = @()           # "old.tga=new.tga" (case-insensitive)
)

$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------ constants
$MESH_ATTR_NORMAL   = 0x00000000
$SURFACE_DEFAULT    = 13              # SURFACE_TYPE_DEFAULT (matches retail meshes)
$VCHAN_LOC_NORMAL   = 0x3             # LOCATION|NORMAL, same as every retail mesh
$FCHAN_FACE         = 0x1
$MESH_VERSION       = 0x00040002      # W3D_MAKE_VERSION(4,2)
$HIER_VERSION       = 0x00040001      # W3D_MAKE_VERSION(4,1)
$HLOD_VERSION       = 0x00010000      # W3D_MAKE_VERSION(1,0)
$FLOAT_MAX          = 0x7F7FFFFF
$W3D_NAME_LEN       = 16

# ============================================================================
#  byte helpers
# ============================================================================
function U32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }

function BytesU32([uint32]$v) { return ,([BitConverter]::GetBytes([uint32]$v)) }
function BytesF32([single]$v) { return ,([BitConverter]::GetBytes([single]$v)) }

function BytesString16([string]$s) {
  # fixed 16-byte, NUL-padded
  $buf = New-Object 'byte[]' $W3D_NAME_LEN
  $n = [Math]::Min($s.Length, $W3D_NAME_LEN - 1)
  for ($i = 0; $i -lt $n; $i++) { $buf[$i] = [byte][char]$s[$i] }
  return ,$buf
}
function BytesStringNul([string]$s) {
  $buf = New-Object 'byte[]' ($s.Length + 1)
  for ($i = 0; $i -lt $s.Length; $i++) { $buf[$i] = [byte][char]$s[$i] }
  $buf[$s.Length] = 0
  return ,$buf
}

function Join-Bytes([byte[][]]$parts) {
  $len = 0
  foreach ($p in $parts) { if ($p) { $len += $p.Length } }
  $out = New-Object 'byte[]' $len
  $o = 0
  foreach ($p in $parts) {
    if ($p -and $p.Length -gt 0) { [System.Array]::Copy($p, 0, $out, $o, $p.Length); $o += $p.Length }
  }
  return ,$out
}

# Build one chunk.  $payload is the data part, $children the already-serialised
# sub-chunks.  Size written is exactly payload+children (MSB set when children
# are present) - this is the whole ball game for a readable w3d.
function New-Chunk([uint32]$id, [byte[]]$payload, [byte[]]$children) {
  $body = Join-Bytes @($payload, $children)
  $size = [uint32]$body.Length
  if ($children -and $children.Length -gt 0) { $size = [uint32]($size -bor 0x80000000) }
  # NB: 'return ,$x' is mandatory - a bare 'return $byteArray' enumerates the
  # array into the output stream and the caller receives Object[] instead of
  # byte[], which then explodes in List[byte].AddRange.
  $res = Join-Bytes @((BytesU32 $id), (BytesU32 $size), $body)
  return ,$res
}

# ============================================================================
#  mesh assembly
# ============================================================================
# A "mesh accumulator": flat-shaded vertices, per-face normals, UVs, triangles.
function New-Acc { return @{ V = New-Object System.Collections.Generic.List[double]
                             N = New-Object System.Collections.Generic.List[double]
                             U = New-Object System.Collections.Generic.List[double]
                             T = New-Object System.Collections.Generic.List[int] } }

# Add one triangle. Winding must be counter-clockwise seen from the front;
# the face normal is derived from the winding so it is always self-consistent.
function Add-Tri($acc, [double[]]$p0, [double[]]$p1, [double[]]$p2,
                        [double[]]$uv0, [double[]]$uv1, [double[]]$uv2) {
  $e1 = @(($p1[0]-$p0[0]), ($p1[1]-$p0[1]), ($p1[2]-$p0[2]))
  $e2 = @(($p2[0]-$p0[0]), ($p2[1]-$p0[1]), ($p2[2]-$p0[2]))
  $nx = ($e1[1]*$e2[2]) - ($e1[2]*$e2[1])
  $ny = ($e1[2]*$e2[0]) - ($e1[0]*$e2[2])
  $nz = ($e1[0]*$e2[1]) - ($e1[1]*$e2[0])
  $l = [Math]::Sqrt($nx*$nx + $ny*$ny + $nz*$nz)
  if ($l -le 1e-12) { return }          # degenerate, drop
  $nx = $nx/$l; $ny = $ny/$l; $nz = $nz/$l

  $base = $acc.V.Count / 3
  foreach ($p in @($p0, $p1, $p2)) {
    $acc.V.Add($p[0]); $acc.V.Add($p[1]); $acc.V.Add($p[2])
    $acc.N.Add($nx);   $acc.N.Add($ny);   $acc.N.Add($nz)
  }
  $acc.U.Add($uv0[0]); $acc.U.Add($uv0[1])
  $acc.U.Add($uv1[0]); $acc.U.Add($uv1[1])
  $acc.U.Add($uv2[0]); $acc.U.Add($uv2[1])
  $acc.T.Add($base); $acc.T.Add($base+1); $acc.T.Add($base+2)
}

# Quad p0..p3 in order around the perimeter; split 0-1-2 / 0-2-3.
function Add-Quad($acc, [double[]]$p0, [double[]]$p1, [double[]]$p2, [double[]]$p3,
                         [double[]]$uv0, [double[]]$uv1, [double[]]$uv2, [double[]]$uv3) {
  Add-Tri $acc $p0 $p1 $p2 $uv0 $uv1 $uv2
  Add-Tri $acc $p0 $p2 $p3 $uv0 $uv2 $uv3
}

function Get-AccBounds($acc) {
  $n = $acc.V.Count / 3
  if ($n -eq 0) { throw 'empty accumulator' }
  $minX = 1e30; $minY = 1e30; $minZ = 1e30
  $maxX = -1e30; $maxY = -1e30; $maxZ = -1e30
  for ($i = 0; $i -lt $n; $i++) {
    $x = $acc.V[$i*3]; $y = $acc.V[$i*3+1]; $z = $acc.V[$i*3+2]
    if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
    if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
    if ($z -lt $minZ) { $minZ = $z }; if ($z -gt $maxZ) { $maxZ = $z }
  }
  $cx = ($minX+$maxX)/2; $cy = ($minY+$maxY)/2; $cz = ($minZ+$maxZ)/2
  $r = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $dx = $acc.V[$i*3]-$cx; $dy = $acc.V[$i*3+1]-$cy; $dz = $acc.V[$i*3+2]-$cz
    $d = [Math]::Sqrt($dx*$dx+$dy*$dy+$dz*$dz)
    if ($d -gt $r) { $r = $d }
  }
  return @{ Min=@($minX,$minY,$minZ); Max=@($maxX,$maxY,$maxZ); Center=@($cx,$cy,$cz); Radius=$r }
}

# Serialise one 0x00 MESH chunk.
function New-MeshChunk($acc, [string]$container, [string]$meshName, [string]$texture) {
  $nv = [int]($acc.V.Count / 3)
  $nt = [int]($acc.T.Count / 3)
  if ($nv -eq 0 -or $nt -eq 0) { throw "mesh $meshName has no geometry" }
  if ($meshName.Length -gt ($W3D_NAME_LEN - 1)) { throw "mesh name too long: $meshName" }
  if ($container.Length -gt ($W3D_NAME_LEN - 1)) { throw "container name too long: $container" }

  $bx = Get-AccBounds $acc

  # ---- 0x1F MESH_HEADER3 (116 bytes) ----
  $h = New-Object System.Collections.Generic.List[byte]
  $h.AddRange((BytesU32 $MESH_VERSION))
  $h.AddRange((BytesU32 $MESH_ATTR_NORMAL))
  $h.AddRange((BytesString16 $meshName))
  $h.AddRange((BytesString16 $container))
  $h.AddRange((BytesU32 ([uint32]$nt)))
  $h.AddRange((BytesU32 ([uint32]$nv)))
  $h.AddRange((BytesU32 1))                       # NumMaterials
  $h.AddRange((BytesU32 0))                       # NumDamageStages
  $h.AddRange((BytesU32 0))                       # SortLevel
  $h.AddRange((BytesU32 0))                       # PrelitVersion
  $h.AddRange((BytesU32 0))                       # FutureCounts[0]
  $h.AddRange((BytesU32 $VCHAN_LOC_NORMAL))
  $h.AddRange((BytesU32 $FCHAN_FACE))
  foreach ($v in $bx.Min)    { $h.AddRange((BytesF32 ([single]$v))) }
  foreach ($v in $bx.Max)    { $h.AddRange((BytesF32 ([single]$v))) }
  foreach ($v in $bx.Center) { $h.AddRange((BytesF32 ([single]$v))) }
  $h.AddRange((BytesF32 ([single]$bx.Radius)))
  $hdr = $h.ToArray()

  # ---- 0x02 VERTICES / 0x03 NORMALS ----
  $vb = New-Object System.Collections.Generic.List[byte]
  for ($i = 0; $i -lt $acc.V.Count; $i++) { $vb.AddRange((BytesF32 ([single]$acc.V[$i]))) }
  $nb = New-Object System.Collections.Generic.List[byte]
  for ($i = 0; $i -lt $acc.N.Count; $i++) { $nb.AddRange((BytesF32 ([single]$acc.N[$i]))) }

  # ---- 0x20 TRIANGLES (W3dTriStruct = 32 B) ----
  $tb = New-Object System.Collections.Generic.List[byte]
  for ($t = 0; $t -lt $nt; $t++) {
    $i0 = $acc.T[$t*3]; $i1 = $acc.T[$t*3+1]; $i2 = $acc.T[$t*3+2]
    $tb.AddRange((BytesU32 ([uint32]$i0)))
    $tb.AddRange((BytesU32 ([uint32]$i1)))
    $tb.AddRange((BytesU32 ([uint32]$i2)))
    $tb.AddRange((BytesU32 ([uint32]$SURFACE_DEFAULT)))
    # plane normal + distance, taken from the first vertex of the face
    $nx = $acc.N[$i0*3]; $ny = $acc.N[$i0*3+1]; $nz = $acc.N[$i0*3+2]
    $px = $acc.V[$i0*3]; $py = $acc.V[$i0*3+1]; $pz = $acc.V[$i0*3+2]
    $tb.AddRange((BytesF32 ([single]$nx)))
    $tb.AddRange((BytesF32 ([single]$ny)))
    $tb.AddRange((BytesF32 ([single]$nz)))
    $tb.AddRange((BytesF32 ([single](($nx*$px)+($ny*$py)+($nz*$pz)))))
  }

  # ---- 0x22 SHADEINDICES ----
  $sb = New-Object System.Collections.Generic.List[byte]
  for ($i = 0; $i -lt $nv; $i++) { $sb.AddRange((BytesU32 ([uint32]$i))) }

  # ---- 0x28 MATERIAL_INFO ----
  $mi = Join-Bytes @((BytesU32 1), (BytesU32 1), (BytesU32 1), (BytesU32 1))

  # ---- 0x2A VERTEX_MATERIALS -> 0x2B -> 0x2C name, 0x2D info ----
  $vmName = New-Chunk 0x2C (BytesStringNul 'ccx_mat') $null
  $vmat = New-Object System.Collections.Generic.List[byte]
  $vmat.AddRange((BytesU32 0))                                        # Attributes
  $vmat.AddRange([byte[]]@(255,255,255,0))                            # Ambient
  $vmat.AddRange([byte[]]@(255,255,255,0))                            # Diffuse
  $vmat.AddRange([byte[]]@(0,0,0,0))                                  # Specular
  $vmat.AddRange([byte[]]@(0,0,0,0))                                  # Emissive
  $vmat.AddRange((BytesF32 1.0))                                      # Shininess
  $vmat.AddRange((BytesF32 1.0))                                      # Opacity
  $vmat.AddRange((BytesF32 0.0))                                      # Translucency
  $vmInfo = New-Chunk 0x2D ($vmat.ToArray()) $null
  $vm = New-Chunk 0x2B $null (Join-Bytes @($vmName, $vmInfo))
  $vms = New-Chunk 0x2A $null $vm

  # ---- 0x29 SHADERS (16 B) : the standard opaque textured shader ----
  #  DepthCompare=LEQUAL(3) DepthMask=ENABLE(1) ColorMask=0 DestBlend=ZERO(0)
  #  FogFunc=2 PriGradient=MODULATE(1) SecGradient=DISABLE(0) SrcBlend=ONE(1)
  #  Texturing=ENABLE(1) DetailColorFunc=0 DetailAlphaFunc=0 Preset=2
  #  AlphaTest=DISABLE(0) PostDetailColorFunc=0 PostDetailAlphaFunc=0 pad=2
  $shader = New-Chunk 0x29 ([byte[]]@(3,1,0,0,2,1,0,1,1,0,0,2,0,0,0,2)) $null

  # ---- 0x30 TEXTURES -> 0x31 -> 0x32 ----
  $texName = New-Chunk 0x32 (BytesStringNul $texture) $null
  $tex = New-Chunk 0x31 $null $texName
  $texs = New-Chunk 0x30 $null $tex

  # ---- 0x38 MATERIAL_PASS -> 0x39, 0x3A, 0x48 -> 0x49, 0x4A ----
  $uvB = New-Object System.Collections.Generic.List[byte]
  for ($i = 0; $i -lt $acc.U.Count; $i++) { $uvB.AddRange((BytesF32 ([single]$acc.U[$i]))) }
  $tids = New-Chunk 0x49 (BytesU32 0) $null
  $tcoords = New-Chunk 0x4A ($uvB.ToArray()) $null
  $stage = New-Chunk 0x48 $null (Join-Bytes @($tids, $tcoords))
  $pass = New-Chunk 0x38 $null (Join-Bytes @(
    (New-Chunk 0x39 (BytesU32 0) $null),
    (New-Chunk 0x3A (BytesU32 0) $null),
    $stage))

  $children = Join-Bytes @(
    (New-Chunk 0x1F $hdr $null),
    (New-Chunk 0x02 ($vb.ToArray()) $null),
    (New-Chunk 0x03 ($nb.ToArray()) $null),
    (New-Chunk 0x20 ($tb.ToArray()) $null),
    (New-Chunk 0x22 ($sb.ToArray()) $null),
    (New-Chunk 0x28 $mi $null),
    $vms, $shader, $texs, $pass)

  $res = New-Chunk 0x00 $null $children
  return ,$res
}

# ============================================================================
#  hierarchy
# ============================================================================
# $pivots: array of hashtables @{ Name; Parent = index or -1; T = @(x,y,z) }
function New-HierarchyChunk([string]$name, $pivots) {
  $n = $pivots.Count
  $hh = New-Object System.Collections.Generic.List[byte]
  $hh.AddRange((BytesU32 $HIER_VERSION))
  $hh.AddRange((BytesString16 $name))
  $hh.AddRange((BytesU32 ([uint32]$n)))
  $hh.AddRange((BytesF32 0.0)); $hh.AddRange((BytesF32 0.0)); $hh.AddRange((BytesF32 0.0))

  $pb = New-Object System.Collections.Generic.List[byte]
  foreach ($p in $pivots) {
    $pb.AddRange((BytesString16 $p.Name))
    # parent -1 must be written as 0xFFFFFFFF  (0xFFFFFFFF is Int32 -1 in PS 5.1)
    $parent = [int]$p.Parent
    if ($parent -lt 0) { $parentBits = [uint32]::MaxValue } else { $parentBits = [uint32]$parent }
    $pb.AddRange((BytesU32 $parentBits))
    $pb.AddRange((BytesF32 ([single]$p.T[0])))
    $pb.AddRange((BytesF32 ([single]$p.T[1])))
    $pb.AddRange((BytesF32 ([single]$p.T[2])))
    # Euler angles (unused by the loader when a quaternion is present) = 0
    $pb.AddRange((BytesF32 0.0)); $pb.AddRange((BytesF32 0.0)); $pb.AddRange((BytesF32 0.0))
    # identity quaternion, stored W,X,Y,Z  (verified against retail ROOTTRANSFORM)
    $pb.AddRange((BytesF32 0.0)); $pb.AddRange((BytesF32 0.0))
    $pb.AddRange((BytesF32 0.0)); $pb.AddRange((BytesF32 1.0))
  }

  $children = Join-Bytes @(
    (New-Chunk 0x101 ($hh.ToArray()) $null),
    (New-Chunk 0x102 ($pb.ToArray()) $null))
  $res = New-Chunk 0x100 $null $children
  return ,$res
}

# ============================================================================
#  HLOD
# ============================================================================
# $subs: array of @(boneIndex, "MODEL.MESH")
function New-HlodChunk([string]$model, [string]$hier, $subs) {
  $hh = New-Object System.Collections.Generic.List[byte]
  $hh.AddRange((BytesU32 $HLOD_VERSION))
  $hh.AddRange((BytesU32 1))                     # LodCount
  $hh.AddRange((BytesString16 $model))
  $hh.AddRange((BytesString16 $hier))

  $ah = Join-Bytes @((BytesU32 ([uint32]$subs.Count)), ([BitConverter]::GetBytes([uint32]$FLOAT_MAX)))
  $subBytes = New-Object System.Collections.Generic.List[byte]
  foreach ($s in $subs) {
    $nm = [string]$s[1]
    if ($nm.Length -gt 31) { throw "sub-object name too long (>31): $nm" }
    $sb = New-Object System.Collections.Generic.List[byte]
    $sb.AddRange((BytesU32 ([uint32][int]$s[0])))
    $arr = New-Object 'byte[]' 32
    for ($i = 0; $i -lt $nm.Length; $i++) { $arr[$i] = [byte][char]$nm[$i] }
    $sb.AddRange($arr)
    $subBytes.AddRange((New-Chunk 0x704 ($sb.ToArray()) $null))
  }
  $lodArr = New-Chunk 0x702 $null (Join-Bytes @((New-Chunk 0x703 $ah $null), $subBytes.ToArray()))
  $children = Join-Bytes @((New-Chunk 0x701 ($hh.ToArray()) $null), $lodArr)
  $res = New-Chunk 0x700 $null $children
  return ,$res
}

# ============================================================================
#  primitive builders  (all wind counter-clockwise seen from outside)
# ============================================================================
# Prism / frustum / cone about the Z axis.
#   sides, r0 (radius at z0), r1 (radius at z1; 0 = cone), rotDeg, cx, cy
#   uv: u0..u1 per side, vTop (smaller V = higher up the image), vBottom
function Build-Prism($acc, [int]$sides, [double]$r0, [double]$r1,
                     [double]$z0, [double]$z1, [double]$rotDeg, [double]$cx, [double]$cy,
                     [double]$u0, [double]$u1, [double]$vTop, [double]$vBottom,
                     [bool]$capTop, [bool]$capBottom) {
  $rot = $rotDeg * [Math]::PI / 180.0
  $b = New-Object 'double[,]' $sides, 2
  $t = New-Object 'double[,]' $sides, 2
  for ($k = 0; $k -lt $sides; $k++) {
    $a = $rot + 2.0 * [Math]::PI * $k / $sides
    $b[$k,0] = $cx + $r0 * [Math]::Cos($a); $b[$k,1] = $cy + $r0 * [Math]::Sin($a)
    $t[$k,0] = $cx + $r1 * [Math]::Cos($a); $t[$k,1] = $cy + $r1 * [Math]::Sin($a)
  }
  $uStep = ($u1 - $u0) / $sides
  for ($k = 0; $k -lt $sides; $k++) {
    $k2 = ($k + 1) % $sides
    $ua = $u0 + $uStep * $k; $ub = $u0 + $uStep * ($k + 1)
    if ($r1 -le 1e-9) {
      # cone / pyramid
      Add-Tri $acc @($b[$k,0], $b[$k,1], $z0) @($b[$k2,0], $b[$k2,1], $z0) @($cx, $cy, $z1) `
                  @($ua, $vBottom) @($ub, $vBottom) @((($ua+$ub)/2), $vTop)
    } else {
      Add-Quad $acc @($b[$k,0], $b[$k,1], $z0) @($b[$k2,0], $b[$k2,1], $z0) `
                    @($t[$k2,0], $t[$k2,1], $z1) @($t[$k,0], $t[$k,1], $z1) `
                    @($ua, $vBottom) @($ub, $vBottom) @($ub, $vTop) @($ua, $vTop)
    }
  }
  if ($capTop -and $r1 -gt 1e-9) {
    for ($k = 0; $k -lt $sides; $k++) {
      $k2 = ($k + 1) % $sides
      Add-Tri $acc @($cx,$cy,$z1) @($t[$k,0],$t[$k,1],$z1) @($t[$k2,0],$t[$k2,1],$z1) `
                  @((($u0+$u1)/2), $vTop) @($u0,$vTop) @($u1,$vTop)
    }
  }
  if ($capBottom -and $r0 -gt 1e-9) {
    for ($k = 0; $k -lt $sides; $k++) {
      $k2 = ($k + 1) % $sides
      Add-Tri $acc @($cx,$cy,$z0) @($b[$k2,0],$b[$k2,1],$z0) @($b[$k,0],$b[$k,1],$z0) `
                  @((($u0+$u1)/2), $vBottom) @($u1,$vBottom) @($u0,$vBottom)
    }
  }
}

# Axis-aligned box with independent width/depth, per-face U 0..1.
function Build-Box($acc, [double]$w, [double]$d, [double]$z0, [double]$z1,
                   [double]$cx, [double]$cy,
                   [double]$vTop, [double]$vBottom,
                   [bool]$capTop, [bool]$capBottom) {
  $x0 = $cx - $w/2; $x1 = $cx + $w/2
  $y0 = $cy - $d/2; $y1 = $cy + $d/2
  # rim in CCW order seen from +Z
  $p = @(
    @($x1,$y0), @($x1,$y1), @($x0,$y1), @($x0,$y0)
  )
  for ($k = 0; $k -lt 4; $k++) {
    $a = $p[$k]; $b2 = $p[($k+1) % 4]
    Add-Quad $acc @($a[0],$a[1],$z0) @($b2[0],$b2[1],$z0) @($b2[0],$b2[1],$z1) @($a[0],$a[1],$z1) `
                  @(0.0,$vBottom) @(1.0,$vBottom) @(1.0,$vTop) @(0.0,$vTop)
  }
  if ($capTop) {
    Add-Quad $acc @($x0,$y0,$z1) @($x1,$y0,$z1) @($x1,$y1,$z1) @($x0,$y1,$z1) `
                  @(0.0,$vTop) @(1.0,$vTop) @(1.0,$vTop) @(0.0,$vTop)
  }
  if ($capBottom) {
    Add-Quad $acc @($x0,$y0,$z0) @($x0,$y1,$z0) @($x1,$y1,$z0) @($x1,$y0,$z0) `
                  @(0.0,$vBottom) @(0.0,$vBottom) @(1.0,$vBottom) @(1.0,$vBottom)
  }
}

# Free-form quad: 4 points + 4 UVs, in perimeter order, CCW seen from the front.
function Build-Quad($acc, $pts, $uvs) {
  Add-Quad $acc $pts[0] $pts[1] $pts[2] $pts[3] $uvs[0] $uvs[1] $uvs[2] $uvs[3]
}

# ============================================================================
#  recipe interpretation (Primitives mode)
# ============================================================================
function Invoke-Recipe($recipe, [string]$model) {
  # optional global translation (lets a recipe bake in its placement beside a
  # building so the INI module needs no offsets of its own)
  $offX = 0.0; $offY = 0.0; $offZ = 0.0
  if ($recipe.Offset) { $offX = [double]$recipe.Offset[0]; $offY = [double]$recipe.Offset[1]; $offZ = [double]$recipe.Offset[2] }

  # group parts by their "mesh" key -> one 0x00 MESH chunk per group
  $groups = [ordered]@{}
  foreach ($part in $recipe.Parts) {
    $meshName = 'BODY'
    if ($part.mesh) { $meshName = [string]$part.mesh }
    if (-not $groups.Contains($meshName)) { $groups[$meshName] = New-Acc }
    $acc = $groups[$meshName]
    $vTop = 0.0; $vBottom = 1.0
    if ($null -ne $part.vTop) { $vTop = [double]$part.vTop }
    if ($null -ne $part.vBottom) { $vBottom = [double]$part.vBottom }
    $u0 = 0.0; $u1 = 1.0
    if ($null -ne $part.u0) { $u0 = [double]$part.u0 }
    if ($null -ne $part.u1) { $u1 = [double]$part.u1 }
    $cx = 0.0; $cy = 0.0
    if ($null -ne $part.cx) { $cx = [double]$part.cx }
    if ($null -ne $part.cy) { $cy = [double]$part.cy }

    switch ([string]$part.type) {
      'prism' {
        $sides = 8; if ($null -ne $part.sides) { $sides = [int]$part.sides }
        $rot = 0.0; if ($null -ne $part.rot) { $rot = [double]$part.rot }
        $capTop = $true; if ($null -ne $part.capTop) { $capTop = [bool]$part.capTop }
        $capBottom = $true; if ($null -ne $part.capBottom) { $capBottom = [bool]$part.capBottom }
        Build-Prism $acc $sides ([double]$part.r0) ([double]$part.r1) ([double]$part.z0) ([double]$part.z1) `
                    $rot $cx $cy $u0 $u1 $vTop $vBottom $capTop $capBottom
      }
      'box' {
        $capTop = $true; if ($null -ne $part.capTop) { $capTop = [bool]$part.capTop }
        $capBottom = $true; if ($null -ne $part.capBottom) { $capBottom = [bool]$part.capBottom }
        Build-Box $acc ([double]$part.w) ([double]$part.d) ([double]$part.z0) ([double]$part.z1) `
                   $cx $cy $vTop $vBottom $capTop $capBottom
      }
      'quad' {
        $pts = @()
        foreach ($q in $part.pts) { $pts += ,@([double]$q[0], [double]$q[1], [double]$q[2]) }
        $uvs = @()
        foreach ($q in $part.uvs) { $uvs += ,@([double]$q[0], [double]$q[1]) }
        if ($pts.Count -ne 4 -or $uvs.Count -ne 4) { throw 'quad needs exactly 4 pts and 4 uvs' }
        Build-Quad $acc $pts $uvs
      }
      default { throw "unknown part type '$($part.type)'" }
    }
  }

  $meshChunks = @()
  $subs = @()
  $bone = 1
  foreach ($k in $groups.Keys) {
    $acc = $groups[$k]
    # bake the recipe-level offset into the vertices
    if ($offX -ne 0.0 -or $offY -ne 0.0 -or $offZ -ne 0.0) {
      for ($i = 0; $i -lt $acc.V.Count; $i += 3) {
        $acc.V[$i]   = $acc.V[$i]   + $offX
        $acc.V[$i+1] = $acc.V[$i+1] + $offY
        $acc.V[$i+2] = $acc.V[$i+2] + $offZ
      }
    }
    $meshChunks += ,(New-MeshChunk $acc $model $k $recipe.Texture)
    $subs += ,@($bone, ($model + '.' + $k))
    $bone++
  }
  return @{ Meshes = $meshChunks; Subs = $subs }
}

# ============================================================================
#  donor reading (Donor mode)
# ============================================================================
# Return a full chunk tree as nested hashtables: @{ Id; Sub; Data=[byte[]]; Kids=@() }
function Read-ChunkTree([byte[]]$d, [int]$start, [int]$end) {
  $list = New-Object System.Collections.Generic.List[object]
  $p = $start
  while ($p + 8 -le $end) {
    $id = U32 $d $p
    $raw = U32 $d ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $hasSub = [bool]($raw -band 0x80000000)
    $data = $p + 8
    $cend = $data + $size
    if ($size -lt 0 -or $cend -gt $end) { break }
    $node = @{ Id = $id; Sub = $hasSub; Data = $null; Kids = @() }
    if ($hasSub) {
      $node.Kids = Read-ChunkTree $d $data $cend
      # A SUB chunk may legitimately have no data part in this format
      $node.Data = (New-Object 'byte[]' 0)
    } else {
      $node.Data = New-Object 'byte[]' $size
      [System.Array]::Copy($d, $data, $node.Data, 0, $size)
    }
    $list.Add($node)
    $p = $cend
  }
  return ,$list.ToArray()
}

function Write-ChunkTree($nodes) {
  $parts = New-Object System.Collections.Generic.List[byte]
  foreach ($n in $nodes) {
    $childBytes = $null
    if ($n.Sub) { $childBytes = Write-ChunkTree $n.Kids }
    $parts.AddRange((New-Chunk ([uint32]$n.Id) $n.Data $childBytes))
  }
  return ,$parts.ToArray()
}

function Find-Nodes($nodes, [int]$id) {
  $r = New-Object System.Collections.Generic.List[object]
  foreach ($n in $nodes) {
    if ($n.Id -eq $id) { $r.Add($n) }
    if ($n.Sub -and $n.Kids) { foreach ($k in (Find-Nodes $n.Kids $id)) { $r.Add($k) } }
  }
  return ,$r.ToArray()
}

# Read a 16-byte name field out of a byte array
function Read-Name16([byte[]]$d, [int]$o) {
  $e = $o
  while ($e -lt ($o + 16) -and $d[$e] -ne 0) { $e++ }
  return [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o)
}

# Transform a donor mesh chunk tree in place: rename, retint, scale/offset/rotate.
function Convert-DonorMesh($meshNode, [string]$container, [string]$meshName, [string]$textureOverride, $map) {
  # --- header ---
  $hdrNode = $null
  foreach ($k in $meshNode.Kids) { if ($k.Id -eq 0x1F) { $hdrNode = $k; break } }
  if (-not $hdrNode) { throw 'donor mesh has no 0x1F header' }
  $hdr = $hdrNode.Data
  $nv = U32 $hdr 44
  $nt = U32 $hdr 40

  # rotate (yaw) then scale then offset
  $th = $RotZDeg * [Math]::PI / 180.0
  $ct = [Math]::Cos($th); $st = [Math]::Sin($th)

  $vNode = $null; foreach ($k in $meshNode.Kids) { if ($k.Id -eq 0x02) { $vNode = $k; break } }
  $nNode = $null; foreach ($k in $meshNode.Kids) { if ($k.Id -eq 0x03) { $nNode = $k; break } }
  if (-not $vNode) { throw 'donor mesh has no VERTICES' }

  $minX=1e30; $minY=1e30; $minZ=1e30; $maxX=-1e30; $maxY=-1e30; $maxZ=-1e30
  for ($i = 0; $i -lt $nv; $i++) {
    $o = $i * 12
    $x = F32 $vNode.Data $o; $y = F32 $vNode.Data ($o+4); $z = F32 $vNode.Data ($o+8)
    $rx = ($x*$ct - $y*$st) * $Scale
    $ry = ($x*$st + $y*$ct) * $Scale
    $rz = $z * $Scale
    $x = $rx + $OffsetX; $y = $ry + $OffsetY; $z = $rz + $OffsetZ
    [System.Array]::Copy((BytesF32 ([single]$x)), 0, $vNode.Data, $o, 4)
    [System.Array]::Copy((BytesF32 ([single]$y)), 0, $vNode.Data, $o+4, 4)
    [System.Array]::Copy((BytesF32 ([single]$z)), 0, $vNode.Data, $o+8, 4)
    if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
    if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
    if ($z -lt $minZ) { $minZ = $z }; if ($z -gt $maxZ) { $maxZ = $z }
  }
  if ($nNode) {
    for ($i = 0; $i -lt $nv; $i++) {
      $o = $i * 12
      $x = F32 $nNode.Data $o; $y = F32 $nNode.Data ($o+4); $z = F32 $nNode.Data ($o+8)
      $rx = $x*$ct - $y*$st; $ry = $x*$st + $y*$ct; $rz = $z
      $l = [Math]::Sqrt($rx*$rx+$ry*$ry+$rz*$rz)
      if ($l -gt 1e-9) { $rx = $rx/$l; $ry = $ry/$l; $rz = $rz/$l }
      [System.Array]::Copy((BytesF32 ([single]$rx)), 0, $nNode.Data, $o, 4)
      [System.Array]::Copy((BytesF32 ([single]$ry)), 0, $nNode.Data, $o+4, 4)
      [System.Array]::Copy((BytesF32 ([single]$rz)), 0, $nNode.Data, $o+8, 4)
    }
  }
  # triangle plane normals + distances must follow the vertices
  $tNode = $null; foreach ($k in $meshNode.Kids) { if ($k.Id -eq 0x20) { $tNode = $k; break } }
  if ($tNode) {
    for ($t = 0; $t -lt $nt; $t++) {
      $o = $t * 32
      $i0 = U32 $tNode.Data $o
      # recompute the plane from two edges of the (already transformed) vertices
      $i1 = U32 $tNode.Data ($o+4); $i2 = U32 $tNode.Data ($o+8)
      $p0x = F32 $vNode.Data ($i0*12); $p0y = F32 $vNode.Data ($i0*12+4); $p0z = F32 $vNode.Data ($i0*12+8)
      $p1x = F32 $vNode.Data ($i1*12); $p1y = F32 $vNode.Data ($i1*12+4); $p1z = F32 $vNode.Data ($i1*12+8)
      $p2x = F32 $vNode.Data ($i2*12); $p2y = F32 $vNode.Data ($i2*12+4); $p2z = F32 $vNode.Data ($i2*12+8)
      $e1x=$p1x-$p0x; $e1y=$p1y-$p0y; $e1z=$p1z-$p0z
      $e2x=$p2x-$p0x; $e2y=$p2y-$p0y; $e2z=$p2z-$p0z
      $nx = $e1y*$e2z-$e1z*$e2y; $ny = $e1z*$e2x-$e1x*$e2z; $nz = $e1x*$e2y-$e1y*$e2x
      $l = [Math]::Sqrt($nx*$nx+$ny*$ny+$nz*$nz)
      if ($l -lt 1e-12) { $nx=0;$ny=0;$nz=1 } else { $nx=$nx/$l;$ny=$ny/$l;$nz=$nz/$l }
      [System.Array]::Copy((BytesF32 ([single]$nx)), 0, $tNode.Data, $o+16, 4)
      [System.Array]::Copy((BytesF32 ([single]$ny)), 0, $tNode.Data, $o+20, 4)
      [System.Array]::Copy((BytesF32 ([single]$nz)), 0, $tNode.Data, $o+24, 4)
      [System.Array]::Copy((BytesF32 ([single](($nx*$p0x)+($ny*$p0y)+($nz*$p0z)))), 0, $tNode.Data, $o+28, 4)
    }
  }

  # name + bounds in the header
  $cx = ($minX+$maxX)/2; $cy = ($minY+$maxY)/2; $cz = ($minZ+$maxZ)/2
  $r = 0.0
  for ($i = 0; $i -lt $nv; $i++) {
    $o = $i*12
    $dx = (F32 $vNode.Data $o)-$cx; $dy = (F32 $vNode.Data ($o+4))-$cy; $dz = (F32 $vNode.Data ($o+8))-$cz
    $d = [Math]::Sqrt($dx*$dx+$dy*$dy+$dz*$dz)
    if ($d -gt $r) { $r = $d }
  }
  [System.Array]::Copy((BytesString16 $meshName), 0, $hdr, 8, 16)
  [System.Array]::Copy((BytesString16 $container), 0, $hdr, 24, 16)
  [System.Array]::Copy((BytesF32 ([single]$minX)), 0, $hdr, 76, 4)
  [System.Array]::Copy((BytesF32 ([single]$minY)), 0, $hdr, 80, 4)
  [System.Array]::Copy((BytesF32 ([single]$minZ)), 0, $hdr, 84, 4)
  [System.Array]::Copy((BytesF32 ([single]$maxX)), 0, $hdr, 88, 4)
  [System.Array]::Copy((BytesF32 ([single]$maxY)), 0, $hdr, 92, 4)
  [System.Array]::Copy((BytesF32 ([single]$maxZ)), 0, $hdr, 96, 4)
  [System.Array]::Copy((BytesF32 ([single]$cx)), 0, $hdr, 100, 4)
  [System.Array]::Copy((BytesF32 ([single]$cy)), 0, $hdr, 104, 4)
  [System.Array]::Copy((BytesF32 ([single]$cz)), 0, $hdr, 108, 4)
  [System.Array]::Copy((BytesF32 ([single]$r)), 0, $hdr, 112, 4)

  # texture rename
  if ($textureOverride -or $map.Count -gt 0) {
    foreach ($tn in (Find-Nodes $meshNode.Kids 0x32)) {
      $old = [System.Text.Encoding]::ASCII.GetString($tn.Data, 0, [Math]::Max(0, $tn.Data.Length - 1))
      $new = $null
      if ($textureOverride) { $new = $textureOverride }
      else {
        foreach ($k in $map.Keys) { if ($k -ieq $old) { $new = $map[$k]; break } }
      }
      if ($new) { $tn.Data = BytesStringNul $new }
    }
  }
}

# ============================================================================
#  MAIN
# ============================================================================
if ($ModelName -eq '') {
  $ModelName = [System.IO.Path]::GetFileNameWithoutExtension($OutFile).ToUpper()
}
if ($ModelName.Length -gt ($W3D_NAME_LEN - 1)) {
  throw "ModelName '$ModelName' is longer than 15 chars (W3D_NAME_LEN-1)"
}

$texMap = @{}
foreach ($pair in $TextureMap) {
  foreach ($one in ($pair -split ',')) {
    if ($one -match '^\s*([^=]+?)\s*=\s*(\S+)\s*$') { $texMap[$matches[1]] = $matches[2] }
  }
}

$meshChunks = $null
$subs = $null
$texturesUsed = New-Object System.Collections.Generic.List[string]

if ($Mode -eq 'Primitives') {
  if (-not $Spec) { throw 'Primitives mode needs -Spec <recipe.json>' }
  if (-not (Test-Path $Spec)) { throw "recipe not found: $Spec" }
  $raw = [System.IO.File]::ReadAllText($Spec, [System.Text.Encoding]::UTF8)
  $recipe = $raw | ConvertFrom-Json
  if (-not $recipe.Texture) { throw 'recipe needs a "Texture" property' }
  $texturesUsed.Add([string]$recipe.Texture)
  $built = Invoke-Recipe $recipe $ModelName
  $meshChunks = $built.Meshes
  $subs = $built.Subs
}
else {
  if (-not $DonorPath) { throw 'Donor mode needs -DonorPath' }
  if (-not (Test-Path $DonorPath)) { throw "donor not found: $DonorPath" }
  if (-not $MeshName) { $MeshName = 'PART' }
  $db = [System.IO.File]::ReadAllBytes($DonorPath)
  $top = Read-ChunkTree $db 0 $db.Length

  # collect the 0x00 MESH containers in file order
  $meshes = New-Object System.Collections.Generic.List[object]
  foreach ($n in $top) {
    if ($n.Id -eq 0x00 -and $n.Sub) { $meshes.Add($n) }
  }
  if ($meshes.Count -eq 0) {
    # some donors nest meshes one level down
    foreach ($n in $top) {
      if ($n.Sub) { foreach ($k in $n.Kids) { if ($k.Id -eq 0x00 -and $k.Sub) { $meshes.Add($k) } } }
    }
  }
  if ($meshes.Count -eq 0) { throw "no 0x00 MESH chunk found in $DonorPath" }

  $pick = $null
  if ($DonorMeshName) {
    foreach ($m in $meshes) {
      $h = $null; foreach ($k in $m.Kids) { if ($k.Id -eq 0x1F) { $h = $k; break } }
      if ($h -and ((Read-Name16 $h.Data 8) -ieq $DonorMeshName)) { $pick = $m; break }
    }
    if (-not $pick) { throw "donor mesh '$DonorMeshName' not found" }
  } else {
    if ($DonorMeshIndex -lt 1 -or $DonorMeshIndex -gt $meshes.Count) {
      throw "DonorMeshIndex $DonorMeshIndex out of range (file has $($meshes.Count) mesh chunks)"
    }
    $pick = $meshes[$DonorMeshIndex - 1]
  }

  Convert-DonorMesh $pick $ModelName $MeshName '' $texMap
  foreach ($tn in (Find-Nodes $pick.Kids 0x32)) {
    $s = [System.Text.Encoding]::ASCII.GetString($tn.Data, 0, [Math]::Max(0, $tn.Data.Length - 1))
    $texturesUsed.Add($s)
  }
  $meshChunks = @($pick)
  $subs = @(, @(1, ($ModelName + '.' + $MeshName)))
}

# ---- assemble the file ----
$pivots = @(
  @{ Name = 'ROOTTRANSFORM'; Parent = -1; T = @(0.0,0.0,0.0) },
  @{ Name = 'BODY';          Parent = 0;  T = @(0.0,0.0,0.0) }
)

$hierBytes = New-HierarchyChunk $ModelName $pivots
$meshBytes = $null
$mbList = New-Object System.Collections.Generic.List[byte]
foreach ($mc in $meshChunks) {
  if ($mc -is [byte[]]) { $mbList.AddRange($mc) }
  else { $tb = Write-ChunkTree @($mc); $mbList.AddRange($tb) }
}
$meshBytes = $mbList.ToArray()
$hlodBytes = New-HlodChunk $ModelName $ModelName $subs

$fileBytes = Join-Bytes @($hierBytes, $meshBytes, $hlodBytes)

# ---- write ----
$outDir = Split-Path $OutFile -Parent
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
# Join-Path (not string + '\') so Linux/mac paths stay valid; the old '\' join
# created a literal backslash in the filename on non-Windows hosts.
$outAbs = Join-Path (Resolve-Path -LiteralPath $outDir).Path (Split-Path $OutFile -Leaf)
[System.IO.File]::WriteAllBytes($outAbs, $fileBytes)

Write-Output ("WROTE {0}  {1:N0} bytes  model={2}  meshes={3}  mode={4}" -f `
  (Split-Path $OutFile -Leaf), $fileBytes.Length, $ModelName, $subs.Count, $Mode)
foreach ($s in $subs) { Write-Output ("  sub-object bone={0} name={1}" -f $s[0], $s[1]) }
if ($texturesUsed.Count -gt 0) {
  $uniq = $texturesUsed | Sort-Object -Unique
  foreach ($t in $uniq) { Write-Output ("  texture {0}" -f $t) }
}

# ---- self check: re-read the bytes we just wrote ----
if (-not $SkipSelfCheck) {
  $chk = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'W3DValidate.ps1') -Path $OutFile 2>&1
  $chkText = $chk -join "`n"
  Write-Output $chkText
  if ($chkText -match 'RESULT: FAIL') { throw 'self check failed - refusing to report success' }
}
