# A12-AtlasCell.ps1 - measure saturation of specific rectangles inside a TGA atlas.
# Purpose: distinguish "the shipped cameo art is greyscale" (an ART defect) from
# "the game did not load the texture" (a PACKAGING defect). Those need different fixes.
param(
  [Parameter(Mandatory=$true)][string]$Texture,
  [Parameter(Mandatory=$true)][string]$Cells   # "name:L,T,R,B;name:L,T,R,B"
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Texture)
"atlas: $(Split-Path $Texture -Leaf)  $($img.Width)x$($img.Height)"
foreach ($c in ($Cells -split ';')) {
  $p = $c -split ':'
  if ($p.Count -ne 2) { continue }
  $nm = $p[0].Trim()
  $v = $p[1] -split ','
  if ($v.Count -ne 4) { continue }
  $x0 = [int]$v[0]; $y0 = [int]$v[1]; $x1 = [int]$v[2]; $y1 = [int]$v[3]
  $satSum = 0.0; $n = 0; $lumSum = 0.0
  $rSum = 0; $gSum = 0; $bSum = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p2 = $img.GetPixel($x, $y)
      $mx = [Math]::Max($p2.R, [Math]::Max($p2.G, $p2.B))
      $mn = [Math]::Min($p2.R, [Math]::Min($p2.G, $p2.B))
      if ($mx -gt 18) { $satSum += (($mx - $mn) / [double]$mx) }
      $lumSum += (0.299 * $p2.R + 0.587 * $p2.G + 0.114 * $p2.B)
      $rSum += $p2.R; $gSum += $p2.G; $bSum += $p2.B
      $n++
    }
  }
  if ($n -eq 0) { continue }
  $sat = $satSum / $n
  $mn2 = [Math]::Min($rSum, [Math]::Min($gSum, $bSum)) / [double]$n
  $mx2 = [Math]::Max($rSum, [Math]::Max($gSum, $bSum)) / [double]$n
  $chroma = if ($mx2 -gt 0) { ($mx2 - $mn2) / $mx2 } else { 0 }
  $verdict = if ($sat -ge 0.18) { 'COLOURED' } else { 'GREYSCALE' }
  "{0,-18} {1,3},{2,3}..{3,3},{4,3}  sat={5:N3} chroma={6:N3} lum={7,3}  {8}" -f $nm, $x0, $y0, $x1, $y1, $sat, $chroma, [int]($lumSum / $n), $verdict
}
$img.Dispose()
