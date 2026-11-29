# HoleBuild.ps1 - build UKR hole door models from base UBHole_A1/_A1D sources.
# Pipeline: W3DPatch (identity + mesh tag + sub de-dot) -> W3DRebuild (texture remap) -> verify.
# Outputs: mod\uk\Art\W3D\UKRHole_A1.w3d, UKRHole_A1D.w3d
param(
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Tools   = 'C:\Users\libby\Default Project\tools'
)
$ErrorActionPreference = 'Stop'
$fail = 0
$srcDir = Join-Path $WorkDir 'w3dhole\Art\W3D'
$p1Dir  = Join-Path $WorkDir 'ukw3d\hole_p1'
New-Item -ItemType Directory -Force $p1Dir | Out-Null

# ---- maps ----
$tab = [string][char]9
$meshMap = Join-Path $WorkDir 'ukw3d\holemesh.tsv'
$meshRows = New-Object System.Collections.Generic.List[string]
foreach ($pair in @(
  'MESH01,H1MESH01',
  'MESH02,H1MESH02',
  'ARC01,H1ARC01',
  'ARC02,H1ARC02',
  'HOUSECOLOR01,H1HOUSECOLOR01',
  'HOUSECOLOR02,H1HOUSECOLOR02')) {
  $kv = $pair -split ','
  $meshRows.Add($kv[0] + $tab + $kv[1])
}
[System.IO.File]::WriteAllLines($meshMap, $meshRows, (New-Object System.Text.UTF8Encoding($false)))
$texMap = Join-Path $WorkDir 'ukw3d\holetex.tsv'
$texRows = New-Object System.Collections.Generic.List[string]
foreach ($pair in @(
  'UBUndTunn.tga,ukr_undtunn.tga',
  'UBUndTunn_D.tga,ukr_undtunn_d.tga',
  'Housecolor Khan_d.tga,ukr_houseband.tga')) {
  $kv = $pair -split ','
  $texRows.Add($kv[0] + $tab + $kv[1])
}
[System.IO.File]::WriteAllLines($texMap, $texRows, (New-Object System.Text.UTF8Encoding($false)))

# ---- build ----
$specs = @(
  @('UBHole_A1.W3D',  'UBHOLE_A1',  'UKRHole_A1',  'UKRHOLE_A1'),
  @('UBHole_A1D.W3D', 'UBHOLE_A1D', 'UKRHole_A1D', 'UKRHOLE_A1D')
)
foreach ($s in $specs) {
  $p1 = Join-Path $p1Dir ($s[2] + '.w3d')
  $fin = Join-Path $ShipDir ($s[2] + '.w3d')
  Write-Host "=== $($s[2]) ==="
  powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') -Src (Join-Path $srcDir $s[0]) -Dst $p1 -OldModel $s[1] -NewModel $s[3] -MeshMapFile $meshMap
  powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DRebuild.ps1') -Src $p1 -Dst $fin -MapFile $texMap
}

