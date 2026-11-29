$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$here = Join-Path $root 'mod\work\review-ring\r6'

function MakeSet($dir,$mode){
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  Copy-Item (Join-Path $root 'mod\uk\Art\Textures\ukr_*.tga') $dir -Force
  $N=256
  $im=New-Object 'R6Img.Img'; $im.W=$N; $im.H=$N; $im.A=New-Object int[] ($N*$N)
  for($y=0;$y -lt $N;$y++){ for($x=0;$x -lt $N;$x++){
    $v = if($mode -eq 'v'){ $y } else { $x }
    $val=[int][Math]::Round($v/($N-1.0)*255)
    $im.A[$y*$N+$x] = ([int64]0xFF000000 -bor ($val -shl 16) -bor (40 -shl 8) -bor 40)
  } }
  $t = Join-Path $dir '_t.tga'
  $im.SaveTga($t)
  foreach($n in @('ukr_nvtreads.tga','ukr_housecolor2.tga','ukr_extnkmzl01.tga','ukr_uvlitetank.tga','ukr_uvscorpion_m.tga','ukr_l1cage_std.tga')){ Copy-Item $t (Join-Path $dir $n) -Force }
  Remove-Item $t
}
if (-not ('R6Img.Img' -as [type])) { Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp }
MakeSet (Join-Path $here 'utx') 'u'
MakeSet (Join-Path $here 'vtx') 'v'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
foreach($k in @(@{n='U-only';d='mod\work\review-ring\r6\utx'}, @{n='V-only';d='mod\work\review-ring\r6\vtx'})){
  $r=Invoke-W3DRender -Model $w3d -TexDir $k.d -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Amb 1.0 -Key 0 -FillL 0 -Rim 0 -BgTone 2 -Sharpen 0 -Cap 255
  $mm=Invoke-W3DRender -Model $w3d -TexDir $k.d -Hide 'UKRL2TANK.L2MISSLERACK01' -W 120 -H 96 -Az 205 -El 28 -Fill 0.90 -Mask 1
  $s=New-Object 'System.Collections.Generic.HashSet[int]'
  $mn=255;$mx=0;$n=0
  for($i=0;$i -lt 11520;$i++){ if($mm.Px[$i*4] -gt 128){ $val=$r.Px[$i*4]; [void]$s.Add([int]$val); if($val -lt $mn){$mn=$val}; if($val -gt $mx){$mx=$val}; $n++ } }
  Write-Host ("{0,-8} px={1,5}  distinct R={2,4}  R range {3}..{4}" -f $k.n,$n,$s.Count,$mn,$mx)
}
