# imgstat.ps1 - numeric stats for one image (PNG or TGA), plus a silhouette via border flood fill.
# ASCII only. Never dumps an image into an agent's context.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$BgTol = 26,      # max channel distance from the border-median colour to count as "background seed"
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Load-Rgb([string]$p) {
  if ($p.ToLower().EndsWith('.tga')) {
    $b = [IO.File]::ReadAllBytes($p)
    $w = [int]$b[12] + 256 * [int]$b[13]
    $h = [int]$b[14] + 256 * [int]$b[15]
    $desc = $b[17]
    $topDown = (($desc -band 0x20) -ne 0)
    $r = New-Object 'int[]' ($w*$h); $g = New-Object 'int[]' ($w*$h); $bl = New-Object 'int[]' ($w*$h)
    for ($fy = 0; $fy -lt $h; $fy++) {
      $ty = if ($topDown) { $fy } else { $h - 1 - $fy }
      for ($x = 0; $x -lt $w; $x++) {
        $o = 18 + ($fy * $w + $x) * 4
        $r[$ty*$w+$x] = [int]$b[$o+2]; $g[$ty*$w+$x] = [int]$b[$o+1]; $bl[$ty*$w+$x] = [int]$b[$o]
      }
    }
    return @{ W=$w; H=$h; R=$r; G=$g; B=$bl }
  }
  $bm = [System.Drawing.Bitmap]::FromFile((Resolve-Path $p).Path)
  $w = $bm.Width; $h = $bm.Height
  $r = New-Object 'int[]' ($w*$h); $g = New-Object 'int[]' ($w*$h); $bl = New-Object 'int[]' ($w*$h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bm.GetPixel($x, $y)
      $r[$y*$w+$x] = $c.R; $g[$y*$w+$x] = $c.G; $bl[$y*$w+$x] = $c.B
    }
  }
  $bm.Dispose()
  return @{ W=$w; H=$h; R=$r; G=$g; B=$bl }
}

$img = Load-Rgb $Path
$W = $img.W; $H = $img.H
$R = $img.R; $G = $img.G; $B = $img.B
$n = $W*$H

# --- basic stats ---
$lum = New-Object double[] $n
$lumSum = 0.0; $satSum = 0.0
$hist = New-Object int[] 256
$cols = New-Object 'System.Collections.Generic.HashSet[int]'
for ($i = 0; $i -lt $n; $i++) {
  $l = 0.299*$R[$i] + 0.587*$G[$i] + 0.114*$B[$i]
  $lum[$i] = $l; $lumSum += $l
  $v = [int][Math]::Round($l); $hist[$v]++
  $mx = $R[$i]; if ($G[$i] -gt $mx) { $mx = $G[$i] }; if ($B[$i] -gt $mx) { $mx = $B[$i] }
  $mn = $R[$i]; if ($G[$i] -lt $mn) { $mn = $G[$i] }; if ($B[$i] -lt $mn) { $mn = $B[$i] }
  if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
  [void]$cols.Add(($R[$i] -shl 16) -bor ($G[$i] -shl 8) -bor $B[$i])
}
$meanLum = $lumSum / $n
$meanSat = $satSum / $n

# luminance percentile range (1..99) - robust against a few blown pixels
$cum = 0; $p01 = 0; $p99 = 255
for ($v = 0; $v -lt 256; $v++) { $cum += $hist[$v]; if ($cum -ge ($n*0.01) -and $p01 -eq 0) { $p01 = $v }; if ($cum -ge ($n*0.99)) { $p99 = $v; break } }

# Sobel edge
$edgeSum = 0.0; $edgeN = 0
for ($y = 1; $y -lt $H-1; $y++) {
  for ($x = 1; $x -lt $W-1; $x++) {
    $gx = -$lum[($y-1)*$W+$x-1] - 2*$lum[$y*$W+$x-1] - $lum[($y+1)*$W+$x-1] + $lum[($y-1)*$W+$x+1] + 2*$lum[$y*$W+$x+1] + $lum[($y+1)*$W+$x+1]
    $gy = -$lum[($y-1)*$W+$x-1] - 2*$lum[($y-1)*$W+$x] - $lum[($y-1)*$W+$x+1] + $lum[($y+1)*$W+$x-1] + 2*$lum[($y+1)*$W+$x] + $lum[($y+1)*$W+$x+1]
    $edgeSum += [Math]::Sqrt($gx*$gx + $gy*$gy); $edgeN++
  }
}
$meanEdge = $edgeSum / $edgeN

# --- silhouette: seed from the border, flood fill background, remainder = subject ---
# border reference colour = median of the 4 corners
$cornerIdx = @(0, ($W-1), (($H-1)*$W), (($H-1)*$W + $W-1))
$cr = New-Object int[] 4; $cg = New-Object int[] 4; $cb = New-Object int[] 4
for ($k = 0; $k -lt 4; $k++) { $cr[$k]=$R[$cornerIdx[$k]]; $cg[$k]=$G[$cornerIdx[$k]]; $cb[$k]=$B[$cornerIdx[$k]] }
$mr = ($cr | Measure-Object -Average).Average
$mg = ($cg | Measure-Object -Average).Average
$mb = ($cb | Measure-Object -Average).Average

