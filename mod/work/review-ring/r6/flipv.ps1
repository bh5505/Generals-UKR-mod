$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
foreach($fv in @(0,1)){
  $sp = @{ Model=$w3d; TexDir=$tex; Hide='UKRL2TANK.L2MISSLERACK01'; W=240; H=192; Az=205; El=28; Fill=0.90
           Amb=0.50; Key=0.80; FillL=0.35; Cap=255; BgTone=2; GroundBlur=0.9; Sharpen=0; Outline=0; FlipV=$fv }
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $n=0; $s=0.0; $mn=255.0; $mx=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $s+=$l; $n++; if($l -lt $mn){$mn=$l}; if($l -gt $mx){$mx=$l} } }
  Write-Host ("FlipV={0}  subjMean {1,6:N1}  min {2,3:N0} max {3,3:N0}" -f $fv,($s/[Math]::Max(1,$n)),$mn,$mx)
}
