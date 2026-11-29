# CCXBuildTower.ps1 - Track B: append the Carpathian bell tower to the Track A models.
#
# Writes UKRCCT* models (a SEPARATE family from UKRCCX) so the gigit swap is independent: the integrator can
# ship Track A alone (UKRCCX*) or Track A+geometry (UKRCCT*), and revert either way.
#
# Donor: mod\work\baseart\Art\W3D\CBTalTower.W3D  - a single bare MESH (CBTALTOWER), 104 tris, 100 verts,
#        a square shaft x[-9.5..9.3] y[-8.1..8.2] z[0.08..97.3] with a belfry and a pointed cap.
#        Scaled to 0.44 it stands ~43 units, about 2/3 of the CC's 67-unit height: the right proportion for a
#        kaplytsia/bell tower beside the compound rather than a second tower block.
#
# Placement: pivot CHAPEL01 parented to ROOTTRANSFORM (index 0) at (-72, 40, 0). That is OUTSIDE the CC
# footprint (main mesh X -49..57, Y -57..57) on the quiet -X/+Y corner, where the CC's own LINE07 mast sits
# at (-39, 49)  so the tower reads as part of the compound without intersecting any existing geometry
# (verified against CCXMeshDump bounding boxes).
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\ccx',
  [string]$Tools = 'C:\Users\libby\Default Project\tools',
  [string]$Donor = 'C:\Users\libby\Default Project\mod\work\baseart\Art\W3D\CBTalTower.W3D',
  [double]$Scale = 0.44,
  [double]$Tx = -72, [double]$Ty = 40, [double]$Tz = 0,
  [double]$YawDeg = 0,
  [switch]$DamageVariants
)
$ErrorActionPreference = 'Stop'

$states = @(
  @{ Suffix = ''; Mesh = 'X7TOWER' },
  @{ Suffix = '_D'; Mesh = 'X8TOWER' },
  @{ Suffix = '_E'; Mesh = 'X9TOWER' },
  @{ Suffix = '_N'; Mesh = 'XATOWER' },
  @{ Suffix = '_DN'; Mesh = 'XCTOWER' },
  @{ Suffix = '_EN'; Mesh = 'XETOWER' }
)

foreach ($st in $states) {
  $src = Join-Path $ShipDir ('UKRCCX' + $st.Suffix + '.w3d')
  if (-not (Test-Path $src)) { "SKIP $($st.Suffix): $src missing"; continue }
  # the tower needs its own pivot name per state? NO - pivots are per-hierarchy, so the same name is fine
  # and clearer (each file has its own hierarchy).
  $dst = Join-Path $ShipDir ('UKRCCT' + $st.Suffix + '.w3d')
  $stage = Join-Path $WorkDir ('tw' + $st.Suffix + '.w3d')

  # 1) append the tower mesh (named uniquely per state so the global mesh registry never collides)
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DAppendPart.ps1') `
    -Src $src -Donor $Donor -Dst $stage `
    -NewMeshName $st.Mesh -PivotName 'CHAPEL01' -ParentPivotIndex 0 `
    -Tx $Tx -Ty $Ty -Tz $Tz -Scale $Scale -YawDeg $YawDeg | ForEach-Object { "  $_" }

  # 2) retarget the tower's textures to the authored UKR tower art (W3DRebuild can grow the name chunks)
  $map = Join-Path $WorkDir ("twtex" + $st.Suffix + '.tsv')
  [System.IO.File]::WriteAllLines($map, @(
      'PMTalTower.tga' + [char]9 + 'ukr_ccx_tower.tga'
    ), (New-Object System.Text.UTF8Encoding($false)))
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DRebuild.ps1') `
    -Src $stage -Dst $stage -MapFile $map | ForEach-Object { "  $_" }

  # 3) rename the model identity UKRCCX{_S} -> UKRCCT{_S}
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
    -Src $stage -Dst $dst -OldModel ('UKRCCX' + $st.Suffix) -NewModel ('UKRCCT' + $st.Suffix) | ForEach-Object { "  $_" }

  # 4) W3DPatch renames the HLOD/hierarchy/anim but leaves sub-object prefixes on the old model name;
  #    rewrite them (a wrong prefix = the sub-object does not resolve = invisible model, or a hard crash
  #    on any Hide/ShowSubObject).
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DReprefixSubs.ps1') -Path $dst | ForEach-Object { "  $_" }

  "built {0}.w3d  ({1} bytes)" -f ('UKRCCT' + $st.Suffix), (Get-Item $dst).Length
}
'done.'
