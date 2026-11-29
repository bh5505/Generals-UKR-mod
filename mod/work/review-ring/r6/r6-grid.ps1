# r6-grid.ps1 - labelled grid montage. Native pixels, nearest-neighbour upscale only.
# ASCII only.
param(
  [Parameter(Mandatory=$true)][string]$Out,
  [Parameter(Mandatory=$true)][string]$Spec,      # a file: rows separated by blank lines,
                                                  # each line "label|path"
  [int]$Scale = 3,
  [int]$CellW = 120,
  [int]$CellH = 96
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}

$rows = New-Object System.Collections.ArrayList
$cur = New-Object System.Collections.ArrayList
foreach ($ln in [IO.File]::ReadLines($Spec)) {
  if (-not $ln.Trim()) { if ($cur.Count -gt 0) { [void]$rows.Add($cur); $cur = New-Object System.Collections.ArrayList }; continue }
  $p = $ln -split '\|'
  [void]$cur.Add([pscustomobject]@{ Label = $p[0].Trim(); Path = $p[1].Trim() })
}
if ($cur.Count -gt 0) { [void]$rows.Add($cur) }

$maxCols = 0
foreach ($r in $rows) { if ($r.Count -gt $maxCols) { $maxCols = $r.Count } }

$pad = 5
$labelH = 15
$pw = $CellW * $Scale
$ph = $CellH * $Scale
$W = ($pw + $pad) * $maxCols + $pad
$H = ($ph + $labelH + $pad) * $rows.Count + $pad
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 16, 17, 19))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 8
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 214, 214, 210))
$shadow = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 60, 60, 60))

$y0 = $pad
$manifest = @()
foreach ($r in $rows) {
  $x = $pad
  foreach ($it in $r) {
    $im = [R6Img.Img]::Load((Resolve-Path $it.Path).Path)
    # letterbox into the cell if the source is smaller
    $ox = [int](($CellW - $im.W) / 2)
    $oy = [int](($CellH - $im.H) / 2)
    for ($sy = 0; $sy -lt $im.H; $sy++) {
      for ($sx = 0; $sx -lt $im.W; $sx++) {
        if (($sx + $ox) -lt 0 -or ($sx + $ox) -ge $CellW) { continue }
        if (($sy + $oy) -lt 0 -or ($sy + $oy) -ge $CellH) { continue }
        $c = $im.A[$sy * $im.W + $sx]
        $col = [System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
        $fill = New-Object System.Drawing.Rectangle -ArgumentList ($x + ($sx+$ox)*$Scale), ($y0 + $labelH + ($sy+$oy)*$Scale), $Scale, $Scale
        $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $col), $fill)
      }
    }
    $g.DrawString($it.Label, $font, $shadow, ($x + 2), ($y0 + 1))
    $g.DrawString($it.Label, $font, $brush, ($x + 1), $y0)
    $manifest += [pscustomobject]@{ Label = $it.Label; File = [IO.Path]::GetFileName($it.Path); W = $im.W; H = $im.H; Bytes = (Get-Item (Resolve-Path $it.Path)).Length }
    $x += $pw + $pad
  }
  $y0 += $ph + $labelH + $pad
}
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ("MONTAGE {0}" -f $Out)
Write-Host ("  canvas {0}x{1}   FILE SIZE {2} B ({3:N1} KB)   scale {4}x nearest" -f $W, $H, (Get-Item $Out).Length, ((Get-Item $Out).Length/1KB), $Scale)
Write-Host "  panels:"
$manifest | Format-Table -AutoSize | Out-String -Width 100 | Write-Host
