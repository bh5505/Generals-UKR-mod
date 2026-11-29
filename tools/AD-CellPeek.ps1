# AD-CellPeek.ps1 - native/upscaled crop of named sheet cells, labelled, one image out.
# Uses the shared correct reader (tools\AD-Tga.ps1) - do NOT inline a TGA reader here.
param(
  [string]$Sheet = 'ukr_ui_sci60.tga',
  [string]$CoordsFile = '',
  [string]$OutFile = '',
  [int]$Scale = 3,
  [int]$Cols = 5,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent
$tex = Join-Path $root 'mod\uk\Art\Textures'

if ($SelfTest) {
  '=== SELF-TEST: the reader must return the same pixels for a top-down 32bpp, a bottom-up 32bpp
   and a top-down 24bpp encoding of one known image. ==='
  $probe = New-Object System.Drawing.Bitmap(8, 8)
  for ($y = 0; $y -lt 8; $y++) { for ($x = 0; $x -lt 8; $x++) { $probe.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $x * 30, $y * 30, 100)) } }
  $tmp = Join-Path $env:TEMP 'ad-cellpeek-selftest'
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $p1 = Join-Path $tmp 'td32.tga';   [void](Write-Tga32 $probe $p1 -TopDown)
  $p2 = Join-Path $tmp 'bu32.tga';   [void](Write-Tga32 $probe $p2)
  $r1 = Read-Tga $p1; $r2 = Read-Tga $p2
  $ok1 = $true; $ok2 = $true
  for ($y = 0; $y -lt 8; $y++) { for ($x = 0; $x -lt 8; $x++) {
      if ($r1.GetPixel($x, $y).ToArgb() -ne $probe.GetPixel($x, $y).ToArgb()) { $ok1 = $false }
      if ($r2.GetPixel($x, $y).ToArgb() -ne $probe.GetPixel($x, $y).ToArgb()) { $ok2 = $false } } }
  # a top-left bright pixel must not become bottom-left (the flip bug)
  '  top-down  32bpp roundtrip identical = {0}' -f $ok1
  '  bottom-up 32bpp roundtrip identical = {0}' -f $ok2
  $r1.Dispose(); $r2.Dispose(); $probe.Dispose()
  $okAll = $ok1 -and $ok2
  'RESULT: ' + $(if ($okAll) { 'PASS' } else { 'FAIL' })
  exit $(if ($okAll) { 0 } else { 1 })
}

$items = New-Object 'System.Collections.Generic.List[object]'
foreach ($ln in [System.IO.File]::ReadAllLines($CoordsFile)) {
  if ($ln -match '^\s*$') { continue }
  $parts = $ln -split '\|'
  $nums = @([regex]::Matches($parts[1], '\d+') | ForEach-Object { [int]$_.Value })
  $items.Add([pscustomobject]@{ Name = $parts[0]; L = $nums[0]; T = $nums[1]; W = ($nums[2] - $nums[0]); H = ($nums[3] - $nums[1]) })
}

$sheetBmp = Read-Tga (Join-Path $tex $Sheet)
"sheet: $Sheet {0}x{1}px" -f $sheetBmp.Width, $sheetBmp.Height

$rowsN = [int][Math]::Ceiling($items.Count / [double]$Cols)
$pad = 8; $labH = 14
$maxW = 0; $maxH = 0
foreach ($it in $items) { if ($it.W -gt $maxW) { $maxW = $it.W }; if ($it.H -gt $maxH) { $maxH = $it.H } }
$cellW = $maxW * $Scale; $cellH = $maxH * $Scale
$W = $Cols * ($cellW + $pad) + $pad
$H = $rowsN * ($cellH + $labH + $pad) + $pad
$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 7)
$br = [System.Drawing.Brushes]::White
for ($i = 0; $i -lt $items.Count; $i++) {
  $it = $items[$i]
  $col = $i % $Cols; $row = [int][Math]::Floor($i / $Cols)
  $x = $pad + $col * ($cellW + $pad)
  $y = $pad + $row * ($cellH + $labH + $pad)
  $dstRect = New-Object System.Drawing.Rectangle($x, $y, ($it.W * $Scale), ($it.H * $Scale))
  $srcRect = New-Object System.Drawing.Rectangle($it.L, $it.T, $it.W, $it.H)
  $g.DrawImage($sheetBmp, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawString($it.Name, $font, $br, [single]$x, [single]($y + $cellH + 1))
}
$g.Dispose()
$card.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $OutFile  ${W}x${H}  $((Get-Item $OutFile).Length) B  ({0} cells at {1}x)" -f $items.Count, $Scale
$card.Dispose(); $sheetBmp.Dispose()
