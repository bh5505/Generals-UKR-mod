# UiGlyphStudy.ps1 - check the tryzub at the sizes the UI actually uses.
# Compares the literal Grade-A asset against the explicit small-size reduction.
param([string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\crop\glyph_study.png')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')

$sizes = @(10, 14, 18, 20, 22, 24, 28, 32, 48, 96)
$modes = @('A-literal', 'small', 'dispatcher')

$cellW = 96; $cellH = 96
$cols = $sizes.Count
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cellW * $cols), [int]($cellH * $modes.Count))
$ri = 0
foreach ($md in $modes) {
  $ci = 0
  foreach ($sz in $sizes) {
    $img = UImg $cellW $cellH (UArgb 255 26 26 30)
    URectAA $img 2 2 92 92 $script:UkrBlue
    $cx = 48.0; $cy = 48.0
    switch ($md) {
      'A-literal'  { UTrident $img $cx $cy $sz $script:UkrYellow 'A' }
      'small'      { UTridentSmall $img $cx $cy $sz $script:UkrYellow }
      'dispatcher' { UTridentAny $img $cx $cy $sz $script:UkrYellow }
    }
    for ($y = 0; $y -lt $cellH; $y++) {
      for ($x = 0; $x -lt $cellW; $x++) {
        $c = $img.Px[$y * $cellW + $x]
        $bmp.SetPixel($ci * $cellW + $x, $ri * $cellH + $y, [System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
      }
    }
    $ci++
  }
  $ri++
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out"
"columns (glyph height px): " + ($sizes -join ', ')
"rows: " + ($modes -join ', ')
