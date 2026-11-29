# CCXFaceAssign.ps1 - reassign the TEXTURE ID of individual FACES in a w3d mesh.
#
# Why this exists: the CC's main mesh (C1UBCMDHQ, 653 tris) draws each surface with a per-face texture id
# array (0x49 inside a material pass, one u32 per triangle) and holds all 17 textures in that one mesh.
# Blanket texture renaming therefore repaints EVERY surface at once. To make the Command Center read as a
# chapel-khata compound we must paint specific surfaces: the dome gets a cupola, the door surround gets a
# tryzub, the low wall gets a vyshyvanka frieze, etc.
#
# This tool reads the 0x20 TRIANGLES + 0x02 VERTICES and, for the chosen mesh, rewrites the 4-byte entries
# of the per-face texture-id array for faces matching a geometric selector. The texture-id array length
# does not change, so no chunk sizes move.
#
# Selector (all optional, ANDed):
#   -ZMin/-ZMax        face centroid world Z within [min,max]
#   -YMin/-YMax        face centroid world Y within [min,max]
#   -XMin/-XMax        face centroid world X within [min,max]
#   -MaxFaces          hard cap on how many faces to change (safety)
#   -FaceListFile      explicit comma-separated face indices to change
#   -NewTexId          the texture id to write
#   -PrintOnly         report what would change, write nothing
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$Dst,
  [string]$MeshName = '',
  [double]$ZMin = -1e9, [double]$ZMax = 1e9,
  [double]$YMin = -1e9, [double]$YMax = 1e9,
  [double]$XMin = -1e9, [double]$XMax = 1e9,
  [int]$RequireCurrentTexId = -1,
  [int]$MaxFaces = 100000,
  [string]$FaceListFile = '',
  [int]$NewTexId = 0,
  [switch]$OutwardOnly,
  [double]$MinVerticality = 0.0,
  [switch]$PrintOnly
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Src)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function W32([byte[]]$d, [int]$o, [int]$v) {
  $d[$o] = [byte]($v -band 0xFF); $d[$o + 1] = [byte](($v -shr 8) -band 0xFF)
  $d[$o + 2] = [byte](($v -shr 16) -band 0xFF); $d[$o + 3] = [byte](($v -shr 24) -band 0xFF)
}
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$explicit = $null
if ($FaceListFile) {
  $explicit = @{}
  foreach ($tok in ((Get-Content $FaceListFile -Raw) -split '[,\s]+')) {
    if ($tok -match '^\d+$') { $explicit[[int]$tok] = 1 }
  }
}

$script:changed = 0
$script:matched = 0
$script:report = New-Object System.Collections.Generic.List[string]

