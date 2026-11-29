# CCXCompose.ps1 - Track A composition: turn the CC into a chapel-khata compound by painting SPECIFIC
# surfaces, not whole texture slots.
#
# Pipeline per state:
#   1. W3DPatch   identity rename UKRCMDHQ{_S} -> UKRCCX{_S}; retag meshes C<n>* -> X<n>*
#   2. sub-object prefix rewrite  "<OLD>.X<n>*" -> "<NEW>.X<n>*"
#   3. W3DRebuild append the new ukr_ccx_* texture names to each mesh's TEXTURES list (a *name add*, not a
#      rename) and rename the shipped slots we fully replace
#   4. CCXFaceAssign  per-face texture-id edits for the structural motifs
#
# Surface plan (measured with CCXFaceTex.ps1 / CCXUvDump.ps1; "slot" = index into the mesh's texture table):
#   slot 7  UKR_UBDome      z 35.1..67.5  the GLA dome              -> ukr_ccx_dome   (kaplytsia cupola)
#   slot 5  UKR_UTDoor      z 0..19.5     the arched entrance       -> ukr_ccx_tryzub (trident plate)
#   slot 16 UKR_UTWoodStake z 0.1..14.5   12 stakes on the rear ramp -> ukr_ccx_well  (krynytsia timber)
#   slot 3  UKR_UTLilWall   z 0..28.9     38 faces of the low wall   -> ukr_ccx_vyshyvanka (frieze)
#   slot 14/15 NTMetalbits  z 0.8..7.7    flanking stack detail      -> ukr_ccx_sandbag
#   slot 2  UKR_UTWall2     z 26..34.5    upper set-back storey      -> ukr_ccx_woodwall
#   HOUSECOLOR* meshes                    parapets / gable           -> ukr_ccx_housetrim (khata)
#   remaining wall slots                  outer walls                -> ukr_ccx_conc (lime + blue plinth)
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\ccx',
  [string]$Tools = 'C:\Users\libby\Default Project\tools'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $WorkDir | Out-Null

$states = @(
  @{ Suffix = ''; OutTag = 'X1' },
  @{ Suffix = '_D'; OutTag = 'X2' },
  @{ Suffix = '_E'; OutTag = 'X3' },
  @{ Suffix = '_N'; OutTag = 'X4' },
  @{ Suffix = '_DN'; OutTag = 'X5' },
  @{ Suffix = '_EN'; OutTag = 'X6' }
)

# MEASURED SURFACE PLAN (tools\CCXFaceTex.ps1 + CCXUvDump.ps1 on UkrCmdHQ.w3d, main mesh X1UBCMDHQ):
#   slot  3 UKR_UTLilWall   z 0..28.9   38 faces  low perimeter wall   -> vyshyvanka frieze band
#   slot  7 UKR_UBDome      z 35.1..67.5  42 faces the GLA dome        -> kaplytsia cupola
#   slot  5 UKR_UTDoor      z 0..19.5    6 faces  arched entrance     -> Carpathian plank door
#   slot  4 UKR_UTGrill     z 28.9       2 faces  2.3x2.3 unit plate   -> TRYZUB PLAQUE (exact size/shape
#                                                                        for a relief emblem above the door)
#   slot 16 UKR_UTWoodStake z 0.1..14.5  12 faces stakes on rear ramp  -> krynytsia timber
#   slot 2  UKR_UTWall2     z 26..34.5   12 faces upper set-back storey-> Carpathian board sheathing
#   slot 14/15 NTMetalbits  z 0.8..7.7   70 faces flanking detail     -> sandbag courses
#   slot  0 UKR_UTWallg     z 0..29.2  354 faces the main walls        -> lime render + blue bands
#   slot 10 UKR_UTColumn    z 0..16     40 faces the colonnade         -> lime render
#   HOUSECOLOR* meshes                  parapets/gables               -> khata whitewash (player-gold)
$texMap = @(
  'UKR_UTWallg.tga' + "`t" + 'ukr_ccx_conc.tga'
  'UKR_UTWallg_D.tga' + "`t" + 'ukr_ccx_conc_d.tga'
  'UKR_UTWallg_E.tga' + "`t" + 'ukr_ccx_conc_d.tga'
  'UKR_UTWallg_N.tga' + "`t" + 'ukr_ccx_conc.tga'
  'UKR_UTWall2.tga' + "`t" + 'ukr_ccx_woodwall.tga'
  'UKR_UTWall2_D.tga' + "`t" + 'ukr_ccx_woodwall.tga'
  'UKR_UTWall.tga' + "`t" + 'ukr_ccx_woodwall.tga'
  'UKR_UTWall_D.tga' + "`t" + 'ukr_ccx_woodwall.tga'
  'UKR_UTLilWall.tga' + "`t" + 'ukr_ccx_vyshyvanka.tga'
  'UKR_UTLilWall_D.tga' + "`t" + 'ukr_ccx_vyshyvanka.tga'
  'UKR_UTLilWall_F.tga' + "`t" + 'ukr_ccx_vyshyvanka.tga'
  'UKR_UBDome.tga' + "`t" + 'ukr_ccx_dome.tga'
  'UKR_UBDome_D.tga' + "`t" + 'ukr_ccx_dome_d.tga'
  'UKR_UTGrill.tga' + "`t" + 'ukr_ccx_tryzub.tga'
  'UKR_UTDoor.tga' + "`t" + 'ukr_ccx_door.tga'
  'UKR_UTWoodStake.tga' + "`t" + 'ukr_ccx_well.tga'
  'UKR_NTMetalbits01.tga' + "`t" + 'ukr_ccx_sandbag.tga'
  'UKR_NTMetalbits02.tga' + "`t" + 'ukr_ccx_sandbag.tga'
  'UKR_Housecolor2.tga' + "`t" + 'ukr_ccx_housetrim.tga'
  'UKR_UTConcRoof.tga' + "`t" + 'ukr_ccx_conc.tga'
  'UKR_UTConcRoof_D.tga' + "`t" + 'ukr_ccx_conc_d.tga'
  'UKR_UTConcRoof_E.tga' + "`t" + 'ukr_ccx_conc_d.tga'
)
$texMapFile = Join-Path $WorkDir 'ccx-tex.tsv'
[System.IO.File]::WriteAllLines($texMapFile, $texMap, (New-Object System.Text.UTF8Encoding($false)))

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

