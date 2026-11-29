# A12f-Bar.ps1 - measure the command-bar cells so a selection can be IDENTIFIED numerically.
#
# The 14-slot command grid is COLUMN-MAJOR: slot N -> column ceil(N/2), top row for odd N.
# Cell centres in 800x600 DESIGN space (verified in cycle 005 against hover tooltips):
#   x = 248,303,358,413,468,523,578      rows y = 516 (odd slots) / 571 (even slots)
# An empty slot renders as a flat dark cell (lum ~25, spread ~8); a filled slot carries art.
# So counting OCCUPIED cells tells you what kind of thing is selected without any image:
#   worker       14 slots (11 build buttons + rally + fakes)  -> many occupied
#   Command Post  6
#   Aerodrome     4 slots (MiG, Leleka, rally, sell)          -> exactly 4
#   Leleka        4 slots (attack-move, guard-air, guard, stop)
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Tag = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$xs = @(248, 303, 358, 413, 468, 523, 578)
$ys = @(516, 571)
$half = 17   # half-size of the sampled patch, design units

$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
$b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
$s = $b.Width / 800.0
Write-Host ("file: {0}{1}  client {2}x{3}  scale {4:N3}" -f (Split-Path $Path -Leaf), $(if ($Tag) { "  [$Tag]" } else { '' }), $b.Width, $b.Height, $s)

# occupancy rule calibrated on cycle-005 data: empty slot lum<40 AND spread<12
function Measure-Cell([int]$dcx, [int]$dcy) {
  $x0 = [int](($dcx - $half) * $s); $x1 = [int](($dcx + $half) * $s)
  $y0 = [int](($dcy - $half) * $s); $y1 = [int](($dcy + $half) * $s)
  $rs = 0.0; $gs = 0.0; $bs = 0.0; $lum = 0.0; $spread = 0.0; $n = 0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = $y0; $y -lt $y1; $y += 2) {
    for ($x = $x0; $x -lt $x1; $x += 2) {
      if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
      $p = $b.GetPixel($x, $y)
      $rs += $p.R; $gs += $p.G; $bs += $p.B
      $lum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $n++
      $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
      $spread += ($mx - $mn)
      [void]$set.Add($p.ToArgb())
    }
  }
  if ($n -eq 0) { return $null }
  return [pscustomobject]@{
    R = [int]($rs / $n); G = [int]($gs / $n); B = [int]($bs / $n)
    Lum = [Math]::Round($lum / $n, 1); Spread = [Math]::Round($spread / $n, 1); Colours = $set.Count
  }
}

$occupied = 0
$report = @()
for ($r = 0; $r -lt 2; $r++) {
  for ($c = 0; $c -lt $xs.Count; $c++) {
    $slot = $c * 2 + $r + 1        # column-major: odd slots on the top row
    $st = Measure-Cell $xs[$c] $ys[$r]
    if (-not $st) { continue }
    $empty = ($st.Lum -lt 40 -and $st.Spread -lt 12)
    if (-not $empty) { $occupied++ }
    $report += [pscustomobject]@{ Slot = $slot; Row = $r; X = $xs[$c]; Y = $ys[$r]; St = $st; Empty = $empty }
  }
}
foreach ($it in $report) {
  Write-Host ("  slot {0,2}  design({1},{2})  rgb({3,3},{4,3},{5,3})  lum={6,6:N1}  spread={7,5:N1}  cols={8,4}  {9}" -f `
    $it.Slot, $it.X, $it.Y, $it.St.R, $it.St.G, $it.St.B, $it.St.Lum, $it.St.Spread, $it.St.Colours, $(if ($it.Empty) { 'EMPTY' } else { 'occupied' }))
}
Write-Host ("OCCUPIED CELLS: {0} of {1}" -f $occupied, $report.Count)
$b.Dispose()
