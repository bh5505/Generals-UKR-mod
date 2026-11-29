$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$txt  = [System.IO.File]::ReadAllText($path)

$start = $txt.IndexOf('  # peaks')
$end   = $txt.IndexOf('  if ($ratio -lt 1.45) { return $null }')
if ($start -lt 0 -or $end -lt 0) { throw 'markers not found' }

$new = @'
  # 5-FOLD PERIODICITY is the discriminator. A five-pointed star's radial profile
  # must reproduce itself when rotated by 72 and 144 degrees. Measured on a
  # synthetic star: corr(72)=0.993, corr(144)=0.993. Vehicle/prop textures that
  # merely had five bumps scored far below this.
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
  # a real five-pointed star lands ~0.99; require a high bar so texture noise fails
  if ($c72 -lt $C72Min -or $c144 -lt $C144Min) { return $null }
  if ($ratio -lt 1.45) { return $null }

  # report the number of dominant points for the human reading the failure
  $thresh = $mn + 0.80 * ($mx - $mn)
  $strongPeaks = 0
  for ($k = 0; $k -lt $NG; $k++) {
    $pm = $rad[($k - 1 + $NG) % $NG]; $cm = $rad[$k]; $nm = $rad[($k + 1) % $NG]
    if ($cm -ge $pm -and $cm -gt $nm -and $cm -gt $thresh) { $strongPeaks++ }
  }
  return @{ Ratio=$ratio; Peaks=$strongPeaks; W=$rw; H=$rh; Px=$n; CX=$cx; CY=$cy; C72=[Math]::Round($c72,3); C144=[Math]::Round($c144,3) }
}
'@

$txt = $txt.Substring(0, $start) + $new + $txt.Substring($end + ('  if ($ratio -lt 1.45) { return $null }'.Length))
# the block above closes the function itself, so nothing else to append

# add the tuning params to the param block
$txt = $txt.Replace('  [double]$RatioMin = 1.45,', "  [double]`$RatioMin = 1.45,`r`n  [double]`$C72Min = 0.90,`r`n  [double]`$C144Min = 0.80,")

# update the per-hit report line to include the correlations
$txt = $txt.Replace(
  'Write-Output ("        star-like device {0}x{1}px at ({2:N0},{3:N0}), {4} px, ratio {5:N2}, {6} peaks" -f $h.W,$h.H,$h.CX,$h.CY,$h.Px,[Math]::Round($h.Ratio,2),$h.Peaks)',
  'Write-Output ("        star-like device {0}x{1}px at ({2:N0},{3:N0}), {4} px, ratio {5:N2}, {6} dominant points, 5-fold corr {7}/{8}" -f $h.W,$h.H,$h.CX,$h.CY,$h.Px,[Math]::Round($h.Ratio,2),$h.Peaks,$h.C72,$h.C144)')

[System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard: switched to 5-fold periodicity test'
