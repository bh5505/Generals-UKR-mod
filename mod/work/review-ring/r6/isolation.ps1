$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$dirs = @{ real = (Join-Path $root 'mod\uk\Art\Textures'); flat = (Join-Path $root 'mod\work\review-ring\r6\flattex'); grid = (Join-Path $root 'mod\work\review-ring\r6\gridtex') }
Write-Host ("{0,-8} {1,10} {2,10} {3,10} {4,10}" -f 'TEXSET','Amb','subjMean','subjSD','subjMax')
foreach($k in @('real','flat','grid')){
  foreach($amb in @(0.5,1.0)){
    $sp=@{Model=$w3d;TexDir=$dirs[$k];Hide='UKRL2TANK.L2MISSLERACK01';W=120;H=96;Az=205;El=28;Fill=0.90;Amb=$amb;Key=$amb;FillL=$amb;Rim=0;BgTone=2;GroundBlur=0.9;Sharpen=0;Cap=255}
    $r=Invoke-W3DRender @sp
    $mm=Invoke-W3DRender @sp -Mask 1
    $n=0;$s=0.0;$s2=0.0;$mx=0.0
    for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $l=0.299*$r.Px[$i*4]+0.587*$r.Px[$i*4+1]+0.114*$r.Px[$i*4+2]; $s+=$l;$s2+=$l*$l;$n++; if($l -gt $mx){$mx=$l} } }
    $m=0.0;$sd=0.0; if($n -gt 0){ $m=$s/$n; $v=$s2/$n-$m*$m; if($v -gt 0){$sd=[Math]::Sqrt($v)} }
    Write-Host ("{0,-8} {1,10:N2} {2,10:N1} {3,10:N1} {4,10:N0}   miss={5}" -f $k,$amb,$m,$sd,$mx,$r.TexturesMissing)
  }
}
