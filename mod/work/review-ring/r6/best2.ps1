$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$out = Join-Path $root 'mod\work\review-ring\r6\render'
$cfgs = New-Object System.Collections.ArrayList
[void]$cfgs.Add(@{n='mip4'; d='mod\work\review-ring\r6\texmip4'})
[void]$cfgs.Add(@{n='mip8'; d='mod\work\review-ring\r6\texdt'})
foreach($cfg in $cfgs){
  $sp=@{Model=$w3d;TexDir=$cfg.d;Hide='UKRL2TANK.L2MISSLERACK01';W=240;H=192;Az=205;El=28;Fill=0.90;Amb=0.55;Key=0.78;FillL=0.38;Rim=0.32;BgTone=1;GroundBlur=0.85;Sharpen=0.6;Outline=1;Scene='dusk'}
  $r=Invoke-W3DRender @sp
  $p=[W3DRenderLib.Renderer]::Downsample2x($r.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ('BEST_'+$cfg.n+'.tga')),120,96,$p)
  $mm=Invoke-W3DRender @sp -Mask 1
  $pm=[W3DRenderLib.Renderer]::Downsample2x($mm.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ('BEST_'+$cfg.n+'_m.tga')),120,96,$pm)
  Write-Host ("{0}: written miss={1}" -f $cfg.n,$r.TexturesMissing)
}