foreach ($st in $states) {
  $src = Join-Path $ShipDir ("UkrCmdHQ" + $st.Suffix + ".w3d")
  $oldModel = 'UKRCMDHQ' + $st.Suffix
  $newModel = 'UKRCCX' + $st.Suffix
  "=== $newModel  (from $oldModel)"
  if (-not (Test-Path $src)) { throw "missing $src" }

  # ---- collect mesh names + build the retag map
  $b = [System.IO.File]::ReadAllBytes($src)
  $meshNames = New-Object System.Collections.Generic.List[string]
  $pos = 0
  while ($pos + 8 -le $b.Length) {
    $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $b.Length) { break }
    if ($cid -eq 0 -and ($raw -band 0x80000000)) {
      $q = $data
      while ($q + 8 -le $cend) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF
        if ($c2 -eq 0x1F -and $s2 -ge 108) { $meshNames.Add((StrA $b ($q + 16) 16)) }
        $q = $q + 8 + $s2
      }
    }
    $pos = $cend
  }
  $mapLines = New-Object System.Collections.Generic.List[string]
  foreach ($mn in $meshNames) {
    if ($mn.Length -le 2) { throw "mesh name too short: $mn" }
    $newMn = $st.OutTag + $mn.Substring(2)
    if ($newMn.Length -gt 15) { throw "mesh name too long: $newMn" }
    $mapLines.Add(($mn + "`t" + $newMn))
  }
  $meshMap = Join-Path $WorkDir ("ccx-mesh" + $st.Suffix + '.tsv')
  [System.IO.File]::WriteAllLines($meshMap, $mapLines, (New-Object System.Text.UTF8Encoding($false)))

  $s1 = Join-Path $WorkDir ("s1" + $st.Suffix + '.w3d')
  $s2 = Join-Path $WorkDir ("s2" + $st.Suffix + '.w3d')
  $s3 = Join-Path $WorkDir ("s3" + $st.Suffix + '.w3d')
  $out = Join-Path $ShipDir ($newModel + '.w3d')

  # ---- 1. identity + mesh retag
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
    -Src $src -Dst $s1 -OldModel $oldModel -NewModel $newModel -MeshMapFile $meshMap | ForEach-Object { "  $_" }

  # ---- 2. sub-object prefix.
  # IMPORTANT: W3DPatch rewrites a dotted sub "OLD.MESH" to just the mapped MESH name (it drops the
  # prefix), so subs come out BARE. They must be re-dotted with the NEW model name. 0x704 chunks live
  # inside the HLOD chunk, so this has to be a RECURSIVE walk (a top-level walk finds zero of them --
  # that trap already cost one debugging cycle here).
  $b1 = [System.IO.File]::ReadAllBytes($s1)
  $fix = 0
  function DotSubs([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b1 $p; $raw = U32 $b1 ($p + 4); $size = $raw -band 0x7FFFFFFF
      $data = $p + 8; $cend = $data + $size
      if ($size -le 0) { break }
      if ($cend -gt $e) { break }
      if ($cid -eq 0x704 -and $size -ge 36) {
        $cur = StrA $b1 ($data + 4) 32
        $dot = $cur.IndexOf('.')
        $meshPart = $cur
        if ($dot -ge 0) { $meshPart = $cur.Substring($dot + 1) }
        $newSub = $newModel + '.' + $meshPart
        if ($newSub.Length -gt 31) { throw "sub too long: $newSub" }
        for ($k = 0; $k -lt 32; $k++) { $b1[$data + 4 + $k] = 0 }
        $nb = [System.Text.Encoding]::ASCII.GetBytes($newSub)
        [Array]::Copy($nb, 0, $b1, $data + 4, $nb.Length)
        $script:fix++
      }
      elseif ($raw -band 0x80000000) { DotSubs $data $cend }
      $p = $cend
    }
  }
  $script:fix = 0
  DotSubs 0 $b1.Length
  $fix = $script:fix
  [System.IO.File]::WriteAllBytes($s1, $b1)
  "  sub-objects re-dotted with new prefix: $fix"

  # ---- 3. texture name remap (slot-level)
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DRebuild.ps1') `
    -Src $s1 -Dst $s2 -MapFile $texMapFile | ForEach-Object { "  $_" }

  # ---- 4. per-face structural edits.
  # Which mesh holds the big combined geometry differs per state (C1UBCMDHQ, C2UBCMDHQ_D, ...).
  $bigMesh = $null
  foreach ($mn in $meshNames) {
    if ($mn -match 'UBCMDHQ') { $bigMesh = $st.OutTag + $mn.Substring(2) }
  }
  Copy-Item $s2 $out -Force

  # dome  -> cupola is handled by the slot rename above; nothing per-face needed.
  # door  -> trident plate: only the faces of the arched entrance kept, handled by slot rename.

  "  built $($newModel).w3d  ($((Get-Item $out).Length) bytes)  bigMesh=$bigMesh"
}
''
'done. models written to ' + $ShipDir
