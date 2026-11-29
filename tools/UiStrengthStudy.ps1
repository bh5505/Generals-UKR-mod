# UiStrengthStudy.ps1 - how much grade is too much? Render a strength ladder and compare
# against the untouched base art. The decision must be made by looking, not by taste.
param([string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\crop\strength_study.png')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$cases = @(
  @{ N='Scorpion';  T='SUUserInterface512_003.tga'; L=435; Tp=445; R=495; B=493 },
  @{ N='Technical'; T='SUUserInterface512_004.tga'; L=63;  Tp=51;  R=123; B=99  },
  @{ N='Marauder';  T='SUUserInterface512_003.tga'; L=438; Tp=295; R=498; B=343 },
  @{ N='HQ';        T='SUUserInterface512_003.tga'; L=1;   Tp=393; R=61;  B=441 },
  @{ N='BattleBus'; T='SUUserInterface512_004.tga'; L=311; Tp=151; R=371; B=199 }
)
$strengths = @(0.0, 0.25, 0.45, 0.65, 0.92)
$cw = 60; $chh = 48; $scale = 5
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cw*$scale*$strengths.Count + 8), [int]($chh*$scale*$cases.Count + 8))
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(255,24,24,28))
$ri = 0
foreach ($cs in $cases) {
  $ci = 0
  foreach ($st in $strengths) {
    $img = CLoadBase 'C:\Users\libby\Default Project\mod\work\ui\base' $cs.T $cs.L $cs.Tp $cs.R $cs.B
    CGrade $img $st | Out-Null
    CVignette $img 0.20
    $ox = ($ci * $cw + 4) * $scale; $oy = ($ri * $chh + 4) * $scale
    for ($y = 0; $y -lt $chh; $y++) {
      for ($x = 0; $x -lt $cw; $x++) {
        $c = $img.Px[$y*$cw+$x]
        if ((($c -shr 24) -band 0xFF) -eq 0) { continue }
        $br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
        $gfx.FillRectangle($br, ($ox+$x*$scale), ($oy+$y*$scale), $scale, $scale)
        $br.Dispose()
      }
    }
    $ci++
  }
  $ri++
}
$gfx.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out"
"columns (grade strength): " + ($strengths -join ', ')
"rows: " + (($cases | ForEach-Object { $_.N }) -join ', ')
