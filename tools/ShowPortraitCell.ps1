# ShowPortraitCell.ps1 - render named portrait cells at a chosen zoom into ONE small PNG.
# Reading a 1024x1024 sheet into context is forbidden; a 3-cell strip at 2x is ~50 KB and is the
# right oracle for "does this read as a person / a drone".
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\preview\_zoom.png',
  [int[]]$Cells = @(1),
  [int]$CellW = 120, [int]$CellH = 96, [int]$PitchX = 124, [int]$PitchY = 100,
  [int]$Zoom = 2, [int]$Cols = 3
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$s = ReadTga $Sheet

$rows = [int][Math]::Ceiling($Cells.Count / [double]$Cols)
$gap = 6
$dw = $CellW * $Zoom; $dh = $CellH * $Zoom
$bw = $Cols * ($dw + $gap) + $gap
$bh = $rows * ($dh + $gap) + $gap
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$bw, [int]$bh)
for ($y = 0; $y -lt $bh; $y++) { for ($x = 0; $x -lt $bw; $x++) { $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 30, 30, 34)) } }
for ($i = 0; $i -lt $Cells.Count; $i++) {
  $idx = $Cells[$i]
  $col = $idx % 8; $row = [int][Math]::Floor($idx / 8)
  $ox = 1 + $col * $PitchX; $oy = 1 + $row * $PitchY
  $px = $gap + ($i % $Cols) * ($dw + $gap)
  $py = $gap + [int][Math]::Floor($i / $Cols) * ($dh + $gap)
  for ($y = 0; $y -lt $dh; $y++) {
    $sy = $oy + [int][Math]::Floor($y / $Zoom)
    for ($x = 0; $x -lt $dw; $x++) {
      $sx = $ox + [int][Math]::Floor($x / $Zoom)
      $c = $s.Px[$sy * $s.W + $sx]
      $bmp.SetPixel($px + $x, $py + $y, [System.Drawing.Color]::FromArgb(
        (($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
    }
  }
}
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out  ${bw}x${bh}  cells: $($Cells -join ',')"
