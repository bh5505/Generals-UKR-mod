# StencilProbe.ps1 - numeric verification for stencil cells. NEVER reads images into context.
# Measures, per cell buffer:
#   coverage      fraction of pixels that are not the background plate
#   palette       fraction of pixels within tolerance of the reference palette
#   edgeDensity   mean Sobel magnitude (whole cell)
#   boundary      mean Sobel over strong edges (the legibility criterion)
#   lum, sat      mean luminance / saturation
# and across a set:
#   thumbCorr     max pairwise correlation at 12x12 (the thumbnail legibility test)
param(
  [string]$CellsDir = 'mod\work\ui\render\stencil',
  [string]$List = '',            # optional TSV: cell<TAB>filebasename
  [int]$W = 60, [int]$H = 48
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$refPalette = @(
  @(20,22,15), @(74,82,64), @(143,164,118), @(32,36,28), @(89,97,77),
  @(93,107,78), @(107,122,90), @(74,82,64), @(61,67,56), @(57,66,47),
  @(255,213,0), @(192,57,43), @(159,180,216), @(201,162,39), @(207,212,196)
)

function Read-Cell([string]$path, [int]$w, [int]$h) {
  $b = [IO.File]::ReadAllBytes($path)
  $tw = [int]$b[12] + 256 * [int]$b[13]
  $th = [int]$b[14] + 256 * [int]$b[15]
  if ($tw -ne $w -or $th -ne $h) { throw ('bad cell size ' + $tw + 'x' + $th + ' in ' + $path) }
  $lum = New-Object double[] ($w * $h)
  $r = New-Object byte[] ($w * $h)
  $g2 = New-Object byte[] ($w * $h)
  $bl = New-Object byte[] ($w * $h)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = $iy * $w + $x
      $bl[$d] = $b[$o]; $g2[$d] = $b[$o + 1]; $r[$d] = $b[$o + 2]
      $lum[$d] = 0.299 * $b[$o + 2] + 0.587 * $b[$o + 1] + 0.114 * $b[$o]
    }
  }
  return @{ lum = $lum; r = $r; g = $g2; b = $bl; w = $w; h = $h }
}

function Get-Metrics($cell) {
  $w = $cell.w; $h = $cell.h; $n = $w * $h
  $lumSum = 0.0; $satSum = 0.0; $coverN = 0; $palN = 0
  for ($i = 0; $i -lt $n; $i++) {
    $r = $cell.r[$i]; $g = $cell.g[$i]; $b = $cell.b[$i]
    $lumSum += 0.299 * $r + 0.587 * $g + 0.114 * $b
    $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
    if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
    # coverage: distance from the plate colour
    $d = [Math]::Abs($r - 20) + [Math]::Abs($g - 22) + [Math]::Abs($b - 15)
    if ($d -gt 24) { $coverN++ }
    # palette compliance: nearest reference colour within tolerance
    $best = 999
    foreach ($p in $refPalette) {
      $dd = [Math]::Abs($r - $p[0]) + [Math]::Abs($g - $p[1]) + [Math]::Abs($b - $p[2])
      if ($dd -lt $best) { $best = $dd }
    }
    if ($best -le 46) { $palN++ }
  }
  $edgeSum = 0.0; $edgeN = 0; $strongSum = 0.0; $strongN = 0
  for ($y = 1; $y -lt $h - 1; $y++) {
    for ($x = 1; $x -lt $w - 1; $x++) {
      $gx = -$cell.lum[($y-1)*$w+$x-1] - 2*$cell.lum[$y*$w+$x-1] - $cell.lum[($y+1)*$w+$x-1] + $cell.lum[($y-1)*$w+$x+1] + 2*$cell.lum[$y*$w+$x+1] + $cell.lum[($y+1)*$w+$x+1]
      $gy = -$cell.lum[($y-1)*$w+$x-1] - 2*$cell.lum[($y-1)*$w+$x] - $cell.lum[($y-1)*$w+$x+1] + $cell.lum[($y+1)*$w+$x-1] + 2*$cell.lum[($y+1)*$w+$x] + $cell.lum[($y+1)*$w+$x+1]
      $m = [Math]::Sqrt($gx*$gx + $gy*$gy)
      $edgeSum += $m; $edgeN++
      if ($m -gt 40) { $strongSum += $m; $strongN++ }
    }
  }
  return @{
    lum = [Math]::Round($lumSum / $n, 1)
    sat = [Math]::Round($satSum / $n, 3)
    coverage = [Math]::Round(100.0 * $coverN / $n, 1)
    palette = [Math]::Round(100.0 * $palN / $n, 1)
    edge = [Math]::Round($edgeSum / [Math]::Max(1, $edgeN), 1)
    boundary = [Math]::Round($strongSum / [Math]::Max(1, $strongN), 1)
  }
}

