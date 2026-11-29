# CCBuild2.ps1 - rebuild the 12 CC (Command HQ) models from mod\work\w3dpout with
# per-file-tagged mesh names, eliminating:
#   (1) cross-file geometry bleed  (base bug: MESH21 has 5 geometry variants sharing one name)
#   (2) GLA texture bleed          (our CC meshes kept base names like PLANE01, colliding
#                                   globally with base GLA CC prototypes - first-wins registry
#                                   would let base geometry+GLA textures render inside our CC)
#
# Naming: every 0x1F mesh -> <tag><name-or-alias>, tag = C1..C6 (HQ family) / G1..G6 (HQEG family).
# Sub-objects (0x704) "UKRCMDHQ<suffix>.MESH" -> strip prefix -> mesh map -> new tagged name.
# HIER/ANIM names stay base (UBCMDHQS*) - HAnim key contract, verified in hrawanim.cpp.
# HLOD name unchanged (UKRCMDHQ*) - INI Model= lines need no changes.
# Textures: ukr_texmap.tsv (base name -> UKR_base name), same as original CC pass.
$ErrorActionPreference = 'Stop'
$tools  = 'C:\Users\libby\Default Project\tools'
$srcDir = 'C:\Users\libby\Default Project\mod\work\w3dpout'
$outDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
$work   = 'C:\Users\libby\Default Project\mod\work\ukw3d'
$texDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
$tab = [string][char]9

$specs = @(
  @('UkrCmdHQ.w3d','C1'),
  @('UkrCmdHQ_D.w3d','C2'),
  @('UkrCmdHQ_DN.w3d','C3'),
  @('UkrCmdHQ_E.w3d','C4'),
  @('UkrCmdHQ_EN.w3d','C5'),
  @('UkrCmdHQ_N.w3d','C6'),
  @('UkrCmdHQEG.w3d','G1'),
  @('UkrCmdHQEG_D.w3d','G2'),
  @('UkrCmdHQEG_DN.w3d','G3'),
  @('UkrCmdHQEG_E.w3d','G4'),
  @('UkrCmdHQEG_EN.w3d','G5'),
  @('UkrCmdHQEG_N.w3d','G6')
)
$aliases = @{ '1BLOCKEDWINDOW0' = 'BLOCKWIN0'; 'SUPPLTLEVEL_35' = 'SUPPLYLEVEL' }

# texture map (original CC pass): base name -> UKR_ base name
$texMapFile = 'C:\Users\libby\Default Project\mod\work\ukr_texmap.tsv'
$ship = @{}
foreach ($t in (Get-ChildItem $texDir -Filter '*.tga')) { $ship[$t.Name.ToUpper()] = 1 }
$mapCount = 0
foreach ($l in (Get-Content $texMapFile)) {
  if ($l -and $l -notmatch '^\s*#') {
    $p = $l -split "`t"
    if ($p.Count -eq 2) {
      $mapCount++
      if (-not $ship.ContainsKey($p[1].ToUpper())) { 'MISSING TEX TARGET: ' + $p[1] }
    }
  }
}
'tex map entries: ' + $mapCount

