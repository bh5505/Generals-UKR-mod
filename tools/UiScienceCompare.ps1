# UiScienceCompare.ps1 - side-by-side proof sheets for the drawn science cameos.
#
# Two outputs in mod\work\ui\preview\:
#   ukr_science_zoom_<name>.png   one icon at 8x, pixel-locked (judge the silhouette)
#   ukr_science_vs_base.png       new icon | the base icon it replaces, at 5x, same cell size
#
# The vs-base sheet is the real test: the question is not "is this a nice icon" but "does it
# sit in the same row as retail art without looking like a sticker or a placeholder".
param(
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [string]$TexDir     = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Manifest   = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv',
  [string]$UkrSheet   = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [int]$Scale = 4
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# new icon -> the base ButtonImage it replaces (from the placeholder comments)
$pairs = @(
  @('ukr_sci_recon',          'SAScout'),
  @('ukr_sci_repair',         'SSRepair'),
  @('ukr_sci_fpv',            'SAScout'),
  @('ukr_sci_territorial',    'SURebel'),
  @('ukr_sci_salvage',        'SSJunkRepair'),
  @('ukr_sci_motorpool',      'SUScorpion'),
  @('ukr_sci_relay',          'SABattleDrone'),
  @('ukr_sci_fibre',          'SABattleDrone'),
  @('ukr_sci_artillery',      'SAArtillery'),
  @('ukr_sci_spg',            'SNInferno'),
  @('ukr_sci_ammo',           'SSAPShells'),
  @('ukr_sci_armour',         'SSCompositeArmor'),
  @('ukr_sci_ew',             'SSEMP'),
  @('ukr_sci_counterbattery', 'SSRadarVanScan'),
  @('ukr_sci_repair1',        'SSRepair'),
  @('ukr_sci_repair2',        'SSRepair'),
  @('ukr_sci_repair3',        'SSRepair'),
  @('ukr_sci_himars',         'SSScudStorm'),
  @('ukr_sci_air',            'SNMig'),
  @('ukr_sci_deep2',          'SASpGunship'),
  @('ukr_sci_mobilise',       'SURebel'),
  @('ukr_upg_salvage',        'SSJunkRepair'),
  @('ukr_upg_ap',             'SSAPShells'),
  @('ukr_upg_armour',         'SSCompositeArmor'),
  @('ukr_upg_cbt',            'SSRadarVanScan'),
  @('ukr_upg_fibre',          'SAScout'),
  @('ukr_upg_mig',            'SSMigArmor'),
  @('ukr_act_repair',         'SSRepair'),
  @('ukr_unit_recon',         'SAScout'),
  @('ukr_unit_fpv',           'SAScout')
)

$sheet = ReadTga $UkrSheet
$cw = 60; $ch = 48
$perRow = 8
$cellCache = @{}

function GetCell([int]$index, [int]$cwid, [int]$chgt) {
  $col = $index % $perRow
  $row = [int][Math]::Floor($index / $perRow)
  $dx = 1 + $col * 62; $dy = 1 + $row * 50
  $out = UImg $cwid $chgt 0
  for ($yy = 0; $yy -lt $chgt; $yy++) {
    for ($xx = 0; $xx -lt $cwid; $xx++) {
      $out.Px[$yy * $cwid + $xx] = $sheet.Px[($dy + $yy) * $sheet.W + ($dx + $xx)]
    }
  }
  return $out
}

# ---- base rect lookup
$base = @{}
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  $base[$p[0]] = [pscustomobject]@{
    Texture = $p[1]; L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7]
    W = [int]$p[8]; H = [int]$p[9]
  }
}
$texCache = @{}
function GetBaseCell([string]$imgName) {
  if (-not $base.ContainsKey($imgName)) { return $null }
  $bb = $base[$imgName]
  if (-not $texCache.ContainsKey($bb.Texture)) {
    $pth = Join-Path $TexDir $bb.Texture
    $texCache[$bb.Texture] = if (Test-Path $pth) { ReadTga $pth } else { $null }
  }
  $src = $texCache[$bb.Texture]
  if ($null -eq $src) { return $null }
  $out = UImg $cw $ch (UArgb 255 24 26 30)
  for ($yy = 0; $yy -lt $ch; $yy++) {
    for ($xx = 0; $xx -lt $cw; $xx++) {
      $gx = $bb.L + $xx; $gy = $bb.T + $yy
      if ($gx -lt 0 -or $gy -lt 0 -or $gx -ge $src.W -or $gy -ge $src.H) { continue }
      $out.Px[$yy * $cw + $xx] = $src.Px[$gy * $src.W + $gx]
    }
  }
  return $out
}

