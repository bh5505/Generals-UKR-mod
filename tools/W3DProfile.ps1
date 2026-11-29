# W3DProfile.ps1 - silhouette profile of the first mesh in a w3d: radius vs height buckets.
# Helps decide what a donor mesh actually looks like before merging it.
param([Parameter(Mandatory=$true)][string]$Path, [int]$MeshIndex = 1, [int]$Buckets = 12)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$mi = 0
$verts = $null; $vcount = 0; $nm = ''; $hMinZ = 0; $hMaxZ = 0
function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
      $script:mi++
      if ($script:mi -eq $MeshIndex) {
        $q = $data
        while ($q + 8 -le ($data + $size)) {
          $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
          if ($c2 -eq 0x1F) { $script:nm = (Str $b ($d2+8) 16) + '/' + (Str $b ($d2+24) 16)
            $script:hMinZ = F32 $b ($d2+84); $script:hMaxZ = F32 $b ($d2+96) }
          if ($c2 -eq 0x02) { $script:verts = $d2; $script:vcount = [int]($s2/12) }
          $q = $d2 + $s2
        }
        return
      }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
Walk 0 $b.Length
"mesh [$nm] verts=$vcount  Z span $hMinZ .. $hMaxZ"
if (-not $verts) { return }
$zMin = 9e9; $zMax = -9e9
$xMin = 9e9; $xMax = -9e9; $yMin = 9e9; $yMax = -9e9
for ($i=0; $i -lt $vcount; $i++) {
  $x = F32 $b ($verts + $i*12); $y = F32 $b ($verts + $i*12 + 4); $z = F32 $b ($verts + $i*12 + 8)
  if ($z -lt $zMin){$zMin=$z}; if ($z -gt $zMax){$zMax=$z}
  if ($x -lt $xMin){$xMin=$x}; if ($x -gt $xMax){$xMax=$x}
  if ($y -lt $yMin){$yMin=$y}; if ($y -gt $yMax){$yMax=$y}
}
# measure radius about the mesh's OWN centre, not the world origin, so an offset model
# (placed beside a building) still reports a meaningful silhouette
$cx = ($xMin + $xMax) / 2.0; $cy = ($yMin + $yMax) / 2.0
"centre (X,Y) = ($([math]::Round($cx,2)), $([math]::Round($cy,2)))"
$span = $zMax - $zMin
if ($span -le 0) { 'degenerate'; return }
$rMax = New-Object 'double[]' $Buckets
$rMin = New-Object 'double[]' $Buckets
for ($k=0; $k -lt $Buckets; $k++) { $rMax[$k] = 0; $rMin[$k] = 9e9 }
for ($i=0; $i -lt $vcount; $i++) {
  $x = F32 $b ($verts + $i*12); $y = F32 $b ($verts + $i*12 + 4); $z = F32 $b ($verts + $i*12 + 8)
  $dx = $x - $cx; $dy = $y - $cy
  $r = [Math]::Sqrt($dx*$dx + $dy*$dy)
  $k = [int](($z - $zMin) / $span * ($Buckets - 1) + 0.5)
  if ($k -lt 0) { $k = 0 }; if ($k -ge $Buckets) { $k = $Buckets - 1 }
  if ($r -gt $rMax[$k]) { $rMax[$k] = $r }
  if ($r -lt $rMin[$k]) { $rMin[$k] = $r }
}
'z-band   rMin    rMax   bar'
$maxR = 1.0
for ($k=0; $k -lt $Buckets; $k++) { if ($rMax[$k] -gt $maxR) { $maxR = $rMax[$k] } }
for ($k=0; $k -lt $Buckets; $k++) {
  $z = $zMin + $span * $k / ($Buckets - 1)
  $barLen = [int]([Math]::Min(50.0, $rMax[$k] * 50.0 / $maxR))
  $bar = -join (1..$barLen | ForEach-Object { '#' })
  $rmn = $rMin[$k]
  if ($rmn -gt 1e8) { $rmn = 0.0 }
  '{0,7:0.0}  {1,6:0.0}  {2,6:0.0}  {3}' -f $z, $rmn, $rMax[$k], $bar
}