# ---- helpers for verify ----
function U32x([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAtx([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# ---- VERIFY 1: per-file names, sub resolution, texture refs ----
foreach ($s in $specs) {
  $fin = Join-Path $ShipDir ($s[2] + '.w3d')
  $b = [System.IO.File]::ReadAllBytes($fin)
  $meshes = New-Object System.Collections.Generic.List[string]
  $subs = New-Object System.Collections.Generic.List[string]
  $hlods = New-Object System.Collections.Generic.List[string]
  $anims = New-Object System.Collections.Generic.List[string]
  $texp = New-Object System.Collections.Generic.List[string]
  function WalkV([byte[]]$bb, [int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32x $bb $p
      $raw = U32x $bb ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x1F -and $size -ge 108) { $meshes.Add((StrAtx $bb ($data + 8) 16)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $subs.Add((StrAtx $bb ($data + 4) 32)) }
      elseif ($cid -eq 0x701 -and $size -ge 40) { $hlods.Add((StrAtx $bb ($data + 8) 16)) }
      elseif ($cid -eq 0x201 -and $size -ge 36) { $anims.Add((StrAtx $bb ($data + 4) 16)) }
      elseif ($cid -eq 0x32 -and $size -ge 1) { $texp.Add((StrAtx $bb $data 64)) }
      elseif ($raw -band 0x80000000) { WalkV $bb $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkV $b 0 $b.Length
  $baseLeft = 0
  foreach ($m in $meshes) { if ($m -match '^(MESH|ARC|HOUSECOLOR)') { $baseLeft++ } }
  $subUnres = 0
  foreach ($su in $subs) { if ($meshes -notcontains $su) { $subUnres++; '  UNRESOLVED SUB: ' + $su } }
  $texMissing = 0
  $seen = @{}
  foreach ($t in $texp) {
    if ($seen.ContainsKey($t)) { continue }; $seen[$t] = 1
    $baseName = $t
    if (-not (Test-Path (Join-Path $TexDir $baseName))) { $texMissing++; '  MISSING TEX: ' + $t }
  }
  $ok = ($hlods.Count -eq 1) -and ($hlods[0] -eq $s[3]) -and ($anims.Count -eq 1) -and ($anims[0] -eq $s[3]) -and ($baseLeft -eq 0) -and ($subUnres -eq 0) -and ($texMissing -eq 0)
  if (-not $ok) { $fail++ }
  ('{0,-12} HLOD={1} ANIM={2} meshes={3} subs={4} texRefs={5} baseLeft={6} unres={7} missingTex={8}  {9}' -f $s[2], $hlods[0], $anims[0], $meshes.Count, $subs.Count, $seen.Count, $baseLeft, $subUnres, $texMissing, $(if ($ok) { 'PASS' } else { 'FAIL' }))
}

# ---- VERIFY 2: global geometry-collision check across ALL UKR w3d (same logic as CCBuild2) ----
function MeshHashesX([byte[]]$b) {
  $h = @{}
  function MaskTex([byte[]]$d, [int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32x $d $p
      $raw = U32x $d ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x32) { for ($k = $data; $k -lt ($data + $size); $k++) { $d[$k] = 0 } }
      elseif ($raw -band 0x80000000) { MaskTex $d $data ($data + $size) }
      $p = $data + $size
    }
  }
  function WalkM([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32x $b $p
      $raw = U32x $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x1F -and $size -ge 108) {
        $nm = (StrAtx $b ($data + 8) 16).ToUpper()
        $chunk = New-Object byte[] $size
        [Array]::Copy($b, $data, $chunk, 0, $size)
        for ($k = 8; $k -lt 40; $k++) { $chunk[$k] = 0 }
        MaskTex $chunk 108 $size
        $sha = [System.Security.Cryptography.SHA1]::Create()
        $h[$nm] = [BitConverter]::ToString($sha.ComputeHash($chunk))
      }
      elseif ($raw -band 0x80000000) { WalkM $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkM 0 $b.Length
  return $h
}
'nameHashes = @{}' | Out-Null
$nameHashes = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter 'UKR*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hm = MeshHashesX $b
  foreach ($nm in $hm.Keys) {
    if (-not $nameHashes.ContainsKey($nm)) { $nameHashes[$nm] = @{} }
    $nameHashes[$nm][$hm[$nm]] = $f.Name
  }
}
$collisions = 0
foreach ($nm in ($nameHashes.Keys | Sort-Object)) {
  if ($nameHashes[$nm].Count -gt 1) {
    '  COLLISION: ' + $nm + ' differs across: ' + (($nameHashes[$nm].Keys) -join ', ')
    $collisions++
  }
}
'collisions: ' + $collisions + '   (unique UKR mesh names total: ' + $nameHashes.Count + ')'
if ($collisions -gt 0) { $fail++ }

if ($fail -gt 0) { throw "HoleBuild FAILED ($fail)" }
'ALL PASS'
