# R04-PivotTest.ps1 - prove whether a named pivot rotation actually moves geometry.
param([string]$Model = 'UKRY1HIMARS.w3d', [string]$Pivot = 'Y1TURRETEL')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
$mp = 'mod\uk\Art\W3D\' + $Model
$md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, '')
Write-Host ('pivots: ' + $md.PivotParent.Length)
Write-Host ('pivot names: ' + (@($md.PivotNames) -join ', '))
$idx = -1
for ($i = 0; $i -lt $md.PivotNames.Length; $i++) { if ($md.PivotNames[$i] -eq $Pivot) { $idx = $i } }
Write-Host ('index of ' + $Pivot + ' = ' + $idx)
if ($idx -lt 0) { exit 1 }
Write-Host ('bind T for that pivot: {0:N2} {1:N2} {2:N2}' -f $md.PivotPX[$idx], $md.PivotPY[$idx], $md.PivotPZ[$idx])
# which meshes hang off it (directly or via descendants)?
$parent = $md.PivotParent
function IsDesc([int]$child, [int]$anc) {
  $c = $child; $guard = 0
  while ($c -ge 0 -and $guard -lt 200) { if ($c -eq $anc) { return $true }; $c = $script:parent2[$c]; $guard++ }
  return $false
}
$script:parent2 = $parent
foreach ($m in $md.Meshes) {
  if ($m.HlodBone -lt 0) { continue }
  if (IsDesc $m.HlodBone $idx) { Write-Host ('  affected mesh: ' + $m.Name + ' (hlodb=' + $m.HlodBone + ')') }
}
# bbox at bind
$md.ComputeWorldVerts()
$mnz=1e9;$mxz=-1e9;$mny=1e9;$mxy=-1e9;$mnx=1e9;$mxx=-1e9
foreach ($m in $md.Meshes) { if (-not $m.WX) { continue }
  for ($i=0;$i -lt $m.WX.Length;$i++){
    if($m.WX[$i] -lt $mnx){$mnx=$m.WX[$i]}; if($m.WX[$i] -gt $mxx){$mxx=$m.WX[$i]}
    if($m.WY[$i] -lt $mny){$mny=$m.WY[$i]}; if($m.WY[$i] -gt $mxy){$mxy=$m.WY[$i]}
    if($m.WZ[$i] -lt $mnz){$mnz=$m.WZ[$i]}; if($m.WZ[$i] -gt $mxz){$mxz=$m.WZ[$i]} } }
Write-Host ('BIND bbox X {0:N2}..{1:N2} Y {2:N2}..{3:N2} Z {4:N2}..{5:N2}' -f $mnx,$mxx,$mny,$mxy,$mnz,$mxz)
# now rotate that pivot 45 deg about X and rebuild
$hr = 45.0*[Math]::PI/180.0*0.5; $s=[Math]::Sin($hr); $c=[Math]::Cos($hr)
$bx=$md.PivotQX[$idx];$by=$md.PivotQY[$idx];$bz=$md.PivotQZ[$idx];$bw=$md.PivotQW[$idx]
$nx = $c*$bx + $s*$bw
$ny = $c*$by - $s*$bz
$nz = $c*$bz + $s*$by
$nw = $c*$bw - $s*$bx
$l = [Math]::Sqrt($nx*$nx+$ny*$ny+$nz*$nz+$nw*$nw)
Write-Host ('rotated quat raw: {0:N3} {1:N3} {2:N3} {3:N3} (len {4:N3})' -f $nx,$ny,$nz,$nw,$l)
$q1x=[double[]]$md.PivotQX.Clone();$q1y=[double[]]$md.PivotQY.Clone();$q1z=[double[]]$md.PivotQZ.Clone();$q1w=[double[]]$md.PivotQW.Clone()
$q1x[$idx]=$nx/$l;$q1y[$idx]=$ny/$l;$q1z[$idx]=$nz/$l;$q1w[$idx]=$nw/$l
$md.PosedWorld = [W3DRenderLib.ModelData]::ChainWorld($md.PivotParent,$md.PivotPX,$md.PivotPY,$md.PivotPZ,$q1x,$q1y,$q1z,$q1w)
$md.ComputeWorldVerts()
$mnz=1e9;$mxz=-1e9;$mny=1e9;$mxy=-1e9;$mnx=1e9;$mxx=-1e9
foreach ($m in $md.Meshes) { if (-not $m.WX) { continue }
  for ($i=0;$i -lt $m.WX.Length;$i++){
    if($m.WX[$i] -lt $mnx){$mnx=$m.WX[$i]}; if($m.WX[$i] -gt $mxx){$mxx=$m.WX[$i]}
    if($m.WY[$i] -lt $mny){$mny=$m.WY[$i]}; if($m.WY[$i] -gt $mxy){$mxy=$m.WY[$i]}
    if($m.WZ[$i] -lt $mnz){$mnz=$m.WZ[$i]}; if($m.WZ[$i] -gt $mxz){$mxz=$m.WZ[$i]} } }
Write-Host ('ROT45 bbox X {0:N2}..{1:N2} Y {2:N2}..{3:N2} Z {4:N2}..{5:N2}' -f $mnx,$mxx,$mny,$mxy,$mnz,$mxz)

