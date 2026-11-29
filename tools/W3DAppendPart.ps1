# W3DAppendPart.ps1 - append a donor MESH from one w3d into another as a new HLOD sub-object.
#
# WHAT IT DOES (all four edits are required; each one alone gives an invisible or crashing model):
#   1. copy the donor MESH chunk (0x00, with its whole sub-tree) into our file's top level, with the mesh
#      name and container name rewritten to a unique "<TAG><NAME>" / "<MODEL>"
#   2. add a PIVOT (0x102 entry, 60-byte stride) to the HIERARCHY, parented to the pivot that will carry it,
#      with a Translation that places the part where we want it and a Rotation quaternion
#   3. bump HIERARCHY_HEADER.NumPivots (0x101 data+20)
#   4. add an HLOD_SUB_OBJECT (0x704, BoneIndex + Name[32]) to the HLOD's LOD array naming
#      "<MODEL>.<NEWMESHNAME>", and bump HLOD_ARRAY_HEADER.ModelCount (0x703 data+0)
#   All ancestor chunk sizes are recomputed by re-serialising the tree.
#
# PROVEN FORMAT FACTS (from the game source, ggc checkout):
#   - chunk = [u32 id LE][u32 size LE; MSB = has-children][payload][children]
#   - W3dPivotStruct = Name[16] ParentIdx u32 Translation vec3 EulerAngles vec3 Rotation quat4  (60 bytes)
#   - W3dHLodSubObjectStruct = BoneIndex u32 Name[32]                                   (36 bytes)
#   - HLodDefClass::read_lod_array (hlod.cpp L470-495) reads ModelCount from
#     HLOD_SUB_OBJECT_ARRAY_HEADER (0x703) and then requires exactly that many 0x704 chunks
#   - HTreeClass::read_pivots (htree.cpp L203-259) reads NumPivots W3dPivotStructs; ParentIdx 0xFFFFFFFF
#     means root
#   - a sub-object Name is a GLOBAL mesh-prototype key, so it must be unique across the whole game session
#     (registry is first-wins); that is why the mesh name must be retagged.
#
# Usage: append one donor mesh at a translation, under a chosen parent pivot.
param(
  [Parameter(Mandatory=$true)][string]$Src,          # our model
  [Parameter(Mandatory=$true)][string]$Donor,        # donor w3d containing a bare MESH
  [Parameter(Mandatory=$true)][string]$Dst,
  [string]$DonorMeshName = '',                       # default: the donor's only/first mesh
  [Parameter(Mandatory=$true)][string]$NewMeshName,  # <=15 chars, globally unique
  [Parameter(Mandatory=$true)][string]$PivotName,    # <=15 chars
  [Parameter(Mandatory=$true)][int]$ParentPivotIndex,
  [double]$Tx = 0, [double]$Ty = 0, [double]$Tz = 0,
  [double]$Scale = 1.0,
  [double]$YawDeg = 0,
  [switch]$PrintOnly
)
$ErrorActionPreference = 'Stop'
if ($NewMeshName.Length -gt 15) { throw "NewMeshName too long (15 max): $NewMeshName" }
if ($PivotName.Length -gt 15) { throw "PivotName too long (15 max): $PivotName" }

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# ---------------- generic chunk tree ----------------
function ParseChunks([byte[]]$d, [int]$pos, [int]$end) {
  $nodes = New-Object System.Collections.Generic.List[object]
  while (($pos + 8) -le $end) {
    $cid = U32 $d $pos
    $raw = U32 $d ($pos + 4)
    $size = $raw -band 0x7FFFFFFF
    $hasKids = [bool]($raw -band 0x80000000)
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) { throw ("chunk overflow: id=0x{0:X8} at {1}" -f $cid, $pos) }
    $payload = New-Object byte[] $size
    [Array]::Copy($d, $data, $payload, 0, $size)
    $kids = $null
    if ($hasKids) {
      # find where the payload ends and the children begin by walking children forward
      $cp = $data; $csum = 0
      while (($cp + 8) -le $cend) {
        $csz = (U32 $d ($cp + 4)) -band 0x7FFFFFFF
        $step = 8 + $csz
        if (($cp + $step) -gt $cend) { break }
        $cp += $step; $csum += $step
      }
      $plen = $size - $csum
      if ($plen -lt 0) { throw ("child overflow: id=0x{0:X8}" -f $cid) }
      if ($plen -gt 0) { $payload = New-Object byte[] $plen; [Array]::Copy($d, $data, $payload, 0, $plen) }
      else { $payload = New-Object byte[] 0 }
      $kids = ParseChunks $d ($data + $plen) $cend
    }
    $nodes.Add([pscustomobject]@{ Id = $cid; Kids = $kids; Payload = $payload })
    $pos = $cend
  }
  # IMPORTANT: return with the comma operator. Plain `return $nodes` makes PowerShell ENUMERATE the List
  # and hand back a fixed-size Object[] - which then throws on .Add() later ("Collection was of a fixed size").
  return , $nodes
}
function ChunkSize($n) {
  $s = $n.Payload.Length
  if ($null -ne $n.Kids) { foreach ($k in $n.Kids) { $s += 8 + (ChunkSize $k) } }
  return $s
}
function Serialize([System.Collections.Generic.List[object]]$nodes, $bw) {
  foreach ($n in $nodes) {
    $size = ChunkSize $n
    $raw = $size
    if ($null -ne $n.Kids) { $raw = $raw -bor 0x80000000 }
    # write the raw u32 by hand: [uint32] cast throws on a negative int (the has-children flag sets the
    # sign bit), and BitConverter::GetBytes([int]) is the safe path.
    $bw.Write([BitConverter]::GetBytes([int]$n.Id))
    $bw.Write([BitConverter]::GetBytes([int]$raw))
    $bw.Write([byte[]]$n.Payload)
    if ($null -ne $n.Kids) { Serialize $n.Kids $bw }
  }
}
# recursively find chunks by id
function FindAll($nodes, [int]$id) {
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($n in $nodes) {
    if ($n.Id -eq $id) { $out.Add($n) }
    if ($null -ne $n.Kids) { foreach ($x in (FindAll $n.Kids $id)) { $out.Add($x) } }
  }
  return $out
}

