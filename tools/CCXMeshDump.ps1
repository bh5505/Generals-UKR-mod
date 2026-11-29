# CCXMeshDump.ps1 - per-mesh report for a w3d:
#   mesh name, tris/verts, bbox (from 0x02 VERTICES), texture names (recursive 0x32), per-pass
#   texture-id->name grouping, bound bone (from HLOD subs), and a vertical silhouette profile.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [switch]$Profile
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$script:subs = @{}
function Scan([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $bone = U32 $b $data
      $nm = StrA $b ($data + 4) 32
      $script:subs[$nm.ToUpper()] = $bone
    }
    elseif ($raw -band 0x80000000) { Scan $data ($data + $size) }
    $p = $data + $size
  }
}
Scan 0 $b.Length

$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos
  $raw = U32 $b ($pos + 4)
  $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8
  $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0 -and ($raw -band 0x80000000)) {
    $name = ''; $cont = ''; $tris = 0; $verts = 0
    $texs = New-Object System.Collections.Generic.List[string]
    $texChunkSizes = New-Object System.Collections.Generic.List[int]
    $passes = New-Object System.Collections.Generic.List[string]
    $vs = New-Object System.Collections.Generic.List[object]
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p
      $raw2 = U32 $b ($p + 4)
      $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8
      $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) {
        $name = StrA $b ($d2 + 8) 16
        $cont = StrA $b ($d2 + 24) 16
        $tris = U32 $b ($d2 + 40)
        $verts = U32 $b ($d2 + 44)
      }
      elseif ($cid2 -eq 0x02) {
        $nv = [int]($size2 / 12)
        for ($i = 0; $i -lt $nv; $i++) {
          $o = $d2 + $i * 12
          $vs.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) })
        }
      }
      elseif ($cid2 -eq 0x30) {
        # TEXTURES wrapper: children are 0x31 TEXTURE -> 0x32 TEXTURE_NAME
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x31) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x32) { $texs.Add((StrA $b $d4 $s4)); $texChunkSizes.Add($s4) }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      elseif ($cid2 -eq 0x38) {
        # MATERIAL_PASS: note texture id (0x49) if it differs from 0
        $q = $d2; $tid = $null
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x48) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x49 -and $s4 -eq 4) { $tid = U32 $b $d4 }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
        $passes.Add([string]$tid)
      }
      $p = $e2
    }
    $full = if ($cont) { $cont + '.' + $name } else { $name }
    $bone = if ($script:subs.ContainsKey($full.ToUpper())) { $script:subs[$full.ToUpper()] } else { '?' }
    $tlist = for ($i = 0; $i -lt $texs.Count; $i++) { ('{0}[slot{1}]' -f $texs[$i], $texChunkSizes[$i]) }
    $minx = 1e9; $maxx = -1e9; $miny = 1e9; $maxy = -1e9; $minz = 1e9; $maxz = -1e9
    foreach ($v in $vs) {
      if ($v.X -lt $minx) { $minx = $v.X }; if ($v.X -gt $maxx) { $maxx = $v.X }
      if ($v.Y -lt $miny) { $miny = $v.Y }; if ($v.Y -gt $maxy) { $maxy = $v.Y }
      if ($v.Z -lt $minz) { $minz = $v.Z }; if ($v.Z -gt $maxz) { $maxz = $v.Z }
    }
    ('{0,-20} tris={1,5} verts={2,6} bone={3,-3} X[{4,7:N1},{5,7:N1}] Y[{6,7:N1},{7,7:N1}] Z[{8,7:N1},{9,7:N1}] passes={10} tex={11}' -f `
        $name, $tris, $verts, $bone, $minx, $maxx, $miny, $maxy, $minz, $maxz, ($passes -join '/'), ($tlist -join ' '))
    if ($Profile -and $vs.Count -gt 0) {
      $bands = 10
      $h = $maxz - $minz
      if ($h -le 0.001) { $h = 1 }
      for ($k = $bands - 1; $k -ge 0; $k--) {
        $lo = $minz + $h * $k / $bands; $hi = $minz + $h * ($k + 1) / $bands
        $sub = @($vs | Where-Object { $_.Z -ge $lo -and $_.Z -le $hi })
        if ($sub.Count -eq 0) { '     z {0,7:N1}-{1,-7:N1}  (empty)' -f $lo, $hi; continue }
        $sx0 = ($sub | Measure-Object -Property X -Minimum).Minimum
        $sx1 = ($sub | Measure-Object -Property X -Maximum).Maximum
        $sy0 = ($sub | Measure-Object -Property Y -Minimum).Minimum
        $sy1 = ($sub | Measure-Object -Property Y -Maximum).Maximum
        '     z {0,7:N1}-{1,-7:N1}  n={2,4} X[{3,7:N1},{4,7:N1}] Y[{5,7:N1},{6,7:N1}]' -f $lo, $hi, $sub.Count, $sx0, $sx1, $sy0, $sy1
      }
    }
  }
  $pos = $cend
}
