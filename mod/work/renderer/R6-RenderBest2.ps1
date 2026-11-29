# R6-RenderBest2.ps1 - best honest raster attempt #2: texture-detail preserving, no banding.
# ShadeBands=1 enters the detail-renormalisation branch but SKIPS the N-band quantisation,
# so the atlas detail survives while its dark mean is lifted to BaseVal.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$OutDir = Join-Path $root 'mod\work\renderer\best2'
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
# BaseVal / desat per subject family: vehicles need the biggest lift, buildings are already mid.
$tune = @{ T64=@(170,0.45); T72=@(170,0.45); CmdCenter=@(150,0.30); Rebel=@(185,0.35); Pickup=@(175,0.40) }

function SavePng([byte[]]$px,[int]$pw,[int]$ph,[string]$path){
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $pw,$ph
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0,0,$pw,$ph
  $bd = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $n=$pw*$ph*4; $bgra=New-Object byte[] $n
  for($i=0;$i -lt $n;$i+=4){$bgra[$i]=$px[$i+2];$bgra[$i+1]=$px[$i+1];$bgra[$i+2]=$px[$i];$bgra[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bgra,0,$bd.Scan0,$n)
  $bmp.UnlockBits($bd); $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

foreach ($s in $subjects) {
  $bv = $tune[$s.cell][0]; $ds = $tune[$s.cell][1]
  $r = Invoke-W3DRender -Model (Join-Path $w3dDir $s.model) -TexDir $texDir -Hide $s.hide `
      -W 960 -H 768 -Az $s.az -El $s.el -Fill 0.90 -Horizon 0.55 `
      -Amb 0.62 -Key 0.95 -FillL 0.38 -Cap 235 -Sharpen 0.9 -Outline 1 `
      -Scene dusk -Rim 0.50 -SceneSeed 0 -Focal 7.5 -Smooth 1 -BgTone 1 -GroundBlur 0.70 `
      -Bands 1 -UpBias 0.45 -SpecK 0.40 -Desat $ds -BaseVal $bv
  if ($r.Px.Length -eq 0) { Write-Host ('FAILED ' + $s.cell); continue }
  $buf=$r.Px; $bw=$r.W; $bh=$r.H
  while ($bw -gt 240) { $buf=[W3DRenderLib.Renderer]::Downsample2x($buf,$bw,$bh); $bw=[int]($bw/2); $bh=[int]($bh/2) }
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($buf,240,192)
  SavePng $p120 120 96 (Join-Path $OutDir ($s.cell + '_120.png'))
  $p60 = [W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
  SavePng $p60 60 48 (Join-Path $OutDir ($s.cell + '_60.png'))
  Write-Host ('{0,-11} faces={1} miss={2} base={3} desat={4}' -f $s.cell,$r.Faces,$r.TexturesMissing,$bv,$ds)
}
Write-Host ('-> ' + $OutDir)