# ---------------- chunk walker: model name (0x701), meshes (0x1F), subs (0x704) ----------------
function U32x([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAtx([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function CollectCC([byte[]]$b) {
  $modelL = New-Object System.Collections.Generic.List[string]
  $meshes = New-Object System.Collections.Generic.List[string]
  $subs = New-Object System.Collections.Generic.List[string]
  function AddUniq([System.Collections.Generic.List[string]]$l, [string]$s) {
    $su = $s.ToUpper()
    foreach ($x in $l) { if ($x.ToUpper() -eq $su) { return } }
    $l.Add($s)
  }
  function WalkX([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32x $b $p
      $raw = U32x $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x701 -and $size -ge 40 -and $modelL.Count -eq 0) { $modelL.Add((StrAtx $b ($data + 8) 16)) }
      elseif ($cid -eq 0x1F -and $size -ge 108) { AddUniq $meshes ((StrAtx $b ($data + 8) 16)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { AddUniq $subs ((StrAtx $b ($data + 4) 32)) }
      elseif ($raw -band 0x80000000) { WalkX $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkX 0 $b.Length
  if ($modelL.Count -eq 0) { return @{ Model = ''; Meshes = $meshes; Subs = $subs } }
  return @{ Model = $modelL[0]; Meshes = $meshes; Subs = $subs }
}

# ---------------- build loop ----------------
$fail = 0
foreach ($spec in $specs) {
  $fname = $spec[0]
  $tag = $spec[1]
  $srcFile = Join-Path $srcDir $fname
  $p1 = Join-Path $work ('cc_p1_' + $fname)
  $dst = Join-Path $outDir $fname
  $b = [System.IO.File]::ReadAllBytes($srcFile)
  $coll = CollectCC $b
  if ($coll.Model.Length -eq 0 -or $coll.Model.Length -gt 15) { throw 'bad HLOD name in ' + $fname + ': [' + $coll.Model + ']' }
  $model = $coll.Model
  $meshSet = @{}
  foreach ($m in $coll.Meshes) { $meshSet[$m.ToUpper()] = 1 }
  $meshRows = New-Object System.Collections.Generic.List[string]
  foreach ($m in $coll.Meshes) {
    $mu = $m.ToUpper()
    $base = $aliases[$mu]
    if ($null -eq $base) { $base = $mu }
    $nv = $tag + $base
    if ($nv.Length -gt 15) { throw 'mesh new name too long in ' + $fname + ': ' + $m + ' -> ' + $nv }
    $meshRows.Add($m + $tab + $nv)
  }
  # every sub-object (prefix-stripped) must be a mesh of the same file
  $pfx = $model.ToUpper() + '.'
  $unmapped = 0
  foreach ($s in $coll.Subs) {
    $su = $s.ToUpper()
    if ($su.StartsWith($pfx)) { $rest = $su.Substring($pfx.Length) } else { $rest = $su }
    if (-not $meshSet.ContainsKey($rest)) { '  UNMAPPED SUB in ' + $fname + ': ' + $s; $unmapped++ }
  }
  if ($unmapped -gt 0) { throw ($unmapped.ToString() + ' unmapped sub-objects in ' + $fname) }
  $meshTsv = Join-Path $work ('ccmesh_' + $tag + '.tsv')
  [System.IO.File]::WriteAllLines($meshTsv, $meshRows, (New-Object System.Text.UTF8Encoding($false)))
  '##### ' + $fname + '  model=' + $model + '  meshes=' + $coll.Meshes.Count + ' subs=' + $coll.Subs.Count
  powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DPatch.ps1" -Src $srcFile -Dst $p1 -OldModel $model -NewModel $model -MeshMapFile $meshTsv 2>&1 | Out-String
  powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DRebuild.ps1" -Src $p1 -Dst $dst -MapFile $texMapFile 2>&1 | Out-String
}

# ---------------- single-pass collector for all checks ----------------
function CollectAll([byte[]]$b) {
  $meshes = New-Object System.Collections.Generic.List[string]
  $subs = New-Object System.Collections.Generic.List[string]
  $texes = New-Object System.Collections.Generic.List[string]
  $script:caAnim = 0
  $script:caHier = 0
  function WalkA([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32x $b $p
      $raw = U32x $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x1F -and $size -ge 108) { $meshes.Add((StrAtx $b ($data + 8) 16)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $subs.Add((StrAtx $b ($data + 4) 32)) }
      elseif ($cid -eq 0x32 -and $size -gt 0) { $texes.Add((StrAtx $b $data $size)) }
      elseif (($cid -eq 0x201 -or $cid -eq 0x281) -and $size -ge 36) {
        $nm = StrAtx $b ($data + 4) 16
        if ($nm.ToUpper().Contains('UBCMDHQ')) { $script:caAnim++ }
      }
      elseif ($cid -eq 0x101 -and $size -ge 24) {
        $nm = StrAtx $b ($data + 4) 16
        if ($nm.ToUpper().Contains('UBCMDHQ')) { $script:caHier++ }
      }
      elseif ($raw -band 0x80000000) { WalkA $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkA 0 $b.Length
  return @{ Meshes = $meshes; Subs = $subs; Texes = $texes; AnimKept = $script:caAnim; HierKept = $script:caHier }
}

# ---------------- VERIFY 1+2: no base mesh/sub names; all subs resolve within file ----------------
'=== leftover base names + sub-object resolution (expect all OK) ==='
foreach ($spec in $specs) {
  $f = Join-Path $outDir $spec[0]
  $tag = $spec[1]
  $b = [System.IO.File]::ReadAllBytes($f)
  $r = CollectAll $b
  $meshSet = @{}
  foreach ($m in $r.Meshes) { $meshSet[$m.ToUpper()] = 1 }
  $meshBad = 0
  foreach ($m in $r.Meshes) {
    if (-not $m.ToUpper().StartsWith($tag)) { $meshBad++; '  LEFTOVER MESH (no tag): ' + $m }
  }
  $subUnres = 0
  foreach ($s in $r.Subs) {
    if (-not $s.ToUpper().StartsWith($tag)) { $meshBad++; '  LEFTOVER SUB (no tag): ' + $s; continue }
    if (-not $meshSet.ContainsKey($s.ToUpper())) { $subUnres++; '  UNRESOLVED SUB: ' + $s }
  }
  $status = 'OK'
  if ($meshBad -gt 0 -or $subUnres -gt 0) { $status = 'FAIL'; $fail++ }
  ('{0,-20} meshes={1} subs={2} baseLeft={3} unresSub={4} keptAnim={5} keptHier={6}  {7}' -f $spec[0], $r.Meshes.Count, $r.Subs.Count, $meshBad, $subUnres, $r.AnimKept, $r.HierKept, $status)
}

# ---------------- VERIFY 3: global geometry-collision check across ALL UKR w3d ----------------
'=== global mesh-name geometry collisions across all UKR*.w3d (expect none) ==='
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
$nameHashes = @{}
foreach ($f in (Get-ChildItem $outDir -Filter 'UKR*.w3d' | Sort-Object Name)) {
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

# ---------------- VERIFY 4: texture refs resolve against ship dir ----------------
'=== texture refs resolve against ship dir ==='
foreach ($spec in $specs) {
  $f = Join-Path $outDir $spec[0]
  $b = [System.IO.File]::ReadAllBytes($f)
  $r = CollectAll $b
  $miss = 0
  foreach ($n in $r.Texes) { if (-not $ship.ContainsKey($n.ToUpper())) { 'MISSING: ' + $spec[0] + ' -> ' + $n; $miss++ } }
  if ($miss -gt 0) { $fail++ }
  ('{0,-20} {1} tex names, {2} missing' -f $spec[0], $r.Texes.Count, $miss)
}

'=== sizes ==='
Get-ChildItem $outDir -Filter 'UkrCmdHQ*.w3d' | Sort-Object Name | ForEach-Object { '{0,-22} {1,10}' -f $_.Name, $_.Length } | Out-String -Width 60
if ($fail -gt 0) { throw ($fail.ToString() + ' verification failures') }
'ALL 12 CC FILES REBUILT + VERIFIED'
