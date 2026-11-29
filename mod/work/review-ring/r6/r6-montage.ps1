# r6-montage.ps1 - side-by-side comparison montage at NATIVE size (optionally nearest-upscaled
# for review only; the native pixels are never resampled). ASCII-only source.
param(
  [Parameter(Mandatory=$true)][string]$Out,
  [Parameter(Mandatory=$true)][string]$Panels,   # "label|path|label|path|..."  (tab separated triples)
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

$items = @()
foreach ($row in ($Panels -split ';')) {
  if (-not $row.Trim()) { continue }
  $p = $row -split '\|'
  $items += [pscustomobject]@{ Label = $p[0].Trim(); Path = $p[1].Trim() }
}
if ($items.Count -eq 0) { throw 'no panels' }

$pad = 6
$labelH = 18
$pw = $CellW * $Scale
$ph = $CellH * $Scale
$W = ($pw + $pad) * $items.Count + $pad
$H = $labelH + $ph + $pad
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 22, 24, 26))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 225, 225, 225))

$x = $pad
$report = @()
foreach ($it in $items) {
  $im = [R6Img.Img]::Load((Resolve-Path $it.Path).Path)
  if ($im.W -ne $CellW -or $im.H -ne $CellH) { Write-Host ("NOTE " + $it.Label + " is " + $im.W + "x" + $im.H) }
  # draw pixel by pixel, nearest-neighbour, so the review upscale is exact
  for ($sy = 0; $sy -lt $im.H; $sy++) {
    for ($sx = 0; $sx -lt $im.W; $sx++) {
      $c = $im.A[$sy * $im.W + $sx]
      $col = [System.Drawing.Color]::FromArgb(255, (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
      $bx = $x + $sx * $Scale
      $by = $labelH + $sy * $Scale
      $fillRect = New-Object System.Drawing.Rectangle -ArgumentList $bx, $by, $Scale, $Scale
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $col), $fillRect)
    }
  }
  $g.DrawString($it.Label, $font, $brush, ($x + 1), 2)
  $report += [pscustomobject]@{ Label = $it.Label; File = [IO.Path]::GetFileName($it.Path); Bytes = (Get-Item (Resolve-Path $it.Path)).Length }
  $x += $pw + $pad
}
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$len = (Get-Item $Out).Length
Write-Host ("MONTAGE " + $Out + "  " + $W + "x" + $H + "  " + $len + " B  (scale " + $Scale + "x nearest, native pixels preserved)")
$report | Format-Table -AutoSize | Out-String -Width 100 | Write-Host
