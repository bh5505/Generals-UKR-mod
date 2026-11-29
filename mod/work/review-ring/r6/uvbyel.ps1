$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$tex = Join-Path $root 'mod\uk\Art\Textures'
foreach($el in @(15,28,45)){
  $r=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El $el -Fill 0.90 -Dbg 1 -BgTone 2
  $mm=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El $el -Fill 0.90 -Mask 1
  $us=New-Object 'System.Collections.Generic.HashSet[int]'
  $vs=New-Object 'System.Collections.Generic.HashSet[int]'
  $n=0; $sumU=0.0; $sumV=0.0
  for($i=0;$i -lt 11520;$i++){ if($mm.Px[$i*4] -gt 128){ [void]$us.Add([int]$r.Px[$i*4]); [void]$vs.Add([int]$r.Px[$i*4+1]); $sumU+=$r.Px[$i*4]; $sumV+=$r.Px[$i*4+1]; $n++ } }
  Write-Host ("El={0,-3} px={1,5}  distinctU={2,3} distinctV={3,3}  meanU={4:N1} meanV={5:N1}" -f $el,$n,$us.Count,$vs.Count,($sumU/[Math]::Max(1,$n)),($sumV/[Math]::Max(1,$n)))
}
