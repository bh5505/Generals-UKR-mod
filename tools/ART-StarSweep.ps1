# ART-StarSweep.ps1 - find five-pointed-star devices in TGA textures, numerically.
#
# Detector: ART-StarLib.cs (compiled). A 5-point star is the only UI device whose lower half
# splits into EXACTLY TWO runs (the notch between the two legs) and then flares again.
# Squares, discs, bars, rectangles, chevrons and crosses all fail that test.
#
# Modes: -SelfTest (prove rules fire on a star, reject square/disc/bar/chevron)
#        -Mode white   (default; bright near-white devices)
#        -Mode device  (bright warm/white devices on any field, ignores dark plates)
#
# Usage:
#   ART-StarSweep.ps1 -SelfTest
#   ART-StarSweep.ps1 -Dir <texdir> -Report <csv>
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Filter = '*.tga',
  [ValidateSet('white','device')][string]$Mode = 'white',
  [int]$LumMin = 195,
  [int]$MinBlob = 40,
  [int]$MaxBlob = 80000,
  [int]$MinScore = 6,
  [string]$Report = '',
  [string]$Include = '',
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
$cs = Join-Path $here 'ART-StarLib.cs'

# ---- compile (idempotent within a process; each run is a new process so just compile)
if (-not ('StarScan' -as [type])) { Add-Type -Path $cs -ReferencedAssemblies 'System.Drawing' }

function Fail($m) { Write-Output "FAIL: $m"; exit 1 }

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  $fails = 0
  function Mk($bw,$bh,$fn) { $m = New-Object 'bool[]' ($bw*$bh); for($y=0;$y -lt $bh;$y++){for($x=0;$x -lt $bw;$x++){ $m[$y*$bw+$x] = [bool](& $fn $x $y) }}; return ,$m }
  # 1. five-point star (must fire)
  $bw=21;$bh=21; $cx=10.0;$cy=10.0
  $vt=@(); for($k=0;$k -lt 10;$k++){ $a=-[Math]::PI/2+$k*[Math]::PI/5.0; $r= if($k%2 -eq 0){9.6}else{4.0}; $vt += @(($cx+$r*[Math]::Cos($a)),($cy+$r*[Math]::Sin($a))) }
  $m = New-Object 'bool[]' ($bw*$bh)
  for($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){
    $ins=$false; $j=$vt.Count-2
    for($i=0;$i -lt $vt.Count;$i+=2){ $xi=$vt[$i];$yi=$vt[$i+1];$xj=$vt[$j];$yj=$vt[$j+1]
      if ((($yi -gt $y) -ne ($yj -gt $y)) -and ($x -lt ($xj-$xi)*($y-$yi)/($yj-$yi)+$xi)) { $ins = -not $ins }
      $j=$i }
    if($ins){ $m[$y*$bw+$x]=$true } } }
  $s1 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST star      score=$($s1.Score)  fill=$([Math]::Round($s1.Fill,2)) sym=$([Math]::Round($s1.Symmetry,2)) legs=$([Math]::Round($s1.LegRatio,2)) bottomRuns=$($s1.BottomRuns)"
  if ($s1.Score -lt $MinScore) { "  FAIL: star NOT detected"; $fails++ }

  # 2. disc (must not fire)
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){ if((($x-10.0)*($x-10.0)+($y-10.0)*($y-10.0)) -le 92){ $m[$y*$bw+$x]=$true } } }
  $s2 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST disc      score=$($s2.Score)"
  if ($s2.Score -ge $MinScore) { "  FAIL: disc fired"; $fails++ }

  # 3. solid square (must not fire)
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){ $m[$y*$bw+$x]=$true } }
  $s3 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST square    score=$($s3.Score)"
  if ($s3.Score -ge $MinScore) { "  FAIL: square fired"; $fails++ }

  # 4. flat bar (must not fire)
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=8;$y -le 12;$y++){ for($x=0;$x -lt $bw;$x++){ $m[$y*$bw+$x]=$true } }
  $s4 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST bar       score=$($s4.Score)"
  if ($s4.Score -ge $MinScore) { "  FAIL: bar fired"; $fails++ }

  # 5. chevron / V (must not fire) - single run per row, no notch
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){ $d=[Math]::Abs($x-10.0); if([Math]::Abs($y-$d) -le 1.5){ $m[$y*$bw+$x]=$true } } }
  $s5 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST chevron   score=$($s5.Score)"
  if ($s5.Score -ge $MinScore) { "  FAIL: chevron fired"; $fails++ }

  # 6. plus / cross (must not fire)
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){ if([Math]::Abs($x-10) -le 2 -or [Math]::Abs($y-10) -le 2){ $m[$y*$bw+$x]=$true } } }
  $s6 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST cross     score=$($s6.Score)"
  if ($s6.Score -ge $MinScore) { "  FAIL: cross fired"; $fails++ }

  # 7. tryzub-ish: 3 vertical prongs on a base bar (must not fire) - this is the DEVICE we
  #    are replacing the star with, so a false positive here would mean we cannot verify the fix.
  $bw=21;$bh=21; $m = New-Object 'bool[]' ($bw*$bh)
  for($y=2;$y -lt 14;$y++){ for($x=0;$x -lt $bw;$x++){
     if ([Math]::Abs($x-10) -le 1.5) { $m[$y*$bw+$x]=$true }
     elseif ([Math]::Abs($x-4) -le 1.5 -and $y -ge 5) { $m[$y*$bw+$x]=$true }
     elseif ([Math]::Abs($x-16) -le 1.5 -and $y -ge 5) { $m[$y*$bw+$x]=$true } } }
  for($y=14;$y -lt 18;$y++){ for($x=2;$x -lt 19;$x++){ $m[$y*$bw+$x]=$true } }
  $s7 = [StarScan]::ScoreBlob($m,$bw,$bh)
  "SELFTEST tryzub    score=$($s7.Score)  (must NOT fire)"
  if ($s7.Score -ge $MinScore) { "  FAIL: tryzub fired as a star"; $fails++ }

  if ($fails -eq 0) { "`nSELFTEST PASS (7/7: star detected; disc, square, bar, chevron, cross, tryzub rejected)" }
  else { "`nSELFTEST FAIL ($fails case(s))"; exit 1 }
  return
}

