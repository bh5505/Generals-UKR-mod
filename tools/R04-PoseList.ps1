# R04-PoseList.ps1 - list the ANIMATION names each model carries, so a cameo pose can be
# chosen per identity instead of guessed.
param([string]$Models = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
$w3d = 'mod\uk\Art\W3D'
$skel = 'mod\work\ui\render\skel'
# name => skeleton file (only the two external ones the mod needs)
$skelMap = @{
  'UKRW1WORKER.w3d' = 'UIWRKR_SKL.W3D'
  'UKRC1SOKOL.w3d'  = 'UIWRKR_SKL.W3D'
  'UKRC2VESNA.w3d'  = 'NIHERO_SKL.W3D'
}
$list = @()
if ($Models) { $list = $Models -split ',' }
else {
  $list = @('UKRI1REBEL.w3d','UKRI2VOL.w3d','UKRI3RPG.w3d','UKRI4TER.w3d','UKRI5HIJ.w3d','UKRI6SAB.w3d',
            'UKRW1WORKER.w3d','UKRC1SOKOL.w3d','UKRC2VESNA.w3d')
}
foreach ($m in $list) {
  $skp = ''
  if ($skelMap.ContainsKey($m)) { $skp = Join-Path $skel $skelMap[$m] }
  $md = $null
  try { $md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton((Join-Path $w3d $m), $skp) }
  catch { '{0,-20} LOAD ERROR {1}' -f $m, $_.Exception.Message; continue }
  $an = @($md.AnimNames)
  $piv = 0
  if ($md.PivotParent) { $piv = $md.PivotParent.Length }
  '--- {0}  pivots={1} anims={2}' -f $m, $piv, $an.Count
  if ($an.Count) { '    ' + ($an -join ' ') }
}
