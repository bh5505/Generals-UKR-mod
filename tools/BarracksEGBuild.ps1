# BarracksEGBuild.ps1 - build the UKR EG (garrisoned) barracks family (14 files) from base sources.
#
# Source: mod\work\w3dextract2\Art\W3D\UBBarrksEG*.W3D (14 files)
# Output: mod\uk\Art\W3D\UKRBarrksEG<suffix>.w3d
#
# Naming contract (assetmgr.cpp Load_Prototype: global first-wins name registry,
# duplicates are DROPPED; HLodClass resolves sub-objects via global Create_Render_Obj):
#   HIER/HLOD/ANIM name  = UKRBARRKSEG<suffix>      (suffix: '',_D,_DN,_DNS,_DS,_E,_EN,_ENS,_ES,_N,_NS,_R,_RS,_S)
#   shell mesh UBBARRACKS -> UKRBARRKSEG<suffix>   (per-file unique: shell geometry differs per state)
#   other mesh X          -> <tag>X                (tag E1..EE per file; all per-file unique)
#   1BLOCKEDWINDOW0       -> <tag>BLOCKWIN0        (15-char field limit)
#   sub-objects: W3DPatch strips "UBBARRKSEG<suffix>." prefix, then applies mesh map
#   textures: one global map (73 base names -> shipped UKR names; snow/night/damaged
#             variants reuse shipped day/damaged textures - documented v1 delta)
$ErrorActionPreference = 'Stop'
$tools  = 'C:\Users\libby\Default Project\tools'
$srcDir = 'C:\Users\libby\Default Project\mod\work\w3dextract2\Art\W3D'
$outDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
$work   = 'C:\Users\libby\Default Project\mod\work\ukw3d'
$texDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
$tab = [string][char]9

$suffixes = @('', '_D', '_DN', '_DNS', '_DS', '_E', '_EN', '_ENS', '_ES', '_N', '_NS', '_R', '_RS', '_S')
$tags = @('E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E7', 'E8', 'E9', 'EA', 'EB', 'EC', 'ED', 'EE')

