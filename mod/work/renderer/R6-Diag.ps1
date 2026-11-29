# R6-Diag.ps1 - is the rasterizer actually sampling the atlas textures?
# Renders one tank large with FlipV 0 / 1 / and mask, so a human can see whether the
# texture detail lands. Diagnostic only; writes into mod\work\renderer\diag\.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$OutDir = Join-Path $root 'mod\work\renderer\diag'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

function SavePng([byte[]]$px,[int]$pxW,[int]$pxH,[string]$path){
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $pxW,$pxH
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0,0,$pxW,$pxH
  $bd = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $n=$pxW*$pxH*4; $bgra=New-Object byte[] $n
  for($i=0;$i -lt $n;$i+=4){$bgra[$i]=$px[$i+2];$bgra[$i+1]=$px[$i+1];$bgra[$i+2]=$px[$i];$bgra[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bgra,0,$bd.Scan0,$n)
  $bmp.UnlockBits($bd); $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

$mp = Join-Path $w3dDir 'UKRL1TANK.w3d'
foreach ($fv in @(0,1)) {
  $r = Invoke-W3DRender -Model $mp -TexDir $texDir -W 480 -H 384 -Az 240 -El 30 -Fill 0.90 `
      -Horizon 0.55 -Amb 0.75 -Key 1.0 -FillL 0.45 -Cap 255 -Bands 0 -Desat 0.0 -BaseVal 128 `
      -BgTone 1 -GroundBlur 1.0 -Smooth 1 -Outline 0 -Focal 7.0 -FlipV $fv
  Write-Host ('FlipV={0} px={1} faces={2} miss={3} notes={4}' -f $fv,$r.Px.Length,$r.Faces,$r.TexturesMissing,$r.Notes)
  if ($r.Px.Length -gt 0) { SavePng $r.Px 480 384 (Join-Path $OutDir ('t64_flipv' + $fv + '_480.png')) }
}

# debug mode 1 = paint u,v,face-normal -> proves UVs exist
$rd = Invoke-W3DRender -Model $mp -TexDir $texDir -W 480 -H 384 -Az 240 -El 30 -Fill 0.90 -Dbg 1 -BgTone 1
Write-Host ('dbg px={0} faces={1}' -f $rd.Px.Length,$rd.Faces)
if ($rd.Px.Length -gt 0) { SavePng $rd.Px 480 384 (Join-Path $OutDir 't64_uvdebug_480.png') }

# what the atlas actually looks like (downscaled first - never read full res)
$atlas = Join-Path $texDir 'ukr_uvlitetank.tga'
if (Test-Path $atlas) {
  $b=0;$hh=0
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $root 'mod\work\renderer\R6Images.cs'))) -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp
  $px = [R6Images]::ReadTgaTopDown($atlas,[ref]$b,[ref]$hh)
  Write-Host ('atlas ukr_uvlitetank.tga = {0}x{1}' -f $b,$hh)
  $bm = [R6Images]::RgbaToBitmap($px,$b,$hh)
  $small = [R6Images]::Resize($bm, 256, 256)
  $small.Save((Join-Path $OutDir 'atlas_uvlitetank_256.png'), [System.Drawing.Imaging.ImageFormat]::Png)
  $bm.Dispose(); $small.Dispose()
}
