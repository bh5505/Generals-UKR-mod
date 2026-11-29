# CCXDetail.ps1 - per-face structural detailing on top of the slot-level composition.
#
# CCXCompose.ps1 repaints whole texture slots. This adds the motifs that must land on a specific SURFACE:
# only some wall faces carry the vyshyvanka frieze, and only one facade bay carries the tryzub plate.
#
# Everything here is driven by measured geometry (CCXFaceTex.ps1 / CCXPivots.ps1), never guessed.
#
# Bay selectors used:
#   FRIEZE   the low perimeter wall's outer bays at mid height: z 6..17, and only the faces whose outward
#            normal points away from the building centre (the outer skin). That is the band a viewer sees.
#   TRYZUB   one bay on the +X facade (the side the entrance faces), z 12..22, |Y| < 9.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\ccx',
  [string]$Tools = 'C:\Users\libby\Default Project\tools',
  [switch]$PrintOnly
)
$ErrorActionPreference = 'Stop'
$states = @(
  @{ Suffix = ''; Tag = 'X1'; Big = 'X1UBCMDHQ' },
  @{ Suffix = '_D'; Tag = 'X2'; Big = 'X2UBCMDHQ_D' },
  @{ Suffix = '_E'; Tag = 'X3'; Big = 'X3UBCMDHQ_E' },
  @{ Suffix = '_N'; Tag = 'X4'; Big = '' },
  @{ Suffix = '_DN'; Tag = 'X5'; Big = '' },
  @{ Suffix = '_EN'; Tag = 'X6'; Big = '' }
)
# texture ids in the composed models (slot order is the mesh's own TEXTURES list; remap keeps order)
$FRIEZE_ID = 3      # ukr_ccx_vyshyvanka
$TRYZUB_ID = 5      # ukr_ccx_tryzub
$WALL_ID = 0        # ukr_ccx_conc
$WOOD_ID = 2        # ukr_ccx_woodwall

foreach ($st in $states) {
  $f = Join-Path $ShipDir ('UKRCCX' + $st.Suffix + '.w3d')
  if (-not (Test-Path $f)) { continue }
  # find the big combined mesh for this state
  $big = $st.Big
  if (-not $big) {
    # Night states are built from a different source (55/38 meshes, no single combined body): the wall
    # geometry is spread across several small meshes. Paint each of them rather than skipping the state.
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'CCXMeshDump.ps1') -Path $f 2>&1
    $cands = @()
    foreach ($ln in $o) {
      if ($ln -notmatch 'ukr_ccx_conc\.tga') { continue }
      $m = [regex]::Match($ln, '^(\S+)\s+tris=\s*(\d+)')
      if ($m.Success) { $cands += [pscustomobject]@{ Name = $m.Groups[1].Value; Tris = [int]$m.Groups[2].Value } }
    }
    if ($cands.Count -eq 0) { "SKIP $($st.Suffix): no mesh carrying the wall texture"; continue }
  }

  # ---- 1) frieze: repaint the outer low-wall bays from conc to vyshyvanka, in a z band
  $targets = @()
  if ($cands) { $targets = $cands | Sort-Object Tris -Descending | Select-Object -First 3 | ForEach-Object { $_.Name } }
  else { $targets = @($big) }
  foreach ($tgt in $targets) {
    $args1 = @('-Src', $f, '-Dst', $f, '-MeshName', $tgt,
      '-RequireCurrentTexId', $WALL_ID, '-NewTexId', $FRIEZE_ID,
      '-ZMin', '5.5', '-ZMax', '18.0', '-OutwardOnly', '-MinVerticality', '0.85')
    if ($PrintOnly) { $args1 += '-PrintOnly' }
    $n1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'CCXFaceAssign.ps1') @args1 2>&1
    "UKRCCX$($st.Suffix)  $tgt  frieze: " + (($n1 | Select-Object -Last 1))
  }

  # ---- 2) tryzub relief plate: on the +X facade pier (the portal side, a tall narrow surface) directly
  # beside the entrance, in the mid-height band. The trident is a tall emblem, so a pier suits it better
  # than a wide low wall. Only the pier already carrying lime render is converted, so nothing else moves.
  if ($cands) { $tgt2 = ($cands | Sort-Object Tris -Descending | Select-Object -First 1).Name } else { $tgt2 = $big }
  $args2 = @('-Src', $f, '-Dst', $f, '-MeshName', $tgt2,
    '-RequireCurrentTexId', $WALL_ID, '-NewTexId', $TRYZUB_ID,
    '-XMin', '48.0', '-ZMin', '2.0', '-ZMax', '16.5', '-MinVerticality', '0.85',
    '-MaxFaces', '6')
  if ($PrintOnly) { $args2 += '-PrintOnly' }
  $n2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'CCXFaceAssign.ps1') @args2 2>&1
  "UKRCCX$($st.Suffix)  tryzub pier: " + (($n2 | Select-Object -Last 1))
}
'done.'
