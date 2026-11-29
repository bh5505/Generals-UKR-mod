# A19-StateMetric.ps1 - compute candidate "am I in a live match" metrics for frames.
# Regions: command grid (200..610 x 490..595), minimap (0..190 x 430..600), top strip (0..800 x 0..30).
param([Parameter(Mandatory=$true)][string]$Paths)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($p in ($Paths -split ',')) {
  $img = [System.Drawing.Bitmap]::FromFile($p)
  if ($img.Width -lt 700 -or $img.Height -lt 500) { '{0,-46} size {1}x{2} (skipped)' -f (Split-Path $p -Leaf), $img.Width, $img.Height; $img.Dispose(); continue }
  $grid = 0; $mini = 0; $miniVar = 0.0; $top = 0
  for ($y = 490; $y -lt 595; $y += 2) { for ($x = 200; $x -lt 610; $x += 2) { $c = $img.GetPixel($x, $y); if ((0.299*$c.R + 0.587*$c.G + 0.114*$c.B) -gt 55) { $grid++ } } }
  $sum = 0.0; $sum2 = 0.0; $n = 0
  for ($y = 430; $y -lt 600; $y += 3) { for ($x = 5; $x -lt 185; $x += 3) { $c = $img.GetPixel($x, $y); $l = 0.299*$c.R + 0.587*$c.G + 0.114*$c.B; if ($l -gt 55) { $mini++ }; $sum += $l; $sum2 += $l * $l; $n++ } }
  if ($n -gt 0) { $m = $sum / $n; $miniVar = $sum2 / $n - $m * $m }
  for ($x = 0; $x -lt 800; $x += 2) { $c = $img.GetPixel($x, 15); if ((0.299*$c.R + 0.587*$c.G + 0.114*$c.B) -gt 55) { $top++ } }
  '{0,-46} grid={1,5} mini={2,5} miniVar={3,9:N0} top={4,4}' -f (Split-Path $p -Leaf), $grid, $mini, $miniVar, $top
  $img.Dispose()
}
