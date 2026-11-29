$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$combos = New-Object System.Collections.ArrayList
[void]$combos.Add(@{n='none';       h=''})
[void]$combos.Add(@{n='rack';       h='UKRL2TANK.L2MISSLERACK01'})
[void]$combos.Add(@{n='missile';    h='UKRL2TANK.L2MISSILE'})
[void]$combos.Add(@{n='rack+miss';  h='UKRL2TANK.L2MISSLERACK01 UKRL2TANK.L2MISSILE'})
$masks = @{}
foreach($c in $combos){
  $r=Invoke-W3DRender -Model $w3d -TexDir $tex -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1 -Hide $c.h
  $masks[$c.n] = $r
  $cov=0; for($i=0;$i -lt ($r.W*$r.H);$i++){ if($r.Px[$i*4] -gt 128){$cov++} }
  Write-Host ("{0,-10} maskCov={1,5}" -f $c.n,$cov)
}
Write-Host ""
foreach($c in $combos){ if($c.n -eq 'none'){continue}
  $a=$masks['none']; $b=$masks[$c.n]; $d=0
  for($i=0;$i -lt ($a.W*$a.H);$i++){ if(($a.Px[$i*4] -gt 128) -ne ($b.Px[$i*4] -gt 128)){$d++} }
  Write-Host ("none vs {0,-10} mask diff = {1} px ({2:N2}% of frame)" -f $c.n,$d,(100.0*$d/($a.W*$a.H)))
}
