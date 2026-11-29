# MeasurePng.ps1 - measure aspect ratio and enclosed counters of an emblem PNG.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$EmblemColor = 'yellow'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height

$solid = New-Object 'bool[]' ($W * $H)
$minx = $W; $maxx = -1; $miny = $H; $maxy = -1
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $c = $img.GetPixel($x, $y)
    $on = ($c.A -gt 128)
    $solid[$y * $W + $x] = $on
    if ($on) {
      if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
      if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
    }
  }
}
$img.Dispose()
$w = $maxx - $minx + 1; $h = $maxy - $miny + 1
"canvas            : ${W} x ${H}"
"emblem bbox       : ${w} x ${h} px"
"aspect (w/h)      : " + [math]::Round($w / [double]$h, 3)

# enclosed counters: transparent pixels inside the bbox not reachable from the bbox border
$bg = New-Object 'bool[]' ($W * $H)
for ($y = $miny; $y -le $maxy; $y++) { for ($x = $minx; $x -le $maxx; $x++) { $bg[$y * $W + $x] = -not $solid[$y * $W + $x] } }
$vis = New-Object 'bool[]' ($W * $H)
$st = New-Object System.Collections.Generic.Stack[object]
for ($x = $minx; $x -le $maxx; $x++) { $st.Push(@($x, $miny)); $st.Push(@($x, $maxy)) }
for ($y = $miny; $y -le $maxy; $y++) { $st.Push(@($minx, $y)); $st.Push(@($maxx, $y)) }
while ($st.Count -gt 0) {
  $p = $st.Pop(); $x = $p[0]; $y = $p[1]
  if ($x -lt $minx -or $x -gt $maxx -or $y -lt $miny -or $y -gt $maxy) { continue }
  $i = $y * $W + $x
  if ($vis[$i] -or -not $bg[$i]) { continue }
  $vis[$i] = $true
  $st.Push(@(($x + 1), $y)); $st.Push(@(($x - 1), $y)); $st.Push(@($x, ($y + 1))); $st.Push(@($x, ($y - 1)))
}
$counters = 0
$seen = New-Object 'bool[]' ($W * $H)
for ($y = $miny; $y -le $maxy; $y++) {
  for ($x = $minx; $x -le $maxx; $x++) {
    $i = $y * $W + $x
    if (-not $bg[$i] -or $vis[$i] -or $seen[$i]) { continue }
    $counters++
    $s2 = New-Object System.Collections.Generic.Stack[object]
    $s2.Push(@($x, $y))
    while ($s2.Count -gt 0) {
      $q = $s2.Pop(); $qx = $q[0]; $qy = $q[1]
      if ($qx -lt $minx -or $qx -gt $maxx -or $qy -lt $miny -or $qy -gt $maxy) { continue }
      $j = $qy * $W + $qx
      if ($seen[$j] -or -not $bg[$j] -or $vis[$j]) { continue }
      $seen[$j] = $true
      $s2.Push(@(($qx + 1), $qy)); $s2.Push(@(($qx - 1), $qy)); $s2.Push(@($qx, ($qy + 1))); $s2.Push(@($qx, ($qy - 1)))
    }
  }
}
"enclosed counters : $counters   (official state arms: 9)"
$aspect = $w / [double]$h
if ($aspect -lt 0.75 -and $counters -ge 6) { 'VERDICT: PASS - proportions and counters are tryzub-like' }
else { 'VERDICT: REVIEW - ' + $(if ($aspect -ge 0.75) { 'too wide ' } else { '' }) + $(if ($counters -lt 6) { 'too few counters' } else { '' }) }
