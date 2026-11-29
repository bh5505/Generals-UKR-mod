# AD-cameo-native.ps1 -- build a NATIVE-SIZE contact sheet (no upscale) of the worst-offender
# duplicate groups, so judgement is made at exactly the size the player sees.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'

# name, sheet, L, T, W, H  -- coords from AD-final-audit.csv / AD-sci-census.csv
$items = @(
  @('UkrSAScout', 'ukr_ui_cameos.tga', 141, 37, 60, 48),
  @('UkrSUHijacker', 'ukr_ui_cameos.tga', 1, 37, 60, 48),
  @('UkrSUScudLauncher', 'ukr_ui_cameos.tga', 311, 1, 60, 48),
  @('UkrSNMig', 'ukr_ui_cameos.tga', 249, 1, 60, 48),
  @('UkrSAArtillery', 'ukr_ui_cameos.tga', 63, 1, 60, 48),
  @('ukr_sci_repair2', 'ukr_ui_sci60.tga', 1, 1, 60, 48),
  @('UkrPortrait_T72', 'ukr_ui_portraits.tga', 1, 1, 120, 96),
  @('UkrPortrait_CmdCenter', 'ukr_ui_portraits.tga', 1, 49, 120, 96)
)

$scale = 1
$pad = 4
$cellW = 120; $cellH = 96
$cols = 4
$rows = [int][Math]::Ceiling($items.Count / [double]$cols)
$bmp = New-Object System.Drawing.Bitmap(($cols * ($cellW + $pad) + $pad), ($rows * ($cellH + $pad) + $pad))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 48, 48, 48))
$gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gr.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half

$cache = @{}
foreach ($it in $items) {
  $name = $it[0]; $sheet = $it[1]; $L = [int]$it[2]; $T = [int]$it[3]; $W = [int]$it[4]; $H = [int]$it[5]
  if (-not $cache.ContainsKey($sheet)) { $cache[$sheet] = ReadTga (Join-Path $texDir $sheet) }
  $img = $cache[$sheet]; $sw = $img.W; $px = $img.Px
  $idx = [array]::IndexOf($items, $it)
  $cx = $pad + ($idx % $cols) * ($cellW + $pad)
  $cy = $pad + [Math]::Floor($idx / $cols) * ($cellH + $pad)
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $v = $px[($T + $y) * $sw + ($L + $x)]
      $a = ($v -shr 24) -band 0xFF
      if ($a -lt 8) { continue }
      $c = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
      $bmp.SetPixel($cx + $x, $cy + $y, $c)
    }
  }
}
$out = Join-Path $PSScriptRoot 'AD-NATIVE-WORST.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $out (native size, cells 120x96 holding 60x48 cameos top-left)"
