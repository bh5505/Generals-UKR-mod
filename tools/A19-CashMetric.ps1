# A19-CashMetric.ps1 - count bright text pixels in the top-left cash/timer strip (match always has it).
param([Parameter(Mandatory=$true)][string]$Paths)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($p in ($Paths -split ',')) {
  $img = [System.Drawing.Bitmap]::FromFile($p)
  if ($img.Width -lt 700 -or $img.Height -lt 500) { '{0,-44} size {1}x{2} (skipped)' -f (Split-Path $p -Leaf), $img.Width, $img.Height; $img.Dispose(); continue }
  $cash = 0; $n = 0
  for ($y = 0; $y -lt 20; $y++) { for ($x = 0; $x -lt 150; $x++) {
    $c = $img.GetPixel($x, $y)
    $l = 0.299*$c.R + 0.587*$c.G + 0.114*$c.B
    if ($l -gt 150) { $cash++ }
    $n++
  } }
  $grid = 0
  for ($y = 490; $y -lt 595; $y += 2) { for ($x = 200; $x -lt 610; $x += 2) { $c = $img.GetPixel($x, $y); if ((0.299*$c.R + 0.587*$c.G + 0.114*$c.B) -gt 55) { $grid++ } } }
  '{0,-44} cashstrip={1,4} grid={2,5}' -f (Split-Path $p -Leaf), $cash, $grid
  $img.Dispose()
}
