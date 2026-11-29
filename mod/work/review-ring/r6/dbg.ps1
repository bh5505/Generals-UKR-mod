$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
Write-Host "debug: what does the renderer think the shade value is?"
foreach($dbg in @(0,1)){
  $r=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Amb 0.62 -Key 0.78 -FillL 0.40 -Cap 255 -BgTone 2 -Dbg $dbg
  $mm=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Mask 1
  $n=0; $s=0.0; $s2=0.0; $mn=255.0; $mx=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $s+=$l; $s2+=$l*$l; $n++; if($l -lt $mn){$mn=$l}; if($l -gt $mx){$mx=$l} } }
  Write-Host ("Dbg={0} subjMean {1,6:N1} sd {2,5:N1} min {3,3:N0} max {4,3:N0}" -f $dbg,($s/[Math]::Max(1,$n)),([Math]::Sqrt([Math]::Max(0,($s2/[Math]::Max(1,$n)) - ($s/[Math]::Max(1,$n))*($s/[Math]::Max(1,$n))))),$mn,$mx)
}