# ---------------- global EG texture map (73 base names -> shipped UKR names) ----------------
$egPairs = @(
'CBDamageBits01.tga','UKR_CBDAMAGEBITS01.tga',
'UTCloth_E.tga','UKR_UTCLOTH_E.tga',
'CBMogWell01.tga','UKR_CBMOWELL01.tga',
'Housecolor Khan_d.tga','UKR_HOUSECOLOR_KHAN_D.tga',
'LAKEDUSK.tga','UKR_LAKEDUSK.tga',
'UBBarSlab.tga','UKR_UBBARSSLAB.tga',
'UBBarSlab_D.tga','UKR_UBBARSSLAB.tga',
'UBBarSlab_S.tga','UKR_UBBARSSLAB.tga',
'UBBarSlab_DS.tga','UKR_UBBARSSLAB.tga',
'UBBarSlab_E.tga','UKR_UBBARSSLAB.tga',
'UTCloth.tga','UKR_UTCLOTH.tga',
'UTCloth2.tga','UKR_UTCLOTH2.tga',
'UTCloth2_D.tga','UKR_UTCLOTH2_D.tga',
'UTCloth2_S.tga','UKR_UTCLOTH2.tga',
'UTCloth2_DS.tga','UKR_UTCLOTH2.tga',
'UTCloth_S.tga','UKR_UTCLOTH.tga',
'UTCloth3_S.tga','UKR_UTCLOTH.tga',
'UTCloth_ES.tga','UKR_UTCLOTH_E.tga',
'UTColumn.tga','UKR_UTCOLUMN.tga',
'UTColumn_D.tga','UKR_UTCOLUMN.tga',
'UTConcRoof.tga','UKR_UTCONCROOF.tga',
'UTConcRoof_D.tga','UKR_UTCONCROOF_D.tga',
'UTConcRoof_S.tga','UKR_UTCONCROOF.tga',
'UTConcRoof_DS.tga','UKR_UTCONCROOF_DS.tga',
'UTConcRoof2_DS.tga','UKR_UTCONCROOF_DS.tga',
'UTConRoof5.tga','UKR_UTCONCROOF.tga',
'UTCrate.tga','UKR_UTCRATE.tga',
'UTDoor.tga','UKR_UTDOOR.tga',
'UTDoor_S.tga','UKR_UTDOOR.tga',
'UTDrkWall.tga','UKR_UTDRKWALL.tga',
'UTDrkWall_D.tga','UKR_UTDRKWALL.tga',
'UTDrkWall_S.tga','UKR_UTDRKWALL.tga',
'UTDrkWall_DS.tga','UKR_UTDRKWALL_DS.tga',
'UTGold.tga','UKR_UTGOLD.tga',
'UTGold_D.tga','UKR_UTGOLD.tga',
'UTGold_S.tga','UKR_UTGOLD.tga',
'UTGold_E.tga','UKR_UTGOLD.tga',
'UTGrill.tga','UKR_UTGRILL.tga',
'UTLilWall.tga','UKR_UTLILWALL.tga',
'UTLilWall_D.tga','UKR_UTLILWALL_D.tga',
'UTLilWall_F.tga','UKR_UTLILWALL_F.tga',
'UTLilWall_S.tga','UKR_UTLILWALL_D.tga',
'UTLilWall_ES.tga','UKR_UTLILWALL_ES.tga',
'UTMetRoof.tga','UKR_UTMETROOF.tga',
'UTMetRoof_D.tga','UKR_UTMETROOF.tga',
'UTMetRoof_S.tga','UKR_UTMETROOF.tga',
'UTMetRoofA_DS.tga','UKR_UTMETROOF_DS.tga',
'UTMetRoof_DS.tga','UKR_UTMETROOF_DS.tga',
'UTRedMetal.tga','UKR_UTREDMETAL.tga',
'UTSlab.tga','UKR_UTSLAB.tga',
'UTSlab_S.tga','UKR_UTSLAB.tga',
'UTSlab_F.tga','UKR_UTSLAB.tga',
'UTWall.tga','UKR_UTWALL.tga',
'UTWall2.tga','UKR_UTWALL2.tga',
'UTWall2_D.tga','UKR_UTWALL2_D.tga',
'UTWallEG.tga','UKR_UTWALLEG.tga',
'UTWall_E.tga','UKR_UTWALL.tga',
'UTWall_ES.tga','UKR_UTWALL.tga',
'UTWall_F.tga','UKR_UTWALL.tga',
'UTWall_FN.tga','UKR_UTWALL.tga',
'UTWall_N.tga','UKR_UTWALL.tga',
'UTWallg_S.tga','UKR_UTWALLG.tga',
'UTWallg_ES.tga','UKR_UTWALLG_E.tga',
'UTWallg_RS.tga','UKR_UTWALLG_RS.tga',
'UTWoodStake.tga','UKR_UTWOODSTAKE.tga',
'wirey.tga','UKR_WIREY.tga',
'wirey1.tga','UKR_WIREY1.tga',
'wirey2.tga','UKR_WIREY2.tga',
'AAMetalWall_E.tga','UKR_AAMETALWALL_E.tga',
'Lightbeam.tga','UKR_LIGHTBEAM.tga',
'Coplight4.tga','UKR_COPLIGHT4.tga',
'SnowTmplt.tga','UKR_UTCLOTH2.tga',
'PMBarbwire2.tga','UKR_PMBARBWIRE2.tga',
'PMSandbags2.tga','UKR_PMSANDBAGS2.tga',
'PMSandbags2_D.tga','UKR_PMSANDBAGS2_D.tga',
'PMSandbags2_s.tga','UKR_PMSANDBAGS2_D.tga',
'PMSandbags2_ds.tga','UKR_PMSANDBAGS2_D.tga'
)
$egTex = @()
for ($i = 0; $i -lt $egPairs.Count; $i += 2) { $egTex += $egPairs[$i] + $tab + $egPairs[$i+1] }
$egTexPath = Join-Path $work 'egtex.tsv'
[System.IO.File]::WriteAllLines($egTexPath, $egTex, (New-Object System.Text.UTF8Encoding($false)))
'egtex.tsv: ' + $egTex.Count + ' lines'

# every texture map TARGET must exist in the ship dir
$ship = @{}
foreach ($t in (Get-ChildItem $texDir -Filter '*.tga')) { $ship[$t.Name.ToUpper()] = 1 }
$missingTarget = 0
for ($i = 1; $i -lt $egPairs.Count; $i += 2) {
  $tu = $egPairs[$i].ToUpper()
  if (-not $ship.ContainsKey($tu)) { 'MISSING TARGET: ' + $egPairs[$i]; $missingTarget++ }
}
if ($missingTarget -gt 0) { throw ($missingTarget.ToString() + ' texture targets missing from ship dir') }
'all texture targets present in ship dir'

