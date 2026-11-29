# CheckW3DFatal.ps1 - gate #17: will the engine REJECT this .w3d at load?
#
# Difference from tools\W3DValidate.ps1: that one is a *style/consistency* linter. This one asks a
# narrower and much more useful question - "does WW3D's loader return WW3D_ERROR_LOAD_FAILED (or
# corrupt memory) for this file?", and it answers it by mirroring the loader's own byte-level reads.
#
# Every hard check below cites the engine line it is modelled on. Source of truth is
# Core/Libraries/Source/WWVegas/WW3D2 + WWLib and GeneralsMD/Code/Libraries/Source/WWVegas/WW3D2.
#
# WHY THIS EXISTS: a W3D that fails to load is not an error dialog. Load_3D_Assets() returns true
# regardless, Load_Prototype() logs "Could not generate prototype!" (assetmgr.cpp:597), and the only
# consequence is that Create_Render_Obj(name) later returns nullptr, so W3DModelDraw's
# DEBUG_ASSERTCRASH("*** ASSET ERROR: Model %s not found!") fires in debug and the model is simply
# invisible in release. That is why a broken model shows up as "blank / unselectable", never as a
# crash. Confirmed: hlod.cpp:807 `if (robj != nullptr)`.
#
# Exit 0 = PASS (no model can fail a hard load check), 1 = FAIL.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  # Where to look for skeletons that live in another file (retail art). A sub-object whose name
  # suffix is a pivot of the model's OWN hierarchy is a legitimate Max bone row, not a defect.
  [string[]]$PivotSources = @(
    'C:\Users\libby\Default Project\mod\work\baseart\Art\W3D',
    'C:\Users\libby\Default Project\mod\work\w3dbasecc\Art\W3D'
  ),
  [switch]$Selftest,
  [switch]$Verbose
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DCore.ps1')

# chunk ids used below
$ID_MESH = 0x00000000; $ID_VERTICES = 0x00000002; $ID_NORMALS = 0x00000003
$ID_INFLUENCES = 0x0000000E; $ID_HEADER3 = 0x0000001F; $ID_TRIANGLES = 0x00000020
$ID_MATINFO = 0x00000028; $ID_SHADERS = 0x00000029; $ID_VMATS = 0x0000002A
$ID_TEXTURES = 0x00000030; $ID_TEXTURE = 0x00000031; $ID_TEXNAME = 0x00000032
$ID_TEXINFO = 0x00000033; $ID_MATPASS = 0x00000038
$ID_PERFACE = 0x0000004B
$ID_HIER = 0x00000100; $ID_HIERHDR = 0x00000101; $ID_PIVOTS = 0x00000102
$ID_HLOD = 0x00000700; $ID_HLODHDR = 0x00000701; $ID_HLODLOD = 0x00000702
$ID_HLODSUB = 0x00000704; $ID_HLODAGG = 0x00000705; $ID_HLODPROXY = 0x00000706

$MAX_PASSES = 4            # meshmatdesc.h:65
$MAX_TEX_STAGES = 2        # meshmatdesc.h:66
$SIZEOF_HDR3 = 116         # w3d_file.h:1237 W3dMeshHeader3Struct
$SIZEOF_TRI = 32           # w3d_file.h:1084 W3dTriStruct
$SIZEOF_VERTEX = 12        # W3dVectorStruct
$SIZEOF_VINF = 8           # w3d_file.h:1273 W3dVertInfStruct
$SIZEOF_SHADER = 16        # w3d_file.h:881  W3dShaderStruct
$SIZEOF_PIVOT = 60         # w3d_file.h:1397 W3dPivotStruct
$SIZEOF_HIERHDR = 36       # w3d_file.h:1389 W3dHierarchyStruct
$SIZEOF_HLODHDR = 40       # w3d_file.h:2084 W3dHLodHeaderStruct
$SIZEOF_SUB = 36           # w3d_file.h:2098 W3dHLodSubObjectStruct
$SIZEOF_TEXINFO = 12       # w3d_file.h:1070 W3dTextureInfoStruct (u16,u16,u32,f32)

