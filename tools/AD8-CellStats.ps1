# AD8-CellStats.ps1 - numeric occupancy of named 60x48 cells. Never reads an image into context.
# Reports, per named rect: mean luma, mean RGB, distinct-colour count, edge density (Sobel-ish),
# alpha stats, and a BLANK verdict. Blank = flat AND low edge density AND near-uniform colour.
param([string]$Sheet = 'mod\uk\Art\Textures\ukr_ui_sci60.tga', [string]$Coords = 'mod\work\round6\coords-sci.txt')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$sheetPath = Join-Path $root $Sheet
$coordsPath = Join-Path $root $Coords
if (-not (Test-Path $sheetPath)) { 'ABORT: sheet missing: ' + $sheetPath; exit 2 }

$b = [System.IO.File]::ReadAllBytes($sheetPath)
$W = [int]$b[12] -bor ([int]$b[13] -shl 8)
$H = [int]$b[14] -bor ([int]$b[15] -shl 8)
$bmp = New-Object System.Drawing.Bitmap($W, $H)
for ($y = 0; $y -lt $H; $y++) {
  $row = $H - 1 - $y
  $off = 18 + ($row * $W * 4)
  for ($x = 0; $x -lt $W; $x++) {
    $j = $off + ($x * 4)
    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
  }
}
"{0}  {1}x{2}" -f (Split-Path $sheetPath -Leaf), $W, $H
'{0,-26} {1,5} {2,6} {3,6} {4,6} {5,6} {6,7} {7,6} {8,8}' -f 'cell', 'rgb', 'lum', 'distn', 'edge', 'alpha', 'aMin', 'verdict', ''

foreach ($line in (Get-Content $coordsPath)) {
  $line = $line.Trim()
  if (-not $line -or $line.StartsWith('#')) { continue }
  $parts = $line -split '\|'
  if ($parts.Count -lt 2) { continue }
  $name = $parts[0].Trim()
  $r = $parts[1] -split ','
  if ($r.Count -lt 4) { continue }
  $x0 = [int]$r[0]; $y0 = [int]$r[1]; $x1 = [int]$r[2]; $y1 = [int]$r[3]

  $rs = 0.0; $gs = 0.0; $bs2 = 0.0; $ls = 0.0; $as = 0.0; $aMin = 255
  $n = 0
  $colors = @{}
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $rs += $c.R; $gs += $c.G; $bs2 += $c.B
      $ls += (0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B)
      $as += $c.A
      if ($c.A -lt $aMin) { $aMin = $c.A }
      $key = ("{0},{1},{2}" -f $c.R, $c.G, $c.B)
      if ($colors.ContainsKey($key)) { $colors[$key]++ } else { $colors[$key] = 1 }
      $n++
    }
  }
  # edge density: mean |horizontal gradient| + |vertical gradient| over the cell
  $es = 0.0; $en = 0
  for ($y = $y0; $y -lt ($y1 - 1); $y++) {
    for ($x = $x0; $x -lt ($x1 - 1); $x++) {
      $p = $bmp.GetPixel($x, $y); $pr = $bmp.GetPixel($x + 1, $y); $pd = $bmp.GetPixel($x, $y + 1)
      $l0 = 0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B
      $l1 = 0.2126 * $pr.R + 0.7152 * $pr.G + 0.0722 * $pr.B
      $l2 = 0.2126 * $pd.R + 0.7152 * $pd.G + 0.0722 * $pd.B
      $es += [Math]::Abs($l1 - $l0) + [Math]::Abs($l2 - $l0); $en++
    }
  }
  $meanL = $ls / $n
  $edge = if ($en -gt 0) { $es / $en } else { 0.0 }
  $distinct = $colors.Count
  $meanA = $as / $n
  $verdict =
    if ($distinct -le 2 -and $edge -lt 2.0) { 'BLANK/flat' }
    elseif ($edge -lt 1.0) { 'near-flat' }
    elseif ($distinct -lt 8) { 'simple-but-drawn' }
    else { 'drawn' }
  '{0,-26} {1,5} {2,6:N1} {3,6} {4,6:N2} {5,6:N0} {6,7:N0} {7,8}' -f $name, ("(" + [int]($rs/$n) + "," + [int]($gs/$n) + "," + [int]($bs2/$n) + ")"), $meanL, $distinct, $edge, $meanA, $aMin, $verdict
}
$bmp.Dispose()
