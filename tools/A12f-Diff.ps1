# A12f-Diff.ps1 - numeric A->B diff between two captures, as TEXT.
#
# Two jobs this serves:
#   * does a region differ at all between two frames (flight / AI activity), and
#   * WHERE in the region did it differ (a change-blob list), so a moved unit can be
#     located without looking at a picture.
# Also prints, per frame, the strong-blue and strong-yellow centroid+count in the region, which
# is how a Ukraine-coloured object's position is tracked across frames.
param(
  [Parameter(Mandatory=$true)][string]$A,
  [Parameter(Mandatory=$true)][string]$B,
  [string]$Region = '0,0,800,400',
  [int]$Step = 2,
  [string]$Block = '40,30',       # change-blob grid
  [int]$Threshold = 60,           # per-pixel |dR|+|dG|+|dB| counted as changed
  [switch]$Centroids
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$v = $Region -split ',' | ForEach-Object { [double]$_ }
$rx = [int]$v[0]; $ry = [int]$v[1]; $rw = [int]$v[2]; $rh = [int]$v[3]
$bl = $Block -split ',' | ForEach-Object { [int]$_ }
$bcols = $bl[0]; $brows = $bl[1]

function LoadBmp([string]$p) {
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $p).Path)
  $bm = New-Object System.Drawing.Bitmap($img); $img.Dispose(); return $bm
}
$ia = LoadBmp $A; $ib = LoadBmp $B
if ($ia.Width -ne $ib.Width -or $ia.Height -ne $ib.Height) {
  Write-Host ("SIZE MISMATCH {0}x{1} vs {2}x{3}" -f $ia.Width, $ia.Height, $ib.Width, $ib.Height)
  $ia.Dispose(); $ib.Dispose(); exit 2
}
$s = $ia.Width / 800.0
Write-Host ("A: {0}" -f (Split-Path $A -Leaf))
Write-Host ("B: {0}" -f (Split-Path $B -Leaf))
Write-Host ("client {0}x{1}  region(design) {2},{3} {4}x{5}  threshold {6}" -f $ia.Width, $ia.Height, $rx, $ry, $rw, $rh, $Threshold)

$changed = 0; $total = 0
$cellHits = New-Object 'int[]' ($bcols * $brows)
for ($y = $ry; $y -lt ($ry + $rh); $y += $Step) {
  for ($x = $rx; $x -lt ($rx + $rw); $x += $Step) {
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $ia.Width -or $y -ge $ia.Height) { continue }
    $p = $ia.GetPixel($x, $y); $q = $ib.GetPixel($x, $y)
    $d = [Math]::Abs($p.R - $q.R) + [Math]::Abs($p.G - $q.G) + [Math]::Abs($p.B - $q.B)
    $total++
    if ($d -gt $Threshold) {
      $changed++
      $cx = [int](($x - $rx) / [double]$rw * $bcols); $cy = [int](($y - $ry) / [double]$rh * $brows)
      if ($cx -ge 0 -and $cx -lt $bcols -and $cy -ge 0 -and $cy -lt $brows) { $cellHits[$cy * $bcols + $cx]++ }
    }
  }
}
$pct = if ($total) { 100.0 * $changed / $total } else { 0 }
Write-Host ("CHANGED: {0:N2}%  ({1:N0} of {2:N0} samples above threshold)" -f $pct, $changed, $total)

# top change blobs
$tops = @()
$work = $cellHits.Clone()
for ($k = 0; $k -lt 6; $k++) {
  $best = 0; $bi = -1
  for ($i = 0; $i -lt $work.Count; $i++) { if ($work[$i] -gt $best) { $best = $work[$i]; $bi = $i } }
  if ($bi -lt 0 -or $best -lt 10) { break }
  $cx = [int]($rx + (($bi % $bcols) + 0.5) * $rw / $bcols)
  $cy = [int]($ry + ([Math]::Floor($bi / $bcols) + 0.5) * $rh / $brows)
  $tops += ("design({0},{1}) n={2}" -f $cx, $cy, $best)
  $work[$bi] = 0
}
if ($tops.Count) { Write-Host ("TOP CHANGE BLOBS: {0}" -f ($tops -join '   ')) } else { Write-Host 'TOP CHANGE BLOBS: none' }

if ($Centroids) {
  foreach ($pair in @(@('A', $ia), @('B', $ib))) {
    $label = $pair[0]; $bm = $pair[1]
    $br = 0; $bg = 0; $bb = 0; $bn = 0; $bminx = 99999; $bmaxx = -1; $bminy = 99999; $bmaxy = -1
    $yr = 0; $yg = 0; $yb = 0; $yn = 0; $yminx = 99999; $ymaxx = -1; $yminy = 99999; $ymaxy = -1
    for ($y = $ry; $y -lt ($ry + $rh); $y += $Step) {
      for ($x = $rx; $x -lt ($rx + $rw); $x += $Step) {
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $bm.Width -or $y -ge $bm.Height) { continue }
        $p = $bm.GetPixel($x, $y)
        if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) {
          $br += $p.R; $bg += $p.G; $bb += $p.B; $bn++
          if ($x -lt $bminx) { $bminx = $x }; if ($x -gt $bmaxx) { $bmaxx = $x }
          if ($y -lt $bminy) { $bminy = $y }; if ($y -gt $bmaxy) { $bmaxy = $y }
        }
        if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) {
          $yr += $p.R; $yg += $p.G; $yb += $p.B; $yn++
          if ($x -lt $yminx) { $yminx = $x }; if ($x -gt $ymaxx) { $ymaxx = $x }
          if ($y -lt $yminy) { $yminy = $y }; if ($y -gt $ymaxy) { $ymaxy = $y }
        }
      }
    }
    if ($bn -gt 0) {
      Write-Host ("{0} BLUE  n={1,6} centroid(design)=({2},{3})  bbox=({4},{5})..({6},{7})  meanRgb=({8},{9},{10})" -f `
        $label, $bn, [int](($bminx + $bmaxx) / 2 / $s), [int](($bminy + $bmaxy) / 2 / $s), `
        [int]($bminx / $s), [int]($bminy / $s), [int]($bmaxx / $s), [int]($bmaxy / $s), `
        [int]($br / $bn), [int]($bg / $bn), [int]($bb / $bn))
    } else { Write-Host ("{0} BLUE  n=0" -f $label) }
    if ($yn -gt 0) {
      Write-Host ("{0} YELLOW n={1,6} centroid(design)=({2},{3})  bbox=({4},{5})..({6},{7})  meanRgb=({8},{9},{10})" -f `
        $label, $yn, [int](($yminx + $ymaxx) / 2 / $s), [int](($yminy + $ymaxy) / 2 / $s), `
        [int]($yminx / $s), [int]($yminy / $s), [int]($ymaxx / $s), [int]($ymaxy / $s), `
        [int]($yr / $yn), [int]($yg / $yn), [int]($yb / $yn))
    } else { Write-Host ("{0} YELLOW n=0" -f $label) }
  }
}
$ia.Dispose(); $ib.Dispose()
