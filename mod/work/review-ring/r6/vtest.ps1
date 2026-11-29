$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$r=Invoke-W3DRender -Model $w3d -TexDir 'mod\work\review-ring\r6\vtex' -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Amb 1.0 -Key 0 -FillL 0 -Rim 0 -BgTone 2 -Sharpen 0 -Cap 255
$mm=Invoke-W3DRender -Model $w3d -TexDir 'mod\work\review-ring\r6\vtex' -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1
Write-Host ("miss=" + $r.TexturesMissing + " faces=" + $r.Faces)
Write-Host "R channel (= V of the sampled texel) over the subject:"
for($ry=0;$ry -lt 18;$ry++){
  $line=''
  for($rx=0;$rx -lt 44;$rx++){
    $s=0.0;$k=0
    for($y=[int]($ry*5);$y -lt [int](($ry+1)*5);$y++){ for($x=[int]($rx*3);$x -lt [int](($rx+1)*3);$x++){ if($x -lt 120 -and $y -lt 96){ $i=$y*120+$x; if($mm.Px[$i*4] -gt 128){ $s+=$r.Px[$i*4]; $k++ } } } }
    if($k -eq 0){ $line+=' ' } else { $v=($s/$k)/255.0; $line += (' .:-=+*#%@'[[int][Math]::Min(9,[Math]::Floor($v*10))]) }
  }
  Write-Host $line
}
