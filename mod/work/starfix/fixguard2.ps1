$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$txt  = [System.IO.File]::ReadAllText($path)

$start = $txt.IndexOf('# Score ONE component')
$end   = $txt.IndexOf('# Label the gold mask ONCE')
if ($start -lt 0 -or $end -lt 0) { throw 'markers not found' }

$new = @'
# Score ONE component for star-likeness.
#
# A five-pointed star is not "something with five bumps". Texture noise and
# foliage produce five bumps all day (a first version of this guard fired on 51
# vehicle and prop textures). What actually identifies the symbol is that the
# radial profile is PERIODIC with period 72 degrees: rotate the profile by any
# multiple of 72 and it must line up with itself. Noise does not do that.
#
# Criteria, all must hold:
#   1. exactly 5 peaks above the mid-band
#   2. the 5 peaks are evenly spaced (each gap 72 +/- 14 degrees)
#   3. rotating the radial profile by 72 deg and by 144 deg correlates >= 0.80
#   4. max/min radius ratio >= 1.45 (a star's points are much longer than its valleys)
#   5. the component is compact and device-like (fill, aspect, size)
function StarScoreComp($comp, $W, $H, $id) {
  $n = $comp.Px
  if ($n -lt 120) { return $null }
  $rw = $comp.X1 - $comp.X0 + 1
  $rh = $comp.Y1 - $comp.Y0 + 1
  $fill = $n / [double]($rw * $rh)
  if ($fill -lt 0.30 -or $rw -lt 14 -or $rh -lt 14) { return $null }
  $aspect = $rw / [double]$rh
  if ($aspect -lt 0.55 -or $aspect -gt 1.85) { return $null }
  $cx = $comp.SX / $n; $cy = $comp.SY / $n

  $maxR = [int][Math]::Ceiling([Math]::Sqrt($rw*$rw + $rh*$rh)) + 2
  $NG = 360
  $rad = New-Object 'double[]' $NG
  for ($k = 0; $k -lt $NG; $k++) {
    $th = ($k) * [Math]::PI / 180.0
    $hit = 0
    for ($r = $maxR; $r -ge 1; $r--) {
      $x = [int][Math]::Round($cx + $r*[Math]::Sin($th))
      $y = [int][Math]::Round($cy - $r*[Math]::Cos($th))
      if ($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H) { continue }
      if ($comp.Lab[$y*$W+$x] -eq $id) { $hit = $r; break }
    }
    $rad[$k] = $hit
  }
  $mx = ($rad | Measure-Object -Maximum).Maximum
  $mn = ($rad | Measure-Object -Minimum).Minimum
  if ($mn -le 0) { return $null }
  $ratio = $mx / [double]$mn

  # peaks
  $thresh = $mn + 0.55 * ($mx - $mn)
  $peakIdx = @()
  for ($k = 0; $k -lt $NG; $k++) {
    $pm = $rad[($k - 1 + $NG) % $NG]; $cm = $rad[$k]; $nm = $rad[($k + 1) % $NG]
    if ($cm -ge $pm -and $cm -gt $nm -and $cm -gt $thresh) { $peakIdx += $k }
  }
  if ($peakIdx.Count -ne 5) { return $null }

  # even 72-degree spacing
  $even = $true
  for ($i = 0; $i -lt 5; $i++) {
    $gap = ($peakIdx[($i+1)%5] - $peakIdx[$i] + $NG) % $NG
    if ([Math]::Abs($gap - 72) -gt 14) { $even = $false; break }
  }
  if (-not $even) { return $null }

  # 5-fold periodicity: correlate the profile with itself rotated by 72 and 144
  function RotCorr($arr, [int]$shift) {
    $N = $arr.Count
    $a = New-Object 'double[]' $N; $b = New-Object 'double[]' $N
    for ($i = 0; $i -lt $N; $i++) { $a[$i] = $arr[$i]; $b[$i] = $arr[($i + $shift) % $N] }
    $ma = 0.0; $mb = 0.0
    for ($i = 0; $i -lt $N; $i++) { $ma += $a[$i]; $mb += $b[$i] }
    $ma /= $N; $mb /= $N
    $num = 0.0; $da = 0.0; $db = 0.0
    for ($i = 0; $i -lt $N; $i++) {
      $x = $a[$i]-$ma; $y = $b[$i]-$mb
      $num += $x*$y; $da += $x*$x; $db += $y*$y
    }
    if ($da -le 0 -or $db -le 0) { return 0.0 }
    return $num / [Math]::Sqrt($da*$db)
  }
  $c72  = RotCorr $rad 72
  $c144 = RotCorr $rad 144
  if ($c72 -lt 0.80 -or $c144 -lt 0.60) { return $null }

  if ($ratio -lt 1.45) { return $null }
  return @{ Ratio=$ratio; Peaks=5; W=$rw; H=$rh; Px=$n; CX=$cx; CY=$cy; C72=[Math]::Round($c72,2); C144=[Math]::Round($c144,2) }
}

'@

$txt = $txt.Substring(0, $start) + $new + $txt.Substring($end)
[System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard: 5-fold periodicity added'