$bg = New-Object bool[] $n
$q = New-Object System.Collections.Generic.Queue[int]
$seedable = New-Object bool[] $n
# a pixel is a valid background seed if it is within BgTol of the border mean
for ($i = 0; $i -lt $n; $i++) {
  $d = [Math]::Abs($R[$i]-$mr) + [Math]::Abs($G[$i]-$mg) + [Math]::Abs($B[$i]-$mb)
  if ($d -le $BgTol) { $seedable[$i] = $true }
}
for ($x = 0; $x -lt $W; $x++) {
  foreach ($y in @(0, ($H-1))) {
    $i = $y*$W + $x
    if ($seedable[$i] -and -not $bg[$i]) { $bg[$i] = $true; $q.Enqueue($i) }
  }
}
for ($y = 0; $y -lt $H; $y++) {
  foreach ($x in @(0, ($W-1))) {
    $i = $y*$W + $x
    if ($seedable[$i] -and -not $bg[$i]) { $bg[$i] = $true; $q.Enqueue($i) }
  }
}
while ($q.Count -gt 0) {
  $i = $q.Dequeue()
  $x = $i % $W; $y = [int](($i - $x) / $W)
  if ($x -gt 0)      { $j = $i-1;  if ($seedable[$j] -and -not $bg[$j]) { $bg[$j] = $true; $q.Enqueue($j) } }
  if ($x -lt $W-1)   { $j = $i+1;  if ($seedable[$j] -and -not $bg[$j]) { $bg[$j] = $true; $q.Enqueue($j) } }
  if ($y -gt 0)      { $j = $i-$W; if ($seedable[$j] -and -not $bg[$j]) { $bg[$j] = $true; $q.Enqueue($j) } }
  if ($y -lt $H-1)   { $j = $i+$W; if ($seedable[$j] -and -not $bg[$j]) { $bg[$j] = $true; $q.Enqueue($j) } }
}

$cov = 0; $minX = $W; $maxX = -1; $minY = $H; $maxY = -1
$massX = 0.0; $massY = 0.0; $massW = 0.0
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $i = $y*$W + $x
    if (-not $bg[$i]) {
      $cov++
      if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
      if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
      $wgt = 1.0 + ($lum[$i] / 255.0)   # brightness-weighted centroid
      $massX += $x * $wgt; $massY += $y * $wgt; $massW += $wgt
    }
  }
}
$covFrac = $cov / $n
$bw = 0; $bh = 0
if ($maxX -ge $minX) { $bw = $maxX - $minX + 1 }
if ($maxY -ge $minY) { $bh = $maxY - $minY + 1 }
$bboxFrac = ($bw * $bh) / $n
$fill = 0.0
if ($bw * $bh -gt 0) { $fill = $cov / ($bw * $bh) }
$asp = 0.0
if ($bh -gt 0) { $asp = $bw / $bh }
$cx = 0.0; $cy = 0.0
if ($massW -gt 0) { $cx = $massX / $massW; $cy = $massY / $massW }

# RMS contrast of the subject region only
$ss = 0.0; $ss2 = 0.0; $sc = 0
for ($i = 0; $i -lt $n; $i++) { if (-not $bg[$i]) { $ss += $lum[$i]; $ss2 += $lum[$i]*$lum[$i]; $sc++ } }
$subjMean = 0.0; $subjSd = 0.0
if ($sc -gt 1) {
  $subjMean = $ss / $sc
  $v2 = ($ss2 / $sc) - ($subjMean * $subjMean)
  if ($v2 -gt 0) { $subjSd = [Math]::Sqrt($v2) }
}

if (-not $Quiet) {
  Write-Host ("FILE       " + [IO.Path]::GetFileName($Path))
  Write-Host ("SIZE       {0}x{1}  ({2} B)" -f $W, $H, (Get-Item $Path).Length)
  Write-Host ("COLOURS    {0} distinct" -f $cols.Count)
  Write-Host ("LUM        mean {0:N1}  p01 {1}  p99 {2}" -f $meanLum, $p01, $p99)
  Write-Host ("SAT        mean {0:N3}" -f $meanSat)
  Write-Host ("EDGE       mean sobel {0:N1}" -f $meanEdge)
  Write-Host ("SIL        coverage {0:N4} ({1} px)  bbox {2}x{3} @ {4},{5}  bboxFrac {6:N3}  fill {7:N3}  aspect {8:N3}" -f $covFrac, $cov, $bw, $bh, $minX, $minY, $bboxFrac, $fill, $asp)
  Write-Host ("SUBJ       mean {0:N1}  sd {1:N1}  centroid {2:N1},{3:N1}" -f $subjMean, $subjSd, $cx, $cy)
  $cornerLum = ''
  foreach ($ci in $cornerIdx) { $cornerLum += ([string][int][Math]::Round($lum[$ci])) + ' ' }
  Write-Host ("BORDER     mean rgb {0:N0},{1:N0},{2:N0}  corners L {3}" -f $mr, $mg, $mb, $cornerLum)
}
# machine-readable tail
Write-Host ("STAT|{0}|{1}|{2}|{3:N1}|{4:N3}|{5:N1}|{6:N4}|{7}|{8}|{9:N3}|{10:N3}|{11:N1}|{12:N1}" -f `
  [IO.Path]::GetFileName($Path), $W, $H, $meanLum, $meanSat, $meanEdge, $covFrac, $bw, $bh, $fill, $asp, $subjMean, $cx)