# ---------------- donor mesh ----------------
$db = [System.IO.File]::ReadAllBytes($Donor)
$dnodes = ParseChunks $db 0 $db.Length
$dmesh = $null
foreach ($n in $dnodes) {
  if ($n.Id -ne 0 -or $null -eq $n.Kids) { continue }
  $hdr = $null
  foreach ($k in $n.Kids) { if ($k.Id -eq 0x1F) { $hdr = $k } }
  if ($null -eq $hdr) { continue }
  $mn = StrA $hdr.Payload 8 16
  if ($DonorMeshName -and $mn.ToUpper() -ne $DonorMeshName.ToUpper()) { continue }
  $dmesh = $n
  if (-not $DonorMeshName) { break }
}
if ($null -eq $dmesh) { throw "donor mesh not found in $Donor (want '$DonorMeshName')" }
$dmeshName = StrA (($dmesh.Kids | Where-Object { $_.Id -eq 0x1F })[0]).Payload 8 16

# ---------------- our model ----------------
$sb = [System.IO.File]::ReadAllBytes($Src)
$nodes = ParseChunks $sb 0 $sb.Length

$hlod = (FindAll $nodes 0x700)[0]
if ($null -eq $hlod) { throw "no HLOD chunk in $Src" }
$hdrHlod = $hlod.Kids | Where-Object { $_.Id -eq 0x701 }
$modelName = StrA $hdrHlod.Payload 8 16
$hierName = StrA $hdrHlod.Payload 24 16
$hier = (FindAll $nodes 0x100)[0]
if ($null -eq $hier) { throw "no HIERARCHY chunk in $Src" }
$hierHdr = $hier.Kids | Where-Object { $_.Id -eq 0x101 }
$numPiv = U32 $hierHdr.Payload 20
$pivChunk = $hier.Kids | Where-Object { $_.Id -eq 0x102 }
if ($null -eq $pivChunk) { throw "no PIVOTS chunk" }
if (($pivChunk.Payload.Length % $numPiv) -ne 0) { throw "PIVOTS size $($pivChunk.Payload.Length) not divisible by NumPivots $numPiv" }
$stride = [int]($pivChunk.Payload.Length / $numPiv)
# The HLOD LOD array: the file carries 0x702 (wrapper) > 0x703 (header) + N x 0x704.
# W3DV3 files put 0x703 inline in 0x702 with no extra nesting; some exporters nest one more level,
# so search the whole HLOD subtree for the header and take the array wrapper that CONTAINS it.
$arr = $null; $arrHdr = $null
$all704 = FindAll $hlod.Kids 0x703
if ($all704.Count -eq 0) { throw "no HLOD_ARRAY_HEADER (0x703) anywhere under the HLOD" }
$arrHdr = $all704[0]
$arr = $hlod.Kids | Where-Object { $_.Id -eq 0x702 } | Select-Object -First 1
if ($null -eq $arr) { throw "no HLOD_LOD_ARRAY (0x702)" }
# ensure the wrapper actually owns 0x704 chunks; if not, fall back to whichever 0x702 has them
$subCount = @($arr.Kids | Where-Object { $_.Id -eq 0x704 }).Count
if ($subCount -eq 0) {
  $alt = $hlod.Kids | Where-Object { $_.Id -eq 0x702 -and @($_.Kids | Where-Object { $_.Id -eq 0x704 }).Count -gt 0 } | Select-Object -First 1
  if ($alt) { $arr = $alt }
}
$subCount = @($arr.Kids | Where-Object { $_.Id -eq 0x704 }).Count
if ($subCount -ne (U32 $arrHdr.Payload 0)) {
  "  NOTE: 0x703 ModelCount=$((U32 $arrHdr.Payload 0)) but $subCount x 0x704 present; trusting the chunk count"
}

