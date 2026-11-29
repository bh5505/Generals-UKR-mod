# AD-SrcCheck.ps1 - vet generated source images BEFORE they reach a sheet.
# Checks: letterbox pillars, background uniformity, decal crispness, subject coverage.
param([string]$Glob = 'mod\work\round7\out\*', [switch]$SelfTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent

function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

# a letterbox pillar is a near-constant vertical band that differs from the interior by > 6 lum
function Measure-Pillars($bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $colMean = [double[]]::new($w)
  for ($x = 0; $x -lt $w; $x++) {
    $s = 0.0
    for ($y = 0; $y -lt $h; $y += 2) { $s += (Lum $bmp.GetPixel($x, $y)) }
    $colMean[$x] = $s / [Math]::Ceiling($h / 2.0)
  }
  # biggest single-column jump
  $maxJump = 0.0; $atX = -1
  for ($x = 1; $x -lt $w; $x++) {
    $d = [Math]::Abs($colMean[$x] - $colMean[$x - 1])
    if ($d -gt $maxJump) { $maxJump = $d; $atX = $x }
  }
  # are the outer bands constant? sd of the first 20 and last 20 columns
  function BandSD($arr, [int]$from, [int]$to) {
    $m = 0.0; $n = 0
    for ($i = $from; $i -lt $to; $i++) { $m += $arr[$i]; $n++ }
    if ($n -eq 0) { return 0.0 }
    $m = $m / $n
    $v = 0.0
    for ($i = $from; $i -lt $to; $i++) { $v += ($arr[$i] - $m) * ($arr[$i] - $m) }
    return [Math]::Sqrt($v / $n)
  }
  $leftSD = BandSD $colMean 0 ([Math]::Min(20, $w))
  return @{ MaxJump = $maxJump; AtX = $atX; LeftSD = $leftSD; LeftMean = (($colMean[0..([Math]::Min(19,$w-1))] | Measure-Object -Average).Average); MidMean = $colMean[[int]($w/2)] }
}

# background = the outer 6% frame; report mean + spread
function Measure-Bg($bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $band = [int]([Math]::Min($w, $h) * 0.06)
  $vals = New-Object 'System.Collections.Generic.List[double]'
  $sats = New-Object 'System.Collections.Generic.List[double]'
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $edge = ($x -lt $band -or $x -ge ($w - $band) -or $y -lt $band -or $y -ge ($h - $band))
      if (-not $edge) { continue }
      $c = $bmp.GetPixel($x, $y)
      $vals.Add((Lum $c))
      $mx = [Math]::Max([int]$c.R, [Math]::Max([int]$c.G, [int]$c.B)); $mn = [Math]::Min([int]$c.R, [Math]::Min([int]$c.G, [int]$c.B))
      if ($mx -gt 0) { $sats.Add(($mx - $mn) / [double]$mx) }
    }
  }
  $mn2 = ($vals | Measure-Object -Minimum).Minimum
  $mx2 = ($vals | Measure-Object -Maximum).Maximum
  return @{ Mean = (($vals | Measure-Object -Average).Average); Spread = ($mx2 - $mn2); Sat = (($sats | Measure-Object -Average).Average) }
}

