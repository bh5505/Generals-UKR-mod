# r6-banded.ps1 - attempt the "stencil language" (flat N-tone, ink outline, dark plate)
# driven by REAL W3D geometry instead of hand-drawn glyphs.
# Produces 120x96 and 60x48 native cells.
param(
  [string]$Id = 'T72',
  [string]$Model = 'mod\uk\Art\W3D\UKRL2TANK.w3d',
  [string]$Hide = 'UKRL2TANK.L2MISSLERACK01',
  [double]$Az = 205, [double]$El = 28, [double]$Fill = 0.90,
  [int]$Bands = 4,
  [double]$BaseVal = 118,
  [double]$Desat = 0.55,
  [double]$Amb = 0.62, [double]$KeyS = 0.78, [double]$FillL = 0.40,
  [double]$Rim = 0.30, [double]$BgTone = 2,
  [double]$SpecK = 0.0, [double]$Sharpen = 0.0,
  [string]$OutDir = 'mod\work\review-ring\r6\render'
)
$ErrorActionPreference='Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$guard = 0
while ($guard -lt 10 -and -not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) { $root = Split-Path -Parent $root; $guard++ }
. (Join-Path $root 'tools\W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$tex = Join-Path $root 'mod\uk\Art\Textures'

$sp = @{ Model = (Join-Path $root $Model); TexDir = $tex; Hide = $Hide
         W = 240; H = 192; Az = $Az; El = $El; Fill = $Fill; Horizon = 0.55
         Amb = $Amb; Key = $KeyS; FillL = $FillL; Cap = 255.0
         Sharpen = $Sharpen; Outline = 1; Scene = 'dusk'; Rim = $Rim
         Bands = $Bands; BaseVal = $BaseVal; Desat = $Desat
         BgTone = $BgTone; SpecK = $SpecK; GroundBlur = 0.8 }
$r = Invoke-W3DRender @sp
if ($r.Px.Length -eq 0) { throw 'render failed' }
$p120 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, 240, 192)
$p60  = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_band_240.tga')), 240, 192, $r.Px)
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_band_120.tga')), 120, 96, $p120)
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_band_60.tga')), 60, 48, $p60)
Write-Host ("{0}: faces={1} meshes={2} miss={3} lum={4:N0}-{5:N0}" -f $Id,$r.Faces,$r.MeshesUsed,$r.TexturesMissing,$r.MinLum,$r.MaxLum)
