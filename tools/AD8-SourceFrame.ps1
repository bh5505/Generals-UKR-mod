# AD8-SourceFrame.ps1 - where is the SUBJECT in the source photograph, and what crop contains it?
#
# The build crops `zelensky_source.jpg` (1309x1696) top-left to a 1309x1309 square (CropBias 0.0).
# That is a framing decision that predates tonight. This tool asks the only question that can
# validate it: where does the skin-tone mass actually sit in the source, and does the chosen square
# contain it with clearance on every side?
#
# Reports the skin bbox in SOURCE coordinates and, for a list of candidate crops, the clearance each
# crop leaves around the subject. A negative clearance means that crop cuts the subject.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$photo = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'

function IsSkin([int]$r, [int]$g, [int]$bl) {
  if ($r -lt 55) { return $false }
  if (-not ($r -ge $g -and $g -ge $bl)) { return $false }
  $mx = [Math]::Max($r, [Math]::Max($g, $bl)); $mn = [Math]::Min($r, [Math]::Min($g, $bl))
  if ($mx -le 0) { return $false }
  $sat = ($mx - $mn) / [double]$mx
  if ($sat -lt 0.10 -or $sat -gt 0.72) { return $false }
  $d = $r - $bl
  if ($d -lt 12 -or $d -gt 150) { return $false }
  return $true
}

$img = [System.Drawing.Bitmap]::FromFile($photo)
try {
  $W = $img.Width; $H = $img.Height
  "source: {0}x{1}" -f $W, $H
  $x0 = $W; $x1 = -1; $y0 = $H; $y1 = -1; $cnt = 0
  for ($y = 0; $y -lt $H; $y += 2) {
    for ($x = 0; $x -lt $W; $x += 2) {
      $c = $img.GetPixel($x, $y)
      if (IsSkin $c.R $c.G $c.B) {
        $cnt++
        if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
        if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
      }
    }
  }
  "skin pixels (2px stride): {0}" -f $cnt
  "subject bbox in source: x {0}..{1}   y {2}..{3}" -f $x0, $x1, $y0, $y1
  "subject bbox as fractions: x {0:N3}..{1:N3}   y {2:N3}..{3:N3}" -f ($x0/[double]$W), ($x1/[double]$W), ($y0/[double]$H), ($y1/[double]$H)
  ''
  'crop candidates (square side = min(W,H) = {0}):' -f ([Math]::Min($W, $H))
  $side = [Math]::Min($W, $H)
  $maxTop = $H - $side
  $cands = @(
    @{ n = 'top-left   (CropBias 0.00)'; l = 0; t = 0 },
    @{ n = 'centre     (CropBias 0.50)'; l = [int](($W - $side) / 2); t = [int]($maxTop * 0.5) },
    @{ n = 'head-anchored (bias 0.20)';  l = [int](($W - $side) / 2); t = [int]($maxTop * 0.20) }
  )
  '{0,-30} {1,6} {2,6} {3,9} {4,9} {5,9} {6,9} {7,7}' -f 'candidate crop', 'left', 'top', 'clearL', 'clearR', 'clearT', 'clearB', 'verdict'
  foreach ($cd in $cands) {
    $cl = $x0 - $cd.l                 # px of background left of the subject
    $cr = ($cd.l + $side) - $x1       # px right of the subject
    $ct = $y0 - $cd.t
    $cb = ($cd.t + $side) - $y1
    $v = if ($cl -lt 0 -or $cr -lt 0 -or $ct -lt 0 -or $cb -lt 0) { 'CUTS SUBJECT' } else { 'contains' }
    '{0,-30} {1,6} {2,6} {3,9} {4,9} {5,9} {6,9} {7,7}' -f $cd.n, $cd.l, $cd.t, $cl, $cr, $ct, $cb, $v
  }
} finally { $img.Dispose() }
