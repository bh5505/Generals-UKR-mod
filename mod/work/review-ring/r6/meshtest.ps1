$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
foreach($mf in @('L2MISSLERACK01','L2MISSILE','L2TURRET01','L2BARREL01')){
  $r=Invoke-W3DRender -Model (Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d') -TexDir (Join-Path $root 'mod\uk\Art\Textures') -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1 -MeshFilter $mf
  $cov=0; for($i=0;$i -lt ($r.W*$r.H);$i++){ if($r.Px[$i*4] -gt 128){$cov++} }
  Write-Host ("{0,-16} maskCov={1,5} px  ({2:N2}% of frame)  notes={3}" -f $mf,$cov,(100.0*$cov/($r.W*$r.H)),$r.Notes)
}
