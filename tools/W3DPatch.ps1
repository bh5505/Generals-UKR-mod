# W3DPatch.ps1 - in-place rename of a .w3d's model identity (same-size output).
# Renames (all fields are fixed-width, NUL-padded; new names must fit):
#   HIERARCHY_HEADER.Name[16]      (0x101, data+4)   -OldModel -> -NewModel
#   ANIMATION_HEADER.Name[16]      (0x201, data+4)   -OldModel -> -NewModel
#   ANIMATION_HEADER.HierName[16]  (0x201, data+20)  -OldModel -> -NewModel
#   COMP_ANIM_HEADER.Name/HierName (0x281, +4/+20)   -OldModel -> -NewModel
#   HLOD_HEADER.Name[16]           (0x701, data+8)   -OldModel -> -NewModel
#   HLOD_HEADER.HierName[16]       (0x701, data+24)  -OldModel -> -NewModel
#   MESH_HEADER3.ContainerName[16] (0x1F,  data+24)  -OldModel -> -NewModel
#   MESH_HEADER3.Name[16]          (0x1F,  data+8)   via -MeshMap (old mesh name -> new)
#   HLOD_SUB_OBJECT.Name[32]       (0x704, data+4)   "OldModel.MESH" -> new mesh name
#                                                        "MESH"          -> new mesh name
#   PIVOT.Name[16]                 (0x102, k*stride) via -PivotMap (old pivot name -> new)
#   NOTE: ZH pivot stride = PIVOTS_chunk_size / NumPivots (60 bytes in ZH:
#   Name16 ParentIdx4 Translation12 EulerAngles12 Rotation12 + 4 extra)
# Optionally remaps TEXTURE_NAME strings (0x32): equal/shorter-length replacements only
# (longer texture names need W3DRebuild.ps1 -MapFile, which rewrites chunk sizes).
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$Dst,
  [Parameter(Mandatory=$true)][string]$OldModel,
  [Parameter(Mandatory=$true)][string]$NewModel,
  [hashtable]$MeshMap = @{},
  [string]$MeshMapFile,
  [hashtable]$PivotMap = @{},
  [string]$PivotMapFile,
  [hashtable]$TextureMap = @{}
)
$ErrorActionPreference = 'Stop'
if ($MeshMapFile) {
  foreach ($l in (Get-Content $MeshMapFile)) {
    if ($l -and $l -notmatch '^\s*#') {
      $parts = $l -split "`t"
      if ($parts.Count -eq 2) { $MeshMap[$parts[0]] = $parts[1] }
    }
  }
}
if ($PivotMapFile) {
  foreach ($l in (Get-Content $PivotMapFile)) {
    if ($l -and $l -notmatch '^\s*#') {
      $parts = $l -split "`t"
      if ($parts.Count -eq 2) { $PivotMap[$parts[0]] = $parts[1] }
    }
  }
}
$b = [System.IO.File]::ReadAllBytes($Src)
$script:oldU = $OldModel.ToUpper(); $script:newU = $NewModel.ToUpper()
if ($script:newU.Length -gt 15) { throw "NewModel too long (max 15 chars): $NewModel" }
# normalize mesh map to uppercase keys
$script:meshMapU = @{}
foreach ($k in $MeshMap.Keys) {
  $v = [string]$MeshMap[$k]
  if ($v.Length -gt 15) { throw "MeshMap new name too long (max 15): $k -> $v" }
  $script:meshMapU[$k.ToUpper()] = $v
}
# normalize pivot map to uppercase keys
$script:pivotMapU = @{}
foreach ($k in $PivotMap.Keys) {
  $v = [string]$PivotMap[$k]
  if ($v.Length -gt 15) { throw "PivotMap new name too long (max 15): $k -> $v" }
  $script:pivotMapU[$k.ToUpper()] = $v
}

function GetU32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}
function ReadName([byte[]]$d, [int]$o, [int]$n) {
  $e = $o
  while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }
  return [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o)
}
function WriteName([byte[]]$d, [int]$o, [int]$n, [string]$s) {
  for ($i = 0; $i -lt $n; $i++) { $d[$o + $i] = 0 }
  $nb = [System.Text.Encoding]::ASCII.GetBytes($s)
  if ($nb.Length -le $n) { [Array]::Copy($nb, 0, $d, $o, $nb.Length) }
  else { throw "name too long for field: $s ($($nb.Length) > $n)" }
}

$script:hlodRenamed = 0; $script:contRenamed = 0; $script:subRenamed = 0
$script:texRenamed = 0; $script:hierRenamed = 0; $script:animRenamed = 0
$script:meshRenamed = 0; $script:pivotRenamed = 0; $script:numPivots = 0

