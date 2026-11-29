$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $root 'mod\work\review-ring\r6\R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
function Measure-ImgDiff($p1,$p2){
  $a=[R6Img.Img]::Load($p1); $b=[R6Img.Img]::Load($p2)
  $n=$a.W*$a.H; $sum=0.0; $big=0
  for($i=0;$i -lt $n;$i++){
    $ca=$a.A[$i]; $cb=$b.A[$i]
    $dd=([Math]::Abs((($ca -shr 16) -band 0xFF)-(($cb -shr 16) -band 0xFF)) + [Math]::Abs((($ca -shr 8) -band 0xFF)-(($cb -shr 8) -band 0xFF)) + [Math]::Abs(($ca -band 0xFF)-($cb -band 0xFF)))/3.0
    $sum=$sum+$dd; if($dd -gt 20){$big=$big+1}
  }
  $o=New-Object PSObject; $o|Add-Member -NotePropertyMembers @{mean=($sum/$n);bigPct=(100.0*$big/$n)}; return $o
}
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$out = Join-Path $root 'mod\work\review-ring\r6\render'
# T-64 as shipped (no hides) vs T-72 as shipped (hide rack only) vs T-72 with missile also hidden
$cfgs = New-Object System.Collections.ArrayList
[void]$cfgs.Add(@{id='SHIP_T64'; h=''})
[void]$cfgs.Add(@{id='SHIP_T72'; h='UKRL2TANK.L2MISSLERACK01'})
[void]$cfgs.Add(@{id='T72_minusMissile'; h='UKRL2TANK.L2MISSLERACK01 UKRL2TANK.L2MISSILE'})
foreach($c in $cfgs){
  $m = if($c.id -eq 'SHIP_T64'){ 'UKRL1TANK.w3d' } else { 'UKRL2TANK.w3d' }
  $r=Invoke-W3DRender -Model (Join-Path $root ('mod\uk\Art\W3D\'+$m)) -TexDir $tex -Hide $c.h -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Horizon 0.55 -Amb 0.50 -Key 0.80 -FillL 0.35 -Cap 200 -Sharpen 0.85 -Outline 1 -Scene 'dusk' -Rim 0.38
  $p=[W3DRenderLib.Renderer]::Downsample2x($r.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ($c.id+'.tga')),120,96,$p)
}
$d1=Measure-ImgDiff (Join-Path $out 'SHIP_T64.tga') (Join-Path $out 'SHIP_T72.tga')
$d2=Measure-ImgDiff (Join-Path $out 'SHIP_T64.tga') (Join-Path $out 'T72_minusMissile.tga')
Write-Host ("T-64 shipped  vs T-72 shipped           : mean {0:N3}  >20 {1:N2}%" -f $d1.mean,$d1.bigPct)
Write-Host ("T-64 shipped  vs T-72 w/ missile hidden : mean {0:N3}  >20 {1:N2}%" -f $d2.mean,$d2.bigPct)
