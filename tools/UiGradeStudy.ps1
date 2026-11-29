# UiGradeStudy.ps1 - render several grade variants side by side and pick the one that
# reads Ukrainian without destroying the subject. Numbers in the report cite this study.
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\crop\grade_study.png'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

# ---- candidate grades -------------------------------------------------------
# A: pure global cool-balance, saturation retained. Keeps tan reading as tan.
function GradeA($img) {
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]; if ((UA $c) -eq 0) { continue }
    $r = UR $c; $g = UG $c; $b = UB $c
    $l = ULum $c
    $t = $l / 255.0
    $r = $r - 26 * $t - 6
    $g = $g - 4 * $t
    $b = $b + 30 * $t + 8
    $img.Px[$i] = (UArgb (UA $c) ([int][Math]::Max(0,[Math]::Min(255,$r))) ([int][Math]::Max(0,[Math]::Min(255,$g))) ([int][Math]::Max(0,[Math]::Min(255,$b))))
  }
}
# B: desaturate 30% then cool-balance. The "studio" look most RTS UIs use.
function GradeB($img) {
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]; if ((UA $c) -eq 0) { continue }
    $l = ULum $c
    $r = UR $c * 0.72 + $l * 0.28
    $g = UG $c * 0.72 + $l * 0.28
    $b = UB $c * 0.72 + $l * 0.28
    $t = $l / 255.0
    $r = $r - 22 * $t - 4
    $g = $g - 2 * $t
    $b = $b + 26 * $t + 10
    $img.Px[$i] = (UArgb (UA $c) ([int][Math]::Max(0,[Math]::Min(255,$r))) ([int][Math]::Max(0,[Math]::Min(255,$g))) ([int][Math]::Max(0,[Math]::Min(255,$b))))
  }
}
# C: hue-shift orange->cool only where the pixel is BOTH bright and orange (sand & sky haze).
#    Keeps dark/olive hardware exactly as drawn. No connectivity, so it cannot leak.
function GradeC($img) {
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]; if ((UA $c) -eq 0) { continue }
    $r = UR $c; $g = UG $c; $b = UB $c
    $l = ULum $c
    $t = $l / 255.0
    # orange-ness: red clearly dominant over blue, and mid-to-bright
    $orange = [Math]::Max(0.0, [Math]::Min(1.0, (($r - $b) / 90.0))) * [Math]::Max(0.0, [Math]::Min(1.0, ($t - 0.22) / 0.4))
    $orange = [Math]::Min(1.0, $orange * 1.25)
    $tr = $l * 0.88; $tg = $l * 0.95; $tb = $l * 1.10
    $r = $r * (1 - $orange * 0.88) + $tr * $orange * 0.88
    $g = $g * (1 - $orange * 0.88) + $tg * $orange * 0.88
    $b = $b * (1 - $orange * 0.88) + $tb * $orange * 0.88
    $r = $r - 6 * $t; $b = $b + 10 * $t
    $img.Px[$i] = (UArgb (UA $c) ([int][Math]::Max(0,[Math]::Min(255,$r))) ([int][Math]::Max(0,[Math]::Min(255,$g))) ([int][Math]::Max(0,[Math]::Min(255,$b))))
  }
}
# D: C plus a hard environment darkening keyed on orange-ness (so the ground recedes but the
#    vehicle keeps its exposure).
function GradeD($img) {
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]; if ((UA $c) -eq 0) { continue }
    $r = UR $c; $g = UG $c; $b = UB $c
    $l = ULum $c
    $t = $l / 255.0
    $orange = [Math]::Max(0.0, [Math]::Min(1.0, (($r - $b) / 90.0))) * [Math]::Max(0.0, [Math]::Min(1.0, ($t - 0.22) / 0.4))
    $orange = [Math]::Min(1.0, $orange * 1.25)
    $tr = $l * 0.86; $tg = $l * 0.94; $tb = $l * 1.12
    $r = $r * (1 - $orange * 0.90) + $tr * $orange * 0.90
    $g = $g * (1 - $orange * 0.90) + $tg * $orange * 0.90
    $b = $b * (1 - $orange * 0.90) + $tb * $orange * 0.90
    $k = 1.0 - 0.30 * $orange
    $r = $r * $k - 4 * $t; $g = $g * $k; $b = $b * $k + 10 * $t
    $img.Px[$i] = (UArgb (UA $c) ([int][Math]::Max(0,[Math]::Min(255,$r))) ([int][Math]::Max(0,[Math]::Min(255,$g))) ([int][Math]::Max(0,[Math]::Min(255,$b))))
  }
}

$cases = @(
  @{ N='Scorpion';  T='SUUserInterface512_003.tga'; L=435; Tp=445; R=495; B=493 },
  @{ N='Technical'; T='SUUserInterface512_004.tga'; L=63;  Tp=51;  R=123; B=99  },
  @{ N='BattleBus'; T='SUUserInterface512_004.tga'; L=311; Tp=151; R=371; B=199 },
  @{ N='HQ';        T='SUUserInterface512_003.tga'; L=1;   Tp=393; R=61;  B=441 },
  @{ N='Marauder';  T='SUUserInterface512_003.tga'; L=438; Tp=295; R=498; B=343 }
)
$grades = @(
  @{ N='0 base';   F=$null },
  @{ N='A cool';   F='GradeA' },
  @{ N='B studio'; F='GradeB' },
  @{ N='C hue';    F='GradeC' },
  @{ N='D hue+dk'; F='GradeD' }
)
$cw = 60; $chh = 48; $scale = 4
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cw*$scale*$grades.Count + 8), [int]($chh*$scale*$cases.Count + 8))
$g2 = [System.Drawing.Graphics]::FromImage($bmp)
$g2.Clear([System.Drawing.Color]::FromArgb(255,24,24,28))
$ri = 0
foreach ($cs in $cases) {
  $ci = 0
  foreach ($gr in $grades) {
    $img = CLoadBase $TexDir $cs.T $cs.L $cs.Tp $cs.R $cs.B
    if ($gr.F) { & $gr.F $img }
    $ox = $ci * $cw * $scale + 4; $oy = $ri * $chh * $scale + 4
    for ($y = 0; $y -lt $chh; $y++) {
      for ($x = 0; $x -lt $cw; $x++) {
        $c = $img.Px[$y*$cw+$x]
        $col = [System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
        $br = New-Object System.Drawing.SolidBrush -ArgumentList $col
        $g2.FillRectangle($br, ($ox+$x*$scale), ($oy+$y*$scale), $scale, $scale)
        $br.Dispose()
      }
    }
    $ci++
  }
  $ri++
}
$g2.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out"
"columns: " + (($grades | ForEach-Object { $_.N }) -join ' | ')
"rows   : " + (($cases  | ForEach-Object { $_.N }) -join ', ')