$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0 -and ($raw -band 0x80000000)) {
    # ---- first pass over the mesh: name, vertices and triangles
    $name = ''; $tris = 0
    $vx = New-Object System.Collections.Generic.List[object]
    $tA = New-Object System.Collections.Generic.List[int]
    $tB = New-Object System.Collections.Generic.List[int]
    $tC = New-Object System.Collections.Generic.List[int]
    $texIdArrays = New-Object System.Collections.Generic.List[object]   # @{ DataOffset; Count }
    $p = $data
    while ($p + 8 -le $cend) {
      $c2 = U32 $b $p; $r2 = U32 $b ($p + 4); $s2 = $r2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $s2
      if ($e2 -gt $cend) { break }
      if ($c2 -eq 0x1F -and $s2 -ge 108) { $name = StrA $b ($d2 + 8) 16; $tris = U32 $b ($d2 + 40) }
      elseif ($c2 -eq 0x02) {
        $nv = [int]($s2 / 12)
        for ($i = 0; $i -lt $nv; $i++) { $o = $d2 + $i * 12; $vx.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) }) }
      }
      elseif ($c2 -eq 0x20) {
        $nt = [int]($s2 / 32)
        for ($i = 0; $i -lt $nt; $i++) { $o = $d2 + $i * 32; $tA.Add((U32 $b $o)); $tB.Add((U32 $b ($o + 4))); $tC.Add((U32 $b ($o + 8))) }
      }
      elseif ($c2 -eq 0x38) {
        # material pass: find 0x48 TEXTURE_STAGE -> 0x49 TEXTURE_IDS
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF
          $d3 = $q + 8; $e3 = $d3 + $s3
          if ($e3 -gt $e2) { break }
          if ($c3 -eq 0x48) {
            $r = $d3
            while ($r + 8 -le $e3) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF
              $d4 = $r + 8
              if (($d4 + $s4) -gt $e3) { break }
              if ($c4 -eq 0x49 -and $s4 -gt 4) { $texIdArrays.Add([pscustomobject]@{ Off = $d4; Count = [int]($s4 / 4) }) }
              $r = $d4 + $s4
            }
          }
          $q = $e3
        }
      }
      $p = $e2
    }
    if ($MeshName -and $name.ToUpper() -ne $MeshName.ToUpper()) { $pos = $cend; continue }
    if ($texIdArrays.Count -eq 0) { $pos = $cend; continue }
    if ($tA.Count -eq 0) { $pos = $cend; continue }

    foreach ($arr in $texIdArrays) {
      for ($f = 0; $f -lt $arr.Count; $f++) {
        if ($f -ge $tA.Count) { break }
        $ia = $tA[$f]; $ib = $tB[$f]; $ic = $tC[$f]
        if ($ia -ge $vx.Count -or $ib -ge $vx.Count -or $ic -ge $vx.Count) { continue }
        $cx = ($vx[$ia].X + $vx[$ib].X + $vx[$ic].X) / 3.0
        $cy = ($vx[$ia].Y + $vx[$ib].Y + $vx[$ic].Y) / 3.0
        $cz = ($vx[$ia].Z + $vx[$ib].Z + $vx[$ic].Z) / 3.0
        if ($cz -lt $ZMin -or $cz -gt $ZMax) { continue }
        if ($cy -lt $YMin -or $cy -gt $YMax) { continue }
        if ($cx -lt $XMin -or $cx -gt $XMax) { continue }
        # geometric normal (double-sided, so use the absolute Z component for "verticality")
        $ux = $vx[$ib].X - $vx[$ia].X; $uy = $vx[$ib].Y - $vx[$ia].Y; $uz = $vx[$ib].Z - $vx[$ia].Z
        $wx = $vx[$ic].X - $vx[$ia].X; $wy = $vx[$ic].Y - $vx[$ia].Y; $wz = $vx[$ic].Z - $vx[$ia].Z
        $nx = $uy * $wz - $uz * $wy
        $ny = $uz * $wx - $ux * $wz
        $nz = $ux * $wy - $uy * $wx
        $len = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
        if ($len -gt 1e-9) { $nx = $nx / $len; $ny = $ny / $len; $nz = $nz / $len }
        # vertical faces: |nz| small. roofs/floors: |nz| near 1.
        if ($MinVerticality -gt 0) {
          if ([Math]::Abs($nz) -gt (1.0 - $MinVerticality)) { continue }
        }
        if ($OutwardOnly) {
          # outward = horizontal normal pointing away from the building's vertical axis
          $rad = [Math]::Sqrt($cx * $cx + $cy * $cy)
          if ($rad -gt 1.0) {
            $ox = $cx / $rad; $oy = $cy / $rad
            if (($nx * $ox + $ny * $oy) -lt 0.35) { continue }
          }
        }
        $cur = U32 $b ($arr.Off + $f * 4)
        if ($RequireCurrentTexId -ge 0 -and $cur -ne $RequireCurrentTexId) { continue }
        if ($null -ne $explicit -and -not $explicit.ContainsKey($f)) { continue }
        if ($script:changed -ge $MaxFaces) { continue }
        $script:report.Add(('  face {0,4} centroid ({1,7:N1},{2,7:N1},{3,6:N1})  texid {4} -> {5}' -f $f, $cx, $cy, $cz, $cur, $NewTexId))
        if (-not $PrintOnly) { W32 $b ($arr.Off + $f * 4) $NewTexId }
        $script:changed++
      }
    }
    $script:matched++
  }
  $pos = $cend
}

if ($PrintOnly) {
  $script:report | Select-Object -First 60
  ''
  "WOULD change $($script:changed) face texture ids in $($script:matched) mesh(es)  (dry run, nothing written)"
} else {
  [System.IO.File]::WriteAllBytes($Dst, $b)
  "changed $($script:changed) face texture ids in $($script:matched) mesh(es)  -> $Dst"
}
