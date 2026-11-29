# AD8-GridScan.ps1 - classify EVERY 60x48 cell on the 62/50 pitch grid of a sci60 sheet.
# Tells you which cells are drawn and which are flat background, for the whole matrix, so
# "the icons leaked into the wrong rects" and "the icons were never drawn" are distinguishable.
param([string]$Sheet, [int]$PitchX = 62, [int]$PitchY = 50, [int]$CW = 60, [int]$CH = 48)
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

"{0}  {1}x{2}  grid {3}x{4} pitch {5}/{6} cell {7}x{8}" -f (Split-Path $p -Leaf), $W, $H, [int](($W-1)/$PitchX), [int](($H-1)/$PitchY), $PitchX, $PitchY, $CW, $CH
'drawn = >6 distinct colours and edge > 4 ; flat = otherwise'
''
$cols = [int](($W - 1) / $PitchX)
$rows = [int](($H - 1) / $PitchY)
$header = '      '
for ($c = 0; $c -lt $cols; $c++) { $header += ('c{0,-4}' -f $c) }
$header
$drawnCount = 0
for ($r = 0; $r -lt $rows; $r++) {
  $line = ('r{0,-4} ' -f $r)
  for ($c = 0; $c -lt $cols; $c++) {
    $x0 = $c * $PitchX + 1; $y0 = $r * $PitchY + 1
    $x1 = $x0 + $CW; $y1 = $y0 + $CH
    if ($x1 -gt $W) { $x1 = $W }; if ($y1 -gt $H) { $y1 = $H }
    $colors = @{}
    $es = 0.0; $en = 0
    for ($y = $y0; $y -lt $y1; $y++) {
      for ($x = $x0; $x -lt $x1; $x++) {
        $cc = $bmp.GetPixel($x, $y)
        $k = "$($cc.R),$($cc.G),$($cc.B)"
        if ($colors.ContainsKey($k)) { $colors[$k]++ } else { $colors[$k] = 1 }
        if ($x -lt ($x1 - 1) -and $y -lt ($y1 - 1)) {
          $l0 = 0.2126*$cc.R + 0.7152*$cc.G + 0.0722*$cc.B
          $cc2 = $bmp.GetPixel($x + 1, $y); $cc3 = $bmp.GetPixel($x, $y + 1)
          $l1 = 0.2126*$cc2.R + 0.7152*$cc2.G + 0.0722*$cc2.B
          $l2 = 0.2126*$cc3.R + 0.7152*$cc3.G + 0.0722*$cc3.B
          $es += [Math]::Abs($l1 - $l0) + [Math]::Abs($l2 - $l0); $en++
        }
      }
    }
    $edge = if ($en -gt 0) { $es / $en } else { 0 }
    $isDrawn = (($colors.Count -gt 6) -and ($edge -gt 4.0))
    if ($isDrawn) { $drawnCount++ }
    $tag = if ($isDrawn) { ' X  ' } else { ' .  ' }
    $line += $tag
  }
  $line
}
''
'rect of each drawn cell (Left/Top/Right/Bottom, the INI form):'
for ($r = 0; $r -lt $rows; $r++) {
  for ($c = 0; $c -lt $cols; $c++) {
    $x0 = $c * $PitchX + 1; $y0 = $r * $PitchY + 1
    $x1 = $x0 + $CW; $y1 = $y0 + $CH
    if ($x1 -gt $W) { continue }; if ($y1 -gt $H) { continue }
    $colors = @{}
    $es = 0.0; $en = 0
    for ($y = $y0; $y -lt $y1; $y++) {
      for ($x = $x0; $x -lt $x1; $x++) {
        $cc = $bmp.GetPixel($x, $y)
        $k = "$($cc.R),$($cc.G),$($cc.B)"
        if ($colors.ContainsKey($k)) { $colors[$k]++ } else { $colors[$k] = 1 }
        if ($x -lt ($x1-1) -and $y -lt ($y1-1)) {
          $l0 = 0.2126*$cc.R + 0.7152*$cc.G + 0.0722*$cc.B
          $cc2 = $bmp.GetPixel($x+1,$y); $cc3 = $bmp.GetPixel($x,$y+1)
          $l1 = 0.2126*$cc2.R + 0.7152*$cc2.G + 0.0722*$cc2.B
          $l2 = 0.2126*$cc3.R + 0.7152*$cc3.G + 0.0722*$cc3.B
          $es += [Math]::Abs($l1-$l0) + [Math]::Abs($l2-$l0); $en++
        }
      }
    }
    $edge = if ($en -gt 0) { $es / $en } else { 0 }
    if (($colors.Count -gt 6) -and ($edge -gt 4.0)) {
      '  r{0}c{1}  Left:{2} Top:{3} Right:{4} Bottom:{5}   colours={6} edge={7:N1}' -f $r, $c, $x0, $y0, $x1, $y1, $colors.Count, $edge
    }
  }
}
''
'drawn cells: {0} of {1}' -f $drawnCount, ($rows * $cols)
$bmp.Dispose()
