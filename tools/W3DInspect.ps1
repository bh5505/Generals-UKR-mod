# W3DInspect.ps1 - Inspect a .w3d file: chunk tree, model names, DCG colors, textures, pivots.
# Format (from ggc source):
#   chunk header = [u32 ChunkType LE][u32 ChunkSize LE]
#   ChunkSize MSB (0x80000000) = "contains sub-chunks" flag; real size = low 31 bits.
param(
  [string]$Path,
  [string]$OutFile = '',
  [int]$MaxLines = 3000
)

$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
$out = New-Object System.Collections.Generic.List[string]
$lines = 0

function Add([string]$s) {
  if ($script:lines -ge $script:MaxLines) { return }
  $script:out.Add($s)
  $script:lines++
}

function GetU32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}
function GetU16([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8)
}
function GetStr([byte[]]$d, [int]$o, [int]$n) {
  $e = $o
  while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }
  return [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o)
}
function GetStr16([byte[]]$d, [int]$o) { return GetStr $d $o 16 }

$names = @{}
function NameOf([int]$id) {
  if ($names.ContainsKey($id)) { return $names[$id] }
  $map = @{
    0x00='MESH'; 0x1F='MESH_HEADER3'; 0x1E='MESH'; 0x100='HIERARCHY'; 0x101='HIERARCHY_HEADER'
    0x102='PIVOTS'; 0x103='PIVOT_FIXUPS'; 0x200='ANIMATION'; 0x201='ANIMATION_HEADER'
    0x280='COMPRESSED_ANIMATION'; 0x281='COMPRESSED_ANIMATION_HEADER'; 0x30='TEXTURES'
    0x31='TEXTURE'; 0x32='TEXTURE_NAME'; 0x33='TEXTURE_MAPPER'; 0x3B='DCG(vertex color)'
    0x3C='DIG'; 0x300='HMODEL'; 0x301='HMODEL_HEADER'; 0x302='HMODEL_NODE'
    0x303='HMODEL_COLLISION_NODE'; 0x304='HMODEL_SKIN_NODE'; 0x305='HMODEL_POINTS'
    0x40='LOD_MODEL'; 0x41='LOD_MODEL_HEADER'; 0x42='LOD'; 0x50='COLLECTION'
    0x51='COLLECTION_HEADER'; 0x52='COLLECTION_ITEM'
    0x700='HLOD'; 0x701='HLOD_HEADER'; 0x702='HLOD_LOD_ARRAY'
    0x703='HLOD_ARRAY_HEADER'; 0x704='HLOD_SUB_OBJECT'
    0x705='HLOD_AGGREGATE_ARRAY'; 0x706='HLOD_PROXY_ARRAY'
  }
  if ($map.ContainsKey($id)) { $names[$id] = $map[$id] } else { $names[$id] = ('0x{0:X8}' -f $id) }
  return $names[$id]
}

$dcgTotal = 0
$dcgColors = @{}

