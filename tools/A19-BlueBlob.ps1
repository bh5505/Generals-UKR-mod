# A19-BlueBlob.ps1 - locate the strong-blue subject pixels (Ukrainian livery) in the viewport.
param([Parameter(Mandatory=$true)][string[]]$Paths, [int]$YMax = 415)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($p in ($Paths -split ',')) {
  $img = [System.Drawing.Bitmap]::FromFile($p)
  $minx = 99999; $maxx = -1; $miny = 99999; $maxy = -1; $n = 0
  for ($y = 0; $y -lt $YMax; $y++) {
    for ($x = 0; $x -lt 800; $x++) {
      $c = $img.GetPixel($x, $y)
      if ($c.B -gt 90 -and $c.B -gt ($c.R + 30) -and $c.B -gt ($c.G + 25)) {
        $n++
        if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
        if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
      }
    }
  }
  if ($maxx -lt 0) { '{0,-30} no blue' -f (Split-Path $p -Leaf) }
  else { '{0,-30} blue px={1,6} bbox x {2}..{3} y {4}..{5}  ({6}x{7}) centre ({8},{9})' -f (Split-Path $p -Leaf), $n, $minx, $maxx, $miny, $maxy, ($maxx - $minx), ($maxy - $miny), [int](($minx + $maxx) / 2), [int](($miny + $maxy) / 2) }
  $img.Dispose()
}
