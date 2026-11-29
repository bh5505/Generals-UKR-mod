# AD-tanks.ps1 -- native 120x96 sheet of duplicate GROUP 6 (4 tanks share one portrait)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing
$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'
$items = @(
  @('T72', 'ukr_ui_portraits.tga', 869, 201),
  @('Trophy', 'ukr_ui_portraits.tga', 1, 301),
  @('Abrams', 'ukr_ui_portraits.tga', 621, 301),
  @('T64', 'ukr_ui_portraits.tga', 745, 301)
)
$img = ReadTga (Join-Path $texDir 'ukr_ui_portraits.tga')
$sw = $img.W; $px = $img.Px
$pad = 2
$bmp = New-Object System.Drawing.Bitmap((4 * (120 + $pad) + $pad), (96 + 2 * $pad))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 32, 32, 36))
for ($i = 0; $i -lt $items.Count; $i++) {
  $L = [int]$items[$i][2]; $T = [int]$items[$i][3]
  $cx = $pad + $i * (120 + $pad)
  for ($y = 0; $y -lt 96; $y++) {
    for ($x = 0; $x -lt 120; $x++) {
      $v = $px[($T + $y) * $sw + ($L + $x)]
      if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
      $bmp.SetPixel($cx + $x, $pad + $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
    }
  }
}
$out = Join-Path $PSScriptRoot 'AD-TANKS-NATIVE.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $out  order: T72 | Trophy | Abrams | T64  (native 120x96)"