# ============================== the analyser ==============================
# Returns @{ Hard = @(strings); Soft = @(strings) } for one file.
function Test-W3DFile {
  param([byte[]]$b, [string]$nm, $pivotIndex)

  $hard = New-Object System.Collections.Generic.List[string]
  $soft = New-Object System.Collections.Generic.List[string]
  function AddHard([string]$m) { $hard.Add($m) }
  function AddSoft([string]$m) { $soft.Add($m) }

  $n = $b.Length
  if ($n -lt 16) { AddHard 'file shorter than one chunk header'; return @{ Hard = $hard; Soft = $soft } }

  # ---- 1. framing: a top-level chunk whose declared length overruns EOF.
  # chunkio.cpp:248-269 Close_Chunk() seeks (size - pos) forward and happily runs off the end;
  # FileClass::Read then returns 0 for everything after (chunkio.cpp:401), so the next
  # Open_Chunk() fails and the remaining prototypes are silently never registered.
  $top = W3D-Children $b 0 $n
  $consumed = 0
  foreach ($c in $top) { $consumed = $c.End }
  if ($consumed -ne $n) {
    if ($consumed -lt $n) {
      AddHard ("top-level chunks end at {0} but file is {1} bytes - {2} trailing bytes are unreachable" -f $consumed, $n, ($n - $consumed))
    } else {
      AddHard ("top-level chunk at 0x{0:X} declares size {1}, running past EOF ({2} bytes)" -f $top[$top.Count-1].HeaderOff, $top[$top.Count-1].Size, $n)
    }
  }
  # every container's children must exactly fill it, at any depth
  $script:framingBad = 0
  W3D-Walk $b {
    param($node, $depth)
    if (-not $node.HasSub -or $node.Size -le 0) { return }
    if ($node.Overrun) {
      if ($script:framingBad -lt 3) { $script:framingBad++; AddHard ("chunk 0x{0:X} at 0x{1:X} declares payload end past its parent (size {2})" -f $node.Id, $node.HeaderOff, $node.Size) }
      return
    }
    $kids = W3D-Children $b $node.PayloadOff $node.End
    $cdone = $node.PayloadOff
    foreach ($k in $kids) { $cdone = $k.End }
    if ($cdone -ne $node.End -and $script:framingBad -lt 3) {
      $script:framingBad++
      AddHard ("chunk 0x{0:X} at 0x{1:X}: children end at {2}, declared payload end {3}" -f $node.Id, $node.HeaderOff, $cdone, $node.End)
    }
  }

  # ---- texture names: Load_Texture reads TEXTURE_NAME into a fixed 256-byte stack buffer with no
  # bound (texture.cpp:1041-1054).  Walk every 0x31 wrapper at any depth.
  $script:texBad = 0
  W3D-Walk $b {
    param($node, $depth)
    if ($node.Id -eq $ID_TEXNAME) {
      if ($node.Size -ge 256 -and $script:texBad -lt 3) { $script:texBad++; AddHard ("TEXTURE_NAME is {0} bytes but Load_Texture reads it into 'char name[256]' with no bound -> stack overflow (texture.cpp:1041-1054)" -f $node.Size) }
      if ($node.Size -eq 0) { AddSoft 'TEXTURE_NAME is 0 bytes -> texture name is uninitialised stack' }
    }
    elseif ($node.Id -eq $ID_TEXINFO -and $node.Size -lt $SIZEOF_TEXINFO) {
      AddSoft ("TEXTURE_INFO is {0} bytes, loader reads {1} with no length check (texture.cpp:1058)" -f $node.Size, $SIZEOF_TEXINFO)
    }
  } 2>$null

  $hier = @{}; $hlods = @(); $meshes = @()
  $maxPivots = @{}     # hierarchy name -> pivot count actually present

  foreach ($c in $top) {

    # ---- hierarchies (0x100).  htree.cpp:110-179, read_pivots htree.cpp:182-266
    if ($c.Id -eq $ID_HIER) {
      $hname = ''; $declared = -1; $pivots = @()
      foreach ($k in (W3D-Children $b $c.PayloadOff $c.End)) {
        if ($k.Id -eq $ID_HIERHDR) {
          if ($k.Size -lt $SIZEOF_HIERHDR) { AddHard ("HIERARCHY_HEADER is {0} bytes, loader reads {1} -> HTreeClass::Load_W3D returns LOAD_ERROR (htree.cpp:125)" -f $k.Size, $SIZEOF_HIERHDR) }
          else { $hname = W3D-StrN $b ($k.PayloadOff + 4) 16; $declared = W3D-U32 $b ($k.PayloadOff + 20) }
        }
        elseif ($k.Id -eq $ID_PIVOTS) {
          if (($k.Size % $SIZEOF_PIVOT) -ne 0) { AddHard ("PIVOTS is {0} bytes, not a multiple of {1}" -f $k.Size, $SIZEOF_PIVOT) }
          $pivots = @(); for ($i = 0; $i -lt [int]($k.Size / $SIZEOF_PIVOT); $i++) { $pivots += (W3D-StrN $b ($k.PayloadOff + $SIZEOF_PIVOT * $i) 16) }
        }
      }
      # htree.cpp:147  NumPivots < 1 -> LOAD_ERROR ; htree.cpp:205 short PIVOTS -> false
      if ($declared -ge 0) {
        if ($declared -lt 1) { AddHard ("hierarchy '{0}' declares NumPivots={1} -> HTreeClass::Load_W3D returns LOAD_ERROR (htree.cpp:147)" -f $hname, $declared) }
        elseif ($pivots.Count -lt $declared) { AddHard ("hierarchy '{0}' declares {1} pivots but PIVOTS chunk holds {2} -> read_pivots fails (htree.cpp:205)" -f $hname, $declared, $pivots.Count) }
        elseif ($hname) { $maxPivots[$hname.ToUpper()] = $pivots.Count }
      }
      continue
    }

    # ---- HLOD (0x700).  hlod.cpp:382-431 HLodDefClass::Load_W3D
    if ($c.Id -eq $ID_HLOD) {
      $h = @{ Name = ''; Hier = ''; Lods = -1; LodArrays = 0; Subs = @() }
      foreach ($k in (W3D-Children $b $c.PayloadOff $c.End)) {
        if ($k.Id -eq $ID_HLODHDR) {
          if ($k.Size -ne $SIZEOF_HLODHDR) { AddHard ("HLOD_HEADER is {0} bytes, loader reads {1} -> read_header fails (hlod.cpp:447)" -f $k.Size, $SIZEOF_HLODHDR) }
          else {
            $h.Lods = W3D-U32 $b ($k.PayloadOff + 4)
            $h.Name = W3D-StrN $b ($k.PayloadOff + 8) 16
            $h.Hier = W3D-StrN $b ($k.PayloadOff + 24) 16
          }
        }
        elseif ($k.Id -eq $ID_HLODLOD -or $k.Id -eq $ID_HLODAGG -or $k.Id -eq $ID_HLODPROXY) {
          if ($k.Id -eq $ID_HLODLOD) { $h.LodArrays++ }
          foreach ($s in (W3D-Children $b $k.PayloadOff $k.End)) {
            if ($s.Id -ne $ID_HLODSUB) { continue }
            if ($s.Size -ne $SIZEOF_SUB) { AddHard ("HLOD_SUB_OBJECT is {0} bytes, loader reads {1}" -f $s.Size, $SIZEOF_SUB) }
            else { $h.Subs += @{ Bone = [int64](W3D-U32 $b $s.PayloadOff); Name = (W3D-StrN $b ($s.PayloadOff + 4) 32); Kind = $k.Id } }
          }
        }
      }
      # hlod.cpp:788 WWASSERT(LodCount>=1) and Lod=LodCount array; 0 -> asserts then 0-length array
      if ($h.Lods -eq 0) { AddHard ("HLOD '{0}' declares LodCount=0 -> HLodClass asserts LodCount>=1 and allocates a zero-length LOD array (hlod.cpp:788)" -f $h.Name) }
      if ($h.Lods -gt 0 -and $h.LodArrays -ne $h.Lods) { AddHard ("HLOD '{0}' declares {1} LOD arrays, file has {2} -> HLodDefClass::Load_W3D returns LOAD_FAILED (hlod.cpp:401)" -f $h.Name, $h.Lods, $h.LodArrays) }
      $hlods += $h
      continue
    }

    # ---- mesh (0x00).  MeshModelClass::Load_W3D meshmdlio.cpp:182-371
    if ($c.Id -eq $ID_MESH) {
      $m = @{ Name = ''; Verts = -1; Tris = -1; VertsSize = -1; TrisSize = -1; HasTex = $false
              Shaders = -1; ShaderBytes = -1; ShaderIdMax = -1; VMatIdMax = -1; PassCount = -1
              VisRef = $false; MaxBoneLink = -1 }
      $kids = W3D-Children $b $c.PayloadOff $c.End
      # meshgeometry.cpp:1044 the first child MUST be the header, else "Old format mesh" goto Error
      if ($kids.Count -eq 0 -or $kids[0].Id -ne $ID_HEADER3) {
        AddHard ("MESH at 0x{0:X} does not begin with 0x1F (found 0x{1:X}) -> MeshModelClass::Load_W3D fails (meshmdlio.cpp:191)" -f $c.HeaderOff, $(if ($kids.Count) { $kids[0].Id } else { -1 }))
      }
      foreach ($k in $kids) {
        switch ($k.Id) {
          $ID_HEADER3 {
            if ($k.Size -ne $SIZEOF_HDR3) { AddHard ("MESH_HEADER3 is {0} bytes, loader reads {1} -> read fails (meshmdlio.cpp:198)" -f $k.Size, $SIZEOF_HDR3) }
            else {
              $m.Name = W3D-StrN $b ($k.PayloadOff + 8) 16
              $m.Tris = W3D-U32 $b ($k.PayloadOff + 40)
              $m.Verts = W3D-U32 $b ($k.PayloadOff + 44)
              # meshmdlio.cpp:211-223 strlen/strcat on a 16-byte field: a missing NUL makes the
              # name run into the next field and then past the struct.
              if (-not (W3D-HasNul $b ($k.PayloadOff + 8) 16)) { AddHard 'mesh MeshName[16] is not NUL-terminated -> strlen in meshmdlio.cpp:211 over-reads' }
              if (-not (W3D-HasNul $b ($k.PayloadOff + 24) 16)) { AddHard 'mesh ContainerName[16] is not NUL-terminated -> strlen in meshmdlio.cpp:211 over-reads' }
            }
          }
          $ID_VERTICES { $m.VertsSize = $k.Size }
          $ID_TRIANGLES { $m.TrisSize = $k.Size }
          $ID_INFLUENCES {
            if ($m.Verts -ge 0 -and $k.Size -ne $SIZEOF_VINF * $m.Verts) {
              AddHard ("VERTEX_INFLUENCES is {0} bytes, loader reads 8*NumVertices={1} -> read_vertex_influences returns LOAD_FAILED (meshgeometry.cpp:1327)" -f $k.Size, ($SIZEOF_VINF * $m.Verts))
            }
            if ($m.Verts -ge 0 -and $k.Size -ge $SIZEOF_VINF * $m.Verts) {
              for ($i = 0; $i -lt $m.Verts; $i++) { $bl = [int](W3D-U32 $b ($k.PayloadOff + $SIZEOF_VINF * $i) -band 0xFFFF); if ($bl -gt $m.MaxBoneLink) { $m.MaxBoneLink = $bl } }
            }
          }
          $ID_MATINFO {
            if ($k.Size -lt 16) { AddHard ("MATERIAL_INFO is {0} bytes, loader reads 16" -f $k.Size) }
            else {
              $m.PassCount = W3D-U32 $b $k.PayloadOff
              $m.Shaders = W3D-U32 $b ($k.PayloadOff + 8)
              # meshmatdesc.h:65 MAX_PASSES=4; Set_Pass_Count() stores it unclamped and later
              # indexing is Texture[pass][stage] with WWASSERT only (compiled out in release).
              if ($m.PassCount -gt $MAX_PASSES) { AddHard ("MATERIAL_INFO PassCount={0} > MAX_PASSES({1}) -> MeshMatDescClass indexes Texture[pass][stage] out of bounds (meshmatdesc.h:65,210)" -f $m.PassCount, $MAX_PASSES) }
              if ($m.PassCount -lt 1) { AddHard 'MATERIAL_INFO PassCount=0 -> mesh has no material pass, MeshMatDescClass::Set_Pass_Count(0)' }
            }
          }
          $ID_SHADERS {
            $m.ShaderBytes = $k.Size
            if (($k.Size % $SIZEOF_SHADER) -ne 0) { AddHard ("SHADERS is {0} bytes, not a multiple of {1}" -f $k.Size, $SIZEOF_SHADER) }
            # meshmdlio.cpp:805-807 loops ShaderCount times, reading 16 bytes each; a short chunk
            # makes cload.Read return 0 and read_shaders bail with LOAD_FAILED.
            if ($m.Shaders -ge 0 -and $k.Size -lt $SIZEOF_SHADER * $m.Shaders) {
              AddHard ("SHADERS holds {0} entries but MATERIAL_INFO.ShaderCount={1} -> read_shaders returns LOAD_FAILED (meshmdlio.cpp:806)" -f [int]($k.Size / $SIZEOF_SHADER), $m.Shaders)
            }
          }
          $ID_TEXTURES { $m.HasTex = $true }
          $ID_TEXNAME { }   # validated recursively above, so it works even outside a mesh
          $ID_TEXINFO { }
          $ID_PERFACE {
            # meshmdlio.cpp:1256-1271 hard-requires 12*PolyCount
            if ($m.Tris -ge 0 -and $k.Size -ne 12 * $m.Tris) {
              AddHard ("PER_FACE_TEXCOORD_IDS is {0} bytes, must be 12*NumTris={1} -> returns WW3D_ERROR_LOAD_FAILED (meshmdlio.cpp:1271)" -f $k.Size, (12 * $m.Tris))
            }
          }
        }
      }
      # ---- declared counts vs chunk payload.  meshgeometry.cpp:1222/1266 loop header counts and
      # each iteration requires a full struct read, so SHORT is a hard failure; LONG is merely ignored.
      if ($m.Verts -gt 0) {
        if ($m.VertsSize -lt 0) { AddHard ("mesh '{0}' declares {1} vertices but has no 0x02 VERTICES chunk -> read_vertices never runs, Vertex array stays zeroed" -f $m.Name, $m.Verts) }
        elseif ($m.VertsSize -lt $SIZEOF_VERTEX * $m.Verts) { AddHard ("mesh '{0}': VERTICES is {1} bytes but NumVertices={2} needs {3} -> read_vertices returns LOAD_FAILED (meshgeometry.cpp:1224)" -f $m.Name, $m.VertsSize, $m.Verts, ($SIZEOF_VERTEX * $m.Verts)) }
        elseif ($m.VertsSize -gt $SIZEOF_VERTEX * $m.Verts) { AddSoft ("mesh '{0}': VERTICES is {1} bytes, {2} needed for NumVertices={3}; extra data is ignored" -f $m.Name, $m.VertsSize, ($SIZEOF_VERTEX * $m.Verts), $m.Verts) }
      }
      if ($m.Tris -gt 0) {
        if ($m.TrisSize -lt 0) { AddHard ("mesh '{0}' declares {1} triangles but has no 0x20 TRIANGLES chunk" -f $m.Name, $m.Tris) }
        elseif ($m.TrisSize -lt $SIZEOF_TRI * $m.Tris) { AddHard ("mesh '{0}': TRIANGLES is {1} bytes but NumTris={2} needs {3} -> read_triangles returns LOAD_FAILED (meshgeometry.cpp:1268)" -f $m.Name, $m.TrisSize, $m.Tris, ($SIZEOF_TRI * $m.Tris)) }
        elseif ($m.TrisSize -gt $SIZEOF_TRI * $m.Tris) { AddSoft ("mesh '{0}': TRIANGLES is {1} bytes, {2} needed for NumTris={3}; trailing triangles dropped" -f $m.Name, $m.TrisSize, ($SIZEOF_TRI * $m.Tris), $m.Tris) }
      }
      # ---- triangle attribute must fit a uint8: meshgeometry.cpp:1284 WWASSERT(tri.Attributes<256)
      foreach ($k in $kids) {
        if ($k.Id -ne $ID_TRIANGLES -or $m.Verts -le 0) { continue }
        $cnt = [int]($k.Size / $SIZEOF_TRI); $oob = 0; $worst = -1
        $attrBad = 0
        for ($i = 0; $i -lt $cnt; $i++) {
          $o = $k.PayloadOff + $SIZEOF_TRI * $i
          for ($v = 0; $v -lt 3; $v++) {
            $vi = [int64](W3D-U32 $b ($o + 4 * $v))
            if ($vi -ge $m.Verts) { $oob++; if ($vi -gt $worst) { $worst = $vi } }
          }
          if ((W3D-U32 $b ($o + 12)) -ge 256) { $attrBad++ }
        }
        if ($oob -gt 0) { AddSoft ("mesh '{0}': {1} triangle indices >= NumVertices {2} (max {3}) -> Collapse/RT reads past the vertex array (meshgeometry.cpp read_triangles stores them verbatim)" -f $m.Name, $oob, $m.Verts, $worst) }
        if ($attrBad -gt 0) { AddSoft ("mesh '{0}': {1} triangles have Attributes >= 256 -> truncated to uint8 (meshgeometry.cpp:1284)" -f $m.Name, $attrBad) }
      }
      $meshes += $m
      continue
    }
  }

  # ---- mesh-id ranges: Peek_Shader / Peek_Texture index a DynamicVectorClass.  Only SHADERS has a
  # loader-side length check; texture and vertex-material ids are used as raw indices.
  foreach ($m in $meshes) { }

  # ---- model-level: HLOD -> hierarchy resolution and LOD sub-object resolution
  foreach ($h in $hlods) {
    # Pivots of THIS model's hierarchy, wherever it lives. A sub-object whose suffix is one of
    # them is retail's normal "one row per exported Max bone" artefact: Create_Render_Obj fails
    # for a bone name, hlod.cpp:807 skips it, and that is expected - not a defect.
    $thisPivots = $null
    if ($h.Hier -and $pivotIndex -and $pivotIndex.ContainsKey($h.Hier.ToUpper())) { $thisPivots = $pivotIndex[$h.Hier.ToUpper()] }
    $meshSet = @{}
    foreach ($m in $meshes) { if ($m.Name) { $meshSet[$m.Name.ToUpper()] = 1 } }

    if (-not $h.Hier) { AddSoft ("HLOD '{0}' has an empty HierarchyName -> Animatable3DObjClass calls Init_Default (1 pivot) (animobj.cpp:71-73)" -f $h.Name) }
    elseif ($maxPivots.ContainsKey($h.Hier.ToUpper())) {
      $pc = $maxPivots[$h.Hier.ToUpper()]
      foreach ($s in ($h.Subs | Where-Object { $_.Kind -eq $ID_HLODLOD })) {
        # hlod.cpp:2392 out-of-range bone is CLAMPED to 0, not fatal
        if ($s.Bone -ge $pc -or $s.Bone -lt 0) { AddSoft ("HLOD '{0}' sub-object '{1}' uses bone {2} but hierarchy '{3}' has {4} pivots -> clamped to bone 0 (hlod.cpp:2392)" -f $h.Name, $s.Name, $s.Bone, $h.Hier, $pc) }
        $d = $s.Name.IndexOf('.')
        $tail = if ($d -ge 0) { $s.Name.Substring($d + 1).ToUpper() } else { $s.Name.ToUpper() }
        if (-not $meshSet.ContainsKey($tail) -and -not ($thisPivots -and $thisPivots.Contains($tail))) {
          AddSoft ("HLOD '{0}' LOD sub-object '{1}' names no mesh and is not a pivot of '{2}' -> Create_Render_Obj returns null and it is dropped (hlod.cpp:807)" -f $h.Name, $s.Name, $h.Hier)
        }
      }
    }
    else {
      # hierarchy not in this file: resolved against the global HTreeManager at runtime
      AddSoft ("HLOD '{0}' HierarchyName '{1}' is not defined in this file - must resolve from another W3D at runtime, else Init_Default 1-pivot fallback (animobj.cpp:75-82)" -f $h.Name, $h.Hier)
      foreach ($s in ($h.Subs | Where-Object { $_.Kind -eq $ID_HLODLOD })) {
        $d = $s.Name.IndexOf('.')
        $tail = if ($d -ge 0) { $s.Name.Substring($d + 1).ToUpper() } else { $s.Name.ToUpper() }
        if ($meshSet.ContainsKey($tail)) { continue }
        if ($thisPivots -and $thisPivots.Contains($tail)) { continue }
        if ($null -eq $thisPivots) {
          AddSoft ("HLOD '{0}' LOD sub-object '{1}' names no mesh, and hierarchy '{2}' could not be found in the pivot index - cannot tell a bone row from a missing mesh" -f $h.Name, $s.Name, $h.Hier)
        } else {
          AddSoft ("HLOD '{0}' LOD sub-object '{1}' names no mesh and is not a pivot of '{2}' -> Create_Render_Obj returns null and it is dropped (hlod.cpp:807)" -f $h.Name, $s.Name, $h.Hier)
        }
      }
    }
  }

  return @{ Hard = $hard; Soft = $soft }
}

