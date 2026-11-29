# UiTestCameo.ps1 - quick visual iteration on a few cameos before the full batch.
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\ui\crop'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

function Mk($tex, $l, $t, $r, $b, $tier, $rot) {
  $img = CLoadBase $TexDir $tex $l $t $r $b
  CGrade $img
  CVignette $img 0.26
  CMarkings $img $tier '23' $rot
  CGrain $img 3.5 11
  return $img
}

CSavePng (Mk 'SUUserInterface512_003.tga' 435 445 495 493 'hardware' -5) (Join-Path $OutDir 't_scorpion.png') 8
CSavePng (Mk 'SUUserInterface512_004.tga' 63 51 123 99 'hardware' 6) (Join-Path $OutDir 't_technical.png') 8
CSavePng (Mk 'SUUserInterface512_004.tga' 311 151 371 199 'hardware' -3) (Join-Path $OutDir 't_battlebus.png') 8
CSavePng (Mk 'SUUserInterface512_003.tga' 1 393 61 441 'building' 0) (Join-Path $OutDir 't_hq.png') 8
CSavePng (Mk 'SUUserInterface512_003.tga' 438 295 498 343 'hardware' 4) (Join-Path $OutDir 't_marauder.png') 8

$i = CSilhouette 60 48 'rifle'; CMarkings $i 'none'; CGrain $i 3 17; CSavePng $i (Join-Path $OutDir 't_worker.png') 8
$i = CSilhouette 60 48 'rpg';   CMarkings $i 'none'; CGrain $i 3 19; CSavePng $i (Join-Path $OutDir 't_rpg.png') 8
$i = CSilhouette 60 48 'drone'; CMarkings $i 'none'; CGrain $i 3 23; CSavePng $i (Join-Path $OutDir 't_drone.png') 8
$i = CSilhouette 60 48 'medic'; CMarkings $i 'none'; CGrain $i 3 31; CSavePng $i (Join-Path $OutDir 't_medic.png') 8
"done"
