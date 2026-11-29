# A12f-Minimap.ps1 - locate and count the faction-coloured cluster on the MINIMAP, as numbers.
#
# What this proves for Leg 2 (Ukraine AI on a patched map): the minimap is a linear map->screen
# transform over the WHOLE map, so an AI base that exists shows up as a coloured cluster at a
# stable position even when the camera is nowhere near it. Running this on a series of captures
# answers three things without looking at any image:
#   * does the enemy cluster EXIST at all (count > 0),
#   * is it GROWING (count rising over time = the AI is building), and
#   * did it MOVE (centroid shifting toward our base = the AI is attacking).
#
# Minimap region (cycle-005-calibrated): left ~12% of the client, bottom ~20%.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Tag = '',
  [string]$Region = ''      # optional override 'x,y,w,h' in 800x600 design space
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
$b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
$s = $b.Width / 800.0

if ($Region) {
  $v = $Region -split ',' | ForEach-Object { [double]$_ }
  $mx0 = [int]($v[0] * $s); $my0 = [int]($v[1] * $s)
  $mx1 = [int](($v[0] + $v[2]) * $s); $my1 = [int](($v[1] + $v[3]) * $s)
} else {
  $mx0 = [int]($b.Width * 0.005); $mx1 = [int]($b.Width * 0.125)
  $my0 = [int]($b.Height * 0.795); $my1 = [int]($b.Height * 0.955)
}

# Count four faction-ish colour classes separately. Ukraine fields blue/yellow chrome on its
# buildings; GLA fields green/olive. Scanning all four means one run fingerprints whichever
# faction the AI slot actually rolled, which is exactly what Leg 2 needs to verify.
$nRed = 0; $nBlue = 0; $nYellow = 0; $nGreen = 0; $nAny = 0
$sumX = 0.0; $sumY = 0.0
$bx0 = 99999; $bx1 = -1; $by0 = 99999; $by1 = -1
$set = New-Object 'System.Collections.Generic.HashSet[int]'
for ($y = $my0; $y -lt $my1; $y += 1) {
  for ($x = $mx0; $x -lt $mx1; $x += 1) {
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
    $p = $b.GetPixel($x, $y)
    [void]$set.Add($p.ToArgb())
    $hit = $false
    if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) { $nBlue++; $hit = $true }
    if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) { $nYellow++; $hit = $true }
    if ($p.R -gt 120 -and $p.R -gt $p.G + 50 -and $p.R -gt $p.B + 50) { $nRed++; $hit = $true }
    if ($p.G -gt 90 -and $p.G -gt $p.R + 30 -and $p.G -gt $p.B + 30) { $nGreen++; $hit = $true }
    if ($hit) {
      $nAny++; $sumX += $x; $sumY += $y
      if ($x -lt $bx0) { $bx0 = $x }; if ($x -gt $bx1) { $bx1 = $x }
      if ($y -lt $by0) { $by0 = $y }; if ($y -gt $by1) { $by1 = $y }
    }
  }
}
$cx = if ($nAny) { [int]($sumX / $nAny / $s) } else { -1 }
$cy = if ($nAny) { [int]($sumY / $nAny / $s) } else { -1 }
Write-Host ("{0,-34} {1,-22} mm  blue={2,5} yellow={3,5} red={4,5} green={5,5} total={6,5} centroid(design)=({7},{8}) bbox=({9},{10})..({11},{12}) colours={13}" -f `
  (Split-Path $Path -Leaf), $(if ($Tag) { $Tag } else { '' }), `
  $nBlue, $nYellow, $nRed, $nGreen, $nAny, $cx, $cy, `
  $(if ($nAny) { [int]($bx0 / $s) } else { -1 }), $(if ($nAny) { [int]($by0 / $s) } else { -1 }), `
  $(if ($nAny) { [int]($bx1 / $s) } else { -1 }), $(if ($nAny) { [int]($by1 / $s) } else { -1 }), $set.Count)
$b.Dispose()
