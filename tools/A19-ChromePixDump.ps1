# A19-ChromePixDump.ps1 - dump exact pixel values at probe points.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\DdsOps.ps1')
$logo = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_logo.tga')
foreach ($pt in @(@(70,10), @(70,58), @(70,100), @(20,58), @(135,58))) {
  $p = $logo.Px[$pt[1] * $logo.W + $pt[0]]
  Write-Host ('logo({0},{1}) a={2} rgb=({3},{4},{5})' -f $pt[0], $pt[1], (($p -shr 24) -band 0xFF), (($p -shr 16) -band 0xFF), (($p -shr 8) -band 0xFF), ($p -band 0xFF))
}
$base = ReadTga (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_base.tga')
foreach ($pt in @(@(400,56), @(400,60), @(400,77), @(100,150), @(700,150), @(400,250))) {
  $p = $base.Px[$pt[1] * $base.W + $pt[0]]
  Write-Host ('base({0},{1}) a={2} rgb=({3},{4},{5})' -f $pt[0], $pt[1], (($p -shr 24) -band 0xFF), (($p -shr 16) -band 0xFF), (($p -shr 8) -band 0xFF), ($p -band 0xFF))
}
