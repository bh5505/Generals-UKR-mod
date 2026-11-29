# UiSheet.ps1 - build a labelled contact sheet from a TSV manifest of cameo rects.
# Each row of the sheet is one batch of N cameos; the PNG is scaled up so pixels are visible.
param(
  [Parameter(Mandatory=$true)][string]$Manifest,
  [Parameter(Mandatory=$true)][string]$TexDir,
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$Cols = 6,
  [int]$Scale = 4,
  [string]$Only
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$rows = @()
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  if ($Only -and ($p[0] -notmatch $Only)) { continue }
  $rows += [pscustomobject]@{ Name = $p[0]; Texture = $p[1]; L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7] }
}
if ($rows.Count -eq 0) { throw "no rows selected" }

$cw = 60; $chh = 48
$cell = $cw * $Scale; $cellh = $chh * $Scale
$nRows = [int][Math]::Ceiling($rows.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cell * $Cols + 8), [int]($cellh * $nRows + 8))
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 30, 30, 34))
$cache = @{}
$i = 0
foreach ($r in $rows) {
  if (-not $cache.ContainsKey($r.Texture)) {
    $path = Join-Path $TexDir $r.Texture
    if (-not (Test-Path $path)) { $path = (Get-ChildItem $TexDir -Recurse -Filter $r.Texture | Select-Object -First 1).FullName }
    $cache[$r.Texture] = ReadTga $path
  }
  $img = $cache[$r.Texture]
  $ox = ($i % $Cols) * $cell + 4
  $oy = [int][Math]::Floor($i / $Cols) * $cellh + 4
  for ($y = 0; $y -lt $chh; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $gx = $r.L + $x; $gy = $r.T + $y
      if ($gx -lt 0 -or $gy -lt 0 -or $gx -ge $img.W -or $gy -ge $img.H) { continue }
      $c = $img.Px[$gy * $img.W + $gx]
      $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
      $b = New-Object System.Drawing.SolidBrush -ArgumentList $col
      $g.FillRectangle($b, ($ox + $x * $Scale), ($oy + $y * $Scale), $Scale, $Scale)
      $b.Dispose()
    }
  }
  $i++
}
$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"$Out  $($rows.Count) cameos, ${Cols} per row"
$i = 0
foreach ($r in $rows) { "{0,2} {1,-20} row {2} col {3}" -f $i, $r.Name, [int][Math]::Floor($i / $Cols), ($i % $Cols); $i++ }
