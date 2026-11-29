# AD-medallion-measure.ps1 -- find the diameter of the general-select medallions in a capture.
param([string]$Png, [int]$BandTop, [int]$BandBottom)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Png))
"$Png  $($src.Width)x$($src.Height)"

# Scan the medallion band for bright (gold frame) runs on each row -> circle extents.
"bright-pixel run extents per row in band y=${BandTop} to ${BandBottom}:"
for ($y = $BandTop; $y -le $BandBottom; $y += 4) {
  $runs = @(); $inRun = $false; $start = 0
  for ($x = 0; $x -lt $src.Width; $x++) {
    $c = $src.GetPixel($x, $y)
    $lum = ($c.R * 0.3 + $c.G * 0.59 + $c.B * 0.11)
    $bright = $lum -gt 95
    if ($bright -and -not $inRun) { $inRun = $true; $start = $x }
    elseif (-not $bright -and $inRun) { $inRun = $false; if (($x - $start) -ge 8) { $runs += ("{0}-{1}({2})" -f $start, ($x - 1), ($x - $start)) } }
  }
  if ($runs.Count -gt 0) { "  y{0,-4} {1}" -f $y, ($runs -join ' ') }
}
$src.Dispose()
