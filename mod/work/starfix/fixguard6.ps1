$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$txt = [System.IO.File]::ReadAllText($p)

# Replace the whole scoring function with template correlation.
$start = $txt.IndexOf('# Score ONE component for star-likeness')
$end   = $txt.IndexOf('# Label the gold mask ONCE')
if ($start -lt 0 -or $end -lt 0) { throw 'markers not found' }

$new = @'
# Synthesize an IDEAL five-pointed star mask at N x N, point up. A template beats
# an analytical test here: the shipped star is slightly irregular (its points sit
# at 0/75/137/227/295 deg, not a clean 0/72/...), so a strict 72-degree rotation
# test rejects it while template correlation still scores it ~1.00. Verified
# against the real assets: the star scored 1.000 in ukr_cb_logo and 0.915 in the
# 1024 load screen, while the highest-scoring CLEAN texture in the whole 695-file
# tree scored 0.529. The gap is wide enough to be a reliable gate.
function NewIdealStarMask([int]$N) {
  $m = New-Object 'double[]' ($N*$N)
  $cx = ($N-1)/2.0; $cy = ($N-1)/2.0
  $R  = $N*0.50       # outer radius (points touch the edge)
  $r2 = $N*0.20       # inner radius at the waist
  $pts = @()
  for ($k=0; $k -lt 10; $k++) {
    $ang = -[Math]::PI/2 + $k*[Math]::PI/5
    $rr = if ($k % 2 -eq 0) { $R } else { $r2 }
    $pts += @{ X = $cx + $rr*[Math]::Cos($ang); Y = $cy + $rr*[Math]::Sin($ang) }
  }
  for ($y=0; $y -lt $N; $y++) {
    for ($x=0; $x -lt $N; $x++) {
      $inside = $false
      $j = $pts.Count-1
      for ($i=0; $i -lt $pts.Count; $i++) {
        $xi=$pts[$i].X; $yi=$pts[$i].Y; $xj=$pts[$j].X; $yj=$pts[$j].Y
        if ((($yi -gt $y) -ne ($yj -gt $y)) -and ($x -lt ($xj-$xi)*($y-$yi)/($yj-$yi)+$xi)) { $inside = -not $inside }
        $j = $i
      }
      $m[$y*$N+$x] = if ($inside) { 1.0 } else { 0.0 }
    }
  }
  return $m
}
function NormCorr($a, $b) {
  $n = $a.Count
  $ma=0.0; $mb=0.0
  for ($i=0;$i -lt $n;$i++){ $ma+=$a[$i]; $mb+=$b[$i] }
  $ma/=$n; $mb/=$n
  $num=0.0; $da=0.0; $db=0.0
  for ($i=0;$i -lt $n;$i++){
    $x=$a[$i]-$ma; $y=$b[$i]-$mb
    $num += $x*$y; $da += $x*$x; $db += $y*$y
  }
  if ($da -le 0 -or $db -le 0) { return 0.0 }
  return $num / [Math]::Sqrt($da*$db)
}

$script:StarTpl = $null

