$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$r=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Dbg 1 -BgTone 2 -Amb 1.0 -Key 0 -FillL 0
$mm=Invoke-W3DRender -Model $w3d -TexDir $tex -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1
function ChanMap($r,$mm,$chan,$label){
  Write-Host ("--- " + $label + " (channel " + $chan + ") ---")
  for($ry=0;$ry -lt 16;$ry++){
    $line=''
    for($rx=0;$rx -lt 40;$rx++){
      $s=0.0;$k=0
      for($y=[int]($ry*6);$y -lt [int](($ry+1)*6);$y++){ for($x=[int]($rx*3);$x -lt [int](($rx+1)*3);$x++){ $i=$y*120+$x; if($mm.Px[$i*4] -gt 128){ $s+=$r.Px[$i*4+$chan]; $k++ } } }
      if($k -eq 0){ $line+=' ' } else { $v=($s/$k)/255.0; $line += (' .:-=+*#%@'[[int][Math]::Min(9,[Math]::Floor($v*10))]) }
    }
    Write-Host $line
  }
}
ChanMap $r $mm 0 'U'
ChanMap $r $mm 1 'V'