# ============================== pivot index ==============================
# UPPER hierarchy name -> HashSet of UPPER pivot names, built once from the audit tree plus the
# retail art, so a skeleton that lives in another file is still recognised by name.
function Build-PivotIndex([string[]]$Sources) {
  $idx = @{}
  foreach ($src in $Sources) {
    if (-not $src -or -not (Test-Path $src)) { continue }
    foreach ($f in (Get-ChildItem $src -Filter '*.w3d' -ErrorAction SilentlyContinue)) {
      $b = [IO.File]::ReadAllBytes($f.FullName)
      foreach ($c in (W3D-Children $b 0 $b.Length)) {
        if ($c.Id -ne 0x100) { continue }
        $hn = ''
        foreach ($k in (W3D-Children $b $c.PayloadOff $c.End)) {
          if ($k.Id -eq 0x101) { $hn = (W3D-StrN $b ($k.PayloadOff + 4) 16).ToUpper() }
          if ($k.Id -eq 0x102 -and $hn) {
            if (-not $idx.ContainsKey($hn)) { $idx[$hn] = New-Object System.Collections.Generic.HashSet[string] }
            for ($i = 0; $i -lt [int]($k.Size / 60); $i++) { [void]$idx[$hn].Add((W3D-StrN $b ($k.PayloadOff + 60 * $i) 16).ToUpper()) }
          }
        }
      }
    }
  }
  return $idx
}

