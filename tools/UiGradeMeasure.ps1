# UiGradeMeasure.ps1 - numeric check of what the grade actually does to background vs subject.
param([string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

function Report([string]$label, $img, [int]$l, [int]$t, [int]$r, [int]$b) {
  # background probe = the top-left 12x12 of the rect (always sand/sky on these plates)
  $sumR = 0.0; $sumG = 0.0; $sumB = 0.0; $n = 0
  for ($y = $t; $y -lt $t + 12; $y++) {
    for ($x = $l; $x -lt $l + 12; $x++) {
      $c = $img.Px[$y * $img.W + $x]
      $sumR += ($c -shr 16) -band 0xFF; $sumG += ($c -shr 8) -band 0xFF; $sumB += $c -band 0xFF; $n++
    }
  }
  $ar = $sumR/$n; $ag = $sumG/$n; $ab = $sumB/$n
  # saturation-ish measure: how far red leads blue
  "{0,-12} bg R={1,5:0.0} G={2,5:0.0} B={3,5:0.0}   red-blue={4,6:0.0}" -f $label, $ar, $ag, $ab, ($ar-$ab)
}

$cases = @(
  @{ N='Scorpion';  T='SUUserInterface512_003.tga'; L=435; Tp=445; R=495; B=493 },
  @{ N='HQ';        T='SUUserInterface512_003.tga'; L=1;   Tp=393; R=61;  B=441 },
  @{ N='BattleBus'; T='SUUserInterface512_004.tga'; L=311; Tp=151; R=371; B=199 }
)
foreach ($cs in $cases) {
  "=== $($cs.N)"
  $img0 = CLoadBase $TexDir $cs.T $cs.L $cs.Tp $cs.R $cs.B
  Report 'base' $img0 0 0 $img0.W $img0.H
  foreach ($st in @(0.45, 0.92)) {
    $img = CLoadBase $TexDir $cs.T $cs.L $cs.Tp $cs.R $cs.B
    CGrade $img $st | Out-Null
    Report ("grade $st") $img 0 0 $img.W $img.H
  }
  # what does COrangeW think of a typical sand pixel?
  $c = $img0.Px[3 * $img0.W + 3]
  $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b2 = $c -band 0xFF
  "  probe px RGB=$r,$g,$b2  COrangeW={0:0.000}" -f (COrangeW $r $g $b2)
  $bm = CBusyMap $img0
  "  busy at 3,3 = {0:0.000}" -f $bm.V[3 * $img0.W + 3]
}
