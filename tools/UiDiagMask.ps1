# UiDiagMask.ps1 - visualise the background mask so we can SEE whether segmentation is right.
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\ui\crop',
  [double]$Tol = 0.24
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$cases = @(
  @{ N = 'SUScorpion';     T = 'SUUserInterface512_003.tga'; L=435; Tp=445; R=495; B=493 },
  @{ N = 'SUTechnical';    T = 'SUUserInterface512_004.tga'; L=63;  Tp=51;  R=123; B=99  },
  @{ N = 'SUBattleBus';    T = 'SUUserInterface512_004.tga'; L=311; Tp=151; R=371; B=199 },
  @{ N = 'SUHeadquarters'; T = 'SUUserInterface512_003.tga'; L=1;   Tp=393; R=61;  B=441 },
  @{ N = 'SUMarauder';     T = 'SUUserInterface512_003.tga'; L=438; Tp=295; R=498; B=343 },
  @{ N = 'SUWorker';       T = 'SUUserInterface512_004.tga'; L=187; Tp=101; R=247; B=149 }
)
# contact sheet: for each case, original | mask overlay | subject-only on magenta
$cellW = 60; $cellH = 48; $scale = 5
$cols = 3
$rowsN = $cases.Count
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cellW*$scale*$cols + 12), [int]($cellH*$scale*$rowsN + 12))
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,20,20,24))
$ri = 0
foreach ($c in $cases) {
  $img = CLoadBase $TexDir $c.T $c.L $c.Tp $c.R $c.B
  $bgm = CBgMask $img $Tol
  $variants = @()
  $variants += ,$img
  # mask overlay: subject tinted green, bg tinted red
  $ov = UImg $img.W $img.H 0
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $cc = $img.Px[$i]
    $l = [int](ULum $cc)
    if ($bgm.M[$i]) { $ov.Px[$i] = (UArgb 255 ([int]($l*0.5)) ([int]($l*0.25)) ([int]($l*0.25))) }
    else { $ov.Px[$i] = (UArgb 255 ([int]($l*0.25)) ([int]($l*0.65)) ([int]($l*0.30))) }
  }
  $variants += ,$ov
  # subject only on magenta
  $so = UImg $img.W $img.H (UArgb 255 200 0 200)
  for ($i = 0; $i -lt $img.Px.Length; $i++) { if (-not $bgm.M[$i]) { $so.Px[$i] = $img.Px[$i] } }
  $variants += ,$so

  $vi = 0
  foreach ($v in $variants) {
    $ox = ($vi * $cellW + 2) * $scale
    $oy = ($ri * $cellH + 2) * $scale
    for ($y = 0; $y -lt $cellH; $y++) {
      for ($x = 0; $x -lt $cellW; $x++) {
        $cc = $v.Px[$y * $cellW + $x]
        $col = [System.Drawing.Color]::FromArgb(255, (($cc -shr 16) -band 0xFF), (($cc -shr 8) -band 0xFF), ($cc -band 0xFF))
        $b = New-Object System.Drawing.SolidBrush -ArgumentList $col
        $g.FillRectangle($b, ($ox + $x*$scale), ($oy + $y*$scale), $scale, $scale)
        $b.Dispose()
      }
    }
    $vi++
  }
  $ri++
}
$g.Dispose()
New-Item -ItemType Directory -Force $OutDir | Out-Null
$bmp.Save((Join-Path $OutDir 'mask_check.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote mask_check.png  rows: " + (($cases | ForEach-Object { $_.N }) -join ', ')
