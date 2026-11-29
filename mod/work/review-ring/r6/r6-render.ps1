# r6-render.ps1 - render a subject at 240x192 with the exact-mask channel enabled.
# Writes <id>_full.tga (240x192), <id>_mask.tga (240x192), and 120x96 downsamples of both.
param(
  [string]$Id = 'T72',
  [string]$Model = 'mod\uk\Art\W3D\UKRL2TANK.w3d',
  [string]$Hide = '',
  [double]$Az = 205, [double]$El = 30, [double]$Fill = 0.86,
  [double]$Horizon = 0.55, [double]$Bias = 0,
  [double]$Amb = 0.50, [double]$KeyS = 0.80, [double]$FillL = 0.35,
  [string]$Scene = 'dusk', [double]$Rim = 0.38,
  [int]$Bands = 0, [double]$BaseVal = 92, [double]$Desat = 0.30,
  [string]$PivotRot = '',
  [string]$Skeleton = '',
  [string]$OutDir = 'mod\work\review-ring\r6\render'
)
$ErrorActionPreference='Stop'
# find the project root by walking up until tools\W3DRender.ps1 exists
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$guard = 0
while ($guard -lt 10 -and -not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) {
  $root = Split-Path -Parent $root; $guard++
}
if (-not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) { throw 'project root not found' }
. (Join-Path $root 'tools\W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$tex = 'mod\uk\Art\Textures'

function Down2([byte[]]$px, [int]$w, [int]$h) { return [W3DRenderLib.Renderer]::Downsample2x($px, $w, $h) }

$base = @{
  Model = $Model; TexDir = $tex; Hide = $Hide; W = 240; H = 192
  Az = $Az; El = $El; Fill = $Fill; Horizon = $Horizon; Bias = $Bias
  Amb = $Amb; Key = $KeyS; FillL = $FillL; Cap = 200.0
  Sharpen = 0.85; Outline = 1; Scene = $Scene; Rim = $Rim
  Bands = $Bands; BaseVal = $BaseVal; Desat = $Desat
}
if ($PivotRot) { $base.PivotRot = $PivotRot }
if ($Skeleton) { $base.Skeleton = $Skeleton }

# 1) full colour render
$r = Invoke-W3DRender @base
if ($r.Px.Length -eq 0) { throw ('render failed: ' + $Id) }
$p120 = Down2 $r.Px 240 192
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_full.tga')), 240, 192, $r.Px)
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_120.tga')), 120, 96, $p120)

# 2) exact silhouette mask (zbuffer coverage)
$m = Invoke-W3DRender @base -Mask 1
$m120raw = Down2 $m.Px 240 192
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_mask.tga')), 240, 192, $m.Px)
[W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($Id + '_mask120.tga')), 120, 96, $m120raw)

Write-Host ("{0}: faces={1} meshes={2} miss={3} lum={4:N0}-{5:N0} notes={6}" -f $Id, $r.Faces, $r.MeshesUsed, $r.TexturesMissing, $r.MinLum, $r.MaxLum, $r.Notes)
Write-Host ("  -> " + $OutDir + '\' + $Id + '_{full,120,mask,mask120}.tga')