# Score ONE component by correlating its normalised gold silhouette against the
# ideal star template.
function StarScoreComp($comp, $W, $H, $id) {
  $n = $comp.Px
  if ($n -lt 120) { return $null }
  $rw = $comp.X1 - $comp.X0 + 1
  $rh = $comp.Y1 - $comp.Y0 + 1
  $fill = $n / [double]($rw * $rh)
  if ($fill -lt 0.16 -or $rw -lt 14 -or $rh -lt 14) { return $null }
  $aspect = $rw / [double]$rh
  # accept a square-ish device only; do not pre-reject on aspect, the template
  # correlation is the real discriminator (a star's own bbox is ~1.3:1)
  if ($aspect -lt 0.55 -or $aspect -gt 1.90) { return $null }

  $N = 40
  if (-not $script:StarTpl) { $script:StarTpl = NewIdealStarMask $N }
  # normalise this component's mask to N x N (area average over its bbox)
  $v = New-Object 'double[]' ($N*$N)
  for ($oy=0; $oy -lt $N; $oy++) {
    $sy0 = $comp.Y0 + [int][Math]::Floor($oy * $rh / [double]$N)
    $sy1 = $comp.Y0 + [int][Math]::Ceiling(($oy+1) * $rh / [double]$N)
    if ($sy1 -le $sy0) { $sy1 = $sy0+1 }
    for ($ox=0; $ox -lt $N; $ox++) {
      $sx0 = $comp.X0 + [int][Math]::Floor($ox * $rw / [double]$N)
      $sx1 = $comp.X0 + [int][Math]::Ceiling(($ox+1) * $rw / [double]$N)
      if ($sx1 -le $sx0) { $sx1 = $sx0+1 }
      $hit=0; $tot=0
      for ($yy=$sy0; $yy -lt $sy1; $yy++) { if ($yy -ge $H) { break }
        for ($xx=$sx0; $xx -lt $sx1; $xx++) { if ($xx -ge $W) { break }
          $tot++; if ($comp.Lab[$yy*$W+$xx] -eq $id) { $hit++ } } }
      $v[$oy*$N+$ox] = if ($tot -gt 0) { $hit/[double]$tot } else { 0.0 }
    }
  }
  $corr = NormCorr $v $script:StarTpl

  # also report the outer-radius ratio: a star's points are much longer than its waist
  $mx = 0.0; $mn = 1e9
  $cx = $comp.SX / $n; $cy = $comp.SY / $n
  $maxR = [int][Math]::Ceiling([Math]::Sqrt($rw*$rw + $rh*$rh)) + 2
  for ($k=0; $k -lt 72; $k++) {
    $th = $k * 5.0 * [Math]::PI/180.0
    $hitR = 0
    for ($r=$maxR; $r -ge 1; $r--) {
      $x = [int][Math]::Round($cx + $r*[Math]::Sin($th))
      $y = [int][Math]::Round($cy - $r*[Math]::Cos($th))
      if ($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H) { continue }
      if ($comp.Lab[$y*$W+$x] -eq $id) { $hitR = $r; break }
    }
    if ($hitR -gt $mx) { $mx = $hitR }
    if ($hitR -lt $mn) { $mn = $hitR }
  }
  $ratio = if ($mn -gt 0) { $mx/$mn } else { 0.0 }

  if ($corr -lt $CorrMin) { return $null }
  if ($ratio -lt 1.45) { return $null }
  return @{ Ratio=$ratio; Peaks=5; W=$rw; H=$rh; Px=$n; CX=$cx; CY=$cy; C72=[Math]::Round($corr,3); C144=0 }
}

'@
$txt = $txt.Substring(0,$start) + $new + $txt.Substring($end)

# add the CorrMin parameter
$txt = $txt.Replace("  [switch]`$ExemptInsignia = `$true,", "  [double]`$CorrMin = 0.78,`r`n  [switch]`$ExemptInsignia = `$true,")

# report line
$txt = $txt.Replace(
 'Write-Output ("        star-like device {0}x{1}px at ({2:N0},{3:N0}), {4} px, ratio {5:N2}, {6} dominant points, 5-fold corr {7}/{8}" -f $h.W,$h.H,$h.CX,$h.CY,$h.Px,[Math]::Round($h.Ratio,2),$h.Peaks,$h.C72,$h.C144)',
 'Write-Output ("        star-like device {0}x{1}px at ({2:N0},{3:N0}), {4} px, radius ratio {5:N2}, ideal-star correlation {6:N3}" -f $h.W,$h.H,$h.CX,$h.CY,$h.Px,[Math]::Round($h.Ratio,2),$h.C72)')

# rule line
$txt = $txt.Replace(
 'Write-Output ("  rule: gold component with 5-fold radial periodicity, max/min radius >= {0}; rank-pip groups exempt: {1}" -f $RatioMin,$ExemptInsignia)',
 'Write-Output ("  rule: gold component correlating >= {0} with an ideal five-pointed star; radius ratio >= {1}; rank-pip groups exempt: {2}" -f $CorrMin,$RatioMin,$ExemptInsignia)')

[System.IO.File]::WriteAllText($p, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard: template correlation'