# ============================== driver ==============================
function Invoke-Audit {
  param([string]$Root)
  $files = @(Get-ChildItem $Root -Filter '*.w3d' | Sort-Object Name)
  if ($files.Count -eq 0) { throw "no .w3d under $Root" }
  $srcs = @($Root) + $PivotSources
  $pivotIndex = Build-PivotIndex $srcs
  if ($Verbose) { Write-Host "pivot index: $($pivotIndex.Count) hierarchies" }
  $hardFiles = 0; $softFiles = 0; $hardCount = 0; $softCount = 0
  $report = @()
  foreach ($f in $files) {
    $b = [IO.File]::ReadAllBytes($f.FullName)
    $r = Test-W3DFile -b $b -nm $f.Name -pivotIndex $pivotIndex
    if ($r.Hard.Count -gt 0) { $hardFiles++; $hardCount += $r.Hard.Count }
    if ($r.Soft.Count -gt 0) { $softFiles++; $softCount += $r.Soft.Count }
    $report += [pscustomobject]@{ Name = $f.Name; Hard = $r.Hard; Soft = $r.Soft }
  }
  return [pscustomobject]@{
    Files = $files.Count; HardFiles = $hardFiles; SoftFiles = $softFiles
    HardCount = $hardCount; SoftCount = $softCount; Rows = $report
  }
}

