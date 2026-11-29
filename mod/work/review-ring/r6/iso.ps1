$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$hide='UKRL2TANK.L2MISSLERACK01'
function Probe($label,$extra){
  $sp = @{ Model=$w3d; TexDir=$tex; Hide=$hide; W=240; H=192; Az=205; El=28; Fill=0.90 }
  foreach($k in $extra.Keys){ $sp[$k] = $extra[$k] }
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $n=0; $s=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $s += 0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $n++ } }
  Write-Host ("{0,-34} subjMeanLum {1,6:N1}  px {2,6}  minLum {3:N0} maxLum {4:N0}" -f $label, ($s/[Math]::Max(1,$n)), $n, $r.MinLum, $r.MaxLum)
}
Probe 'baseline (dusk, BgTone 0)'        @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1 }
Probe 'BgTone 2 only'                    @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; BgTone=2 }
Probe 'BgTone 2 + GroundBlur 0.8'        @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; BgTone=2; GroundBlur=0.8 }
Probe 'GroundBlur 0.8 only'              @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; GroundBlur=0.8 }
Probe 'Rim 0.30 only'                    @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.30; Sharpen=0.85; Outline=1 }
Probe 'Desat 0.55 only'                  @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; Desat=0.55 }
Probe 'BaseVal 150 only'                 @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; BaseVal=150 }
Probe 'Bands 4 only'                     @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; Bands=4 }
Probe 'SpecK 0'                          @{ Amb=0.50; Key=0.80; FillL=0.35; Rim=0.38; Sharpen=0.85; Outline=1; SpecK=0 }