# the crisp-decal test, same rules as AD-Decals.ps1
function Measure-Decal($bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $n = 0; $x0 = 99999; $x1 = -1; $y0 = 99999; $y1 = -1
  $mask = New-Object 'byte[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $R = [int]$c.R; $G = [int]$c.G; $B = [int]$c.B
      $mx = [Math]::Max($R, [Math]::Max($G, $B)); $mn = [Math]::Min($R, [Math]::Min($G, $B))
      $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
      $m = 0
      if ($B -gt 45 -and ($B - $R) -gt 28 -and ($B - $G) -gt 14 -and $sat -gt 0.32) { $m = 1 }
      elseif ($R -gt 110 -and $G -gt 85 -and ($R - $B) -gt 55 -and ($G - $B) -gt 42 -and $sat -gt 0.45) { $m = 2 }
      if ($m -ne 0) {
        $mask[$y * $w + $x] = $m; $n++
        if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
        if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
      }
    }
  }
  if ($n -lt 20) { return @{ N = $n; Fill = 0.0; Uni = 0.0; Edge = 0.0; Crisp = $false; Pct = 0.0 } }
  $box = ($x1 - $x0 + 1) * ($y1 - $y0 + 1)
  $fill = $n / [double]$box
  $uni = 0.0; $fams = 0
  foreach ($fam in @(1, 2)) {
    $v = New-Object 'System.Collections.Generic.List[double]'
    for ($y = $y0; $y -le $y1; $y++) { for ($x = $x0; $x -le $x1; $x++) {
        if ($mask[$y * $w + $x] -ne $fam) { continue }
        $v.Add((Lum $bmp.GetPixel($x, $y))) } }
    if ($v.Count -lt 10) { continue }
    $m2 = ($v | Measure-Object -Average).Average
    $vv = 0.0; foreach ($t in $v) { $vv += ($t - $m2) * ($t - $m2) }
    $uni += [Math]::Sqrt($vv / $v.Count); $fams++
  }
  if ($fams -gt 0) { $uni = $uni / $fams }
  return @{ N = $n; Fill = $fill; Uni = $uni; Crisp = ($fill -ge 0.86 -and $uni -le 14.0); Pct = (100.0 * $n / ($w * $h)) }
}

if ($SelfTest) {
  '=== SELF-TEST ==='
  # a plate with pillars must be detected
  $p = New-Object System.Drawing.Bitmap(200, 100)
  for ($y = 0; $y -lt 100; $y++) { for ($x = 0; $x -lt 200; $x++) {
      if ($x -lt 40 -or $x -ge 160) { $p.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 60, 60, 60)) }
      else { $p.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 150, 150, 150)) } } }
  $mp = Measure-Pillars $p
  '  pillar plate: maxJump={0:N1} at x={1} -> detects = {2}' -f $mp.MaxJump, $mp.AtX, ($mp.MaxJump -gt 30)
  # a clean gradient plate must not
  $g2 = New-Object System.Drawing.Bitmap(200, 100)
  for ($y = 0; $y -lt 100; $y++) { for ($x = 0; $x -lt 200; $x++) { $g2.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]([Math]::Round($x/2.0)), [int]([Math]::Round($x/2.0)), [int]([Math]::Round($x/2.0)))) } }
  $mg = Measure-Pillars $g2
  '  clean plate : maxJump={0:N1} at x={1} -> detects = {2}' -f $mg.MaxJump, $mg.AtX, ($mg.MaxJump -gt 30)
  $p.Dispose(); $g2.Dispose()
  $ok = (($mp.MaxJump -gt 30) -and (-not ($mg.MaxJump -gt 30)))
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

$files = @(Get-ChildItem (Join-Path $root $Glob) -File | Where-Object { $_.Extension -match '\.(jpg|png)$' } | Sort-Object Name)
'{0,-24} {1,10} {2,10} {3,8} {4,9} {5,8} {6}' -f 'source', 'bgMean', 'bgSpread', 'bgSat', 'pillarJump', 'decalPct', 'decalCrisp'
foreach ($f in $files) {
  $bmp = New-Object System.Drawing.Bitmap($f.FullName)
  $bg = Measure-Bg $bmp
  $pl = Measure-Pillars $bmp
  $dc = Measure-Decal $bmp
  '{0,-24} {1,10:N1} {2,10:N1} {3,8:N3} {4,9:N1} {5,8:N2} {6}' -f $f.Name, $bg.Mean, $bg.Spread, $bg.Sat, $pl.MaxJump, $dc.Pct, $dc.Crisp
  if ($pl.MaxJump -gt 25) { '      ^ PILLAR/SEAM at x={0} - must be cropped out before install' -f $pl.AtX }
  if ($dc.Crisp) { '      ^ CRISP DECAL (fill={0:N2} uni={1:N1}) - fails the painted-marking rule' -f $dc.Fill, $dc.Uni }
  $bmp.Dispose()
}
