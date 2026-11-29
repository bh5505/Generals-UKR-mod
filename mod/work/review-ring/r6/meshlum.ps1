$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
Write-Host "per-mesh subject luminance (Amb 0.50 Key 0.80 FillL 0.35):"
foreach($mf in @('L2CHASSIS','L2TURRET01','L2BARREL01','L2TREADSR01','L2MISSLERACK01','L2TURRETEL')){
  $sp = @{ Model=$w3d; TexDir=$tex; W=240; H=192; Az=205; El=28; Fill=0.90
           Amb=0.50; Key=0.80; FillL=0.35; Cap=255; BgTone=2; GroundBlur=0.9; Sharpen=0; Outline=0; MeshFilter=$mf }
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $n=0; $s=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $s+=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $n++ } }
  Write-Host ("  {0,-14} px={1,6}  subjMeanLum {2,6:N1}" -f $mf,$n,($s/[Math]::Max(1,$n)))
}
