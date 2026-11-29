# A12-Probe.ps1 - numeric-only image analysis for the Evidence Auditor.
#
# WHY: reading full-resolution PNGs into an agent's context killed two agents this session
# (33.6 MB of PNGs = model limit). This never returns pixels, only numbers.
#
# Reports, for the whole frame and for named regions:
#   distinctColourCount (sampled), mean RGB, mean luminance, near-black %, edge density %,
#   colourfulness (mean saturation), and a 8x6 coarse luminance grid so a blank/grey/frozen
#   surface is obvious without looking at it.
#
# Regions are given in FRACTIONS of the frame so they survive any client size.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Regions = 'controlbar=0,0.82,1,1;buildbar=0,0.60,0.30,0.86;minimap=0.72,0.62,1,0.98;scene=0,0,0.72,0.62',
  [int]$Sample = 2,
  [switch]$Grid
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $Path)) { throw "no such file: $Path" }
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height

function Measure-Region([string]$name, [double]$x0, [double]$y0, [double]$x1, [double]$y1) {
  $px0 = [int]($x0 * $W); $px1 = [int]($x1 * $W)
  $py0 = [int]($y0 * $H); $py1 = [int]($y1 * $H)
  if ($px1 -le $px0) { $px1 = $px0 + 1 }
  if ($py1 -le $py0) { $py1 = $py0 + 1 }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $n = 0; $black = 0; $lumSum = 0.0; $satSum = 0.0
  $rs = 0; $gs = 0; $bs = 0
  $edge = 0; $edgeN = 0
  $prevRow = $null
  $step = [Math]::Max(1, $Sample)
  for ($y = $py0; $y -lt $py1; $y += $step) {
    $row = New-Object 'int[]' ([Math]::Ceiling(($px1 - $px0) / $step) + 1)
    $ri = 0
    for ($x = $px0; $x -lt $px1; $x += $step) {
      $c = $img.GetPixel($x, $y)
      $row[$ri] = $c.ToArgb(); $ri++
      [void]$set.Add($c.ToArgb())
      $rs += $c.R; $gs += $c.G; $bs += $c.B
      if ($c.R -lt 12 -and $c.G -lt 12 -and $c.B -lt 12) { $black++ }
      $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
      $lumSum += $lum
      $mx = [Math]::Max($c.R, [Math]::Max($c.G, $c.B))
      $mn = [Math]::Min($c.R, [Math]::Min($c.G, $c.B))
      if ($mx -gt 0) { $satSum += (($mx - $mn) / [double]$mx) }
      $n++
      if ($ri -ge 2) {
        $p = [System.Drawing.Color]::FromArgb($row[$ri - 2])
        if (([Math]::Abs($p.R - $c.R) + [Math]::Abs($p.G - $c.G) + [Math]::Abs($p.B - $c.B)) -gt 40) { $edge++ }
        $edgeN++
      }
      if ($null -ne $prevRow -and $ri -le $prevRow.Length) {
        $pv = [System.Drawing.Color]::FromArgb($prevRow[$ri - 1])
        if (([Math]::Abs($pv.R - $c.R) + [Math]::Abs($pv.G - $c.G) + [Math]::Abs($pv.B - $c.B)) -gt 40) { $edge++ }
        $edgeN++
      }
    }
    $prevRow = $row
  }
  if ($n -eq 0) { return }
  [pscustomobject]@{
    region   = $name
    px       = ('{0}x{1}' -f ($px1 - $px0), ($py1 - $py0))
    colours  = $set.Count
    meanRGB  = ('{0},{1},{2}' -f [int]($rs / $n), [int]($gs / $n), [int]($bs / $n))
    meanLum  = [int]($lumSum / $n)
    satPct   = [Math]::Round(100.0 * $satSum / $n, 1)
    blackPct = [Math]::Round(100.0 * $black / $n, 1)
    edgePct  = if ($edgeN) { [Math]::Round(100.0 * $edge / $edgeN, 1) } else { 0 }
    samples  = $n
  }
}

"file    : $(Split-Path $Path -Leaf)  ${W}x${H}  $([Math]::Round((Get-Item $Path).Length/1MB,2)) MB"
"sha256  : $((Get-FileHash $Path -Algorithm SHA256).Hash)"
''
Measure-Region 'WHOLE FRAME' 0 0 1 1 | Format-List | Out-String -Width 200

foreach ($spec in ($Regions -split ';')) {
  if (-not $spec.Trim()) { continue }
  $parts = $spec -split '='
  if ($parts.Count -ne 2) { continue }
  $nm = $parts[0].Trim()
  $co = ($parts[1] -split ',') | ForEach-Object { [double]$_.Trim() }
  if ($co.Count -ne 4) { continue }
  Measure-Region $nm $co[0] $co[1] $co[2] $co[3] | Format-Table -AutoSize | Out-String -Width 200
}

if ($Grid) {
  ''
  'coarse luminance grid (8 cols x 6 rows, 0=black 9=white):'
  for ($gy = 0; $gy -lt 6; $gy++) {
    $line = ''
    for ($gx = 0; $gx -lt 8; $gx++) {
      $x0 = [int]($gx / 8.0 * $W); $x1 = [int](($gx + 1) / 8.0 * $W)
      $y0 = [int]($gy / 6.0 * $H); $y1 = [int](($gy + 1) / 6.0 * $H)
      $s = 0.0; $c = 0
      for ($y = $y0; $y -lt $y1; $y += 6) { for ($x = $x0; $x -lt $x1; $x += 6) { $p = $img.GetPixel($x, $y); $s += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B); $c++ } }
      if ($c -gt 0) { $line += [string][int]([Math]::Round(($s / $c) / 255.0 * 9)) } else { $line += '?' }
    }
    '  ' + $line
  }
}

$img.Dispose()
