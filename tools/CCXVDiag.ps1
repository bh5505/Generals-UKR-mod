# CCXVDiag.ps1 - settle which py formula matches the engine, using the 8-band synthetic texture.
# For a set of faces on one slot, print each corner's world Z and BOTH candidate samples
# (A: py = v*(H-1)  "v=0 is image top"   B: py = (1-v)*(H-1)  "v=0 is image bottom").
# The correct formula is the one where world Z increases monotonically with the band index
# RED(0) ORANGE(1) YELLOW(2) GREEN(3) CYAN(4) BLUE(5) PURPLE(6) WHITE(7).
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$TexDir,
  [string]$MeshName = '',
  [int]$TexId = 0,
  [int]$MaxFaces = 24
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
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
    $tA = New-Object System.Collections.Generic.List[int]
    $tB = New-Object System.Collections.Generic.List[int]
    $tC = New-Object System.Collections.Generic.List[int]
    $faceTex = $null; $uv = $null
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p; $raw2 = U32 $b ($p + 4); $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) { $name = StrA $b ($d2 + 8) 16 }
      elseif ($cid2 -eq 0x02) { $nv = [int]($size2 / 12); for ($i = 0; $i -lt $nv; $i++) { $o = $d2 + $i * 12; $vx.Add([pscustomobject]@{ X = (F32 $b $o); Y = (F32 $b ($o + 4)); Z = (F32 $b ($o + 8)) }) } }
      elseif ($cid2 -eq 0x20) { $nt = [int]($size2 / 32); for ($i = 0; $i -lt $nt; $i++) { $o = $d2 + $i * 32; $tA.Add((U32 $b $o)); $tB.Add((U32 $b ($o + 4))); $tC.Add((U32 $b ($o + 8))) } }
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

    $tex = ReadTga (Join-Path $TexDir $texs[$TexId])
    $W = $tex.W; $H = $tex.H; $P = $tex.Px
    $bandNames = @('RED', 'ORANGE', 'YELLOW', 'GREEN', 'CYAN', 'BLUE', 'PURPLE', 'WHITE')

    # for each candidate formula, accumulate (z -> band index) and report correlation
    $rows = @()
    $shown = 0
    for ($f = 0; $f -lt $tA.Count -and $shown -lt $MaxFaces; $f++) {
      $ft = -1
      if ($null -ne $faceTex -and $f -lt $faceTex.Count) { $ft = $faceTex[$f] }
      if ($null -ne $faceTex -and $ft -ne $TexId) { continue }
      foreach ($ix in @($tA[$f], $tB[$f], $tC[$f])) {
        if ($ix -ge $uv.Count) { continue }
        $u = $uv[$ix][0]; $v = $uv[$ix][1]
        $uu = $u - [Math]::Floor($u); $vv = $v - [Math]::Floor($v)
        $pxc = [int]($uu * ($W - 1))
        $pyA = [int]($vv * ($H - 1))
        $pyB = [int]((1.0 - $vv) * ($H - 1))
        $cA = $P[$pyA * $W + $pxc]; $cB = $P[$pyB * $W + $pxc]
        $rows += [pscustomobject]@{
          F = $f; Z = $vx[$ix].Z; V = $vv
          BA = [int]($pyA / ($H / 8)); BB = [int]($pyB / ($H / 8))
          HA = ('{0:X2}{1:X2}{2:X2}' -f (($cA -shr 16) -band 0xFF), (($cA -shr 8) -band 0xFF), ($cA -band 0xFF))
          HB = ('{0:X2}{1:X2}{2:X2}' -f (($cB -shr 16) -band 0xFF), (($cB -shr 8) -band 0xFF), ($cB -band 0xFF))
        }
      }
      $shown++
    }
    "MESH [$name] texid=$TexId ($($texs[$TexId]))  sampled $($rows.Count) corners of $shown faces"
    '   face      Z      v   A:band A:hex    B:band B:hex'
    foreach ($r in $rows) {
      $nmA = '?'
      if ($r.BA -ge 0 -and $r.BA -lt 8) { $nmA = $bandNames[$r.BA] }
      '   f{0,4} {1,7:N2} {2,6:N3}   {3,2} {4,-8}   {5,2} {6,-8} {7}' -f $r.F, $r.Z, $r.V, $r.BA, $r.HA, $r.BB, $r.HB, $nmA
    }
    # correlation: which formula gives band index rising with Z?
    $n = $rows.Count
    if ($n -gt 3) {
      $sz = 0.0; $sa = 0.0; $sb2 = 0.0; $sza = 0.0; $szb = 0.0; $saa = 0.0; $sbb = 0.0; $szz = 0.0
      foreach ($r in $rows) {
        $sz += $r.Z; $sa += $r.BA; $sb2 += $r.BB
        $sza += $r.Z * $r.BA; $szb += $r.Z * $r.BB
        $saa += $r.BA * $r.BA; $sbb += $r.BB * $r.BB; $szz += $r.Z * $r.Z
      }
      $numA = $n * $sza - $sz * $sa; $denA = [Math]::Sqrt(($n * $szz - $sz * $sz) * ($n * $saa - $sa * $sa))
      $numB = $n * $szb - $sz * $sb2; $denB = [Math]::Sqrt(($n * $szz - $sz * $sz) * ($n * $sbb - $sb2 * $sb2))
      $rA = if ($denA -gt 0) { $numA / $denA } else { 0 }
      $rB = if ($denB -gt 0) { $numB / $denB } else { 0 }
      ''
      '   correlation of band-index with world Z:   A py=v*(H-1):  {0,7:N3}      B py=(1-v)*(H-1):  {1,7:N3}' -f $rA, $rB
      '   => the formula with |r| closer to 1 (and positive) is the engine behaviour'
    }
    ''
  }
  $pos = $cend
}
