# A12-FindText.ps1 - locate button-label rows by white-ish text density in a column strip.
# More reliable than border detection because the menu buttons are translucent dark plates over
# a bright animated backdrop, so their border colour varies; their LABEL is always near-white.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$X0 = 0.70, [double]$X1 = 0.96,
  [double]$Y0 = 0.05, [double]$Y1 = 0.75,
  [int]$MinWhite = 190,
  [double]$MinFrac = 0.004
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height
$px0 = [int]($X0 * $W); $px1 = [int]($X1 * $W)
$py0 = [int]($Y0 * $H); $py1 = [int]($Y1 * $H)
"file ${W}x${H} strip x=$px0..$px1 y=$py0..$py1"
$in = $false; $start = 0; $prev = 0
for ($y = $py0; $y -lt $py1; $y++) {
  $white = 0; $tot = 0
  for ($x = $px0; $x -lt $px1; $x++) {
    $c = $img.GetPixel($x, $y)
    if ($c.R -gt $MinWhite -and $c.G -gt $MinWhite -and $c.B -gt $MinWhite) { $white++ }
    $tot++
  }
  $f = $white / [double]$tot
  if ($f -gt $MinFrac -and -not $in) { $in = $true; $start = $y }
  elseif ($f -le $MinFrac -and $in) {
    $in = $false
    if (($y - $start) -ge 5) { 'text row y={0}..{1}  h={2}  centre={3}' -f $start, ($y - 1), ($y - $start), [int](($start + $y - 1) / 2) }
  }
  $prev = $y
}
if ($in) { 'text row y={0}..{1}  centre={2}' -f $start, $prev, [int](($start + $prev) / 2) }
$img.Dispose()