# ---------------- rewrite the donor mesh identity ----------------
$dhdr = ($dmesh.Kids | Where-Object { $_.Id -eq 0x1F })[0]
# W3dMeshHeader3Struct: Version0 Attributes4 MeshName8 ContainerName24 ...
$namBuf = New-Object byte[] 16
$nb = [System.Text.Encoding]::ASCII.GetBytes($NewMeshName)
[Array]::Copy($nb, 0, $namBuf, 0, [Math]::Min($nb.Length, 15))
[Array]::Copy($namBuf, 0, $dhdr.Payload, 8, 16)
$cnBuf = New-Object byte[] 16
$cb2 = [System.Text.Encoding]::ASCII.GetBytes($modelName)
[Array]::Copy($cb2, 0, $cnBuf, 0, [Math]::Min($cb2.Length, 15))
[Array]::Copy($cnBuf, 0, $dhdr.Payload, 24, 16)

# ---------------- new pivot ----------------
$pv = New-Object byte[] $stride
$pn = New-Object byte[] 16
$pb = [System.Text.Encoding]::ASCII.GetBytes($PivotName)
[Array]::Copy($pb, 0, $pn, 0, [Math]::Min($pb.Length, 15))
[Array]::Copy($pn, 0, $pv, 0, 16)
# ParentIdx
$parentBytes = [BitConverter]::GetBytes([uint32]$ParentPivotIndex)
[Array]::Copy($parentBytes, 0, $pv, 16, 4)
# Translation
[Array]::Copy([BitConverter]::GetBytes([single]$Tx), 0, $pv, 20, 4)
[Array]::Copy([BitConverter]::GetBytes([single]$Ty), 0, $pv, 24, 4)
[Array]::Copy([BitConverter]::GetBytes([single]$Tz), 0, $pv, 28, 4)
# EulerAngles (unused by the loader; it builds from Rotation)
$yaw = $YawDeg * [Math]::PI / 180.0
[Array]::Copy([BitConverter]::GetBytes([single]0.0), 0, $pv, 32, 4)
[Array]::Copy([BitConverter]::GetBytes([single]0.0), 0, $pv, 36, 4)
[Array]::Copy([BitConverter]::GetBytes([single]$YawDeg), 0, $pv, 40, 4)
# Rotation quaternion (x,y,z,w) for a yaw about Z: (0,0,sin(yaw/2),cos(yaw/2))
[Array]::Copy([BitConverter]::GetBytes([single]0.0), 0, $pv, 44, 4)
[Array]::Copy([BitConverter]::GetBytes([single]0.0), 0, $pv, 48, 4)
[Array]::Copy([BitConverter]::GetBytes([single][Math]::Sin($yaw / 2.0)), 0, $pv, 52, 4)
[Array]::Copy([BitConverter]::GetBytes([single][Math]::Cos($yaw / 2.0)), 0, $pv, 56, 4)
$newPivotIndex = $numPiv

