# ProbePortraitRectsExactly.ps1 - for each portrait, read the rect from the FRAGMENT (the shipped
# definition) and report where the national rule actually falls inside it.
#
# The previous probes hardcoded coordinates and used a loose "bluish" test that also matched blue
# SKY in the base photographs (T-72, MiG, buildings), which produced a false alarm about a
# 409-row offset. This version:
#   - takes the rect from portraits-mappedimages.ini, so it tests what ships
#   - looks for the faction colours SPECIFICALLY: blue #0057B7 and yellow #FFD700, within a tight
#     tolerance, and requires the run to span >=80% of the cell width (a rule, not a highlight)
param(
  [string]$Fragment = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$CellW = 120, [int]$CellH = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet

$lines = [System.IO.File]::ReadAllLines($Fragment)
$ent = @()
$cur = $null; $co = $null; $obj = $null; $pend = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+') { $pend = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $co = $null; $obj = $pend }
  if ($lines[$i] -match '^\s*Coords\s*=\s*(.+)') { $co = $matches[1] }
  if ($lines[$i] -match '^\s*End\s*$' -and $cur) {
    $n = @([regex]::Matches($co, '-?\d+') | ForEach-Object { [int]$_.Value })
    $ent += [pscustomobject]@{ Name = $cur; Obj = $obj; L = $n[0]; T = $n[1]; R = $n[2]; B = $n[3] }
    $cur = $null
  }
}

# faction colours
$tgt = @(
  @{ K = 'blue';   R = 0;   G = 87;  B = 183 },
  @{ K = 'yellow'; R = 255; G = 215; B = 0   }
)
function Frac([int]$l, [int]$t, [int]$y, [int]$r, [int]$g, [int]$b) {
  $n = 0
  for ($x = 0; $x -lt $CellW; $x++) {
    $c = $img.Px[($t + $y) * $img.W + ($l + $x)]
    $cr = ($c -shr 16) -band 0xFF; $cg = ($c -shr 8) -band 0xFF; $cb = $c -band 0xFF
    if ([Math]::Abs($cr - $r) -le 40 -and [Math]::Abs($cg - $g) -le 40 -and [Math]::Abs($cb - $b) -le 40) { $n++ }
  }
  return $n / [double]$CellW
}

$fails = New-Object System.Collections.Generic.List[string]
'{0,-30} {1,5} {2,5} {3,9} {4,9} {5}' -f 'portrait','blueY','yelY','blueSpan','yelSpan','verdict'
foreach ($e in $ent) {
  $bY = -1; $yY = -1; $bS = 0.0; $yS = 0.0
  for ($y = 0; $y -lt $CellH; $y++) {
    $fb = Frac $e.L $e.T $y 0 87 183
    $fy = Frac $e.L $e.T $y 255 215 0
    if ($fb -gt $bS) { $bS = $fb; $bY = $y }
    if ($fy -gt $yS) { $yS = $fy; $yY = $y }
  }
  # a rule is a full-width band present in the bottom 6 rows
  $isRule = ($bS -ge 0.80) -and ($bY -ge $CellH - 6)
  $verdict = if ($isRule) { 'rule at bottom' } else { "NO RULE at bottom (blueY=$bY span=$([Math]::Round($bS,2)))" }
  if (-not $isRule) { $fails.Add(('{0}: {1}' -f $e.Name, $verdict)) }
  '{0,-30} {1,5} {2,5} {3,9:N2} {4,9:N2} {5}' -f ($e.Name -replace 'UkrPortrait_',''), $bY, $yY, $bS, $yS, $verdict
}
''
"portraits           : $($ent.Count)"
"without a bottom rule: $($fails.Count)"
if ($fails.Count -eq 0) { 'RESULT: PASS - every portrait carries its national rule on the bottom rows' }
else { 'RESULT: FAIL'; exit 1 }
