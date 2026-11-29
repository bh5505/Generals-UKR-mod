$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$r=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Dbg 1
$mm=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Mask 1
$n=0; $su=0.0; $sv=0.0; $minu=255; $maxu=0; $minv=255; $maxv=0
for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $u=$r.Px[$i*4]; $v=$r.Px[$i*4+1]; $su+=$u; $sv+=$v; $n++; if($u -lt $minu){$minu=$u}; if($u -gt $maxu){$maxu=$u}; if($v -lt $minv){$minv=$v}; if($v -gt $maxv){$maxv=$v} } }
Write-Host ("subject px = {0}" -f $n)
Write-Host ("U  mean {0:N1} (u={1:N3})  min {2}  max {3}" -f ($su/$n),($su/$n/255.0),$minu,$maxu)
Write-Host ("V  mean {0:N1} (v={1:N3})  min {2}  max {3}" -f ($sv/$n),($sv/$n/255.0),$minv,$maxv)
Write-Host ("expected for a correct UV unwrap: mean u,v near 0.5, range spanning most of 0..255")
