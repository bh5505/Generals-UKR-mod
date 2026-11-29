# R6-Masks.ps1 - exact silhouettes from the renderer's own MaskOut channel.
# The corner-colour heuristic is not trustworthy on a textured plate (proven: two
# geometrically identical models masked to 2085 vs 4791 px). MaskOut is the zbuffer cover,
# so it is exact by construction.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$OutDir = Join-Path $root 'mod\work\renderer\masks'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$subjects = @(
  @{ cell='T64';       model='UKRL1TANK.w3d'; az=240; el=30; hide='' }
  @{ cell='T72';       model='UKRL2TANK.w3d'; az=240; el=30; hide='UKRL2TANK.L2MISSLERACK01' }
  @{ cell='CmdCenter'; model='UkrCmdHQ.w3d';  az=205; el=28; hide='' }
  @{ cell='Rebel';     model='UKRI1REBEL.w3d';az=210; el=12; hide='' }
  @{ cell='Pickup';    model='UKRV1TECH.w3d'; az=205; el=30; hide='' }
)

foreach ($s in $subjects) {
  $r = Invoke-W3DRender -Model (Join-Path $w3dDir $s.model) -TexDir $texDir -Hide $s.hide `
      -W 480 -H 384 -Az $s.az -El $s.el -Fill 0.90 -Mask 1 -BgTone 1
  # downsample the mask by halving (mask is 0/255 in R)
  $buf=$r.Px; $bw=$r.W; $bh=$r.H
  while ($bw -gt 240) { $buf=[W3DRenderLib.Renderer]::Downsample2x($buf,$bw,$bh); $bw=[int]($bw/2); $bh=[int]($bh/2) }
  $m120 = [W3DRenderLib.Renderer]::Downsample2x($buf,240,192)
  # binarise at 50% then write as 120x96 grey PNG
  $n=120*96; $out=New-Object byte[] $n
  for($i=0;$i -lt $n;$i++){ $out[$i]= if($m120[$i*4] -gt 127){255}else{0} }
  $cov=0; foreach($v in $out){ if($v -gt 127){$cov++} }
  $path = Join-Path $OutDir ($s.cell + '_mask120.pgm')
  # plain PGM: trivial, exact, no library loss
  $bytes = New-Object System.Collections.Generic.List[byte]
  $hdr = [Text.Encoding]::ASCII.GetBytes("P5`n120 96`n255`n")
  $bytes.AddRange($hdr); $bytes.AddRange($out)
  [IO.File]::WriteAllBytes($path, $bytes.ToArray())
  Write-Host ('{0,-11} coverage={1,5:N1}%  -> {2}' -f $s.cell, (100.0*$cov/$n), $path)
}
