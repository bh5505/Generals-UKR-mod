# R6-Housecolor.ps1 - quantify the rasterizer's unsimulated housecolour.
# Hypothesis: the pale/white band on every vehicle render is the OkToChangeModelColor atlas
# region drawn at raw texture brightness instead of being tinted by the engine.
# Test: render the same tank twice, once hiding housecolor meshes, once not; compare the
# fraction of the subject that is "bright" (>150 lum).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

function BrightFrac($r) {
  $n = $r.W * $r.H; $bright = 0; $subj = 0
  for ($i=0;$i -lt $n;$i++) {
    $o=$i*4
    $lum = 0.299*$r.Px[$o] + 0.587*$r.Px[$o+1] + 0.114*$r.Px[$o+2]
    if ($lum -gt 150) { $bright++ }
  }
  return @{ bright=$bright; n=$n; frac=($bright/[double]$n) }
}

$md = [W3DRenderLib.ModelData]::LoadW3D((Join-Path $w3dDir 'UKRL1TANK.w3d'))
$hc = @()
foreach ($me in $md.Meshes) { if ($me.Name -match 'HOUSECOLOR') { $hc += ('UKRL1TANK.' + $me.Name) } }
Write-Host ('housecolor meshes in UKRL1TANK: ' + ($hc -join ' '))

$withHC = Invoke-W3DRender -Model (Join-Path $w3dDir 'UKRL1TANK.w3d') -TexDir $texDir -W 480 -H 384 `
  -Az 240 -El 30 -Fill 0.90 -Amb 0.62 -Key 0.95 -FillL 0.38 -Cap 235 -BgTone 1 -GroundBlur 1.0 `
  -Smooth 1 -Bands 1 -BaseVal 170 -Desat 0.45 -SpecK 0
$noHC = Invoke-W3DRender -Model (Join-Path $w3dDir 'UKRL1TANK.w3d') -TexDir $texDir -W 480 -H 384 `
  -Az 240 -El 30 -Fill 0.90 -Amb 0.62 -Key 0.95 -FillL 0.38 -Cap 235 -BgTone 1 -GroundBlur 1.0 `
  -Smooth 1 -Bands 1 -BaseVal 170 -Desat 0.45 -SpecK 0 -Hide ($hc -join ' ')

$a = BrightFrac $withHC
$b = BrightFrac $noHC
Write-Host ('  WITH housecolor   : faces={0,-4} bright(>150) = {1,6} of {2} ({3:P1})' -f $withHC.Faces,$a.bright,$a.n,$a.frac)
Write-Host ('  WITHOUT housecolor: faces={0,-4} bright(>150) = {1,6} of {2} ({3:P1})' -f $noHC.Faces,$b.bright,$b.n,$b.frac)
$drop = $a.bright - $b.bright
Write-Host ''
Write-Host ('  bright pixels removed by hiding housecolor: {0} ({1:P1} of the whole cell)' -f $drop, ($drop/[double]$a.n))
Write-Host ''
if ($drop -gt ($a.n * 0.02)) {
  Write-Host 'RESULT: CONFIRMED - the pale band is the unsimulated housecolour region.'
} else {
  Write-Host 'RESULT: NOT confirmed - brightness is not coming from housecolor meshes.'
}