function Patch([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = GetU32 $b $pos
    $raw = GetU32 $b ($pos + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) { throw "chunk overflow at $pos (id=0x{0:X8})" -f $cid }
    if ($cid -eq 0x101 -and $size -ge 36) {
      $nm = ReadName $b ($data + 4) 16
      if ($nm.ToUpper() -eq $script:oldU) {
        WriteName $b ($data + 4) 16 $script:newU
        $script:hierRenamed++
      }
      $script:numPivots = GetU32 $b ($data + 20)
    }
    elseif ($cid -eq 0x201 -and $size -ge 36) {
      $nm = ReadName $b ($data + 4) 16
      if ($nm.ToUpper() -eq $script:oldU) { WriteName $b ($data + 4) 16 $script:newU; $script:animRenamed++ }
      $hn = ReadName $b ($data + 20) 16
      if ($hn.ToUpper() -eq $script:oldU) { WriteName $b ($data + 20) 16 $script:newU; $script:animRenamed++ }
    }
    elseif ($cid -eq 0x281 -and $size -ge 36) {
      $nm = ReadName $b ($data + 4) 16
      if ($nm.ToUpper() -eq $script:oldU) { WriteName $b ($data + 4) 16 $script:newU; $script:animRenamed++ }
      $hn = ReadName $b ($data + 20) 16
      if ($hn.ToUpper() -eq $script:oldU) { WriteName $b ($data + 20) 16 $script:newU; $script:animRenamed++ }
    }
    elseif ($cid -eq 0x701 -and $size -ge 40) {
      $nm = ReadName $b ($data + 8) 16
      if ($nm.ToUpper() -eq $script:oldU) { WriteName $b ($data + 8) 16 $script:newU; $script:hlodRenamed++ }
      $hn = ReadName $b ($data + 24) 16
      if ($hn.ToUpper() -eq $script:oldU) { WriteName $b ($data + 24) 16 $script:newU; $script:hlodRenamed++ }
    }
    elseif ($cid -eq 0x102 -and $script:pivotMapU.Count -gt 0) {
      if ($script:numPivots -gt 0 -and ($size % $script:numPivots) -eq 0) {
        $stride = $size / $script:numPivots
        if ($stride -ge 16) {
          for ($k = 0; $k -lt $script:numPivots; $k++) {
            $no = $data + ($k * $stride)
            $pn = ReadName $b $no 16
            $hit = $script:pivotMapU[$pn.ToUpper()]
            if ($null -ne $hit) { WriteName $b $no 16 $hit; $script:pivotRenamed++ }
          }
        }
      }
    }
    elseif ($cid -eq 0x1F -and $size -ge 108) {
      $cn = ReadName $b ($data + 24) 16
      if ($cn.ToUpper() -eq $script:oldU) { WriteName $b ($data + 24) 16 $script:newU; $script:contRenamed++ }
      if ($script:meshMapU.Count -gt 0) {
        $mn = ReadName $b ($data + 8) 16
        $hit = $script:meshMapU[$mn.ToUpper()]
        if ($null -ne $hit) { WriteName $b ($data + 8) 16 $hit; $script:meshRenamed++ }
      }
    }
    elseif ($cid -eq 0x704 -and $size -ge 36) {
      $nm = ReadName $b ($data + 4) 32
      $nmU = $nm.ToUpper()
      $pfx = $script:oldU + '.'
      $newName = $null
      if ($script:meshMapU.Count -gt 0) {
        if ($nmU.StartsWith($pfx)) {
          $rest = $nm.Substring($nm.IndexOf('.')).Substring(1).ToUpper()
          $hit = $script:meshMapU[$rest]
          if ($null -ne $hit) { $newName = $hit }
        }
        if ($null -eq $newName) {
          $hit = $script:meshMapU[$nmU]
          if ($null -ne $hit) { $newName = $hit }
        }
      }
      if ($null -ne $newName) {
        WriteName $b ($data + 4) 32 $newName
        $script:subRenamed++
      }
    }
    elseif ($cid -eq 0x32 -and $size -gt 0 -and $script:TextureMap.Count -gt 0) {
      $nm = ReadName $b $data $size
      $hit = $script:TextureMap[$nm]
      if ($null -ne $hit) {
        if ($hit.Length -gt $size) { throw "texture name too long: $nm -> $hit (field=$size)" }
        WriteName $b $data $size $hit
        $script:texRenamed++
      }
    }
    if ($raw -band 0x80000000) { Patch $data $cend }
    $pos = $cend
  }
}

Patch 0 $b.Length
[System.IO.File]::WriteAllBytes($Dst, $b)
"OK {0} -> {1}  (hier={2} anim={3} HLOD={4} containers={5} meshes={6} subobjs={7} textures={8} pivots={9}, {10} bytes)" -f (Split-Path $Src -Leaf), (Split-Path $Dst -Leaf), $hierRenamed, $animRenamed, $hlodRenamed, $contRenamed, $meshRenamed, $subRenamed, $texRenamed, $pivotRenamed, $b.Length
