# A12f-Grid.ps1 - render any capture region as TEXT, never as an image in the agent's context.
#
# Why this exists: the image budget. Every in-game verification in this session is done by turning
# pixels into numbers and printing those numbers. This tool prints
#   * a coarse luminance/colour grid (ASCII) so a region's STRUCTURE can be read as text, and
#   * per-cell rgb / luminance / colour-spread / distinct-colour counts.
#
# Regions are given in 800x600 DESIGN space (every capture in this project is scaled from that),
# so the same command works on 800x600 and 1280x960 frames.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Region = '0,0,800,600',      # design x,y,w,h
  [string]$Grid   = '40,30',            # cells across, down (ASCII map)
  [int]$Step = 2,
  [switch]$Stats,                       # also print one row of rgb/lum/spread per cell (loud)
  [string]$Bands = ''                   # optional 'n' -> n horizontal bands, printed as numbers
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$v = $Region -split ',' | ForEach-Object { [double]$_ }
$rx = [int]$v[0]; $ry = [int]$v[1]; $rw = [int]$v[2]; $rh = [int]$v[3]
$g = $Grid -split ',' | ForEach-Object { [int]$_ }
$cols = $g[0]; $rows = $g[1]

$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path).Path)
$b = New-Object System.Drawing.Bitmap($img)
$img.Dispose()
$s = $b.Width / 800.0
Write-Host ("file: {0}  client {1}x{2}  scale {3:N3}  region(design) {4},{5} {6}x{7}" -f `
  (Split-Path $Path -Leaf), $b.Width, $b.Height, $s, $rx, $ry, $rw, $rh)

# ---- ASCII structure map -------------------------------------------------------------
# One character per cell. Chosen from luminance AND colour so shape is readable:
#   ' ' near-black  '.' dark  ':' mid-dark  '-' mid  '=' mid-light  '+' light  '#' near-white
#   'B' strongly blue  'Y' strongly yellow  'R' strongly red  'G' strongly green
function CellChar($p) {
  $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
  $lum = 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
  if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) { return 'B' }
  if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) { return 'Y' }
  if ($p.R -gt 110 -and $p.R -gt $p.G + 45 -and $p.R -gt $p.B + 45) { return 'R' }
  if ($p.G -gt 100 -and $p.G -gt $p.R + 35 -and $p.G -gt $p.B + 35) { return 'G' }
  if ($lum -lt 12) { return ' ' }
  if ($lum -lt 40) { return '.' }
  if ($lum -lt 75) { return ':' }
  if ($lum -lt 115) { return '-' }
  if ($lum -lt 160) { return '=' }
  if ($lum -lt 205) { return '+' }
  return '#'
}

Write-Host ''
Write-Host '--- ASCII structure map (1 char per cell) ---'
$rowChars = New-Object 'string[]' $rows
$cellStats = New-Object 'object[]' ($cols * $rows)
for ($r = 0; $r -lt $rows; $r++) {
  $line = ''
  for ($c = 0; $c -lt $cols; $c++) {
    $x0 = [int]($rx + $c * $rw / $cols); $x1 = [int]($rx + ($c + 1) * $rw / $cols)
    $y0 = [int]($ry + $r * $rh / $rows); $y1 = [int]($ry + ($r + 1) * $rh / $rows)
    $rs = 0.0; $gs = 0.0; $bs = 0.0; $lum = 0.0; $n = 0; $spread = 0.0; $blue = 0; $yellow = 0
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = $y0; $y -lt $y1; $y += $Step) {
      for ($x = $x0; $x -lt $x1; $x += $Step) {
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
        $p = $b.GetPixel($x, $y)
        $rs += $p.R; $gs += $p.G; $bs += $p.B
        $lum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $n++
        $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
        $spread += ($mx - $mn)
        if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) { $blue++ }
        if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) { $yellow++ }
        [void]$set.Add($p.ToArgb())
      }
    }
    if ($n -eq 0) { $line += '?'; continue }
    $mr = $rs / $n; $mg = $gs / $n; $mb = $bs / $n
    # dominant-character choice: colour hits win over luminance shading
    if ($blue -gt ($n * 0.25)) { $line += 'B' }
    elseif ($yellow -gt ($n * 0.25)) { $line += 'Y' }
    else {
      $lumAvg = $lum / $n
      $line += (CellChar ([System.Drawing.Color]::FromArgb([int]$mr, [int]$mg, [int]$mb)))
    }
    $cellStats[$r * $cols + $c] = [pscustomobject]@{
      R = [int]$mr; G = [int]$mg; B = [int]$mb
      Lum = [Math]::Round($lum / $n, 1)
      Spread = [Math]::Round($spread / $n, 1)
      Colours = $set.Count
      BluePct = [Math]::Round(100.0 * $blue / $n, 1)
      YellowPct = [Math]::Round(100.0 * $yellow / $n, 1)
    }
  }
  Write-Host ("{0,3} |{1}|" -f $r, $line)
}

if ($Stats) {
  Write-Host ''
  Write-Host '--- per-cell rgb / lum / spread / colours / blue% / yellow% ---'
  for ($r = 0; $r -lt $rows; $r++) {
    for ($c = 0; $c -lt $cols; $c++) {
      $st = $cellStats[$r * $cols + $c]
      if (-not $st) { continue }
      Write-Host ("  r{0,2} c{1,2}  rgb({2,3},{3,3},{4,3})  lum={5,6:N1}  spread={6,5:N1}  cols={7,4}  blue={8,5:N1}%  yel={9,5:N1}%" -f `
        $r, $c, $st.R, $st.G, $st.B, $st.Lum, $st.Spread, $st.Colours, $st.BluePct, $st.YellowPct)
    }
  }
}

if ($Bands) {
  $nb = [int]$Bands
  Write-Host ''
  Write-Host ("--- {0} horizontal bands ---" -f $nb)
  for ($k = 0; $k -lt $nb; $k++) {
    $y0 = [int]($ry + $k * $rh / $nb); $y1 = [int]($ry + ($k + 1) * $rh / $nb)
    $rs = 0.0; $gs = 0.0; $bs = 0.0; $lum = 0.0; $spread = 0.0; $n = 0; $blue = 0; $yellow = 0
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = $y0; $y -lt $y1; $y += $Step) {
      for ($x = $rx; $x -lt ($rx + $rw); $x += $Step) {
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $b.Width -or $y -ge $b.Height) { continue }
        $p = $b.GetPixel($x, $y)
        $rs += $p.R; $gs += $p.G; $bs += $p.B
        $lum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $n++
        $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
        $spread += ($mx - $mn)
        if ($p.B -gt 90 -and $p.B -gt $p.R + 40 -and $p.B -gt $p.G + 20) { $blue++ }
        if ($p.R -gt 140 -and $p.G -gt 110 -and $p.B -lt 90 -and $p.R -gt $p.B + 80) { $yellow++ }
        [void]$set.Add($p.ToArgb())
      }
    }
    if ($n -eq 0) { continue }
    Write-Host ("  band {0}  y {1}..{2}  rgb({3,3},{4,3},{5,3})  lum={6,6:N1}  spread={7,5:N1}  cols={8,5}  blue={9,5:N1}%  yel={10,5:N1}%" -f `
      $k, $y0, $y1, [int]($rs / $n), [int]($gs / $n), [int]($bs / $n), ($lum / $n), ($spread / $n), $set.Count, (100.0 * $blue / $n), (100.0 * $yellow / $n))
  }
}
$b.Dispose()