# 12x12 thumbnail of luminance, for the legibility test
function Thumb($cell) {
  $t = 12
  $out = New-Object double[] ($t * $t)
  $sx = $cell.w / [double]$t; $sy = $cell.h / [double]$t
  for ($y = 0; $y -lt $t; $y++) {
    for ($x = 0; $x -lt $t; $x++) {
      $x0 = [int][Math]::Floor($x * $sx); $x1 = [int][Math]::Ceiling(($x+1) * $sx) - 1
      $y0 = [int][Math]::Floor($y * $sy); $y1 = [int][Math]::Ceiling(($y+1) * $sy) - 1
      if ($x1 -lt $x0) { $x1 = $x0 }; if ($y1 -lt $y0) { $y1 = $y0 }
      $s = 0.0; $n = 0
      for ($yy = $y0; $yy -le $y1; $yy++) { for ($xx = $x0; $xx -le $x1; $xx++) { $s += $cell.lum[$yy * $cell.w + $xx]; $n++ } }
      $out[$y * $t + $x] = $s / $n
    }
  }
  return $out
}

function Corr2([double[]]$a, [double[]]$b) {
  $n = $a.Length; $ma = 0.0; $mb = 0.0
  for ($i = 0; $i -lt $n; $i++) { $ma += $a[$i]; $mb += $b[$i] }
  $ma /= $n; $mb /= $n
  $num = 0.0; $da = 0.0; $db = 0.0
  for ($i = 0; $i -lt $n; $i++) { $va = $a[$i]-$ma; $vb = $b[$i]-$mb; $num += $va*$vb; $da += $va*$va; $db += $vb*$vb }
  $den = [Math]::Sqrt($da * $db)
  if ($den -lt 1e-9) { return 0.0 }
  return $num / $den
}

# enumerate cells
$cells = @()
if ($List) {
  foreach ($line in [IO.File]::ReadLines($List)) {
    if ($line -match '^\s*$' -or $line -match '^cell\s') { continue }
    $p = $line -split "`t"
    $f = Join-Path $CellsDir ($p[1])
    if (Test-Path $f) { $cells += [pscustomobject]@{ name = $p[0]; path = $f } }
  }
} else {
  Get-ChildItem $CellsDir -Filter '*_60.tga' | ForEach-Object { $cells += [pscustomobject]@{ name = $_.BaseName; path = $_.FullName } }
}

Write-Host ('=== ' + $cells.Count + ' cells')
Write-Host ('{0,-26} {1,6} {2,6} {3,7} {4,7} {5,6} {6,7}' -f 'cell', 'lum', 'sat', 'cover%', 'palette%', 'edge', 'boundary')
$rows = @()
foreach ($c in $cells) {
  $cell = Read-Cell $c.path $W $H
  $m = Get-Metrics $cell
  $rows += [pscustomobject]@{ name = $c.name; metrics = $m; thumb = (Thumb $cell) }
  Write-Host ('{0,-26} {1,6} {2,6} {3,7} {4,7} {5,6} {6,7}' -f $c.name, $m.lum, $m.sat, $m.coverage, $m.palette, $m.edge, $m.boundary)
}
if ($rows.Count -gt 1) {
  $maxC = 0.0; $maxPair = ''
  for ($i = 0; $i -lt $rows.Count; $i++) {
    for ($j = $i + 1; $j -lt $rows.Count; $j++) {
      $cc = Corr2 $rows[$i].thumb $rows[$j].thumb
      if ($cc -gt $maxC) { $maxC = $cc; $maxPair = $rows[$i].name + ' vs ' + $rows[$j].name }
    }
  }
  Write-Host ''
  Write-Host ('12x12 thumbnail legibility: max pairwise correlation ' + [Math]::Round($maxC, 3) + ' (' + $maxPair + ')  -> ' + $(if ($maxC -lt 0.9) { 'PASS (<0.9)' } else { 'FAIL' }))
  $avgEdge = ($rows | ForEach-Object { $_.metrics.edge } | Measure-Object -Average).Average
  $avgBound = ($rows | ForEach-Object { $_.metrics.boundary } | Measure-Object -Average).Average
  $avgPal = ($rows | ForEach-Object { $_.metrics.palette } | Measure-Object -Average).Average
  Write-Host ('mean edge=' + [Math]::Round($avgEdge,1) + '  mean boundary=' + [Math]::Round($avgBound,1) + '  mean palette compliance=' + [Math]::Round($avgPal,1) + '%')
}
