$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$out = Join-Path $root 'mod\work\review-ring\r6\render'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$hide='UKRL2TANK.L2MISSLERACK01'
foreach($amb in @(0.62,0.85,1.0,1.3,1.6)){
  $tag = 'p' + [int]($amb*100)
  $sp = @{ Model=$w3d; TexDir=$tex; Hide=$hide; W=240; H=192; Az=205; El=28; Fill=0.90
           Amb=$amb; Key=0.78; FillL=$amb; Cap=255.0; Sharpen=0.0; Outline=1; Scene='dusk'
           Rim=0.30; Bands=0; BaseVal=150; Desat=0.55; BgTone=2; GroundBlur=0.8 }
  $r=Invoke-W3DRender @sp
  $p=[W3DRenderLib.Renderer]::Downsample2x($r.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ($tag+'_c.tga')),120,96,$p)
  $mm=Invoke-W3DRender @sp -Mask 1
  $pm=[W3DRenderLib.Renderer]::Downsample2x($mm.Px,240,192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $out ($tag+'_m.tga')),120,96,$pm)
}
Write-Host "done"
