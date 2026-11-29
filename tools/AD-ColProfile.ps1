# AD-ColProfile.ps1 - column luminance profile, sampled, so a band boundary is visible as a step.
param([string]$File = '', [int]$Samples = 40)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
$p = if ([System.IO.Path]::IsPathRooted($File)) { $File } else { Join-Path $root $File }
$bmp = New-Object System.Drawing.Bitmap($p)
$w = $bmp.Width; $h = $bmp.Height
"$File  ${w}x${h}"
# column mean over the TOP 12% of rows only (pure background for these compositions)
$y0 = 0; $y1 = [int]($h * 0.12)
$col = [double[]]::new($w)
for ($x = 0; $x -lt $w; $x++) {
  $s = 0.0; $n = 0
  for ($y = $y0; $y -lt $y1; $y++) { $s += (Lum $bmp.GetPixel($x, $y)); $n++ }
  $col[$x] = $s / $n
}
'column mean over top 12% of rows, every 32px:'
$line1 = ''; $line2 = ''
for ($x = 0; $x -lt $w; $x += 32) { $line1 += ('{0,6}' -f $x); $line2 += ('{0,6:N1}' -f $col[$x]) }
$line1
$line2
''
'max step between adjacent columns:'
$mx = 0.0; $at = -1
for ($x = 1; $x -lt $w; $x++) { $d = [Math]::Abs($col[$x] - $col[$x-1]); if ($d -gt $mx) { $mx = $d; $at = $x } }
"  {0:N2} at x={1}" -f $mx, $at
'steps > 1.5:'
$cnt = 0
for ($x = 1; $x -lt $w; $x++) {
  $d = [Math]::Abs($col[$x] - $col[$x-1])
  if ($d -gt 1.5) { "  x=$x  step={0:N2}" -f $d; $cnt++ }
  if ($cnt -gt 12) { '  ... (truncated)'; break }
}
$bmp.Dispose()
