$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D'
$models = New-Object System.Collections.ArrayList
[void]$models.Add(@{n='T72'; f='UKRL2TANK.w3d'; h='UKRL2TANK.L2MISSLERACK01'})
[void]$models.Add(@{n='Abrams'; f='UKRE1LEO.w3d'; h=''})
[void]$models.Add(@{n='Trophy'; f='UKRM1MAR.w3d'; h='UKRM1MAR.M1TURRETUP01 UKRM1MAR.M1TURRETUP02'})
[void]$models.Add(@{n='CmdHQ'; f='UkrCmdHQ.w3d'; h=''})
Write-Host "UV diagnostics (debug mode encodes u*255 in R, v*255 in G over the subject)"
Write-Host ("{0,-10} {1,8} {2,8} {3,8} {4,8} {5}" -f 'MODEL','u_mean','u_min','u_max','v_mean','verdict')
foreach($m in $models){
  $sp=@{Model=(Join-Path $w3d $m.f);TexDir=$tex;Hide=$m.h;W=240;H=192;Az=205;El=28;Fill=0.90;Dbg=1}
  $r=Invoke-W3DRender @sp
  $mm=Invoke-W3DRender @sp -Mask 1
  $n=0;$su=0.0;$sv=0.0;$minu=255;$maxu=0;$minv=255;$maxv=0
  for($i=0;$i -lt ($r.W*$r.H);$i++){ if($mm.Px[$i*4] -gt 128){ $u=$r.Px[$i*4];$v=$r.Px[$i*4+1]; $su+=$u;$sv+=$v;$n++; if($u -lt $minu){$minu=$u};if($u -gt $maxu){$maxu=$u};if($v -lt $minv){$minv=$v};if($v -gt $maxv){$maxv=$v} } }
  $v = 'OK'
  if($maxu - $minu -lt 60){ $v = 'U COLLAPSED' }
  if($maxv - $minv -lt 60){ $v = 'V COLLAPSED' }
  Write-Host ("{0,-10} {1,8:N1} {2,8} {3,8} {4,8:N1} {5}" -f $m.n,($su/[Math]::Max(1,$n)),$minu,$maxu,($sv/[Math]::Max(1,$n)),$v)
}
