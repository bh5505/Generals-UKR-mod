$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$pairs = New-Object System.Collections.ArrayList
[void]$pairs.Add(@{n='LOD0 (shipped)'; d='mod\uk\Art\Textures'})
[void]$pairs.Add(@{n='LOD 1/8 box';   d='mod\work\review-ring\r6\texdt'})
foreach($p in $pairs){
  $sp=@{Model=$w3d;TexDir=$p.d;Hide='UKRL2TANK.L2MISSLERACK01';W=120;H=96;Az=205;El=28;Fill=0.90;Amb=0.55;Key=0.75;FillL=0.40;Rim=0.30;BgTone=2;GroundBlur=0.9;Sharpen=0;Cap=255}
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $n=0;$s=0.0;$s2=0.0;$mx=0.0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $s+=$l;$s2+=$l*$l;$n++; if($l -gt $mx){$mx=$l} } }
  $m=$s/[Math]::Max(1,$n); $v=$s2/[Math]::Max(1,$n)-$m*$m; $sd=0.0; if($v -gt 0){$sd=[Math]::Sqrt($v)}
  Write-Host ("{0,-16} subjMean {1,6:N1}  sd {2,5:N1}  max {3,3:N0}  miss={4}" -f $p.n,$m,$sd,$mx,$r.TexturesMissing)
}
