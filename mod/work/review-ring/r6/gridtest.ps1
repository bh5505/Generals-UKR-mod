$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$grid = Join-Path $root 'mod\work\review-ring\r6\gridtex\_uvgrid.tga'
$r=Invoke-W3DRender -Model (Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d') -TexDir (Split-Path $grid) -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Amb 0.6 -Key 0.8 -FillL 0.4 -BgTone 2
$mm=Invoke-W3DRender -Model (Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d') -TexDir (Split-Path $grid) -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1
Write-Host ("missing textures: " + $r.TexturesMissing)
Write-Host ("notes: " + $r.Notes)
Write-Host "R channel (U proxy) over subject:"
for($ry=0;$ry -lt 18;$ry++){
  $line=''
  for($rx=0;$rx -lt 44;$rx++){
    $s=0.0;$k=0
    for($y=[int]($ry*5);$y -lt [int](($ry+1)*5);$y++){ for($x=[int]($rx*3);$x -lt [int](($rx+1)*3);$x++){ if($x -lt 120 -and $y -lt 96){ $i=$y*120+$x; if($mm.Px[$i*4] -gt 128){ $s+=$r.Px[$i*4]; $k++ } } } }
    if($k -eq 0){ $line+=' ' } else { $v=($s/$k)/255.0; $line += (' .:-=+*#%@'[[int][Math]::Min(9,[Math]::Floor($v*10))]) }
  }
  Write-Host $line
}
