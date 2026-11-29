# R04-PivotMat.ps1 - print the world matrix of one pivot at bind and after a rotation.
param([string]$Model = 'UKRY1HIMARS.w3d', [string]$Pivot = 'TURRETEL')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
$mp = 'mod\uk\Art\W3D\' + $Model
$md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, '')
$idx = -1
for ($i = 0; $i -lt $md.PivotNames.Length; $i++) { if ($md.PivotNames[$i] -eq $Pivot) { $idx = $i } }
$nw = $md.NodeWorld
$M = $nw[$idx]
Write-Host ('BIND  world[{0}] T=({1:N2},{2:N2},{3:N2})' -f $idx, $M[3], $M[7], $M[11])
Write-Host ('      rot row0=({0:N2},{1:N2},{2:N2})' -f $M[0],$M[1],$M[2])
# rotate 45 about X on the local quaternion
$hr = 45.0*[Math]::PI/180.0*0.5; $s=[Math]::Sin($hr); $c=[Math]::Cos($hr)
$bx=$md.PivotQX[$idx];$by=$md.PivotQY[$idx];$bz=$md.PivotQZ[$idx];$bw=$md.PivotQW[$idx]
$nx = $c*$bx + $s*$bw
$ny = $c*$by - $s*$bz
$nz = $c*$bz + $s*$by
$nw2 = $c*$bw - $s*$bx
$l = [Math]::Sqrt($nx*$nx+$ny*$ny+$nz*$nz+$nw2*$nw2)
$q1x=[double[]]$md.PivotQX.Clone();$q1y=[double[]]$md.PivotQY.Clone();$q1z=[double[]]$md.PivotQZ.Clone();$q1w=[double[]]$md.PivotQW.Clone()
$q1x[$idx]=$nx/$l;$q1y[$idx]=$ny/$l;$q1z[$idx]=$nz/$l;$q1w[$idx]=$nw2/$l
$pose = [W3DRenderLib.ModelData]::ChainWorld($md.PivotParent,$md.PivotPX,$md.PivotPY,$md.PivotPZ,$q1x,$q1y,$q1z,$q1w)
$M2 = $pose[$idx]
Write-Host ('ROT45 world[{0}] T=({1:N2},{2:N2},{3:N2})' -f $idx, $M2[3], $M2[7], $M2[11])
Write-Host ('      rot row0=({0:N2},{1:N2},{2:N2})' -f $M2[0],$M2[1],$M2[2])
Write-Host ('parent of {0} = {1}' -f $idx, $md.PivotParent[$idx])
Write-Host ('bind T of pivot: {0:N2} {1:N2} {2:N2}' -f $md.PivotPX[$idx],$md.PivotPY[$idx],$md.PivotPZ[$idx])
# and check whether the child MISSILE world moves
$mi = -1
for ($i=0;$i -lt $md.PivotNames.Length;$i++){ if ($md.PivotNames[$i] -eq 'MISSILE'){$mi=$i} }
Write-Host ('MISSILE idx={0} bind T=({1:N2},{2:N2},{3:N2}) world T=({4:N2},{5:N2},{6:N2})' -f $mi,$md.PivotPX[$mi],$md.PivotPY[$mi],$md.PivotPZ[$mi],$nw[$mi][3],$nw[$mi][7],$nw[$mi][11])
Write-Host ('MISSILE   rot T=({0:N2},{1:N2},{2:N2})' -f $pose[$mi][3],$pose[$mi][7],$pose[$mi][11])
