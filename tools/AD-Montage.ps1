# AD-Montage.ps1 - build ONE contact sheet at NATIVE pixel size (never upscaled).
#
# WHY: this project has killed two agents by reading a directory of full-size screenshots
# into context (33.6 MB incident). The rule is: measurements from files, eyes from one montage.
# Native size, no scaling, so what the reviewer sees is exactly the pixels the game will show.
#
# Usage:
#   AD-Montage.ps1 -Items 'a.png|label',... -Out sheet.png [-Cols 4] [-CellW 128] [-CellH 128]
param(
  [string[]]$Items = @(),
  [string]$SpecFile = '',
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$Cols = 4,
  [int]$CellW = 128,
  [int]$CellH = 128,
  [int]$CropW = 0,       # 0 = draw whole texture; else draw only the CropW x CropH window
  [int]$CropH = 0,
  [int]$CropX = 0,
  [int]$CropY = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$flat = @()
if ($SpecFile) { $flat = [System.IO.File]::ReadAllLines($SpecFile) }
foreach ($i in $Items) { $flat += ($i -split ',') }
$list = @()
foreach ($f in $flat) {
  if (-not $f) { continue }
  $p = $f -split '\|'
  $list += [pscustomobject]@{ Path = $p[0]; Label = $p[1] }
}
if ($list.Count -eq 0) { throw 'no items' }

$pad = 6
$labH = 16
$cw = $CellW + $pad * 2
$ch = $CellH + $pad * 2 + $labH
$rows = [int][Math]::Ceiling($list.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap(($cw * $Cols), ($ch * $rows), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 26, 30))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 9)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 220, 220, 210))
$brushDim = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 120, 130, 140))
$pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 60, 66, 74))

for ($i = 0; $i -lt $list.Count; $i++) {
  $col = $i % $Cols
  $row = [int][Math]::Floor($i / $Cols)
  $x0 = $col * $cw
  $y0 = $row * $ch
  $it = $list[$i]
  $g.DrawString($it.Label, $font, $brushDim, ($x0 + $pad), ($y0 + 2))
  $box = New-Object System.Drawing.Rectangle(($x0 + $pad), ($y0 + $labH + 2), $CellW, $CellH)
  $g.DrawRectangle($pen, $box)
  if (Test-Path $it.Path) {
    $p = (Resolve-Path $it.Path).Path
    if ($p -match '\.tga$') {
      # read the SHIPPED file through ReadTga so the montage proves the TGA itself is upright,
      # not the intermediate PNG we happen to still have on disk.
      $t = ReadTga $p
      $src = New-Object System.Drawing.Bitmap($t.W, $t.H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      $rc = New-Object System.Drawing.Rectangle(0, 0, $t.W, $t.H)
      $lb = $src.LockBits($rc, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      $buf = New-Object byte[] ($lb.Stride * $t.H)
      for ($yy = 0; $yy -lt $t.H; $yy++) {
        for ($xx = 0; $xx -lt $t.W; $xx++) {
          $vv = $t.Px[$yy * $t.W + $xx]
          $oo = $yy * $lb.Stride + $xx * 4
          $buf[$oo] = [byte]($vv -band 0xFF)
          $buf[$oo + 1] = [byte](($vv -shr 8) -band 0xFF)
          $buf[$oo + 2] = [byte](($vv -shr 16) -band 0xFF)
          $buf[$oo + 3] = 255
        }
      }
      [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $lb.Scan0, $buf.Length)
      $src.UnlockBits($lb)
      $sw = $src.Width; $sh = $src.Height
      if ($CropW -gt 0 -and $CropW -le $sw) { $sw = $CropW }
      if ($CropH -gt 0 -and $CropH -le $sh) { $sh = $CropH }
      $g.DrawImage($src, $box, $CropX, $CropY, $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel)
      $src.Dispose()
    } else {
      $img = [System.Drawing.Image]::FromFile($p)
      $sw = $img.Width; $sh = $img.Height
      if ($CropW -gt 0 -and $CropW -le $sw) { $sw = $CropW }
      if ($CropH -gt 0 -and $CropH -le $sh) { $sh = $CropH }
      $g.DrawImage($img, $box, $CropX, $CropY, $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel)
      $img.Dispose()
    }
  } else {
    $g.FillRectangle($brushDim, $box)
  }
}

$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $Out).Length
"montage -> {0}  ({1}x{2}, {3} bytes, {4} items)" -f (Split-Path $Out -Leaf), $bmp.Width, $bmp.Height, $sz, $list.Count
$bmp.Dispose()