$bmpW = 240 + 60 * $Scale
$rowH = 60 * $Scale + 26
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($bmpW + 40), [int](($pairs.Count * $rowH) + 50))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 26, 28, 32))
$gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gr.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$fT = New-Object System.Drawing.Font -ArgumentList @('Consolas', 12, [System.Drawing.FontStyle]::Bold)
$fL = New-Object System.Drawing.Font -ArgumentList @('Consolas', 9)
$brT = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 236, 238, 230))
$brL = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 190, 194, 186))
$brN = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 215, 0))
$gr.DrawString("new drawn cameo (left)  |  base icon it replaces (right)  -  ${Scale}x", $fT, $brT, 10, 8)

for ($i = 0; $i -lt $pairs.Count; $i++) {
  $nm = $pairs[$i][0]; $bn = $pairs[$i][1]
  $y0 = 44 + $i * $rowH
  $newImg = GetCell $i $cw $ch
  $baseImg = GetBaseCell $bn
  $x0 = 10
  # new
  $tmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$cw, [int]$ch)
  for ($yy = 0; $yy -lt $ch; $yy++) { for ($xx = 0; $xx -lt $cw; $xx++) {
    $c = $newImg.Px[$yy * $cw + $xx]
    $tmp.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb((UA $c), (UR $c), (UG $c), (UB $c))) } }
  $gr.DrawImage($tmp, $x0, $y0, ($cw * $Scale), ($ch * $Scale))
  $gr.DrawRectangle((New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 70, 74, 80))), $x0, $y0, ($cw * $Scale), ($ch * $Scale))
  $gr.DrawString($nm, $fL, $brN, $x0, ($y0 + $ch * $Scale + 3))
  $tmp.Dispose()
  # base
  $xb = $x0 + $cw * $Scale + 12
  if ($null -ne $baseImg) {
    $tmp2 = New-Object System.Drawing.Bitmap -ArgumentList @([int]$cw, [int]$ch)
    for ($yy = 0; $yy -lt $ch; $yy++) { for ($xx = 0; $xx -lt $cw; $xx++) {
      $c = $baseImg.Px[$yy * $cw + $xx]
      $tmp2.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb((UA $c), (UR $c), (UG $c), (UB $c))) } }
    $gr.DrawImage($tmp2, $xb, $y0, ($cw * $Scale), ($ch * $Scale))
    $gr.DrawRectangle((New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 70, 74, 80))), $xb, $y0, ($cw * $Scale), ($ch * $Scale))
    $tmp2.Dispose()
  } else {
    $gr.DrawString("(no base rect: $bn)", $fL, $brL, $xb, ($y0 + 10))
  }
  $gr.DrawString($bn, $fL, $brL, $xb, ($y0 + $ch * $Scale + 3))
}
New-Item -ItemType Directory -Force $PreviewDir | Out-Null
$outPath = Join-Path $PreviewDir 'ukr_science_vs_base.png'
$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $outPath"

# ---- single-icon zooms at 8x for the Tier 1 three
$zoomNames = @('ukr_sci_recon', 'ukr_sci_repair', 'ukr_sci_fpv')
$z = 8
$zw = 20
$zh = $cw * $z + 30
$zbmp = New-Object System.Drawing.Bitmap -ArgumentList @([int](($cw * $z * 3) + 80), [int]$zh)
$zgr = [System.Drawing.Graphics]::FromImage($zbmp)
$zgr.Clear([System.Drawing.Color]::FromArgb(255, 26, 28, 32))
for ($i = 0; $i -lt $zoomNames.Count; $i++) {
  $idx = 0
  for ($k = 0; $k -lt $pairs.Count; $k++) { if ($pairs[$k][0] -eq $zoomNames[$i]) { $idx = $k } }
  $im = GetCell $idx $cw $ch
  $tm = New-Object System.Drawing.Bitmap -ArgumentList @([int]$cw, [int]$ch)
  for ($yy = 0; $yy -lt $ch; $yy++) { for ($xx = 0; $xx -lt $cw; $xx++) {
    $c = $im.Px[$yy * $cw + $xx]
    $tm.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb((UA $c), (UR $c), (UG $c), (UB $c))) } }
  $zgr.DrawImage($tm, (10 + $i * ($cw * $z + 12)), 10, ($cw * $z), ($ch * $z))
  $tm.Dispose()
}
$zPath = Join-Path $PreviewDir 'ukr_science_zoom_tier1.png'
$zbmp.Save($zPath, [System.Drawing.Imaging.ImageFormat]::Png)
$zgr.Dispose(); $zbmp.Dispose()
"wrote $zPath"
