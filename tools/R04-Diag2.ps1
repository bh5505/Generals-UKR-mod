# R04-Diag2.ps1 - camera/framing diagnostic: sweep fill+elevation for a building and a vehicle,
# and report the renderer's own bbox/scale numbers so a framing bug is visible, not guessed.
param(
  [string]$OutDir = 'mod\work\ui\render\r04diag2'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'

$cases = @(
  'cmdhq|UkrCmdHQ.w3d|210|2|0.62',
  'cmdhq|UkrCmdHQ.w3d|210|18|0.80',
  'cmdhq|UkrCmdHQ.w3d|210|32|0.92',
  'pal|UKRP1PAL.w3d|210|2|0.62',
  'pal|UKRP1PAL.w3d|210|18|0.80',
  'pal|UKRP1PAL.w3d|210|32|0.92',
  'truck|UKRY1HIMARS.w3d|205|4|0.66',
  'truck|UKRY1HIMARS.w3d|205|14|0.80',
  'truck|UKRY1HIMARS.w3d|205|26|0.92'
)
foreach ($c in $cases) {
  $p = $c -split '\|'
  $n = $p[0]; $m = $p[1]; $az = [double]$p[2]; $el = [double]$p[3]; $f = [double]$p[4]
  $tag = ('{0}_el{1}_f{2}' -f $n, $el, ($f.ToString('0.00') -replace '\.',''))
  $r = Invoke-W3DRender -Model (Join-Path $w3d $m) -TexDir $tex -W 240 -H 192 -Az $az -El $el `
        -Fill $f -Horizon 0.55 -Amb 0.72 -Key 0.95 -FillL 0.45 -Cap 210 -Sharpen 0.6 -Outline 1 -Scene dusk -Rim 0.30
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ($tag + '.png'))
  Write-Host ('{0,-34} faces={1,-5} meshes={2,-3} lum {3:N1}..{4:N1} notes={5}' -f $tag, $r.Faces, $r.MeshesUsed, $r.MinLum, $r.MaxLum, $r.Notes)
}
