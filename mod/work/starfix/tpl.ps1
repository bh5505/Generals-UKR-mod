$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

# Reproduce NewIdealStar exactly as the guard has it, and print it.
function NewIdealStar([int]$N) {
  $g = New-Object 'double[]' ($N*$N)
  $cx = ($N-1)/2.0; $cy = ($N-1)/2.0
  $outer = $N*0.50
  $inner = $N*0.20
  $vx = New-Object 'double[]' 10
  $vy = New-Object 'double[]' 10
  for ($k=0; $k -lt 10; $k++) {
    $ang = -[Math]::PI/2 + $k*[math]::PI/5
    $rr = if ($k % 2 -eq 0) { $outer } else { $inner }
    $vx[$k] = $cx + $rr*[math]::Cos($ang)
    $vy[$k] = $cy + $rr*[math]::Sin($ang)
  }
  for ($y=0; $y -lt $N; $y++) {
    for ($x=0; $x -lt $N; $x++) {
      $in = $false
      $j = 9
      for ($i=0; $i -lt 10; $i++) {
        if ((($vy[$i] -gt $y) -ne ($vy[$j] -gt $y)) -and
            ($x -lt ($vx[$j]-$vx[$i])*($y-$vy[$i])/($vy[$j]-$vy[$i]) + $vx[$i])) { $in = -not $in }
        $j = $i
      }
      if ($in) { $g[$y*$N+$x] = 1.0 }
    }
  }
  return $g
}
$t = NewIdealStar 40
$cnt=0; for($i=0;$i -lt $t.Length;$i++){ if($t[$i] -gt 0.5){$cnt++} }
Write-Output "ideal star filled cells: $cnt of 1600"
for($y=0;$y -lt 40;$y++){
  $s=''
  for($x=0;$x -lt 40;$x++){ $s += if($t[$y*40+$x] -gt 0.5){'#'}else{'.'} }
  Write-Output $s
}