# ============================== self-test ==============================
# A check that has never failed is worthless. For every hard class, corrupt a known-good copy and
# assert the check fires. Corruptions are made on a COPY in temp; the shipped tree is never touched.
function Invoke-SelfTest {
  $tmp = Join-Path $env:TEMP ('w3dsf' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $src = Get-ChildItem $Dir -Filter '*.w3d' | Where-Object { $_.Length -gt 20000 } | Sort-Object Name | Select-Object -First 1
  if (-not $src) { throw 'need a >20KB model for the self-test' }
  $orig = [IO.File]::ReadAllBytes($src.FullName)

  function Try-Case([string]$label, [byte[]]$bytes) {
    $r = Test-W3DFile -b $bytes -nm 'corrupt.w3d'
    $ok = $r.Hard.Count -gt 0
    [pscustomobject]@{ Case = $label; Detected = $ok; First = $(if ($ok) { $r.Hard[0] } else { '(NOT DETECTED)' }) }
  }

  # helper: find the first chunk of a given id anywhere in the tree; returns @{Off;Payload;Size}
  function Find-Any([byte[]]$x, [int64]$id, [int]$start, [int]$end) {
    $script:findHit = $false; $script:findRes = $null
    W3D-Walk $x {
      param($node, $depth)
      if (-not $script:findHit -and $node.Id -eq $id) {
        $script:findHit = $true
        $script:findRes = @{ Off = [int]$node.HeaderOff; Payload = [int]$node.PayloadOff; Size = [int]$node.Size }
      }
    } 2>$null
    return $script:findRes
  }
  function Find-Payload([byte[]]$x, [int64]$id) {
    $r = Find-Any $x $id 0 $x.Length
    if ($r) { return [int]$r.Payload }
    return -1
  }
  function Find-MeshChild([byte[]]$x, [int64]$childId) {
    return (Find-Any $x $childId 0 $x.Length)
  }

  $cases = @()
  # 1. framing: truncate the file so the last chunk overruns
  $c1 = [byte[]]$orig.Clone(); $cases += Try-Case 'truncated file (framing)' $c1[0..($c1.Length - 200)]

  # 2. MESH_HEADER3 size != 116
  $c2 = [byte[]]$orig.Clone()
  $hdr = Find-MeshChild $c2 0x1F
  if ($hdr) { $c2[$hdr.Off + 4] = 0x76; $cases += Try-Case 'MESH_HEADER3 size 118' $c2 }

  # 3. VERTICES short (declared count unchanged, chunk shrunk)
  $c3 = [byte[]]$orig.Clone()
  $v = Find-MeshChild $c3 0x02
  if ($v -and $v.Size -ge 24) { $new = $v.Size - 12; $c3[$v.Off+4] = [byte]($new -band 0xFF); $c3[$v.Off+5] = [byte](($new -shr 8) -band 0xFF); $cases += Try-Case 'VERTICES chunk short by one vertex' $c3 }

  # 4. TRIANGLES short
  $c4 = [byte[]]$orig.Clone()
  $t = Find-MeshChild $c4 0x20
  if ($t -and $t.Size -ge 64) { $new = $t.Size - 32; $c4[$t.Off+4] = [byte]($new -band 0xFF); $c4[$t.Off+5] = [byte](($new -shr 8) -band 0xFF); $cases += Try-Case 'TRIANGLES chunk short by one triangle' $c4 }

  # 5. HLOD LodCount = 0
  $c5 = [byte[]]$orig.Clone()
  $hp = Find-Payload $c5 0x700
  if ($hp -ge 0) { $c5[$hp + 4] = 0; $c5[$hp + 5] = 0; $cases += Try-Case 'HLOD LodCount = 0' $c5 }

  # 6. HLOD declared LOD count != actual arrays
  $c6 = [byte[]]$orig.Clone()
  $hp = Find-Payload $c6 0x700
  if ($hp -ge 0) { $c6[$hp + 4] = 4; $c6[$hp + 5] = 0; $cases += Try-Case 'HLOD LodCount = 4 but 1 array' $c6 }

  # 7. hierarchy NumPivots = 0  (NumPivots sits at payload+20 of the HIERARCHY_HEADER, not the wrapper)
  $c7 = [byte[]]$orig.Clone()
  $hh = Find-Any $c7 0x101 0 $c7.Length
  if ($hh) { $c7[$hh.Payload + 20] = 0; $c7[$hh.Payload + 21] = 0; $c7[$hh.Payload + 22] = 0; $c7[$hh.Payload + 23] = 0; $cases += Try-Case 'hierarchy NumPivots = 0' $c7 }

  # 8. texture name > 255 bytes
  $c8 = [byte[]]$orig.Clone()
  $tn = Find-MeshChild $c8 0x32
  if ($tn) { $c8[$tn.Off + 4] = 0x2C; $c8[$tn.Off + 5] = 0x01; $cases += Try-Case 'TEXTURE_NAME = 300 bytes' $c8 }

  # 9. PassCount > MAX_PASSES
  $c9 = [byte[]]$orig.Clone()
  $mi = Find-MeshChild $c9 0x28
  if ($mi) { $c9[$mi.Payload] = 9; $cases += Try-Case 'MATERIAL_INFO PassCount = 9' $c9 }

  # 10. mesh doesn't start with 0x1F
  $c10 = [byte[]]$orig.Clone()
  foreach ($c in (W3D-Children $c10 0 $c10.Length)) {
    if ($c.Id -ne 0) { continue }
    $c10[$c.PayloadOff + 4] = 0x21; $c10[$c.PayloadOff + 5] = 0x00
    $cases += Try-Case 'mesh first child is not 0x1F' $c10
    break
  }

  # 11. VERTEX_INFLUENCES wrong size (only if a model in the tree is a skin)
  # find a model that actually contains a 0x0E chunk, else skip honestly
  $skin = $null
  foreach ($f2 in (Get-ChildItem $Dir -Filter '*.w3d' | Sort-Object Name)) {
    $x = [IO.File]::ReadAllBytes($f2.FullName)
    $r = Find-Any $x 0x0E 0 $x.Length
    if ($r -and $r.Size -ge 16) { $skin = @{ Bytes = $x; Chunk = $r; Name = $f2.Name }; break }
  }
  if ($skin) {
    $c11 = [byte[]]$skin.Bytes.Clone()
    $new = $skin.Chunk.Size - 8
    $c11[$skin.Chunk.Off + 4] = [byte]($new -band 0xFF); $c11[$skin.Chunk.Off + 5] = [byte](($new -shr 8) -band 0xFF)
    $cases += Try-Case ("VERTEX_INFLUENCES short by one vertex ($($skin.Name))") $c11
  }

  # 12. PER_FACE_TEXCOORD_IDS wrong size (hard LOAD_FAILED at meshmdlio.cpp:1271)
  $pfSrc = $null
  foreach ($f2 in (Get-ChildItem $Dir -Filter '*.w3d' | Sort-Object Name)) {
    $x = [IO.File]::ReadAllBytes($f2.FullName)
    $r = Find-Any $x 0x4B 0 $x.Length
    if ($r -and $r.Size -ge 24) { $pfSrc = @{ Bytes = $x; Chunk = $r; Name = $f2.Name }; break }
  }
  if ($pfSrc) {
    $c12 = [byte[]]$pfSrc.Bytes.Clone()
    $new = $pfSrc.Chunk.Size - 12
    $c12[$pfSrc.Chunk.Off + 4] = [byte]($new -band 0xFF); $c12[$pfSrc.Chunk.Off + 5] = [byte](($new -shr 8) -band 0xFF)
    $cases += Try-Case ("PER_FACE_TEXCOORD_IDS wrong size ($($pfSrc.Name))") $c12
  }

  # 12. negative control: the untouched copy must PASS
  $neg = Try-Case 'UNTOUCHED copy (must NOT fail)' $orig
  $neg.Detected = -not $neg.Detected     # invert: success means we did NOT flag it

  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  Write-Host ''
  Write-Host "=== self-test on $($src.Name) ==="
  foreach ($c in $cases) { Write-Host ('  {0,-46} {1}' -f $c.Case, $(if ($c.Detected) { 'DETECTED' } else { '*** MISSED ***' })) }
  Write-Host ('  {0,-46} {1}' -f 'untouched control (expected PASS)', $(if ($neg.Detected) { 'PASS (correctly not flagged)' } else { '*** FALSE POSITIVE ***' }))
  Write-Host ''
  $missed = @($cases | Where-Object { -not $_.Detected }).Count
  $fp = if ($neg.Detected) { 0 } else { 1 }
  if ($missed -eq 0 -and $fp -eq 0) {
    Write-Host 'SELFTEST: PASS - every corruption was caught, clean file was not'
    return $true
  }
  Write-Host ('SELFTEST: FAIL - missed=' + $missed + ' falsePositives=' + $fp)
  return $false
}

# ============================== main ==============================
if ($Selftest) {
  $ok = Invoke-SelfTest
  if (-not $ok) { exit 1 } else { exit 0 }
}

$res = Invoke-Audit -Root $Dir
"=== CheckW3DFatal: $Dir ==="
''
'-- hard failures (model will NOT load; Create_Render_Obj returns null) --'
if ($res.HardCount -eq 0) { '   none' }
else { foreach ($r in $res.Rows) { foreach ($m in $r.Hard) { '   X {0,-20} {1}' -f $r.Name, $m } } }
''
'-- soft defects (model loads; renders missing/invisible/misplaced geometry) --'
if ($res.SoftCount -eq 0) { '   none' }
else {
  $byFile = @($res.Rows | Where-Object { $_.Soft.Count -gt 0 })
  "   {0} models affected, {1} defects" -f $byFile.Count, $res.SoftCount
  ''
  $cat = @{ 'A' = 'LOD sub-object names no mesh (skipped at hlod.cpp:807)'; 'B' = 'hierarchy resolved from another file'; 'C' = 'bone index out of range, clamped to bone 0'; 'D' = 'triangle index past NumVertices'; 'E' = 'other' }
  $tagged = foreach ($r in $byFile) {
    foreach ($m in $r.Soft) {
      $t = if ($m -match 'names no mesh') { 'A' } elseif ($m -match 'is not defined in this file') { 'B' } elseif ($m -match 'clamped to bone 0') { 'C' } elseif ($m -match 'triangle indices') { 'D' } else { 'E' }
      [pscustomobject]@{ Tag = $t; File = $r.Name; Msg = $m }
    }
  }
  foreach ($t in @('A','B','C','D','E')) {
    $g = @($tagged | Where-Object Tag -eq $t)
    if ($g.Count -eq 0) { continue }
    '   [{0}] {1}  -- {2} defects in {3} models' -f $t, $cat[$t], $g.Count, (($g | Select-Object -ExpandProperty File -Unique).Count)
    if ($Verbose) { foreach ($x in $g) { '        {0,-20} {1}' -f $x.File, $x.Msg } }
    else { '        ' + ((($g | Select-Object -ExpandProperty File -Unique) | Sort-Object) -join ', ') }
    ''
  }
}
''
'-- summary --'
"   files scanned      : $($res.Files)"
"   hard-failing files : $($res.HardFiles)"
"   hard problems      : $($res.HardCount)"
"   files with soft    : $($res.SoftFiles)"
"   soft problems      : $($res.SoftCount)"
''
if ($res.HardCount -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