# ---------------- chunk walkers ----------------
function U32x([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAtx([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function CollectW3DNames([byte[]]$b) {
  $meshes = New-Object System.Collections.Generic.List[string]
  $pivots = New-Object System.Collections.Generic.List[string]
  $script:egnp = 0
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
      if ($cid -eq 0x101 -and $size -ge 24) { $script:egnp = U32x $b ($data + 20) }
      elseif ($cid -eq 0x102 -and $script:egnp -gt 0 -and ($size % $script:egnp) -eq 0) {
        $stride = $size / $script:egnp
        if ($stride -ge 16) {
          for ($k = 0; $k -lt $script:egnp; $k++) { AddUniq $pivots ((StrAtx $b ($data + ($k * $stride)) 16)) }
        }
      }
      elseif ($cid -eq 0x1F -and $size -ge 108) { AddUniq $meshes ((StrAtx $b ($data + 8) 16)) }
      elseif ($raw -band 0x80000000) { WalkX $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkX 0 $b.Length
  return @{ Meshes = $meshes; Pivots = $pivots }
}

# ---------------- build loop ----------------
$fail = 0
for ($i = 0; $i -lt $suffixes.Count; $i++) {
  $suffix = $suffixes[$i]
  $tag = $tags[$i]
  $oldModel = 'UBBARRKSEG' + $suffix
  $newModel = 'UKRBARRKSEG' + $suffix
  if ($newModel.Length -gt 15) { throw 'model name too long: ' + $newModel }
  $srcFile = Join-Path $srcDir ('UBBarrksEG' + $suffix + '.W3D')
  $p1 = Join-Path $work ('UKRBarrksEG' + $suffix + '.p1.w3d')
  $dst = Join-Path $outDir ('UKRBarrksEG' + $suffix + '.w3d')
  $b = [System.IO.File]::ReadAllBytes($srcFile)
  $coll = CollectW3DNames $b
  $meshRows = New-Object System.Collections.Generic.List[string]
  foreach ($m in $coll.Meshes) {
    $mu = $m.ToUpper()
    if ($mu -eq 'UBBARRACKS') { $nv = $newModel }
    elseif ($mu -eq '1BLOCKEDWINDOW0') { $nv = $tag + 'BLOCKWIN0' }
    else { $nv = $tag + $mu }
    if ($nv.Length -gt 15) { throw 'mesh new name too long: ' + $m + ' -> ' + $nv }
    $meshRows.Add($m + $tab + $nv)
  }
  $meshTsv = Join-Path $work ('egmesh' + $i.ToString() + '.tsv')
  [System.IO.File]::WriteAllLines($meshTsv, $meshRows, (New-Object System.Text.UTF8Encoding($false)))
  $pivotRows = New-Object System.Collections.Generic.List[string]
  foreach ($pv in $coll.Pivots) {
    $pvu = $pv.ToUpper()
    if ($pvu -eq 'UBBARRACKS' -or $pvu -eq $oldModel) { $pivotRows.Add($pv + $tab + $newModel) }
  }
  $pivotTsv = Join-Path $work ('egpivot' + $i.ToString() + '.tsv')
  [System.IO.File]::WriteAllLines($pivotTsv, $pivotRows, (New-Object System.Text.UTF8Encoding($false)))
  '##### ' + (Split-Path $srcFile -Leaf) + ' -> ' + (Split-Path $dst -Leaf) + '  (meshes=' + $coll.Meshes.Count + ' pivots=' + $coll.Pivots.Count + ' pivotRenames=' + $pivotRows.Count + ')'
  powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DPatch.ps1" -Src $srcFile -Dst $p1 -OldModel $oldModel -NewModel $newModel -MeshMapFile $meshTsv -PivotMapFile $pivotTsv 2>&1 | Out-String
  powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DRebuild.ps1" -Src $p1 -Dst $dst -MapFile $egTexPath 2>&1 | Out-String
}

# ---------------- VERIFY ----------------
'=== leftover base-name scan (expect 0 for both names, all files) ==='
foreach ($f in (Get-ChildItem $outDir -Filter 'UKRBarrksEG*.w3d' | Sort-Object Name)) {
  $line = powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DNameScan.ps1" -Path $f.FullName -Names 'UBBARRKSEG','UBBARRACKS' 2>&1 | Out-String
  $t1 = [regex]::Match($line, "UBBARRKSEG':\s*(\d+)")
  $t2 = [regex]::Match($line, "UBBARRACKS':\s*(\d+)")
  $n1 = 0; $n2 = 0
  if ($t1.Success) { $n1 = [int]$t1.Groups[1].Value }
  if ($t2.Success) { $n2 = [int]$t2.Groups[1].Value }
  $status = 'OK'
  if ($n1 -gt 0 -or $n2 -gt 0) { $status = 'LEFTOVER!'; $fail++ }
  ('{0,-24} UBBARRKSEG={1} UBBARRACKS={2}  {3}' -f $f.Name, $n1, $n2, $status)
}
'=== texture refs resolve against ship dir ==='
foreach ($f in (Get-ChildItem $outDir -Filter 'UKRBarrksEG*.w3d' | Sort-Object Name)) {
  $lines = powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DTexList.ps1" -Path $f.FullName 2>&1
  $names = $lines | Where-Object { $_ -match '^\s+\S' } | ForEach-Object { $_.Trim() }
  $miss = 0
  foreach ($n in $names) { if (-not $ship.ContainsKey($n.ToUpper())) { 'MISSING: ' + $f.Name + ' -> ' + $n; $miss++ } }
  if ($miss -gt 0) { $fail++ }
  ('{0,-24} {1} tex names, {2} missing' -f $f.Name, $names.Count, $miss)
}
'=== sizes ==='
Get-ChildItem $outDir -Filter 'UKRBarrksEG*.w3d' | Sort-Object Name | ForEach-Object { '{0,-24} {1,10}' -f $_.Name, $_.Length } | Out-String -Width 60
if ($fail -gt 0) { throw ($fail.ToString() + ' verification failures') }
'ALL 14 EG FILES BUILT + VERIFIED'