# apply scale to the mesh vertices so we can place a donor built at a different unit scale
if ([Math]::Abs($Scale - 1.0) -gt 1e-6) {
  $vch = $dmesh.Kids | Where-Object { $_.Id -eq 0x02 }
  if ($vch) {
    $n = [int]($vch.Payload.Length / 12)
    for ($i = 0; $i -lt $n; $i++) {
      foreach ($k in @(0, 4, 8)) {
        $v = [BitConverter]::ToSingle($vch.Payload, $i * 12 + $k) * $Scale
        [Array]::Copy([BitConverter]::GetBytes([single]$v), 0, $vch.Payload, $i * 12 + $k, 4)
      }
    }
  }
  # also scale the header bounding box so culling is right
  for ($k = 0; $k -lt 6; $k++) {
    $off = 96 + $k * 4
    if ($off + 4 -le $dhdr.Payload.Length) {
      $v = [BitConverter]::ToSingle($dhdr.Payload, $off) * $Scale
      [Array]::Copy([BitConverter]::GetBytes([single]$v), 0, $dhdr.Payload, $off, 4)
    }
  }
}

if ($PrintOnly) {
  $arr0 = $hlod.Kids | Where-Object { $_.Id -eq 0x702 }
  $mcTxt = '?'
  if ($arr0) {
    $h0 = $arr0.Kids | Where-Object { $_.Id -eq 0x703 }
    if ($h0) { $mcTxt = [string](U32 $h0.Payload 0) }
  }
  "WOULD append donor mesh '$dmeshName' as '$NewMeshName' to $modelName"
  "  pivot '$PivotName' index $newPivotIndex parent $ParentPivotIndex at ($Tx,$Ty,$Tz) yaw $YawDeg scale $Scale"
  "  HLOD ModelCount $mcTxt -> +1"
  return
}

# ---------------- mutate our tree ----------------
# helper: replace a node's Kids with a List that also contains $newNode (nested collections can be
# fixed-size arrays after parsing, so never Insert on them)
function AppendKid($node, $newNode) {
  $l = New-Object System.Collections.Generic.List[object]
  if ($null -ne $node.Kids) { foreach ($k in $node.Kids) { $l.Add($k) } }
  $l.Add($newNode)
  $node.Kids = $l
}
# 1) append the mesh at top level
$nodes.Add($dmesh)
# 2) pivots
$np = New-Object byte[] ($pivChunk.Payload.Length + $stride)
[Array]::Copy($pivChunk.Payload, 0, $np, 0, $pivChunk.Payload.Length)
[Array]::Copy($pv, 0, $np, $pivChunk.Payload.Length, $stride)
$pivChunk.Payload = $np
# 3) NumPivots
[Array]::Copy([BitConverter]::GetBytes([uint32]($numPiv + 1)), 0, $hierHdr.Payload, 20, 4)
# 4) HLOD array header + sub-object
$mc = U32 $arrHdr.Payload 0
$sub = New-Object byte[] 36
[Array]::Copy([BitConverter]::GetBytes([uint32]$newPivotIndex), 0, $sub, 0, 4)
$fullName = $modelName + '.' + $NewMeshName
if ($fullName.Length -gt 31) { throw "sub-object name too long (31 max): $fullName" }
$fnb = [System.Text.Encoding]::ASCII.GetBytes($fullName)
[Array]::Copy($fnb, 0, $sub, 4, $fnb.Length)
$newSubChunk = [pscustomobject]@{ Id = 0x704; Kids = $null; Payload = $sub }
AppendKid $arr $newSubChunk
[Array]::Copy([BitConverter]::GetBytes([uint32]($mc + 1)), 0, $arrHdr.Payload, 0, 4)

# ---------------- serialise ----------------
$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
Serialize $nodes $bw
$bw.Flush()
[System.IO.File]::WriteAllBytes($Dst, $ms.ToArray())
"appended '{0}' as '{1}.{2}' via pivot '{3}' (index {4}, parent {5}) at ({6},{7},{8}) yaw {9} scale {10}" -f `
  $dmeshName, $modelName, $NewMeshName, $PivotName, $newPivotIndex, $ParentPivotIndex, $Tx, $Ty, $Tz, $YawDeg, $Scale
"-> $Dst  ($($ms.Length) bytes)"
