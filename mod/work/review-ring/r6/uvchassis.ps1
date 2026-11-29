$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$tex = Join-Path $root 'mod\uk\Art\Textures'
# single mesh, big flat-ish faces: chassis
$r=Invoke-W3DRender -Model $w3d -TexDir $tex -W 120 -H 96 -Az 205 -El 45 -Fill 0.95 -Dbg 1 -MeshFilter 'L2CHASSIS' -BgTone 2 -Amb 1.0 -Key 0 -FillL 0 -Rim 0
$mm=Invoke-W3DRender -Model $w3d -TexDir $tex -W 120 -H 96 -Az 205 -El 45 -Fill 0.95 -Mask 1 -MeshFilter 'L2CHASSIS'
$nu=0;$nv=0;$sumU=0.0;$sumV=0.0;$n=0
$uSet=New-Object System.Collections.Generic.HashSet[int]
$vSet=New-Object System.Collections.Generic.HashSet[int]
for($i=0;$i -lt 11520;$i++){ if($mm.Px[$i*4] -gt 128){ $sumU+=$r.Px[$i*4]; $sumV+=$r.Px[$i*4+1]; $n++; [void]$uSet.Add([int]$r.Px[$i*4]); [void]$vSet.Add([int]$r.Px[$i*4+1]) } }
Write-Host ("chassis px={0}  meanU={1:N1} meanV={2:N1}  distinctU={3} distinctV={4}" -f $n,($sumU/[Math]::Max(1,$n)),($sumV/[Math]::Max(1,$n)),$uSet.Count,$vSet.Count)
