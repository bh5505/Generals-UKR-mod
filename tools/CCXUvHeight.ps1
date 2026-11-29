# CCXUvHeight.ps1 - rasterise one texture id's faces into UV space and print, per UV cell,
# the mean world Z (and mean radius) of the surface that lands there.
# This is how I "see" which part of a texture paints which part of the building without images.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$MeshName = '',
  [int]$TexId = 0,
  [int]$N = 16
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
    $name = ''
    $texs = New-Object System.Collections.Generic.List[string]
    $vx = New-Object System.Collections.Generic.List[object]
    $triA = New-Object System.Collections.Generic.List[int]
    $triB = New-Object System.Collections.Generic.List[int]
    $triC = New-Object System.Collections.Generic.List[int]
    $faceTex = $null; $uv = $null
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p; $raw2 = U32 $b ($p + 4); $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) { $name = StrA $b ($d2 + 8) 16 }
      elseif ($cid2 -eq 0x02) { $nv = [int]($size2 / 12); for ($i = 0; $i -lt $nv; $i++) { $o = $d2 + $i * 12; $vx.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) }) } }
      elseif ($cid2 -eq 0x20) { $nt = [int]($size2 / 32); for ($i = 0; $i -lt $nt; $i++) { $o = $d2 + $i * 32; $triA.Add((U32 $b $o)); $triB.Add((U32 $b ($o + 4))); $triC.Add((U32 $b ($o + 8))) } }
      elseif ($cid2 -eq 0x30) {
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x31) { $r = $d3; while ($r + 8 -le ($d3 + $s3)) { $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8; if (($d4 + $s4) -gt ($d3 + $s3)) { break }; if ($c4 -eq 0x32) { $texs.Add((StrA $b $d4 $s4)) }; $r = $d4 + $s4 } }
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
              if ($c4 -eq 0x49 -and $s4 -gt 4) { $n4 = [int]($s4 / 4); $faceTex = New-Object 'int[]' $n4; for ($k = 0; $k -lt $n4; $k++) { $faceTex[$k] = U32 $b ($d4 + $k * 4) } }
              elseif ($c4 -eq 0x4A) { $nuv = [int]($s4 / 8); $uv = New-Object 'float[][]' $nuv; for ($k = 0; $k -lt $nuv; $k++) { $uv[$k] = @((F32 $b ($d4 + $k * 8)), (F32 $b ($d4 + $k * 8 + 4))) } }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      $p = $e2
    }
    if ($MeshName -and $name.ToUpper() -ne $MeshName.ToUpper()) { $pos = $cend; continue }
    if ($null -eq $uv) { $pos = $cend; continue }

    # rasterise into an N x N grid over the texture's own uv bbox (use full 0..1 so we see the whole map)
    $sumZ = New-Object 'double[]' ($N * $N)
    $cnt = New-Object 'int[]' ($N * $N)
    $sumR = New-Object 'double[]' ($N * $N)
    $maxZ = New-Object 'double[]' ($N * $N)
    $minZ = New-Object 'double[]' ($N * $N)
    for ($i = 0; $i -lt $cnt.Length; $i++) { $maxZ[$i] = -1e9; $minZ[$i] = 1e9 }

    for ($f = 0; $f -lt $triA.Count; $f++) {
      $tid = 0
      if ($null -ne $faceTex -and $f -lt $faceTex.Count) { $tid = $faceTex[$f] }
      if ($tid -ne $TexId) { continue }
      $ia = $triA[$f]; $ib = $triB[$f]; $ic = $triC[$f]
      if ($ia -ge $uv.Count -or $ib -ge $uv.Count -or $ic -ge $uv.Count) { continue }
      $u0 = $uv[$ia][0]; $v0 = $uv[$ia][1]
      $u1 = $uv[$ib][0]; $v1 = $uv[$ib][1]
      $u2 = $uv[$ic][0]; $v2 = $uv[$ic][1]
      $z0 = $vx[$ia].Z; $z1 = $vx[$ib].Z; $z2 = $vx[$ic].Z
      $r0 = [Math]::Sqrt($vx[$ia].X * $vx[$ia].X + $vx[$ia].Y * $vx[$ia].Y)
      $r1 = [Math]::Sqrt($vx[$ib].X * $vx[$ib].X + $vx[$ib].Y * $vx[$ib].Y)
      $r2 = [Math]::Sqrt($vx[$ic].X * $vx[$ic].X + $vx[$ic].Y * $vx[$ic].Y)
      # only rasterise faces whose uv stays inside 0..1 (others are tiled/clipped off-map)
      $den = ($v1 - $v2) * ($u0 - $u2) + ($u2 - $u1) * ($v0 - $v2)
      if ([Math]::Abs($den) -lt 1e-9) { continue }
      $umin = [Math]::Min($u0, [Math]::Min($u1, $u2)); $umax = [Math]::Max($u0, [Math]::Max($u1, $u2))
      $vmin = [Math]::Min($v0, [Math]::Min($v1, $v2)); $vmax = [Math]::Max($v0, [Math]::Max($v1, $v2))
      $c0 = [int][Math]::Floor($umin * $N); if ($c0 -lt 0) { $c0 = 0 }
      $c1 = [int][Math]::Ceiling($umax * $N); if ($c1 -gt $N) { $c1 = $N }
      $r0i = [int][Math]::Floor($vmin * $N); if ($r0i -lt 0) { $r0i = 0 }
      $r1i = [int][Math]::Ceiling($vmax * $N); if ($r1i -gt $N) { $r1i = $N }
      for ($cy = $r0i; $cy -lt $r1i; $cy++) {
        for ($cx = $c0; $cx -lt $c1; $cx++) {
          $su = ($cx + 0.5) / $N; $sv = ($cy + 0.5) / $N
          $l0 = (($v1 - $v2) * ($su - $u2) + ($u2 - $u1) * ($sv - $v2)) / $den
          $l1 = (($v2 - $v0) * ($su - $u2) + ($u0 - $u2) * ($sv - $v2)) / $den
          $l2 = 1.0 - $l0 - $l1
          if ($l0 -lt -0.02 -or $l1 -lt -0.02 -or $l2 -lt -0.02) { continue }
          $z = $l0 * $z0 + $l1 * $z1 + $l2 * $z2
          $rr = $l0 * $r0 + $l1 * $r1 + $l2 * $r2
          $idx = $cy * $N + $cx
          $sumZ[$idx] += $z; $cnt[$idx]++; $sumR[$idx] += $rr
          if ($z -gt $maxZ[$idx]) { $maxZ[$idx] = $z }
          if ($z -lt $minZ[$idx]) { $minZ[$idx] = $z }
        }
      }
    }

    $tn = if ($TexId -lt $texs.Count) { $texs[$TexId] } else { '?' }
    "MESH [$name] texid=$TexId ($tn)  UV-height grid ${N}x${N}  (rows = v max->min i.e. image top->bottom)"
    '      ' + (0..($N - 1) | ForEach-Object { '{0,5}' -f $_ }) -join ''
    for ($cy = $N - 1; $cy -ge 0; $cy--) {
      $line = ''
      for ($cx = 0; $cx -lt $N; $cx++) {
        $idx = $cy * $N + $cx
        if ($cnt[$idx] -eq 0) { $line += '    .' } else { $line += ('{0,5:N0}' -f ($sumZ[$idx] / $cnt[$idx])) }
      }
      'v{0,4:N2} {1}' -f (($cy + 0.5) / $N), $line
    }
    ''
    '  cell detail (meanZ | minZ..maxZ | meanRadius | hits) for non-empty cells:'
    for ($cy = $N - 1; $cy -ge 0; $cy--) {
      for ($cx = 0; $cx -lt $N; $cx++) {
        $idx = $cy * $N + $cx
        if ($cnt[$idx] -eq 0) { continue }
        '    u{0:N2} v{1:N2}  z={2,6:N1} [{3,6:N1}..{4,6:N1}]  r={5,5:N1}  n={6}' -f `
          (($cx + 0.5) / $N), (($cy + 0.5) / $N), ($sumZ[$idx] / $cnt[$idx]), $minZ[$idx], $maxZ[$idx], ($sumR[$idx] / $cnt[$idx]), $cnt[$idx]
      }
    }
    ''
  }
  $pos = $cend
}
