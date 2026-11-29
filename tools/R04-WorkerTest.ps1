# R04-WorkerTest.ps1 - does UKRW1WORKER + its external skeleton render a usable figure?
# It carries NO animation chunks, so the question is whether the BIND pose is usable.
param([string]$OutDir = 'mod\work\ui\render\r04wrk')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$p){
  $b=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $r=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$b.LockBits($r,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bg=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bg[$i]=$px[$i+2];$bg[$i+1]=$px[$i+1];$bg[$i+2]=$px[$i];$bg[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bg,0,$bd.Scan0,$w*$h*4)
  $b.UnlockBits($bd); $b.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}
$RW=480;$RH=384
$cases = @(
  @{ t='worker_skel'; m='UKRW1WORKER.w3d'; sk='UIWRKR_SKL.W3D'; hide='BOX MINED_SKIN'; az=200 },
  @{ t='worker_skel_e'; m='UKRW1WORKER.w3d'; sk='UIWRKR_SKL.W3D'; hide='BOX MINED_SKIN'; az=250 },
  @{ t='worker_noskel'; m='UKRW1WORKER.w3d'; sk=''; hide=''; az=200 },
  @{ t='worker_skel_nohide'; m='UKRW1WORKER.w3d'; sk='UIWRKR_SKL.W3D'; hide=''; az=200 }
)
foreach ($c in $cases) {
  $skp=''
  if ($c.sk) { $skp = Join-Path 'mod\work\ui\render\skel' $c.sk }
  $r = Invoke-W3DRender -Model ('mod\uk\Art\W3D\' + $c.m) -TexDir 'mod\uk\Art\Textures' -Skeleton $skp -Hide $c.hide `
        -W $RW -H $RH -Az ([double]$c.az) -El 8 -Fill 0.96 -Horizon 0.55 `
        -Amb 0.88 -Key 0.72 -FillL 0.46 -Cap 255 -Sharpen 0.0 -Outline 1 `
        -Scene dusk -Rim 0.40 -SceneSeed 3.7 -Focal 9.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
        -Bands 4 -UpBias 0.55 -SpecK 0.22 -Desat 0.30 -BaseVal 148
  $p240=[W3DRenderLib.Renderer]::Downsample2x($r.Px,$RW,$RH)
  $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
  $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
  $bw=240;$bh=192;$big=New-Object byte[] ($bw*$bh*4)
  for($y=0;$y -lt $bh;$y++){for($x=0;$x -lt $bw;$x++){
    $so=(([int]($y/4))*60+[int]($x/4))*4; $do=(($y*$bw)+$x)*4
    $big[$do]=$p[$so];$big[$do+1]=$p[$so+1];$big[$do+2]=$p[$so+2];$big[$do+3]=255}}
  SavePng $big $bw $bh (Join-Path $OutDir ($c.t + '.png'))
  Write-Host ('{0,-22} faces={1,-4} meshes={2,-3} missing={3} notes={4}' -f $c.t,$r.Faces,$r.MeshesUsed,$r.TexturesMissing,$r.Notes)
}
