# AD-Sheet.ps1 - stack ROWS of items into one contact sheet, each row at its own native cell size.
#
# WHY: the round-6 review needs ONE file a human can look at. AD-Montage.ps1 uses a single uniform
# cell size, so mixing 192x192 general portraits with 120x96 unit portraits in it would force one
# group to be upscaled - and an upscaled sheet lies about what the game will draw. This stacks rows
# of different geometry instead, always 1:1 with the shipped TGA pixels. Nothing is ever scaled.
#
# Spec file: one row per line, items separated by ';'
#   <cellW>x<cellH>#<label of row>:<tgaOrPng>|<label>;<tgaOrPng>|<label> ...
param(
  [Parameter(Mandatory=$true)][string]$SpecFile,
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$Pad = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

function Load-Image([string]$p, [int]$cropW, [int]$cropH) {
  if ($p -match '\.tga$') {
    $t = ReadTga $p
    $bmp = New-Object System.Drawing.Bitmap($t.W, $t.H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rc = New-Object System.Drawing.Rectangle(0, 0, $t.W, $t.H)
    $lb = $bmp.LockBits($rc, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $buf = New-Object byte[] ($lb.Stride * $t.H)
    for ($iy = 0; $iy -lt $t.H; $iy++) {
      for ($ix = 0; $ix -lt $t.W; $ix++) {
        $v = $t.Px[$iy * $t.W + $ix]
        $o = $iy * $lb.Stride + $ix * 4
        $buf[$o] = [byte]($v -band 0xFF)
        $buf[$o + 1] = [byte](($v -shr 8) -band 0xFF)
        $buf[$o + 2] = [byte](($v -shr 16) -band 0xFF)
        $buf[$o + 3] = 255
      }
    }
    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $lb.Scan0, $buf.Length)
    $bmp.UnlockBits($lb)
    return $bmp
  }
  return [System.Drawing.Image]::FromFile($p)
}

$rows = @()
foreach ($ln in [System.IO.File]::ReadAllLines($SpecFile)) {
  if (-not $ln.Trim()) { continue }
  $m = [regex]::Match($ln, '^(\d+)x(\d+)#([^:]*):(.*)$')
  if (-not $m.Success) { throw ("bad spec line: " + $ln) }
  $items = @()
  foreach ($seg in ($m.Groups[4].Value -split ';')) {
    if (-not $seg.Trim()) { continue }
    $pr = $seg -split '\|'
    $items += [pscustomobject]@{ Path = $pr[0].Trim(); Label = $pr[1].Trim() }
  }
  $rows += [pscustomobject]@{ CW = [int]$m.Groups[1].Value; CH = [int]$m.Groups[2].Value; Title = $m.Groups[3].Value; Items = $items }
}

$labH = 14
$titleH = 18
$rowH = @()
foreach ($r in $rows) { $rowH += ($r.CH + $titleH + $labH + $Pad) }
$totalW = 0
foreach ($r in $rows) { $w = $r.Items.Count * ($r.CW + $Pad) + $Pad; if ($w -gt $totalW) { $totalW = $w } }
$totalH = 0
foreach ($hh in $rowH) { $totalH = $totalH + $hh }
$totalH = $totalH + $Pad

$bmp = New-Object System.Drawing.Bitmap($totalW, $totalH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 22, 24, 28))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$font = New-Object System.Drawing.Font('Consolas', 9)
$fontRow = New-Object System.Drawing.Font('Consolas', 9, [System.Drawing.FontStyle]::Bold)
$brText = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 235, 235, 225))
$brRow = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 214, 0))
$pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 70, 78, 88))

$yOff = $Pad
foreach ($r in $rows) {
  $g.DrawString($r.Title, $fontRow, $brRow, $Pad, $yOff)
  $xOff = $Pad
  foreach ($it in $r.Items) {
    $g.DrawString($it.Label, $font, $brText, $xOff, ($yOff + $titleH))
    $box = New-Object System.Drawing.Rectangle($xOff, ($yOff + $titleH + $labH), $r.CW, $r.CH)
    $g.DrawRectangle($pen, $box)
    if (Test-Path $it.Path) {
      $img = Load-Image $it.Path $r.CW $r.CH
      $sw = $img.Width; $sh = $img.Height
      if ($r.CW -lt $sw) { $sw = $r.CW }
      if ($r.CH -lt $sh) { $sh = $r.CH }
      $g.DrawImage($img, $box, 0, 0, $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel)
      $img.Dispose()
    }
    $xOff = $xOff + $r.CW + $Pad
  }
  $yOff = $yOff + $r.CH + $titleH + $labH + $Pad
}
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"sheet -> {0}  ({1}x{2}, {3} bytes, {4} row(s))" -f (Split-Path $Out -Leaf), $bmp.Width, $bmp.Height, (Get-Item $Out).Length, $rows.Count
$bmp.Dispose()
