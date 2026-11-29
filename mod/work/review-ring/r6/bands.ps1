$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
Write-Host "Bands mode: subject histogram"
foreach($b in @(3,4,5,6)){
  $sp=@{Model=$w3d;TexDir=$tex;Hide='UKRL2TANK.L2MISSLERACK01';W=240;H=192;Az=205;El=28;Fill=0.90;Amb=0.55;Key=0.75;FillL=0.35;Rim=0.30;Cap=255;BgTone=2;GroundBlur=0.9;Sharpen=0;Bands=$b;BaseVal=150;Desat=0.4}
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $hist=New-Object int[] 256; $n=0; $s=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $hist[[int][Math]::Round($l)]++; $n++; $s+=$l } }
  $distinct=0; foreach($v in $hist){ if($v -gt 0){$distinct++} }
  Write-Host ("  Bands={0}: subjMean {1:N1}  distinctLumLevels {2}" -f $b,($s/[Math]::Max(1,$n)),$distinct)
  if($b -eq 4){ $lv=''; for($v=0;$v -lt 256;$v++){ if($hist[$v] -gt ($n*0.01)){ $lv += ("{0}:{1} " -f $v,$hist[$v]) } }; Write-Host ("    levels>1%: " + $lv) }
}
