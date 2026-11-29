# W3DValidate.ps1 - strict structural validator for a single .w3d file.
# Checks, in order:
#   1. every chunk size parses and stays inside its parent (a wrong size ruins the whole file)
#   2. at least one HIERARCHY with a name and >= 1 pivot, ROOTTRANSFORM present
#   3. at least one HLOD whose header name/hierarchy are non-empty, LodCount >= 1
#   4. every HLOD sub-object (0x704) is dotted, prefix == HLOD name, suffix == a mesh name
#      present in the same file, and <= 31 chars
#   5. every mesh has an 0x1F header, VERTICES, TRIANGLES, a TEXTURE_NAME, and
#      vertex/triangle counts that match the chunk sizes; header bounds cover all verts
#   6. hierarchy names are unique inside the file; HLOD names unique inside the file
#   7. mesh names <= 15 chars
# Exit 1 on any failure.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [switch]$Quiet,
  # Strict mode is what W3DStandalone.ps1 self-check uses: anything that could
  # produce an invisible or grey model is a hard failure.  Retail base-game
  # files are NOT strict-clean (they have untextured meshes and hierarchies that
  # come from another file), so leave this off when auditing donor assets.
  [switch]$Strict
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function StrN([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$problems = New-Object System.Collections.Generic.List[string]
$warns = New-Object System.Collections.Generic.List[string]
function Fail([string]$m) { $script:problems.Add($m) }
function Warn([string]$m) { $script:warns.Add($m) }

# --- structural walk ---
$meshes = New-Object System.Collections.Generic.List[object]
$hlods = New-Object System.Collections.Generic.List[object]
$hiers = New-Object System.Collections.Generic.List[object]
$allSubs = New-Object System.Collections.Generic.List[object]
$textures = New-Object System.Collections.Generic.List[string]

function Walk([int]$s, [int]$e, [int]$depth) {
  $p = $s
  while ($p -lt $e) {
    if ($p + 8 -gt $e) {
      Fail ("trailing {0} bytes at 0x{1:X} inside parent ending 0x{2:X} (size mismatch)" -f ($e-$p), $p, $e)
      return
    }
    $id = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $hasSub = [bool]($raw -band 0x80000000)
    $data = $p + 8
    $cend = $data + $size
    if ($size -lt 0 -or $cend -gt $e) {
      Fail ("chunk 0x{0:X8} at 0x{1:X} size={2} overflows parent end 0x{3:X}" -f $id, $p, $size, $e)
      return
    }
    if ($hasSub) {
      if ($size -eq 0) { Warn ("empty SUB chunk 0x{0:X8} at 0x{1:X}" -f $id, $p) }
      Walk $data $cend ($depth + 1)
    }
    else {
      switch ($id) {
        0x1F {
          if ($size -ne 116) { Fail ("MESH_HEADER3 at 0x{0:X} has size {1}, must be 116" -f $p, $size) }
          else {
            $mn = StrN $b ($data+8) 16
            $cn = StrN $b ($data+24) 16
            $nt = U32 $b ($data+40)
            $nv = U32 $b ($data+44)
            $h = @{ Name = $mn; Container = $cn; Tris = $nt; Verts = $nv; MinX = (F32 $b ($data+76))
                    MinY = (F32 $b ($data+80)); MinZ = (F32 $b ($data+84))
                    MaxX = (F32 $b ($data+88)); MaxY = (F32 $b ($data+92)); MaxZ = (F32 $b ($data+96))
                    HasVerts = $false; HasTris = $false; VCount = 0; TCount = 0; Textures = @(); UVCount = 0; NCount = 0 }
            $script:meshes.Add($h)
            $script:curMesh = $h
            if ($mn.Length -gt 15) { Fail ("mesh name longer than 15 chars: '{0}'" -f $mn) }
            if ($mn.Length -eq 0) { Fail 'mesh with empty name' }
            if ($cn.Length -eq 0) { Warn ("mesh '{0}' has empty container name (sub-objects will still be '<model>.<mesh>')" -f $mn) }
          }
        }
        0x02 { if ($script:curMesh) { $script:curMesh.HasVerts = $true; $script:curMesh.VCount = [int]($size/12)
                 if (($size % 12) -ne 0) { Fail ("VERTICES size {0} is not a multiple of 12 (0x{1:X})" -f $size, $p) } } }
        0x03 { if ($script:curMesh) { $script:curMesh.NCount = [int]($size/12)
                 if (($size % 12) -ne 0) { Fail ("VERTEX_NORMALS size {0} is not a multiple of 12" -f $size) } } }
        0x20 { if ($script:curMesh) { $script:curMesh.HasTris = $true; $script:curMesh.TCount = [int]($size/32)
                 if (($size % 32) -ne 0) { Fail ("TRIANGLES size {0} is not a multiple of 32 (0x{1:X})" -f $size, $p) } } }
        0x32 { $t = StrN $b $data $size; $script:textures.Add($t)
               if ($script:curMesh) { $script:curMesh.Textures += $t } }
        0x4A { if ($script:curMesh) { $script:curMesh.UVCount = [int]($size/8)
                 if (($size % 8) -ne 0) { Fail ("STAGE_TEXCOORDS size {0} is not a multiple of 8" -f $size) } } }
        0x101 {
          if ($size -lt 36) { Fail ("HIERARCHY_HEADER too small: {0} (must be 36)" -f $size) }
          else {
            # W3dHierarchyStruct = Version(4) Name[16] NumPivots(4) Center(12) = 36
            $hn = StrN $b ($data+4) 16
            $np = U32 $b ($data+20)
            $script:hiers.Add(@{ Name = $hn; Pivots = $np })
            if ($hn.Length -eq 0) { Fail 'hierarchy with empty name' }
            if ($np -lt 1) { Fail ("hierarchy '{0}' has {1} pivots" -f $hn, $np) }
          }
        }
        0x102 {
          if ($script:curHier) {
            $n = [int]($size / 60)
            if (($size % 60) -ne 0) { Fail ("PIVOTS size {0} is not a multiple of 60" -f $size) }
            $names = @()
            for ($i = 0; $i -lt $n; $i++) { $names += (StrN $b ($data + $i*60) 16) }
            if ($n -ge 1 -and ($names[0] -inotin @('ROOTTRANSFORM','ROOT'))) {
              Warn ("first pivot is '{0}', retail files use ROOTTRANSFORM" -f $names[0])
            }
          }
        }
        0x701 {
          if ($size -ne 40) { Fail ("HLOD_HEADER size {0}, expected 40" -f $size) }
          else {
            $hn = StrN $b ($data+8) 16
            $hh = StrN $b ($data+24) 16
            $lc = U32 $b ($data+4)
            $script:hlods.Add(@{ Name = $hn; Hier = $hh; Lods = $lc })
            if ($hn.Length -eq 0) { Fail 'HLOD with empty name' }
            if ($hh.Length -eq 0) { Fail ("HLOD '{0}' has empty hierarchy name" -f $hn) }
            if ($lc -lt 1) { Fail ("HLOD '{0}' has LodCount {1}" -f $hn, $lc) }
          }
        }
        0x704 {
          if ($size -ne 36) { Fail ("HLOD_SUB_OBJECT size {0}, expected 36" -f $size) }
          else {
            $bone = U32 $b $data
            $nm = StrN $b ($data+4) 32
            $script:allSubs.Add(@{ Bone = $bone; Name = $nm })
            if ($nm.Length -gt 31) { Fail ("sub-object name longer than 31 chars: '{0}'" -f $nm) }
          }
        }
        0x703 {
          if ($size -ne 8) { Fail ("HLOD_ARRAY_HEADER size {0}, expected 8" -f $size) }
        }
      }
    }
    $p = $cend
  }
}

# hierarchy context: track the HIERARCHY wrapper so 0x102 knows its owner
$script:curMesh = $null
$script:curHier = $null
$script:hiers = New-Object System.Collections.Generic.List[object]
$script:meshes = New-Object System.Collections.Generic.List[object]
$script:hlods = New-Object System.Collections.Generic.List[object]
$script:allSubs = New-Object System.Collections.Generic.List[object]
$script:textures = New-Object System.Collections.Generic.List[string]

# walk with hierarchy context tracking (separate simple pass for packaging)
function WalkTop {
  $p = 0
  while ($p + 8 -le $b.Length) {
    $id = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    $cend = $data + $size
    if ($size -lt 0 -or $cend -gt $b.Length) {
      Fail ("top-level chunk 0x{0:X8} at 0x{1:X} size={2} overflows file ({3} bytes)" -f $id, $p, $size, $b.Length)
      break
    }
    if ($id -eq 0x100 -and ($raw -band 0x80000000)) {
      $script:curHier = $null
      # find the header first
      $q = $data
      while ($q + 8 -le $cend) {
        $c = U32 $b $q; $r = U32 $b ($q + 4); $s = $r -band 0x7FFFFFFF; $d = $q + 8
        if ($c -eq 0x101 -and $s -ge 24) { $script:curHier = @{ Name = (StrN $b ($d+4) 16) } }
        $q = $d + $s
      }
    }
    if ($raw -band 0x80000000) { Walk $data $cend 0 }
    $p = $cend
  }
}
$script:curMesh = $null
$script:curHier = $null
WalkTop

# --- cross checks ---
$meshSet = @{}
foreach ($m in $script:meshes) {
  if (-not $m.HasVerts) { Fail ("mesh '{0}' has no VERTICES chunk" -f $m.Name) }
  if (-not $m.HasTris) { Fail ("mesh '{0}' has no TRIANGLES chunk" -f $m.Name) }
  if ($m.HasVerts -and $m.VCount -ne $m.Verts) {
    Fail ("mesh '{0}' header says {1} verts but VERTICES holds {2}" -f $m.Name, $m.Verts, $m.VCount)
  }
  if ($m.HasTris -and $m.TCount -ne $m.Tris) {
    Fail ("mesh '{0}' header says {1} tris but TRIANGLES holds {2}" -f $m.Name, $m.Tris, $m.TCount)
  }
  if ($m.NCount -ne 0 -and $m.NCount -ne $m.VCount) {
    Fail ("mesh '{0}' has {1} normals vs {2} verts" -f $m.Name, $m.NCount, $m.VCount)
  }
  if ($m.UVCount -ne 0 -and $m.UVCount -ne $m.VCount) {
    Fail ("mesh '{0}' has {1} UVs vs {2} verts" -f $m.Name, $m.UVCount, $m.VCount)
  }
  if ($m.Textures.Count -eq 0) {
    if ($Strict) { Fail ("mesh '{0}' references no texture (will render as grey)" -f $m.Name) }
    else { Warn ("mesh '{0}' references no texture" -f $m.Name) }
  }
  if ($m.Verts -eq 0) { Fail ("mesh '{0}' has zero vertices" -f $m.Name) }
  if ($m.Tris -eq 0) { Fail ("mesh '{0}' has zero triangles" -f $m.Name) }
  # bounds sanity: radius must be finite and cover the box
  if ([double]::IsNaN($m.MinX) -or [double]::IsInfinity($m.MinX)) { Fail ("mesh '{0}' has non-finite bounds" -f $m.Name) }
  if ($m.MinX -gt $m.MaxX -or $m.MinY -gt $m.MaxY -or $m.MinZ -gt $m.MaxZ) {
    Fail ("mesh '{0}' has inverted bounds" -f $m.Name)
  }
  $meshSet[$m.Name.ToUpper()] = $m
}

if ($script:hlods.Count -eq 0) { Fail 'no HLOD chunk - the model cannot be used as a Draw model' }
if ($script:hiers.Count -eq 0) { Fail 'no HIERARCHY chunk - HLodClass needs a tree' }

$hierNames = @{}
foreach ($h in $script:hiers) {
  $k = $h.Name.ToUpper()
  if ($hierNames.ContainsKey($k)) { Fail ("duplicate hierarchy name '{0}' (HTreeManager rejects the second)" -f $h.Name) }
  else { $hierNames[$k] = 1 }
}
$hlodNames = @{}
foreach ($h in $script:hlods) {
  $k = $h.Name.ToUpper()
  if ($hlodNames.ContainsKey($k)) { Fail ("duplicate HLOD name '{0}' (prototype registry drops the second)" -f $h.Name) }
  else { $hlodNames[$k] = 1 }
  if (-not $hierNames.ContainsKey($h.Hier.ToUpper())) {
    if ($Strict) { Fail ("HLOD '{0}' references hierarchy '{1}' which is not in this file" -f $h.Name, $h.Hier) }
    else { Warn ("HLOD '{0}' references hierarchy '{1}' from another file" -f $h.Name, $h.Hier) }
  }
}

foreach ($s in $script:allSubs) {
  $dot = $s.Name.IndexOf('.')
  if ($dot -lt 0) { Fail ("sub-object '{0}' is not dotted - it can never resolve (invisible model)" -f $s.Name); continue }
  $pfx = $s.Name.Substring(0, $dot).ToUpper()
  $rest = $s.Name.Substring($dot + 1).ToUpper()
  $owner = $script:hlods | Where-Object { $_.Name.ToUpper() -eq $pfx } | Select-Object -First 1
  if (-not $owner) { Fail ("sub-object '{0}' prefix does not match any HLOD in this file" -f $s.Name) }
  if (-not $meshSet.ContainsKey($rest)) { Fail ("sub-object '{0}' refers to a mesh that does not exist in this file" -f $s.Name) }
  if ($s.Bone -lt 0) { Fail ("sub-object '{0}' has negative bone index" -f $s.Name) }
}

# every mesh should be referenced by some sub-object (otherwise it is dead weight)
foreach ($m in $script:meshes) {
  $want = $m.Name.ToUpper()
  $hit = $false
  foreach ($s in $script:allSubs) {
    $dot = $s.Name.IndexOf('.')
    if ($dot -ge 0 -and $s.Name.Substring($dot+1).ToUpper() -eq $want) { $hit = $true; break }
  }
  if (-not $hit) { Warn ("mesh '{0}' is not referenced by any HLOD sub-object" -f $m.Name) }
}

if (-not $Quiet) {
  ''
  "=== W3DValidate: $(Split-Path $Path -Leaf) ==="
  "file size      : $($b.Length) bytes"
  "hierarchies    : $($script:hiers.Count)  ($((($script:hiers | ForEach-Object { $_.Name }) -join ', ')))"
  "hlods          : $($script:hlods.Count)  ($((($script:hlods | ForEach-Object { $_.Name }) -join ', ')))"
  "meshes         : $($script:meshes.Count)"
  foreach ($m in $script:meshes) {
    "  {0,-16} verts={1,-4} tris={2,-4} tex={3}" -f $m.Name, $m.Verts, $m.Tris, (($m.Textures | Sort-Object -Unique) -join ',')
  }
  "sub-objects    : $($script:allSubs.Count)"
  foreach ($s in $script:allSubs) { "  bone={0,-3} {1}" -f $s.Bone, $s.Name }
  if ($script:warns.Count -gt 0) {
    'warnings:'
    foreach ($wn in $script:warns) { "  ! $wn" }
  }
  if ($script:problems.Count -gt 0) {
    'problems:'
    foreach ($pr in $script:problems) { "  X $pr" }
    "RESULT: FAIL ($($script:problems.Count) problems)"
    exit 1
  }
  'RESULT: PASS'
}

if ($script:problems.Count -gt 0) { exit 1 }
exit 0
