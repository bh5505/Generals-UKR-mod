# ShowUkrZoom.ps1 - render named cells of a sheet at high zoom into one PNG.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\ShowUkrZoom.ps1 -Names ukr_sci_recon,ukr_sci_repair
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\preview\_zoom.png',
  [Parameter(Mandatory=$true)][string]$Names,
  [int]$Scale = 8,
  [int]$CellsPerRow = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# packing order of tools\BuildUkrSci60.ps1
$order = @(
  'ukr_sci_recon', 'ukr_sci_repair', 'ukr_sci_fpv', 'ukr_sci_territorial',
  'ukr_sci_salvage', 'ukr_sci_motorpool', 'ukr_sci_relay', 'ukr_sci_fibre',
  'ukr_sci_artillery', 'ukr_sci_spg', 'ukr_sci_ammo', 'ukr_sci_armour',
  'ukr_sci_ew', 'ukr_sci_counterbattery', 'ukr_sci_repair1', 'ukr_sci_repair2',
  'ukr_sci_repair3', 'ukr_sci_himars', 'ukr_sci_air', 'ukr_sci_deep2',
  'ukr_sci_mobilise', 'ukr_upg_salvage', 'ukr_upg_ap', 'ukr_upg_armour',
  'ukr_upg_cbt', 'ukr_upg_fibre', 'ukr_upg_mig', 'ukr_act_repair',
  'ukr_unit_recon', 'ukr_unit_fpv'
)
$sheetImg = ReadTga $Sheet
$list = @()
foreach ($nm in ($Names -split ',')) {
  $t = $nm.Trim()
  if ($t.Length -gt 0) { $list += $t }
}
$cw = 60; $ch = 48
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int](($cw * $Scale + 12) * $list.Count + 12), [int]($ch * $Scale + 40))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 26, 28, 32))
$gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$f = New-Object System.Drawing.Font -ArgumentList @('Consolas', 9)
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 215, 0))
for ($i = 0; $i -lt $list.Count; $i++) {
  $idx = [Array]::IndexOf($order, $list[$i])
  if ($idx -lt 0) { throw "unknown icon $($list[$i])" }
  $col = $idx % $CellsPerRow
  $row = [int][Math]::Floor($idx / $CellsPerRow)
  $sx = 1 + $col * 62; $sy = 1 + $row * 50
  $tmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$cw, [int]$ch)
  for ($yy = 0; $yy -lt $ch; $yy++) {
    for ($xx = 0; $xx -lt $cw; $xx++) {
      $c = $sheetImg.Px[($sy + $yy) * $sheetImg.W + ($sx + $xx)]
      $tmp.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb((UA $c), (UR $c), (UG $c), (UB $c)))
    }
  }
  $dx = 12 + $i * ($cw * $Scale + 12)
  $gr.DrawImage($tmp, $dx, 10, ($cw * $Scale), ($ch * $Scale))
  $gr.DrawString($list[$i], $f, $br, $dx, ($ch * $Scale + 14))
  $tmp.Dispose()
}
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $Out"
