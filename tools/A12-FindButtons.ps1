# A12-FindButtons.ps1 - locate menu buttons numerically so clicks are not based on stale coords.
# Reports, for a vertical strip of the frame, the rows that contain the bright blue button
# border/plate, grouped into bands. Output is numbers only.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$X0 = 0.72, [double]$X1 = 0.97,
  [int]$Thresh = 90
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height
$px0 = [int]($X0 * $W); $px1 = [int]($X1 * $W)
"file ${W}x${H}  strip x=$px0..$px1"
$rows = @()
for ($y = 0; $y -lt $H; $y++) {
  $hits = 0; $tot = 0
  for ($x = $px0; $x -lt $px1; $x += 2) {
    $c = $img.GetPixel($x, $y)
    # button plate: notably blue and reasonably bright
    if ($c.B -gt $Thresh -and $c.B -gt ($c.R + 25) -and $c.B -gt ($c.G + 10)) { $hits++ }
    $tot++
  }
  $rows += ,@($y, ($hits / [double][Math]::Max(1, $tot)))
}
$inBand = $false; $start = 0
for ($i = 0; $i -lt $rows.Count; $i++) {
  $y = $rows[$i][0]; $f = $rows[$i][1]
  if ($f -gt 0.25 -and -not $inBand) { $inBand = $true; $start = $y }
  elseif ($f -le 0.25 -and $inBand) {
    $inBand = $false
    if (($y - $start) -ge 10) { 'band y={0}..{1}  h={2}  centre={3}' -f $start, ($y - 1), ($y - $start), [int](($start + $y - 1) / 2) }
  }
}
if ($inBand) { 'band y={0}..{1}  h={2}  centre={3}' -f $start, ($H - 1), ($H - $start), [int](($start + $H - 1) / 2) }
$img.Dispose()