# ---------------------------------------------------------------- sweep
if ($Include) {
  $files = @($Include -split ',' | ForEach-Object { Get-ChildItem -Path (Join-Path $Dir $_.Trim()) -File -ErrorAction SilentlyContinue })
} else {
  $files = @(Get-ChildItem $Dir -Filter $Filter -File | Sort-Object Name)
}
if (-not $Quiet) { "sweeping $($files.Count) files in $Dir (mode=$Mode lumMin=$LumMin minScore=$MinScore)" }
$lm = if ($Mode -eq 'device') { -1 } else { $LumMin }
$all = New-Object System.Collections.ArrayList
$skipped = 0
foreach ($f in $files) {
  $t = [TgaImg]::Load($f.FullName)
  if ($t -eq $null) { $skipped++; continue }
  $r = [StarScan]::Scan($t, $f.Name, $lm, $MinBlob, $MaxBlob)
  foreach ($c in $r) { [void]$all.Add($c) }
}
if (-not $Quiet) { "parsed $($files.Count - $skipped) images ($skipped unparsed)`n" }

$cands = @($all | Where-Object { $_.Score -ge $MinScore } | Sort-Object @{Expression='Score';Descending=$true}, @{Expression='Px';Descending=$true})
if (-not $Quiet) {
  "=== CANDIDATES (score >= $MinScore) : $($cands.Count) ==="
  if ($cands.Count -eq 0) { "  none" }
  else {
    foreach ($c in $cands) {
      "  {0,-32} {1,3}x{2,-3} at ({3},{4}) px={5,5} score={6} fill={7} sym={8} legs={9} bottomRuns={10}" -f `
        $c.File,$c.W,$c.H,$c.X,$c.Y,$c.Px,$c.Score,[Math]::Round($c.Fill,2),[Math]::Round($c.Symmetry,2),[Math]::Round($c.LegRatio,2),$c.BottomRuns
    }
  }
}
if ($Report) {
  $rows = $cands | Select-Object File,@{n='W';e={$_.W}},@{n='H';e={$_.H}},X,Y,@{n='Px';e={$_.Px}},Score,
    @{n='Fill';e={[Math]::Round($_.Fill,3)}},@{n='Sym';e={[Math]::Round($_.Symmetry,3)}},@{n='Legs';e={[Math]::Round($_.LegRatio,3)}},BottomRuns
  $rows | Export-Csv -Path $Report -NoTypeInformation -Encoding ASCII
  if (-not $Quiet) { "report -> $Report" }
}
