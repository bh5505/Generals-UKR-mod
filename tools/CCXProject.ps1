# CCXProject.ps1 - PROOF tool: for one model + one texture slot, project the texture's pixels back onto
# the model's world Z, so we can see what colour lands at which height. This is how I verify that a
# painted band actually lands where I intended (I cannot look at screenshots).
#
# Method: for every face drawn with texture id T, sample the face at its uv centroid, and accumulate the
# TGA pixel colour into a z-band histogram (world z of that centroid).
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$TexDir,
  [string]$MeshName = '',
  [int]$Bands = 14,
  [switch]$AllSlots
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$texCache = @{}
function Describe([int]$r, [int]$g, [int]$b) {
  if ($r -lt 60 -and $g -lt 60 -and $b -lt 60) { return 'near-black' }
  $l = 0.299 * $r + 0.587 * $g + 0.114 * $b
  if ($b -gt ($r + 45) -and $b -gt 90) { return 'FLAG BLUE' }
  if ($r -gt 165 -and $g -gt 125 -and $b -lt 115 -and ($r - $b) -gt 70) { return 'gold/yellow' }
  if ($r -gt 150 -and $g -lt 110 -and $b -lt 110 -and ($r - $g) -gt 45) { return 'RED' }
  if ($l -gt 195) { return 'whitewash/white' }
  if ($r -gt $g -and $g -gt $b -and ($r - $b) -gt 18) { return 'warm wood/brown' }
  if ($l -gt 120) { return 'light grey/stone' }
  return 'mid grey'
}
function GetTex([string]$name) {
  if ($texCache.ContainsKey($name)) { return $texCache[$name] }
  $p = Join-Path $TexDir $name
  if (-not (Test-Path $p)) { $texCache[$name] = $null; return $null }
  $r = ReadTga $p
  $texCache[$name] = $r
  return $r
}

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

    $zmin = 1e9; $zmax = -1e9
    foreach ($v in $vx) { if ($v.Z -lt $zmin) { $zmin = $v.Z }; if ($v.Z -gt $zmax) { $zmax = $v.Z } }
    $bandH = ($zmax - $zmin) / $Bands
    if ($bandH -le 0) { $bandH = 1 }

    $slots = @()
    if ($AllSlots) { for ($i = 0; $i -lt $texs.Count; $i++) { $slots += $i } }
    foreach ($tid in $slots) {
      $tex = GetTex $texs[$tid]
      if ($null -eq $tex) { "MESH [$name] slot $tid $($texs[$tid]) - TEXTURE FILE MISSING"; continue }
      $sr = New-Object 'double[]' $Bands
      $sg = New-Object 'double[]' $Bands
      $sb = New-Object 'double[]' $Bands
      $sv = New-Object 'double[]' $Bands
      $cnt = New-Object 'int[]' $Bands
      for ($f = 0; $f -lt $triA.Count; $f++) {
        $ft = -1
        if ($null -ne $faceTex -and $f -lt $faceTex.Count) { $ft = $faceTex[$f] }
        if ($null -ne $faceTex -and $ft -ne $tid) { continue }
        $ia = $triA[$f]; $ib = $triB[$f]; $ic = $triC[$f]
        if ($ia -ge $uv.Count -or $ib -ge $uv.Count -or $ic -ge $uv.Count) { continue }
        # sample 3 points inside the face for a better average
        $barys = @(@(0.6, 0.2, 0.2), @(0.2, 0.6, 0.2), @(0.2, 0.2, 0.6))
        foreach ($bw in $barys) {
          $l0 = $bw[0]; $l1 = $bw[1]; $l2 = $bw[2]
          $u = $l0 * $uv[$ia][0] + $l1 * $uv[$ib][0] + $l2 * $uv[$ic][0]
          $vv = $l0 * $uv[$ia][1] + $l1 * $uv[$ib][1] + $l2 * $uv[$ic][1]
          $z = $l0 * $vx[$ia].Z + $l1 * $vx[$ib].Z + $l2 * $vx[$ic].Z
          # wrap uv into 0..1 (meshes tile)
          $uu = $u - [Math]::Floor($u)
          $vvv = $vv - [Math]::Floor($vv)
          $px = [int]($uu * ($tex.W - 1))
          # V DIRECTION -- settled two independent ways, both agree:
          #  (1) project convention (SKILL.md, verified 2026-11-26): our bottom-up TGA (desc 0x08) goes
          #      through textureloader.cpp L546 (XOR TGAIDF_YORIGIN) + TARGA.cpp L491 (YFlip) which cancel,
          #      so a texture authored the normal way renders upright -> image TOP = geometry top.
          #  (2) the shipped, user-verified art: ukr_utwallg.tga has its blue band at the IMAGE BOTTOM and
          #      the wall slot has v rising with world Z (corr +0.92). Blue-painted plinth at the wall base
          #      is the intended livery -> image bottom = low Z = low v.
          # Both say: v=0 samples the image BOTTOM row. ReadTga returns top-down Px => py = (1-v)*(H-1).
          $py = [int]((1.0 - $vvv) * ($tex.H - 1))
          if ($px -lt 0) { $px = 0 }; if ($px -ge $tex.W) { $px = $tex.W - 1 }
          if ($py -lt 0) { $py = 0 }; if ($py -ge $tex.H) { $py = $tex.H - 1 }
          $c = $tex.Px[$py * $tex.W + $px]
          $bi = [int](($z - $zmin) / $bandH)
          if ($bi -ge $Bands) { $bi = $Bands - 1 }; if ($bi -lt 0) { $bi = 0 }
          $sr[$bi] += ($c -shr 16) -band 0xFF
          $sg[$bi] += ($c -shr 8) -band 0xFF
          $sb[$bi] += $c -band 0xFF
          $sv[$bi] += $vvv
          $cnt[$bi]++
        }
      }
      "MESH [$name] slot $tid ($($texs[$tid]))  projected onto world Z  {0:N1}..{1:N1}" -f $zmin, $zmax
      '   z-band              n   meanV   meanRGB        #hex   reads as'
      for ($i = $Bands - 1; $i -ge 0; $i--) {
        if ($cnt[$i] -eq 0) { '   {0,6:N1}..{1,-6:N1} {2,4}      .     (no geometry)' -f ($zmin + $i * $bandH), ($zmin + ($i + 1) * $bandH), 0; continue }
        $r = [int]($sr[$i] / $cnt[$i]); $g = [int]($sg[$i] / $cnt[$i]); $bl = [int]($sb[$i] / $cnt[$i])
        $mv = $sv[$i] / $cnt[$i]
        '   {0,6:N1}..{1,-6:N1} {2,4}   {3,5:N2}   ({4,3},{5,3},{6,3})   #{7}  {8}' -f ($zmin + $i * $bandH), ($zmin + ($i + 1) * $bandH), $cnt[$i], $mv, $r, $g, $bl, ('{0:X2}{1:X2}{2:X2}' -f $r, $g, $bl), (Describe $r $g $bl)
      }
      ''
    }
  }
  $pos = $cend
}
