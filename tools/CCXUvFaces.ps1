# CCXUvFaces.ps1 - per-face UV rects for one texture id, to detect atlas vs continuous mapping.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$MeshName = '',
  [int]$TexId = 0,
  [int]$MaxFaces = 40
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
    "MESH [$name] texid=$TexId  ($(if ($TexId -lt $texs.Count) { $texs[$TexId] } else { '?' }))"
    $shown = 0
    for ($i = 0; $i -lt $triA.Count -and $shown -lt $MaxFaces; $i++) {
      $tid = 0
      if ($null -ne $faceTex -and $i -lt $faceTex.Count) { $tid = $faceTex[$i] }
      if ($tid -ne $TexId) { continue }
      $ids = @($triA[$i], $triB[$i], $triC[$i])
      $sb = ''
      $zs = @()
      foreach ($ix in $ids) {
        $sb += ('({0:N3},{1:N3}) ' -f $uv[$ix][0], $uv[$ix][1])
        $zs += ('z={0:N1}' -f $vx[$ix].Z)
      }
      '  f{0,4}  uv {1} {2}' -f $i, $sb, ($zs -join ' ')
      $shown++
    }
    ''
  }
  $pos = $cend
}
