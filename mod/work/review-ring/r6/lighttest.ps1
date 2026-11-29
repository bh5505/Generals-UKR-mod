$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
Write-Host "Varying Amb x Key x FillL -> subject mean luminance (240x192, mask-weighted)"
foreach($amb in @(0.9,1.2,1.6)){
  foreach($key in @(1.0,1.5)){
    $sp = @{ Model=$w3d; TexDir=$tex; Hide='UKRL2TANK.L2MISSLERACK01'; W=240; H=192
             Az=205; El=28; Fill=0.90; Amb=$amb; Key=$key; FillL=$amb; Rim=0.2
             BgTone=2; GroundBlur=0.9; Cap=255; Sharpen=0; Outline=0 }
    $r=Invoke-W3DRender @sp
    $mm=Invoke-W3DRender @sp -Mask 1
    $n=0; $s=0.0; $mn=255.0; $mx=0.0
    for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $s+=$l; $n++; if($l -lt $mn){$mn=$l}; if($l -gt $mx){$mx=$l} } }
    Write-Host ("Amb={0,-4} Key={1,-4} -> subjMean {2,6:N1}  min {3,3:N0} max {4,3:N0}  ({5} px)" -f $amb,$key,($s/[Math]::Max(1,$n)),$mn,$mx,$n)
  }
}
