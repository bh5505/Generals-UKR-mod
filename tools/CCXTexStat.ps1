# CCXTexStat.ps1 - numeric stats for one or more TGA textures: size, mean alpha, alpha histogram,
# mean colour, and a coarse 8x8 colour grid (so I can "see" the layout numerically).
param(
  [Parameter(Mandatory=$true)][string[]]$Paths
)
$ErrorActionPreference = 'Stop'
# comma-array CLI args arrive as ONE comma-joined string on this harness - normalise
$flat = New-Object System.Collections.Generic.List[string]
foreach ($x in $Paths) { foreach ($y in ($x -split ',')) { if ($y.Trim()) { $flat.Add($y.Trim()) } } }
$Paths = $flat
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
foreach ($p in $Paths) {
  if (-not (Test-Path $p)) { "MISSING: $p"; continue }
  $r = ReadTga $p
  $w = $r.W; $h = $r.H; $px = $r.Px
  $sumA = 0; $a0 = 0; $a255 = 0; $sumR = 0; $sumG = 0; $sumB = 0
  for ($i = 0; $i -lt $px.Count; $i++) {
    $c = $px[$i]
    $a = ($c -shr 24) -band 0xFF
    $sumA += $a
    if ($a -eq 0) { $a0++ }
    if ($a -eq 255) { $a255++ }
    $sumR += ($c -shr 16) -band 0xFF
    $sumG += ($c -shr 8) -band 0xFF
    $sumB += $c -band 0xFF
  }
  $n = $px.Count
  '{0}' -f (Split-Path $p -Leaf)
  '   {0}x{1}  meanA={2:N1}  opaque={3:N1}%  alpha0={4:N1}%  meanRGB=({5:N0},{6:N0},{7:N0})' -f `
    $w, $h, ($sumA / $n), (100.0 * $a255 / $n), (100.0 * $a0 / $n), ($sumR / $n), ($sumG / $n), ($sumB / $n)
  # 8x8 grid of mean colour, alpha-weighted
  $gx = 8; $gy = 8
  for ($gyi = 0; $gyi -lt $gy; $gyi++) {
    $line = ''
    for ($gxi = 0; $gxi -lt $gx; $gxi++) {
      $x0 = [int]($gxi * $w / $gx); $x1 = [int](($gxi + 1) * $w / $gx)
      $y0 = [int]($gyi * $h / $gy); $y1 = [int](($gyi + 1) * $h / $gy)
      $sr = 0; $sg = 0; $sb = 0; $sa = 0; $k = 0
      for ($y = $y0; $y -lt $y1; $y++) {
        for ($x = $x0; $x -lt $x1; $x++) {
          $c = $px[$y * $w + $x]
          $sr += ($c -shr 16) -band 0xFF; $sg += ($c -shr 8) -band 0xFF; $sb += $c -band 0xFF
          $sa += ($c -shr 24) -band 0xFF; $k++
        }
      }
      if ($k -eq 0) { continue }
      $line += ('{0:X2}{1:X2}{2:X2}/{3:X2} ' -f [int]($sr / $k), [int]($sg / $k), [int]($sb / $k), [int]($sa / $k))
    }
    '   y{0}  {1}' -f $gyi, $line
  }
}
