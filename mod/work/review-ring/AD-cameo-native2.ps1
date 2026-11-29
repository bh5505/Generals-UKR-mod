# AD-cameo-native2.ps1 -- NATIVE-SIZE contact sheet from exact audit coords.
# Judgement is made at 1:1, exactly the size the player sees. No upscale.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'

# label, sheet, L, T, W, H   (coords from AD-final-audit.csv)
$rows = @(
  @('UKR AA/Tank btn',   'ukr_ui_cameos.tga', 1, 1, 60, 48),
  @('Radar upgrade',     'ukr_ui_cameos.tga', 187, 1, 60, 48),
  @('Nuclear Lotus',     'ukr_ui_cameos.tga', 373, 1, 60, 48),
  @('Scout drone D1',    'ukr_ui_cameos.tga', 249, 1, 60, 48),
  @('RPG troop',         'ukr_ui_cameos.tga', 125, 201, 60, 48),
  @('Repair (action)',   'ukr_ui_cameos.tga', 125, 101, 60, 48),
  @('Quad cannon',       'ukr_ui_cameos.tga', 1, 201, 60, 48),
  @('Hijacker D2',       'ukr_ui_cameos.tga', 249, 151, 60, 48),
  @('Worker D2',         'ukr_ui_cameos.tga', 249, 251, 60, 48),
  @('Sci repair2 D3',    'ukr_ui_sci60.tga', 1, 1, 60, 48),
  @('MiG D4',            'ukr_ui_cameos.tga', 1, 51, 60, 48),
  @('Artillery D5',      'ukr_ui_cameos.tga', 63, 1, 60, 48),
  @('SCUD launcher D5',  'ukr_ui_cameos.tga', 311, 201, 60, 48),
  @('T-72 portrait',     'ukr_ui_portraits.tga', 869, 201, 120, 96),
  @('CmdCentre portrait','ukr_ui_portraits.tga', 1, 1, 120, 96),
  @('HIMARS portrait',   'ukr_ui_portraits.tga', 497, 101, 120, 96)
)

$cellW = 124; $cellH = 100; $pad = 3; $cols = 4
$nrows = [int][Math]::Ceiling($rows.Count / [double]$cols)
$bmp = New-Object System.Drawing.Bitmap(($cols * ($cellW + $pad) + $pad), ($nrows * ($cellH + $pad) + $pad))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 40, 40, 44))

$cache = @{}
for ($i = 0; $i -lt $rows.Count; $i++) {
  $r = $rows[$i]
  $sheet = $r[1]; $L = [int]$r[2]; $T = [int]$r[3]; $W = [int]$r[4]; $H = [int]$r[5]
  if (-not $cache.ContainsKey($sheet)) { $cache[$sheet] = ReadTga (Join-Path $texDir $sheet) }
  $img = $cache[$sheet]; $sw = $img.W; $px = $img.Px
  $cx = $pad + ($i % $cols) * ($cellW + $pad)
  $cy = $pad + [int][Math]::Floor($i / $cols) * ($cellH + $pad)
  # draw a 1px frame so cell bounds are unambiguous
  for ($x = 0; $x -lt $W; $x++) { $gr.DrawLine([System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,90,90,96)), $cx+$x, $cy, $cx+$x, $cy) }
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $v = $px[($T + $y) * $sw + ($L + $x)]
      if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
      $bmp.SetPixel($cx + $x, $cy + $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
    }
  }
}
$out = Join-Path $PSScriptRoot 'AD-NATIVE-SHEET.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $out"
"cell order (reading order, 4 per row):"
for ($i = 0; $i -lt $rows.Count; $i++) { "  {0}. {1}" -f ($i + 1), $rows[$i][0] }
