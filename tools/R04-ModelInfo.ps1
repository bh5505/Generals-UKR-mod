# R04-ModelInfo.ps1 - report what the renderer sees for a model: hierarchies, pivots, skinned
# meshes, whether NodeWorld resolves, and the bbox before/after world transform.
param([Parameter(Mandatory=$true)][string]$Model, [string]$Skeleton = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
[void][W3DRenderLib.Renderer]
$skp = ''
if ($Skeleton) { $skp = Join-Path 'mod\work\ui\render\skel' $Skeleton }
$t = [W3DRenderLib.ModelData]
$m = $t::LoadW3DWithSkeleton($Model, $skp)
Write-Host ('file      : ' + $Model)
Write-Host ('skeleton  : ' + $Skeleton)
Write-Host ('hierName  : ' + $m.HierarchyName)
Write-Host ('hierKeys  : ' + (@($m.Hierarchies.Keys) -join ', '))
$nw = $m.NodeWorld
$nwDesc = 'NULL'
if ($null -ne $nw) { $nwDesc = ('' + $nw.Length + ' pivots') }
Write-Host ('NodeWorld : ' + $nwDesc)
Write-Host ''
foreach ($me in $m.Meshes) {
  $sk = 'rigid'
  if ($me.Skinned) { $sk = 'SKINNED' }
  $hb = $me.HlodBone
  $tn = ''
  if ($me.TexNames) { $tn = ($me.TexNames -join ',') }
  $nv = 0
  if ($me.X) { $nv = $me.X.Length }
  $nt = 0
  if ($me.A) { $nt = $me.A.Length }
  Write-Host ('  {0,-22} {1,-8} hlodb={2,-3} verts={3,-5} tris={4,-5} tex={5}' -f $me.Name, $sk, $hb, $nv, $nt, $tn)
}
