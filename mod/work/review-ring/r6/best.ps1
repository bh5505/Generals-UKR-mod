$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$out = Join-Path $root 'mod\work\review-ring\r6\render'
foreach($cfg in @(@{n='mip1'; d='mod\uk\Art\Textures'}, @{n='mip4'; d='mod\work\review-ring\r6\texmip4'}, @{n='mip8'; d='mod\work\review-ring\r6\texdt'})){
  $sp=@{Model=$w3d;TexDir=$cfg.d;Hide='UKRL2TANK.L2MISSLERACK01';W=240;H=192;Az=205;El=28;Fill=0.90;Amb=0.55;Key=0.78;FillL=0.38;Rim=0.32;BgTone=1;GroundBlur=0.85;Sharpen=0.6;Outline=1;Scene='dusk'}
  $r=Invoke-W3DRender @sp
  $p=[W3DRenderLib.Renderer]::Downsample2x($r.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ('BEST_'+$cfg.n+'.tga')),120,96,$p)
  $mm=Invoke-W3DRender @sp -Mask 1
  $pm=[W3DRenderLib.Renderer]::Downsample2x($mm.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ('BEST_'+$cfg.n+'_m.tga')),120,96,$pm)
  $n=0;$s=0.0;$s2=0.0;$mx=0.0
  for($i=0;$i -lt 11520;$i++){ if((($pm.A[$i] -shr 16) -band 0xFF) -ge 128){ $l=0.299*(($p[($i*4)])) + 0.587*($p[($i*4)+1]) + 0.114*($p[($i*4)+2]); $s+=$l;$s2+=$l*$l;$n++; if($l -gt $mx){$mx=$l} } }
  $m=$s/[Math]::Max(1,$n); $v=$s2/[Math]::Max(1,$n)-$m*$m; $sd=0.0; if($v -gt 0){$sd=[Math]::Sqrt($v)}
  Write-Host ("{0}: subjMean {1,6:N1} sd {2,5:N1} max {3,3:N0} miss={4}" -f $cfg.n,$m,$sd,$mx,$r.TexturesMissing)
}
