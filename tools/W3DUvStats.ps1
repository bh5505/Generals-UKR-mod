# W3DUvStats.ps1 - for the first mesh in a w3d: UV extents + correlation of U/V with vertex XYZ.
# Tells you whether V runs with height (so a vertical band texture reads correctly).
param([Parameter(Mandatory=$true)][string]$Path, [int]$MeshIndex = 1)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$mi = 0
function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
      $script:mi++
      if ($script:mi -eq $MeshIndex) { Analyse $data ($data + $size); return }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}

function Analyse([int]$s, [int]$e) {
  $verts = $null; $uvs = $null; $nm = ''
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x1F) { $nm = (Str $b ($data + 8) 16) + '.' + (Str $b ($data + 24) 16) }
    elseif ($cid -eq 0x02) { $verts = $data; $vcount = [int]($size / 12) }
    elseif ($cid -eq 0x4A) { if (-not $uvs) { $uvs = $data; $uvcount = [int]($size / 8) } }
    if ($raw -band 0x80000000) { 
      # recurse one level for MATERIAL_PASS/TEXTURE_STAGE
      $q = $data
      while ($q + 8 -le ($data + $size)) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
        if ($s2 -le 0 -or ($d2 + $s2) -gt ($data + $size)) { break }
        if ($c2 -eq 0x4A -and -not $uvs) { $uvs = $d2; $uvcount = [int]($s2 / 8) }
        if ($r2 -band 0x80000000) {
          $q2 = $d2
          while ($q2 + 8 -le ($d2 + $s2)) {
            $c3 = U32 $b $q2; $r3 = U32 $b ($q2 + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q2 + 8
            if ($s3 -le 0 -or ($d3 + $s3) -gt ($d2 + $s2)) { break }
            if ($c3 -eq 0x4A -and -not $uvs) { $uvs = $d3; $uvcount = [int]($s3 / 8) }
            $q2 = $d3 + $s3
          }
        }
        $q = $d2 + $s2
      }
    }
    $p = $data + $size
  }
  "mesh=[$nm] verts=$vcount uvs=$uvcount"
  if (-not $uvs) { 'no UV chunk found'; return }
  $uMin = 9e9; $uMax = -9e9; $vMin = 9e9; $vMax = -9e9
  for ($i = 0; $i -lt $uvcount; $i++) {
    $u = F32 $b ($uvs + $i*8); $v = F32 $b ($uvs + $i*8 + 4)
    if ($u -lt $uMin) { $uMin = $u }; if ($u -gt $uMax) { $uMax = $u }
    if ($v -lt $vMin) { $vMin = $v }; if ($v -gt $vMax) { $vMax = $v }
  }
  'UV extents: U [{0:0.###} .. {1:0.###}]   V [{2:0.###} .. {3:0.###}]' -f $uMin, $uMax, $vMin, $vMax
  # correlations
  $n = [Math]::Min($vcount, $uvcount)
  $sx = 0.0; $sy = 0.0; $sz = 0.0
  for ($i = 0; $i -lt $n; $i++) { $sx += (F32 $b ($verts + $i*12)); $sy += (F32 $b ($verts + $i*12 + 4)); $sz += (F32 $b ($verts + $i*12 + 8)) }
  $mx = $sx/$n; $my = $sy/$n; $mz = $sz/$n
  function Corr($arr, $mean) {
    $num = 0.0; $da = 0.0; $db2 = 0.0
    for ($i = 0; $i -lt $n; $i++) {
      $a = $arr[$i] - $mean
      $num += $a * ($script:other[$i] - $script:otherMean)
      $da += $a*$a
    }
    $den = [Math]::Sqrt($da * $script:otherSS)
    if ($den -eq 0) { return 0 }
    return $num/$den
  }
  foreach ($axis in 0,1,2) {
    $a = New-Object 'double[]' $n
    for ($i = 0; $i -lt $n; $i++) { $a[$i] = (F32 $b ($verts + $i*12 + $axis*4)) }
    $am = 0.0; for ($i=0;$i -lt $n;$i++){ $am += $a[$i] }; $am = $am/$n
    $ss = 0.0; for ($i=0;$i -lt $n;$i++){ $ss += ($a[$i]-$am)*($a[$i]-$am) }
    $names = @('X','Y','Z')
    foreach ($t in 0,1) {
      $tarr = New-Object 'double[]' $n
      for ($i = 0; $i -lt $n; $i++) { $tarr[$i] = (F32 $b ($uvs + $i*8 + $t*4)) }
      $tm = 0.0; for ($i=0;$i -lt $n;$i++){ $tm += $tarr[$i] }; $tm = $tm/$n
      $tss = 0.0; for ($i=0;$i -lt $n;$i++){ $tss += ($tarr[$i]-$tm)*($tarr[$i]-$tm) }
      $num = 0.0; for ($i=0;$i -lt $n;$i++){ $num += ($a[$i]-$am)*($tarr[$i]-$tm) }
      $den = [Math]::Sqrt($ss*$tss)
      $c = if ($den -gt 0) { $num/$den } else { 0 }
      'corr({0}, {1}) = {2:0.000}' -f $names[$axis], $(if ($t -eq 0) {'U'} else {'V'}), $c
    }
  }
}
Walk 0 $b.Length
