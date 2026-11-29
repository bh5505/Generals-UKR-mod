# QA-RadarMap.ps1 - read the CONTROL BAR RADAR as TEXT instead of pixels.
#
# WHY
#   The question "is there an AI base at its start position" has never been answered because fog hides it
#   from the 3D view. The radar is the only control the engine draws from map space. If the radar is a
#   linear whole-map transform, then radar_px = f(world_xy), and a base at a KNOWN start position lights
#   up a KNOWN cell. That is numeric and falsifiable: no image has to be read, no fog assumed away.
#
#   This tool prints an ASCII luminance map of the radar and the mean/peak luminance of the cell around
#   each start position in BOTH Y orientations (the minimap may or may not flip Y). If the radar is
#   whole-map, one orientation shows OUR OWN known base bright. If NEITHER orientation finds our own base,
#   the radar is not a whole-map transform and every conclusion drawn from it must be thrown away.
#   That failure mode is what -SelfTest injects.
#
# USAGE
#   powershell -File tools\QA-RadarMap.ps1 -Path shot.png
#   powershell -File tools\QA-RadarMap.ps1 -Path shot.png -Starts "536.72,3187.94;1733.30,4204.72"
#   powershell -File tools\QA-RadarMap.ps1 -SelfTest
#
# REGION: measured from ControlBar.wnd:LeftHUD = UPPERLEFT 7 443, BOTTOMRIGHT 174 595 @ 800x600.
param(
  [string]$Path = '',
  [string]$Region = '7,443,167,152',
  [double]$World = 4900.0,
  [string]$Starts = '536.72,3187.94;1733.30,4204.72;3195.90,4102.59;4361.28,3126.10;4426.29,1630.47;3095.26,538.73;1752.53,538.75;460.33,1679.01',
  [int]$Cols = 40,
  [int]$Rows = 32,
  [int]$Cell = 2,
  [switch]$NoMap,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

# grid is a FLAT double[] of length Rows*Cols, row-major. Avoids PowerShell 2D-array unrolling.
function Get-RadarGrid {
  param([System.Drawing.Bitmap]$Bmp, [int]$Rx, [int]$Ry, [int]$Rw, [int]$Rh, [int]$Cols, [int]$Rows)
  $g = New-Object 'double[]' ($Rows * $Cols)
  for ($cy = 0; $cy -lt $Rows; $cy++) {
    for ($cx = 0; $cx -lt $Cols; $cx++) {
      $x0 = [int]($Rx + ($cx * $Rw / $Cols)); $x1 = [int]($Rx + (($cx + 1) * $Rw / $Cols))
      $y0 = [int]($Ry + ($cy * $Rh / $Rows)); $y1 = [int]($Ry + (($cy + 1) * $Rh / $Rows))
      if ($x1 -le $x0) { $x1 = $x0 + 1 }; if ($y1 -le $y0) { $y1 = $y0 + 1 }
      $sum = 0.0; $n = 0
      for ($y = $y0; $y -lt $y1; $y++) {
        for ($x = $x0; $x -lt $x1; $x++) {
          if ($x -ge 0 -and $y -ge 0 -and $x -lt $Bmp.Width -and $y -lt $Bmp.Height) {
            $p = $Bmp.GetPixel($x, $y); $sum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $n++
          }
        }
      }
      $g[$cy * $Cols + $cx] = if ($n -gt 0) { $sum / $n } else { 0.0 }
    }
  }
  return $g
}

function Get-StartCell {
  param([double]$Wx, [double]$Wy, [double]$World, [int]$Cols, [int]$Rows, [string]$Flip)
  $fx = $Wx / $World
  $fy = if ($Flip -eq 'up') { 1.0 - ($Wy / $World) } else { $Wy / $World }
  $cx = [int][Math]::Floor($fx * $Cols); $cy = [int][Math]::Floor($fy * $Rows)
  if ($cx -ge $Cols) { $cx = $Cols - 1 }; if ($cy -ge $Rows) { $cy = $Rows - 1 }
  if ($cx -lt 0) { $cx = 0 }; if ($cy -lt 0) { $cy = 0 }
  return @($cx, $cy)
}

function Get-CellLum {
  param([double[]]$Grid, [int]$Cx, [int]$Cy, [int]$Radius, [int]$Cols, [int]$Rows)
  $sum = 0.0; $n = 0; $mx = 0.0
  for ($y = [Math]::Max(0, $Cy - $Radius); $y -le [Math]::Min($Rows - 1, $Cy + $Radius); $y++) {
    for ($x = [Math]::Max(0, $Cx - $Radius); $x -le [Math]::Min($Cols - 1, $Cx + $Radius); $x++) {
      $v = $Grid[$y * $Cols + $x]; $sum += $v; $n++
      if ($v -gt $mx) { $mx = $v }
    }
  }
  return @(($sum / [Math]::Max(1, $n)), $mx)
}

function Write-RadarReport {
  param([System.Drawing.Bitmap]$Bmp, [int[]]$Rect, [double]$World, [int]$Cols, [int]$Rows,
        [int]$Cell, [string[]]$StartPairs, [switch]$NoMap)
  $grid = Get-RadarGrid -Bmp $Bmp -Rx $Rect[0] -Ry $Rect[1] -Rw $Rect[2] -Rh $Rect[3] -Cols $Cols -Rows $Rows
  $allSum = 0.0
  for ($i = 0; $i -lt $grid.Length; $i++) { $allSum += $grid[$i] }
  $mean = $allSum / $grid.Length
  $mx = 0.0; for ($i = 0; $i -lt $grid.Length; $i++) { if ($grid[$i] -gt $mx) { $mx = $grid[$i] } }
  Write-Host ("  radar rect = {0},{1} {2}x{3}   meanLum={4:N1}  maxCellLum={5:N1}" -f $Rect[0], $Rect[1], $Rect[2], $Rect[3], $mean, $mx)

  Write-Host "  start-position cells (mean/peak luminance of a patch):"
  Write-Host ("    {0,-3} {1,-22} {2,-30} {3}" -f '#', 'world(x,y)', 'Y-down (cell, lum)', 'Y-up (cell, lum)')
  for ($i = 0; $i -lt $StartPairs.Count; $i++) {
    $pr = $StartPairs[$i] -split ','
    $wx = [double]$pr[0]; $wy = [double]$pr[1]
    $dn = Get-StartCell -Wx $wx -Wy $wy -World $World -Cols $Cols -Rows $Rows -Flip 'down'
    $up = Get-StartCell -Wx $wx -Wy $wy -World $World -Cols $Cols -Rows $Rows -Flip 'up'
    $ld = Get-CellLum -Grid $grid -Cx $dn[0] -Cy $dn[1] -Radius $Cell -Cols $Cols -Rows $Rows
    $lu = Get-CellLum -Grid $grid -Cx $up[0] -Cy $up[1] -Radius $Cell -Cols $Cols -Rows $Rows
    Write-Host ("    P{0,-2} {1,-22} ({2,2},{3,2}) {4,6:N1}/{5,-6:N1}      ({6,2},{7,2}) {8,6:N1}/{9,-6:N1}" -f `
      ($i + 1), ("{0:N1},{1:N1}" -f $wx, $wy), $dn[0], $dn[1], $ld[0], $ld[1], $up[0], $up[1], $lu[0], $lu[1])
  }

  if (-not $NoMap) {
    Write-Host "  ASCII luminance (left = world X min; row 0 = top of radar):"
    $ramp = ' .:-=+*#%@'
    for ($y = 0; $y -lt $Rows; $y++) {
      $sb = New-Object System.Text.StringBuilder
      for ($x = 0; $x -lt $Cols; $x++) {
        $v = $grid[$y * $Cols + $x] / 255.0
        $k = [int][Math]::Floor($v * ($ramp.Length - 1))
        if ($k -lt 0) { $k = 0 }; if ($k -ge $ramp.Length) { $k = $ramp.Length - 1 }
        [void]$sb.Append($ramp[$k])
      }
      Write-Host ("    |{0}|" -f $sb.ToString())
    }
  }
  return @($mean, $mx)
}

# ---------------------------------------------------------------- self-test: inject broken cases
if ($SelfTest) {
  $fail = New-Object System.Collections.Generic.List[string]
  $cases = 0
  $rect = @(7, 443, 167, 152)
  $W = 4900.0
  $cols = 40; $rows = 32

  $bmp = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0))
  $c = Get-StartCell -Wx 1733.30 -Wy 4204.72 -World $W -Cols $cols -Rows $rows -Flip 'up'
  $px = $rect[0] + ($c[0] + 0.5) * $rect[2] / $cols
  $py = $rect[1] + ($c[1] + 0.5) * $rect[3] / $rows
  $g.FillRectangle([System.Drawing.Brushes]::White, [single]($px - 2), [single]($py - 2), 5, 5)
  $g.Dispose()
  $grid = Get-RadarGrid -Bmp $bmp -Rx $rect[0] -Ry $rect[1] -Rw $rect[2] -Rh $rect[3] -Cols $cols -Rows $rows
  $lu = Get-CellLum -Grid $grid -Cx $c[0] -Cy $c[1] -Radius 1 -Cols $cols -Rows $rows
  $dnc = Get-StartCell -Wx 1733.30 -Wy 4204.72 -World $W -Cols $cols -Rows $rows -Flip 'down'
  $ld = Get-CellLum -Grid $grid -Cx $dnc[0] -Cy $dnc[1] -Radius 1 -Cols $cols -Rows $rows
  # use PEAK: a 5x5 blob in a ~4.7px cell is diluted in the mean but unmistakable in the peak.
  if ($lu[1] -gt 150 -and $ld[1] -lt 3) { $cases++ }
  else { $fail.Add(("CASE 1 blob at P2 not discriminated: yup peak={0:N1} ydown peak={1:N1}" -f $lu[1], $ld[1])) }

  # CASE 2: a genuinely all-black bitmap must read ~0 everywhere (no false positive).
  $b2 = New-Object System.Drawing.Bitmap(800, 600)
  $g2 = [System.Drawing.Graphics]::FromImage($b2); $g2.Clear([System.Drawing.Color]::FromArgb(0, 0, 0)); $g2.Dispose()
  $g0 = Get-RadarGrid -Bmp $b2 -Rx $rect[0] -Ry $rect[1] -Rw $rect[2] -Rh $rect[3] -Cols $cols -Rows $rows
  $b2.Dispose()
  $zero = $true
  for ($i = 0; $i -lt $g0.Length; $i++) { if ($g0[$i] -gt 3) { $zero = $false } }
  if ($zero) { $cases++ } else { $fail.Add('CASE 2 an all-black bitmap read bright') }

  # CASE 3: INJECTED BROKEN CASE - the wrong radar rect must collapse the reading to ~0.
  $bad = Get-RadarGrid -Bmp $bmp -Rx ($rect[0] + 400) -Ry $rect[1] -Rw $rect[2] -Rh $rect[3] -Cols $cols -Rows $rows
  $bl = Get-CellLum -Grid $bad -Cx $c[0] -Cy $c[1] -Radius 1 -Cols $cols -Rows $rows
  if ($bl[0] -lt 3) { $cases++ } else { $fail.Add(("CASE 3 wrong rect did NOT fire: still {0:N1}" -f $bl[0])) }

  # CASE 4: halving the world extent must move P2's cell (world->cell map is live).
  $c2 = Get-StartCell -Wx 1733.30 -Wy 4204.72 -World ($W / 2) -Cols $cols -Rows $rows -Flip 'up'
  if ($c2[0] -ne $c[0] -or $c2[1] -ne $c[1]) { $cases++ } else { $fail.Add('CASE 4 world extent had no effect on the cell') }

  $bmp.Dispose()
  '  self-test cases passed: ' + $cases + ' / 4'
  foreach ($f in $fail) { '  SELFTEST FAIL: ' + $f }
  if ($fail.Count -gt 0) { 'RESULT: FAIL - radar map self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: blob found in one orientation, absent in the other, dies when the rect is wrong'
  exit 0
}

if (-not $Path) { throw 'specify -Path <capture.png> (or -SelfTest)' }
if (-not (Test-Path $Path)) { throw "no such file: $Path" }

$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
$bmp = New-Object System.Drawing.Bitmap($img)
$img.Dispose()
$scale = $bmp.Width / 800.0
$r = $Region -split ',' | ForEach-Object { [double]$_ }
$rect = @([int]($r[0] * $scale), [int]($r[1] * $scale), [int]($r[2] * $scale), [int]($r[3] * $scale))
$pairs = $Starts -split ';' | Where-Object { $_ }

Write-Host ("=== {0}  ({1}x{2}, scale {3:N3}) ===" -f (Split-Path $Path -Leaf), $bmp.Width, $bmp.Height, $scale)
$res = Write-RadarReport -Bmp $bmp -Rect $rect -World $World -Cols $Cols -Rows $Rows -Cell $Cell -StartPairs $pairs -NoMap:$NoMap
$bmp.Dispose()
Write-Host ("RESULT: radar mean={0:N1} max={1:N1}" -f $res[0], $res[1])
exit 0
