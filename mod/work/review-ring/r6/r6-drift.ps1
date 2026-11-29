# r6-drift.ps1 - measure cross-subject consistency of a set of cameo images.
# Reports background tone, subject coverage, bbox, centroid, luminance and palette so "the
# generator is consistent" and "the generator drifts" can be settled numerically.
param(
  [string[]]$Paths,
  [string]$List = '',
  [string]$Tag = 'set'
)
$ErrorActionPreference='Stop'
if ($List) {
  $Paths = @()
  foreach ($ln in [IO.File]::ReadLines($List)) { if ($ln.Trim()) { $Paths += $ln.Trim() } }
}
elseif ($Paths -and $Paths.Count -eq 1 -and $Paths[0] -like '*,*') {
  $Paths = $Paths[0] -split ','
}
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
$rows = @()
foreach ($p in $Paths) {
  $im = [R6Img.Img]::Load((Resolve-Path $p).Path)
  $W = $im.W; $H = $im.H; $n = $W * $H
  # corner background = mean of the four corners, then the ring of border pixels
  $ring = 0.0; $ringN = 0
  for ($x = 0; $x -lt $W; $x++) { foreach ($y in @(0, 1, ($H-2), ($H-1))) { $ring += $im.Lum($y*$W+$x); $ringN++ } }
  for ($y = 0; $y -lt $H; $y++) { foreach ($x in @(0, 1, ($W-2), ($W-1))) { $ring += $im.Lum($y*$W+$x); $ringN++ } }
  $ringMean = $ring / $ringN
  # subject = pixels brighter than ring+18 (works when the backdrop is dark, which it is)
  $thr = $ringMean + 18
  $cov = 0; $minX = $W; $maxX = -1; $minY = $H; $maxY = -1; $sumL = 0.0
  $mx = 0.0; $mn = 0.0
  $area = New-Object double[] $n
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $i = $y*$W + $x
      $l = $im.Lum($i)
      if ($l -gt $thr) {
        $area[$i] = 1.0
        $cov++; $sumL += $l
        if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
        if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
      } else { $area[$i] = 0.0 }
    }
  }
  # soft centroid with luminance weight over the whole frame
  $mw = 0.0; $cx = 0.0; $cy = 0.0
  for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) { $l = $im.Lum($y*$W+$x); $mw += $l; $cx += $x*$l; $cy += $y*$l } }
  if ($mw -gt 0) { $cx = $cx / $mw; $cy = $cy / $mw }
  $bw = 0; $bh = 0
  if ($maxX -ge $minX) { $bw = $maxX-$minX+1 }
  if ($maxY -ge $minY) { $bh = $maxY-$minY+1 }
  # colour-cast: mean RGB of the subject
  $sr = 0.0; $sg = 0.0; $sb = 0.0; $sc = 0
  for ($i = 0; $i -lt $n; $i++) { if ($area[$i] -gt 0) { $c = $im.A[$i]; $sr += ($c -shr 16) -band 0xFF; $sg += ($c -shr 8) -band 0xFF; $sb += $c -band 0xFF; $sc++ } }
  if ($sc -gt 0) { $sr /= $sc; $sg /= $sc; $sb /= $sc }
  $rows += [pscustomobject]@{
    File = [IO.Path]::GetFileName($p)
    RingL = [Math]::Round($ringMean, 1)
    SubjL = [Math]::Round(($(if ($cov -gt 0) { $sumL / $cov } else { 0 })), 1)
    Cov = [Math]::Round(($cov / [double]$n), 3)
    BBox = ("{0}x{1}" -f $bw, $bh)
    BBoxFrac = [Math]::Round((($bw * $bh) / [double]$n), 3)
    CenX = [Math]::Round($cx, 1)
    CenY = [Math]::Round($cy, 1)
    SubjRGB = ("{0},{1},{2}" -f [int]$sr, [int]$sg, [int]$sb)
  }
}
Write-Host ("=== DRIFT " + $Tag + "  (" + $rows.Count + " images, 120x96 = 11520 px)")
$rows | Format-Table -AutoSize | Out-String -Width 130 | Write-Host

# spread statistics
function Spread($vals) {
  $mn = ($vals | Measure-Object -Minimum).Minimum
  $mx = ($vals | Measure-Object -Maximum).Maximum
  $av = ($vals | Measure-Object -Average).Average
  return @{ min = $mn; max = $mx; avg = $av; range = ($mx - $mn) }
}
if ($rows.Count -gt 1) {
  $rl = Spread ($rows | ForEach-Object { $_.RingL })
  $cv = Spread ($rows | ForEach-Object { $_.Cov })
  $cy = Spread ($rows | ForEach-Object { $_.CenY })
  $bf = Spread ($rows | ForEach-Object { $_.BBoxFrac })
  Write-Host ("SPREAD ringL  min {0} max {1} avg {2:N1} range {3}" -f $rl.min, $rl.max, $rl.avg, $rl.range)
  Write-Host ("SPREAD cov    min {0} max {1} avg {2:N3} range {3:N3}" -f $cv.min, $cv.max, $cv.avg, $cv.range)
  Write-Host ("SPREAD cenY   min {0} max {1} avg {2:N1} range {3:N1}" -f $cy.min, $cy.max, $cy.avg, $cy.range)
  Write-Host ("SPREAD bboxFr min {0} max {1} avg {2:N3} range {3:N3}" -f $bf.min, $bf.max, $bf.avg, $bf.range)
}
