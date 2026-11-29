# MeasureTrident.ps1 - measure the emblem the shipped textures actually contain.
# The official Ukrainian small state arms have w/h = 0.609 (clearly taller than wide) and
# nine enclosed counters. Our DrawTrident() output is reported to be square (1.0) with zero counters.
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$size = 128
$px = DrawTrident $size $size $null (0x00FFD700) (0x000057B7)

$minx = $size; $maxx = -1; $miny = $size; $maxy = -1
for ($y = 0; $y -lt $size; $y++) {
  for ($x = 0; $x -lt $size; $x++) {
    $c = $px[$y * $size + $x]
    $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
    if (($r -gt 200) -and ($g -gt 160) -and ($b -lt 90)) {
      if ($x -lt $minx) { $minx = $x }
      if ($x -gt $maxx) { $maxx = $x }
      if ($y -lt $miny) { $miny = $y }
      if ($y -gt $maxy) { $maxy = $y }
    }
  }
}
$w = $maxx - $minx + 1
$h = $maxy - $miny + 1
"emblem bounding box : ${w} x ${h} px"
"aspect (w/h)        : " + [math]::Round($w / [double]$h, 3)
"official aspect     : 0.609  (state arms are clearly taller than wide)"

# count enclosed background holes (counters) inside the emblem bbox: background pixels
# not reachable from the bbox edge via 4-connected background = enclosed counter
$inBox = New-Object 'bool[]' ($size * $size)
for ($y = $miny; $y -le $maxy; $y++) { for ($x = $minx; $x -le $maxx; $x++) { $inBox[$y * $size + $x] = $true } }
$bg = New-Object 'bool[]' ($size * $size)
for ($y = $miny; $y -le $maxy; $y++) {
  for ($x = $minx; $x -le $maxx; $x++) {
    $c = $px[$y * $size + $x]
    $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
    $isEmblem = ($r -gt 200) -and ($g -gt 160) -and ($b -lt 90)
    $bg[$y * $size + $x] = -not $isEmblem
  }
}
$visited = New-Object 'bool[]' ($size * $size)
$stack = New-Object System.Collections.Generic.Stack[object]
for ($x = $minx; $x -le $maxx; $x++) { $stack.Push(@($x, $miny)); $stack.Push(@($x, $maxy)) }
for ($y = $miny; $y -le $maxy; $y++) { $stack.Push(@($minx, $y)); $stack.Push(@($maxx, $y)) }
while ($stack.Count -gt 0) {
  $p = $stack.Pop(); $x = $p[0]; $y = $p[1]
  if ($x -lt $minx -or $x -gt $maxx -or $y -lt $miny -or $y -gt $maxy) { continue }
  $i = $y * $size + $x
  if ($visited[$i] -or -not $bg[$i]) { continue }
  $visited[$i] = $true
  $stack.Push(@(($x + 1), $y)); $stack.Push(@(($x - 1), $y))
  $stack.Push(@($x, ($y + 1))); $stack.Push(@($x, ($y - 1)))
}
$counters = 0
$seen = New-Object 'bool[]' ($size * $size)
for ($y = $miny; $y -le $maxy; $y++) {
  for ($x = $minx; $x -le $maxx; $x++) {
    $i = $y * $size + $x
    if (-not $bg[$i] -or $visited[$i] -or $seen[$i]) { continue }
    $counters++
    $s2 = New-Object System.Collections.Generic.Stack[object]
    $s2.Push(@($x, $y))
    while ($s2.Count -gt 0) {
      $q = $s2.Pop(); $qx = $q[0]; $qy = $q[1]
      if ($qx -lt $minx -or $qx -gt $maxx -or $qy -lt $miny -or $qy -gt $maxy) { continue }
      $j = $qy * $size + $qx
      if ($seen[$j] -or -not $bg[$j] -or $visited[$j]) { continue }
      $seen[$j] = $true
      $s2.Push(@(($qx + 1), $qy)); $s2.Push(@(($qx - 1), $qy))
      $s2.Push(@($qx, ($qy + 1))); $s2.Push(@($qx, ($qy - 1)))
    }
  }
}
"enclosed counters   : $counters   (official state arms have 9)"
if (($w / [double]$h) -gt 0.85 -and $counters -lt 3) {
  'VERDICT: the shipped glyph is NOT a tryzub - square composition, no counters.'
} else {
  'VERDICT: shape is plausibly a tryzub.'
}
