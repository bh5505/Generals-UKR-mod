# R04-Diag.ps1 - diagnostic: render one model across a sweep of fill/light settings into a grid.
param(
  [string]$Model = 'UKRI1REBEL.w3d',
  [string]$Skeleton = '',
  [string]$Hide = '',
  [string]$OutDir = 'mod\work\ui\render\r04diag',
  [double]$Az = 210, [double]$El = 15
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skp = ''
if ($Skeleton) { $skp = Join-Path 'mod\work\ui\render\skel' $Skeleton }
$fills = @(0.62, 0.72, 0.82, 0.90)
foreach ($f in $fills) {
  $r = Invoke-W3DRender -Model (Join-Path $w3d $Model) -TexDir $tex -Skeleton $skp -Hide $Hide `
        -W 300 -H 240 -Az $Az -El $El -Fill $f -Horizon 0.55 -Amb 0.55 -Key 0.85 -FillL 0.40 -Cap 200 `
        -Sharpen 0.85 -Outline 1 -Scene dusk -Rim 0.38
  $tag = ('fill{0:N2}' -f $f).Replace('.', '')
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ($tag + '.png'))
  Write-Host ('fill={0} faces={1} meshes={2} lum {3:N1}..{4:N1}' -f $f, $r.Faces, $r.MeshesUsed, $r.MinLum, $r.MaxLum)
}
# and a couple of lighting variants at 0.72
foreach ($cfg in @('a|0.35|0.55|0.20', 'b|0.55|0.95|0.45', 'c|0.70|0.70|0.35')) {
  $p = $cfg -split '\|'
  $r = Invoke-W3DRender -Model (Join-Path $w3d $Model) -TexDir $tex -Skeleton $skp -Hide $Hide `
        -W 300 -H 240 -Az $Az -El $El -Fill 0.72 -Horizon 0.55 -Amb ([double]$p[1]) -Key ([double]$p[2]) -FillL ([double]$p[3]) -Cap 200 `
        -Sharpen 0.85 -Outline 1 -Scene dusk -Rim 0.38
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ('lit-' + $p[0] + '.png'))
  Write-Host ('lit-{0} amb={1} key={2} fill={3} lum {4:N1}..{5:N1}' -f $p[0], $p[1], $p[2], $p[3], $r.MinLum, $r.MaxLum)
}