function Walk([int]$pos, [int]$end, [int]$depth) {
  $pad = ' ' * $depth
  while (($pos + 8) -le $end -and $lines -lt $MaxLines) {
    $cid = GetU32 $b $pos
    $raw = GetU32 $b ($pos + 4)
    $sub = [bool]($raw -band 0x80000000)
    $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) {
      Add ("$pad!! id=0x{0:X8} size={1} overflows range (end={2} file={3}) - stopping this level" -f $cid, $size, $end, $b.Length)
      break
    }
    $label = NameOf $cid
    Add ("$pad+ $label  id=0x{0:X8} size={1} {2}" -f $cid, $size, $(if ($sub) { 'SUB' } else { 'data' }))

    if ($sub) {
      # decode header sub-chunks of interest
      $p = $data
      while (($p + 8) -le $cend -and $lines -lt $MaxLines) {
        $cid2 = GetU32 $b $p
        $raw2 = GetU32 $b ($p + 4)
        $sub2 = [bool]($raw2 -band 0x80000000)
        $size2 = $raw2 -band 0x7FFFFFFF
        $data2 = $p + 8
        $cend2 = $data2 + $size2
        $lab2 = NameOf $cid2
        Add ("$pad  + $lab2  id=0x{0:X8} size={1} {2}" -f $cid2, $size2, $(if ($sub2) { 'SUB' } else { 'data' }))
        if ($cid2 -eq 0x301 -and $size2 -ge 38) {
          $v = GetU32 $b $data2
          $nm = GetStr16 $b ($data2 + 4)
          $hn = GetStr16 $b ($data2 + 20)
          $nc = GetU16 $b ($data2 + 36)
          Add ("$pad    MODEL NAME='$nm'  HIERARCHY='$hn'  Version=$v  Nodes=$nc")
        }
        elseif ($cid2 -eq 0x1F -and $size2 -ge 108) {
          $v = GetU32 $b $data2
          $attr = GetU32 $b ($data2 + 4)
          $mn = GetStr16 $b ($data2 + 8)
          $cn = GetStr16 $b ($data2 + 24)
          $nt = GetU32 $b ($data2 + 40)
          $nv = GetU32 $b ($data2 + 44)
          $vm = GetU32 $b ($data2 + 72)
          $fm = GetU32 $b ($data2 + 76)
          Add ("$pad    MESH NAME='$mn' CONTAINER='$cn' V=$v Attr=0x{0:X} Tris={1} Verts={2} VCh=0x{3:X} FCh=0x{4:X}" -f $attr, $nt, $nv, $vm, $fm)
        }
        elseif ($cid2 -eq 0x101 -and $size2 -ge 24) {
          $v = GetU32 $b $data2
          $x = GetU32 $b ($data2 + 4)
          $nm = GetStr16 $b ($data2 + 8)
          Add ("$pad    HIER_HEADER  V=$v X=$x NAME='$nm'")
        }
        elseif ($cid2 -eq 0x201 -and $size2 -ge 20) {
          $v = GetU32 $b $data2
          $nm = GetStr16 $b ($data2 + 4)
          Add ("$pad    ANIM HEADER  V=$v NAME='$nm'")
        }
        elseif ($cid2 -eq 0x281 -and $size2 -ge 20) {
          $v = GetU32 $b $data2
          $nm = GetStr16 $b ($data2 + 4)
          Add ("$pad    COMP_ANIM HEADER  V=$v NAME='$nm'")
        }
        elseif ($cid2 -eq 0x701 -and $size2 -ge 40) {
          $v = GetU32 $b $data2
          $nl = GetU32 $b ($data2 + 4)
          $nm = GetStr16 $b ($data2 + 8)
          $hn = GetStr16 $b ($data2 + 24)
          Add ("$pad    HLOD NAME='$nm'  HIERARCHY='$hn'  Version=$v  LODs=$nl")
        }
        elseif ($cid2 -eq 0x704 -and $size2 -ge 36) {
          $bn = GetU32 $b $data2
          $nm = GetStr $b ($data2 + 4) 32
          Add ("$pad    HLOD SUBOBJ  bone=$bn NAME='$nm'")
        }
        elseif ($cid2 -eq 0x703 -and $size2 -ge 8) {
          $no = GetU32 $b $data2
          Add ("$pad    HLOD ARRAYHDR  Objects=$no")
        }
        if ($sub2) {
          Walk $data2 $cend2 ($depth + 2)
        }
        else {
          DecodeData $cid2 $data2 $size2 $pad
        }
        $p = $cend2
      }
    }
    else {
      DecodeData $cid $data $size $pad
    }
    $pos = $cend
  }
}

function DecodeData([int]$cid, [int]$data, [int]$size, [string]$pad) {
  if ($lines -ge $MaxLines) { return }
  if ($cid -eq 0x3B -and $size -gt 0) {
    $n = [int]($size / 4)
    $script:dcgTotal += $n
    $minr = 255; $ming = 255; $minb = 255
    $maxr = 0; $maxg = 0; $maxb = 0
    for ($i = 0; $i -lt $n -and $lines -lt $MaxLines; $i++) {
      $o = $data + ($i * 4)
      $r = [int]$b[$o]; $g = [int]$b[$o+1]; $bl = [int]$b[$o+2]
      if ($r -lt $minr) { $minr = $r }
      if ($g -lt $ming) { $ming = $g }
      if ($bl -lt $minb) { $minb = $bl }
      if ($r -gt $maxr) { $maxr = $r }
      if ($g -gt $maxg) { $maxg = $g }
      if ($bl -gt $maxb) { $maxb = $bl }
      $k = '{0:X2}{1:X2}{2:X2}' -f $r, $g, $bl
      if ($script:dcgColors.ContainsKey($k)) { $script:dcgColors[$k]++ } else { $script:dcgColors[$k] = 1 }
    }
    Add ("$pad  DCG verts=$n min=($minr,$ming,$minb) max=($maxr,$maxg,$maxb)")
  }
  elseif ($cid -eq 0x32 -and $size -gt 0) {
    $nm = GetStr $b $data $size
    Add ("$pad  TEXTURE NAME='$nm'")
  }
  elseif ($cid -eq 0x102 -and $size -ge 60) {
    $n = [int]($size / 60)
    $plist = @()
    for ($i = 0; $i -lt $n -and $i -lt 24; $i++) {
      $plist += (GetStr16 $b ($data + ($i * 60)))
    }
    Add ("$pad  PIVOTS n=${n}: $($plist -join ', ')" + $(if ($n -gt 24) { ' ...' } else { '' }))
  }
}

Add "FILE: $Path  ($($b.Length) bytes)"
Walk 0 $b.Length 0
if ($lines -ge $MaxLines) { Add '...TRUNCATED (MaxLines) ...' }

Add ''
Add "DCG total vertices with color: $dcgTotal"
if ($dcgColors.Count -gt 0) {
  $top = $dcgColors.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 14
  Add "DCG unique colors: $($dcgColors.Count)"
  foreach ($t in $top) {
    Add ("  #{0,-8} count={1}" -f $t.Key, $t.Value)
  }
}

$text = ($out -join "`r`n")
if ($OutFile) {
  [System.IO.File]::WriteAllText($OutFile, $text, [System.Text.Encoding]::UTF8)
  "wrote $OutFile ($($out.Count) lines)"
} else {
  $text
}
