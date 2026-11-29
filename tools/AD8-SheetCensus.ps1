# AD8-SheetCensus.ps1 - is the WHOLE sheet flat, or just the cells I sampled?
# Prints a coarse 16x16 grid of mean luma so a blank sheet vs a sparse sheet is obvious at a glance
# without ever loading an image into the agent's context.
param([string]$Sheet)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$p = if ([System.IO.Path]::IsPathRooted($Sheet)) { $Sheet } else { Join-Path $root $Sheet }
if (-not (Test-Path $p)) { 'ABORT: ' + $p; exit 2 }
$b = [System.IO.File]::ReadAllBytes($p)
$W = [int]$b[12] -bor ([int]$b[13] -shl 8)
$H = [int]$b[14] -bor ([int]$b[15] -shl 8)
$bmp = New-Object System.Drawing.Bitmap($W, $H)
for ($y = 0; $y -lt $H; $y++) { $row = $H - 1 - $y; $off = 18 + ($row * $W * 4)
  for ($x = 0; $x -lt $W; $x++) { $j = $off + ($x * 4); $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }

$colors = @{}
$sum = 0.0
for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) { $c = $bmp.GetPixel($x,$y); $sum += (0.2126*$c.R+0.7152*$c.G+0.0722*$c.B); $k = "$($c.R),$($c.G),$($c.B)"; if($colors.ContainsKey($k)){$colors[$k]++}else{$colors[$k]=1} } }
"{0}  {1}x{2}  meanLum={3:N2}  distinctColours={4}" -f (Split-Path $p -Leaf), $W, $H, ($sum/($W*$H)), $colors.Count
''
'top colours:'
$colors.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 6 | ForEach-Object { '  ({0})  {1} px  {2:N2}%' -f $_.Key, $_.Value, (100.0*$_.Value/($W*$H)) }
''
'16x16 mean-luma grid (cells of {0}x{1}px; # = bright, . = flat dark):' -f ([int]($W/16)), ([int]($H/16))
for ($gv = 0; $gv -lt 16; $gv++) {
  $line = ''
  for ($gu = 0; $gu -lt 16; $gu++) {
    $x0 = [int]($gu*$W/16); $x1 = [int](($gu+1)*$W/16)
    $y0 = [int]($gv*$H/16); $y1 = [int](($gv+1)*$H/16)
    $s = 0.0; $n = 0; $mn = 255.0; $mx = 0.0
    for ($y=$y0; $y -lt $y1; $y+=2) { for ($x=$x0; $x -lt $x1; $x+=2) { $c=$bmp.GetPixel($x,$y); $l=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $s+=$l; $n++; if($l -lt $mn){$mn=$l}; if($l -gt $mx){$mx=$l} } }
    $m = $s/$n
    $ch = if (($mx - $mn) -lt 6) { '.' } elseif ($m -gt 170) { '#' } elseif ($m -gt 110) { '+' } elseif ($m -gt 60) { '-' } else { ':' }
    $line += $ch
  }
  '  ' + $line
}
$bmp.Dispose()
