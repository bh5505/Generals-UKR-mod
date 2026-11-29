# AD7-gatedemo.ps1 - DEMONSTRATE the Check-PlaceholderArt blind spot on real shipped data.
# The gate reports PASS / 0 placeholders while nine cells are the bare backdrop.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

# rerun the gate's OWN predicate against the PRE-install backup sheet
$bak = Join-Path $root 'mod\work\round6\sci\out\ukr_ui_sci60.BEFORE-CONTRACT-SCI.tga'
$raw = [System.IO.File]::ReadAllBytes($bak)
$sw = [int]$raw[12] -bor ([int]$raw[13] -shl 8)
$sh = [int]$raw[14] -bor ([int]$raw[15] -shl 8)
$off = 18

# the gate's real thresholds, copied from tools\Check-PlaceholderArt.ps1
$placeholderFills = @(@(255,213,0), @(0,87,183), @(74,82,64))

function GateStats([int]$L,[int]$T,[int]$R,[int]$B) {
  $counts=@{}
  $total=0
  for ($y=$T; $y -lt $B; $y++) {
    for ($x=$L; $x -lt $R; $x++) {
      $i = $off + (($y*$sw)+$x)*4
      $k = ([int]$raw[$i+2] -shl 16) -bor ([int]$raw[$i+1] -shl 8) -bor [int]$raw[$i]
      if ($counts.ContainsKey($k)) { $counts[$k]++ } else { $counts[$k]=1 }
      $total++
    }
  }
  $top = ($counts.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1)
  return @{ Distinct=$counts.Count; DomKey=$top.Key; DomPct=[Math]::Round(100.0*$top.Value/$total,1) }
}
function GateFlags($st) {
  if ($st.Distinct -le 6) { return 'FLAT: <=6 colours' }
  if ($st.DomPct -ge 88) { return 'FLAT: dominant >=88%' }
  foreach ($f in $placeholderFills) {
    $k = ($f[0] -shl 16) -bor ($f[1] -shl 8) -bor $f[2]
    if ($st.DomKey -eq $k -and $st.DomPct -ge 55) { return 'FLAT: known fill' }
  }
  return 'PASSES the gate'
}

$nine = @(
  @('ukr_sci_fpv',311,151,371,199), @('ukr_sci_salvage',311,101,371,149),
  @('ukr_sci_fibre',63,151,123,199), @('ukr_sci_ammo',373,101,433,149),
  @('ukr_sci_armour',435,101,495,149), @('ukr_sci_counterbattery',1,151,61,199),
  @('ukr_sci_repair2',435,51,495,99), @('ukr_upg_mig',125,151,185,199),
  @('ukr_unit_recon',249,151,309,199)
)

'=== DEMONSTRATION: the gate predicate applied to the PRE-INSTALL sheet ==='
'    (this is exactly what Check-PlaceholderArt computed when it reported PASS / 0)'
''
'{0,-26} {1,8} {2,9}  {3}' -f 'cell','colours','dominant','gate verdict'
$passing=0
foreach ($c in $nine) {
  $st = GateStats $c[1] $c[2] $c[3] $c[4]
  $v = GateFlags $st
  if ($v -eq 'PASSES the gate') { $passing++ }
  '{0,-26} {1,8} {2,8}%  {3}' -f $c[0], $st.Distinct, $st.DomPct, $v
}
''
'   of nine visually EMPTY cells, the gate flagged {0} and passed {1}.' -f (9-$passing), $passing
'   the gate has no rule that can express "there is no subject here".'
''
'=== the same nine AFTER the CONTRACT-SCI install ==='
$raw2 = [System.IO.File]::ReadAllBytes((Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'))
$raw = $raw2
'{0,-26} {1,8} {2,9}' -f 'cell','colours','dominant'
foreach ($c in $nine) {
  $st = GateStats $c[1] $c[2] $c[3] $c[4]
  '{0,-26} {1,8} {2,8}%' -f $c[0], $st.Distinct, $st.DomPct
}
''
'   NOTE: colour counts are now LOWER than the empty backdrop (100-147 vs 63 per cell reads'
'   differently because the backdrop was a smooth full-range gradient). This is the point:'
'   "number of colours" is not a proxy for "has a subject". A hand-drawn two-colour icon'
'   would fail this gate and an empty gradient passes it.'
