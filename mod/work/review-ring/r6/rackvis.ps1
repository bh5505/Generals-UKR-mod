$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $root 'mod\work\review-ring\r6\R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$tex = Join-Path $root 'mod\uk\Art\Textures'
Write-Host "AZ   EL   hideRackMASK   shownMASK   diffPX"
foreach($az in @(180,200,220,240,260,280,300)){
  foreach($el in @(10,28,45)){
    $a=Invoke-W3DRender -Model $w3d -TexDir $tex -W 120 -H 96 -Az $az -El $el -Fill 0.90 -Mask 1 -Hide 'UKRL2TANK.L2MISSLERACK01 UKRL2TANK.L2MISSILE'
    $b=Invoke-W3DRender -Model $w3d -TexDir $tex -W 120 -H 96 -Az $az -El $el -Fill 0.90 -Mask 1
    $ca=0; $cb=0; $d=0
    for($i=0;$i -lt ($a.W*$a.H);$i++){
      $va = $a.Px[$i*4] -gt 128; $vb = $b.Px[$i*4] -gt 128
      if($va){$ca++}; if($vb){$cb++}; if($va -ne $vb){$d++}
    }
    Write-Host ("{0,3}  {1,3}   {2,6}        {3,6}     {4,5}" -f $az,$el,$ca,$cb,$d)
  }
}
