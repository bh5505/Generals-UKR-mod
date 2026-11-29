# A19-GhostColor.ps1 - read the placement ghost colour at a design point from a probe shot.
# Green ghost (valid) vs red ghost (invalid) vs nothing. Samples a 90x70 client-px patch.
param([Parameter(Mandatory=$true)][string]$Path, [Parameter(Mandatory=$true)][string]$Pts)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$sc = $img.Width / 800.0
foreach ($tok in ($Pts -split ',')) {
  $v = $tok -split ':'
  $dx = [double]$v[0]; $dy = [double]$v[1]
  $cx = [int]($dx * $sc); $cy = [int]($dy * $sc)
  $w = [int](80 * $sc); $h = [int](60 * $sc)
  $r = 0.0; $g = 0.0; $b = 0.0; $n = 0; $green = 0; $red = 0
  for ($y = $cy; $y -lt $cy + $h; $y++) { for ($x = $cx; $x -lt $cx + $w; $x++) {
    if ($x -ge $img.Width -or $y -ge $img.Height) { continue }
    $p = $img.GetPixel($x, $y)
    $r += $p.R; $g += $p.G; $b += $p.B; $n++
    if ($p.G -gt $p.R + 15 -and $p.G -gt $p.B + 10) { $green++ }
    if ($p.R -gt $p.G + 25 -and $p.R -gt $p.B + 25) { $red++ }
  } }
  if ($n -eq 0) { continue }
  '{0,-12} rgb({1,3},{2,3},{3,3}) green%={4,5:P1} red%={5,5:P1} -> {6}' -f $tok, [int]($r/$n), [int]($g/$n), [int]($b/$n), ($green/$n), ($red/$n), $(if ($green -gt $red * 1.5 -and $green -gt ($n * 0.02)) { 'GREEN (valid)' } elseif ($red -gt $green * 1.5 -and $red -gt ($n * 0.02)) { 'RED (invalid)' } else { 'no ghost' })
}
$img.Dispose()
