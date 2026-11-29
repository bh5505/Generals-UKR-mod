# A12-ScrollScan.ps1 - find a listbox/scrollbar thumb by scanning a vertical strip for the
# brightest contiguous run (the thumb is a bright plate against a dark trough).
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$X0 = 880, [int]$X1 = 920,
  [int]$Y0 = 180, [int]$Y1 = 410,
  [int]$Bright = 150
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
"scan x=$X0..$X1 y=$Y0..$Y1"
for ($y = $Y0; $y -lt $Y1; $y++) {
  $n = 0; $tot = 0; $sum = 0
  for ($x = $X0; $x -lt $X1; $x++) {
    $c = $img.GetPixel($x, $y)
    $l = (0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B)
    if ($l -gt $Bright) { $n++ }
    $sum += $l; $tot++
  }
  if ($n -ge 2) { 'y={0,4} bright={1,3} meanLum={2,3}' -f $y, $n, [int]($sum / $tot) }
}
$img.Dispose()
