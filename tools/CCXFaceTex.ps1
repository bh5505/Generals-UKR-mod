# CCXFaceTex.ps1 - for the big combined mesh, group FACES by their per-face texture id and report
# the bounding box + z-band histogram of each group. This tells us which texture paints which part
# of the building (e.g. does UKR_UBDome.tga really only cover the dome?).
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$MeshName = '',
  [int]$Bands = 12
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0 -and ($raw -band 0x80000000)) {
    $name = ''; $tris = 0
    $texs = New-Object System.Collections.Generic.List[string]
    $vx = New-Object System.Collections.Generic.List[object]
    $triA = New-Object System.Collections.Generic.List[int]
    $triB = New-Object System.Collections.Generic.List[int]
    $triC = New-Object System.Collections.Generic.List[int]
    $faceTex = $null
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p; $raw2 = U32 $b ($p + 4); $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) { $name = StrA $b ($d2 + 8) 16; $tris = U32 $b ($d2 + 40) }
      elseif ($cid2 -eq 0x02) {
        $nv = [int]($size2 / 12)
        for ($i = 0; $i -lt $nv; $i++) { $o = $d2 + $i * 12; $vx.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) }) }
      }
      elseif ($cid2 -eq 0x20) {
        $nt = [int]($size2 / 32)
        for ($i = 0; $i -lt $nt; $i++) {
          $o = $d2 + $i * 32
          $triA.Add((U32 $b $o)); $triB.Add((U32 $b ($o + 4))); $triC.Add((U32 $b ($o + 8)))
        }
      }
      elseif ($cid2 -eq 0x30) {
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x31) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x32) { $texs.Add((StrA $b $d4 $s4)) }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      elseif ($cid2 -eq 0x38) {
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x48) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x49 -and $s4 -gt 4) {
                $n4 = [int]($s4 / 4)
                $faceTex = New-Object 'int[]' $n4
                for ($k = 0; $k -lt $n4; $k++) { $faceTex[$k] = U32 $b ($d4 + $k * 4) }
              }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      $p = $e2
    }
    if ($MeshName -and $name.ToUpper() -ne $MeshName.ToUpper()) { $pos = $cend; continue }

    "MESH [$name] tris=$tris verts=$($vx.Count) faceTexEntries=$($faceTex.Count)"
    $groups = @{}
    for ($i = 0; $i -lt $triA.Count; $i++) {
      $tid = 0
      if ($null -ne $faceTex -and $i -lt $faceTex.Count) { $tid = $faceTex[$i] }
      if (-not $groups.ContainsKey($tid)) { $groups[$tid] = New-Object System.Collections.Generic.List[int] }
      $groups[$tid].Add($i)
    }
    $gzmin = 1e9; $gzmax = -1e9
    foreach ($v in $vx) { if ($v.Z -lt $gzmin) { $gzmin = $v.Z }; if ($v.Z -gt $gzmax) { $gzmax = $v.Z } }
    $bandH = ($gzmax - $gzmin) / $Bands
    if ($bandH -le 0) { $bandH = 1 }
    ''
    'z range of mesh: {0:N1} .. {1:N1}  (band height {2:N1})' -f $gzmin, $gzmax, $bandH
    foreach ($k in ($groups.Keys | Sort-Object)) {
      $fl = $groups[$k]
      $tn = if ($k -lt $texs.Count) { $texs[$k] } else { '?' }
      $minx = 1e9; $maxx = -1e9; $miny = 1e9; $maxy = -1e9; $minz = 1e9; $maxz = -1e9
      $hist = New-Object 'int[]' $Bands
      foreach ($f in $fl) {
        $vs = @($vx[$triA[$f]], $vx[$triB[$f]], $vx[$triC[$f]])
        $cz = 0.0
        foreach ($v in $vs) {
          if ($v.X -lt $minx) { $minx = $v.X }; if ($v.X -gt $maxx) { $maxx = $v.X }
          if ($v.Y -lt $miny) { $miny = $v.Y }; if ($v.Y -gt $maxy) { $maxy = $v.Y }
          if ($v.Z -lt $minz) { $minz = $v.Z }; if ($v.Z -gt $maxz) { $maxz = $v.Z }
          $cz += $v.Z
        }
        $cz = $cz / 3.0
        $bi = [int](($cz - $gzmin) / $bandH)
        if ($bi -ge $Bands) { $bi = $Bands - 1 }; if ($bi -lt 0) { $bi = 0 }
        $hist[$bi]++
      }
      'texid {0,2} {1,-22} faces={2,4} X[{3,7:N1},{4,7:N1}] Y[{5,7:N1},{6,7:N1}] Z[{7,6:N1},{8,6:N1}]' -f `
        $k, $tn, $fl.Count, $minx, $maxx, $miny, $maxy, $minz, $maxz
      $bar = ''
      for ($i = 0; $i -lt $Bands; $i++) { $bar += ('{0,4}' -f $hist[$i]) }
      '        z-hist: {0}' -f $bar
    }
    ''
  }
  $pos = $cend
}
