# R6-RenderBest.ps1 - the rasterizer's BEST honest shot, two looks, for the A/B.
#   look 'flat'  = the R04 value-banded production look that actually shipped
#   look 'photo' = fully textured, no banding, no desaturation, strong key + outline
# Writes only into mod\work\renderer\best\.
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -AssemblyName System.Drawing

$OutDir = Join-Path $root 'mod\work\renderer\best'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$subjects = @(
  @{ cell='T64';       model='UKRL1TANK.w3d'; cat='vehicle';  az=240; el=30; hide='' }
  @{ cell='T72';       model='UKRL2TANK.w3d'; cat='vehicle';  az=240; el=30; hide='UKRL2TANK.L2MISSLERACK01' }
  @{ cell='CmdCenter'; model='UkrCmdHQ.w3d';  cat='building'; az=205; el=28; hide='' }
  @{ cell='Rebel';     model='UKRI1REBEL.w3d';cat='infantry'; az=210; el=12; hide='' }
  @{ cell='Pickup';    model='UKRV1TECH.w3d'; cat='vehicle';  az=205; el=30; hide='' }
)

function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$path){
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $n=$w*$h*4; $bgra=New-Object byte[] $n
  for($i=0;$i -lt $n;$i+=4){$bgra[$i]=$px[$i+2];$bgra[$i+1]=$px[$i+1];$bgra[$i+2]=$px[$i];$bgra[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bgra,0,$bd.Scan0,$n)
  $bmp.UnlockBits($bd); $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

$ok=0
foreach ($s in $subjects) {
  $mp = Join-Path $w3dDir $s.model
  foreach ($look in @('flat','photo')) {
    if ($look -eq 'flat') {
      $r = Invoke-W3DRender -Model $mp -TexDir $texDir -Hide $s.hide -W 480 -H 384 `
        -Az $s.az -El $s.el -Fill 0.90 -Horizon 0.55 -Amb 0.62 -Key 0.88 -FillL 0.34 -Cap 255 `
        -Outline 1 -Scene dusk -Rim 0.62 -SceneSeed 0 -Focal 8.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
        -Bands 4 -UpBias 0.55 -SpecK 0.30 -Desat 0.35 -BaseVal 126
    } else {
      $r = Invoke-W3DRender -Model $mp -TexDir $texDir -Hide $s.hide -W 960 -H 768 `
        -Az $s.az -El $s.el -Fill 0.90 -Horizon 0.55 -Amb 0.55 -Key 0.95 -FillL 0.35 -Cap 240 `
        -Sharpen 1.0 -Outline 1 -Scene dusk -Rim 0.45 -SceneSeed 0 -Focal 7.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
        -Bands 0 -UpBias 0.35 -SpecK 0.55 -Desat 0.10 -BaseVal 128
    }
    if ($r.Px.Length -eq 0) { Write-Host ('FAILED ' + $s.cell + ' ' + $look); continue }
    # downsample by halving until each target, then final halving to the delivered sizes
    $buf = $r.Px; $bw = $r.W; $bh = $r.H
    while ($bw -gt 240) { $buf = [W3DRenderLib.Renderer]::Downsample2x($buf, $bw, $bh); $bw = [int]($bw/2); $bh = [int]($bh/2) }
    if ($bw -ne 240) { Write-Host ('  unexpected mid size ' + $bw); }
    $p120 = [W3DRenderLib.Renderer]::Downsample2x($buf, 240, 192)
    SavePng $p120 120 96 (Join-Path $OutDir ($s.cell + '_' + $look + '_120.png'))
    $p60 = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
    SavePng $p60 60 48 (Join-Path $OutDir ($s.cell + '_' + $look + '_60.png'))
    Write-Host ('{0,-11} {1,-6} faces={2,-5} miss={3}' -f $s.cell,$look,$r.Faces,$r.TexturesMissing)
    $ok++
  }
}
Write-Host ('wrote ' + $ok + ' pairs -> ' + $OutDir)
