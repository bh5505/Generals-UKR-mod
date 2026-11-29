# CheckMoneyPlate.ps1 - gate: the control bar's money window must have a drawn plate behind it.
#
# WHY THIS GATE EXISTS
#   The money display is a STATICTEXT window positioned by name in ControlBarScheme.cpp:544,
#   NOT part of any drawn control bar image. Whatever sits behind it is whatever
#   ukr_cb_base.tga contains at that rect. If that region is flat, the player sees
#   "$ 10000" floating on bare bar surface with no plate. That shipped in v2.26. No gate
#   looked, so a user found it instead.
#
# CRITERIA (measured on the plate band = money window + 3px on every side)
#   The test is DESIGN-AGNOSTIC: it does not demand retail's photographic chrome, only the
#   three properties any recessed well has.
#     1. OPAQUE   -- alpha 255 across the window. A punched alpha hole renders NOTHING
#                    (nothing is drawn beneath this layer), so an "alpha fix" is a regression.
#     2. SHADOW   -- the interior must be darker than the darkest of the top bevel rows.
#     3. LIGHT    -- the bottom bevel must be brighter than the interior.
#     4. BOUNDARY -- the plate band must differ measurably from the bar surface outside it.
#     5. NO SEAM  -- our bar carries divider seams every 66px; one lands at x=398, inside
#                    the money window. The plate must erase it (max step <= 2 luma).
#
#   Calibrated on the real v2.26 texture (pre) and the fixed one (post):
#                   pre      post     threshold
#     Shadow       -1.0      15.5    >= 6
#     Light        -1.9      71.5    >= 20
#     Boundary      0.4       9.8    >= 4
#     SeamStep     15.0       0.0    <= 2
#
# Usage: CheckMoneyPlate.ps1 [-Texture <path>] [-SelfTest]

param(
  [string]$Texture = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_base.tga',
  [string]$BaselineReject = 'C:\Users\libby\Default Project\mod\work\moneybanner\backup\ukr_cb_base.pre-moneyplate.tga',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'

# money window (sheet coords; screen Y - 344) and the plate band around it
$WX0=360; $WX1=438; $WY0=99; $WY1=118
$PX0=357; $PX1=441; $PY0=96; $PY1=121

function Lum([int]$p) { return [int](0.299*(($p -shr 16) -band 0xFF) + 0.587*(($p -shr 8) -band 0xFF) + 0.114*($p -band 0xFF)) }

function Measure-Plate([string]$path) {
  if (-not (Test-Path $path)) { return [pscustomobject]@{ Ok=$false; Fails=@("texture missing: $path") } }
  $t = ReadTga $path
  if ($t.W -ne 1024 -or $t.H -ne 256) { return [pscustomobject]@{ Ok=$false; Fails=@("unexpected size $($t.W)x$($t.H)") } }

  # 1. opacity over the whole plate band
  $nonOpaque = 0
  for ($y=$PY0; $y -le $PY1; $y++) { for ($x=$PX0; $x -le $PX1; $x++) {
    if ((($t.Px[$y*$t.W+$x] -shr 24) -band 0xFF) -ne 255) { $nonOpaque++ } } }

  # per-row means across the window width, over the plate band
  $rowM = @{}
  for ($y=$PY0; $y -le $PY1; $y++) {
    $s=0; $n=0
    for ($x=$WX0; $x -le $WX1; $x++) { $s += (Lum $t.Px[$y*$t.W+$x]); $n++ }
    $rowM[$y] = $s / $n
  }
  $inner = $rowM.Keys | Where-Object { $_ -ge ($WY0+2) -and $_ -le ($WY1-2) }
  $s=0; foreach ($y in $inner) { $s += $rowM[$y] }
  $interior = $s / $inner.Count

  $topMin = ($rowM.Keys | Where-Object { $_ -le ($PY0+3) } | ForEach-Object { $rowM[$_] } | Measure-Object -Minimum).Minimum
  $botMax = ($rowM.Keys | Where-Object { $_ -ge ($PY1-3) } | ForEach-Object { $rowM[$_] } | Measure-Object -Maximum).Maximum

  # 4. boundary vs surface just outside the band
  $out = @()
  for ($x=$PX0; $x -le $PX1; $x++) { $out += (Lum $t.Px[($PY0-4)*$t.W+$x]); $out += (Lum $t.Px[($PY1+4)*$t.W+$x]) }
  $outMean = ($out | Measure-Object -Average).Average
  $band = @()
  for ($y=$PY0; $y -le $PY1; $y++) { for ($x=$PX0; $x -le $PX1; $x++) { $band += (Lum $t.Px[$y*$t.W+$x]) } }
  $bandMean = ($band | Measure-Object -Average).Average

  # 5. seam step across x=398 inside the window
  $seam = 0
  for ($y=$WY0+2; $y -le $WY1-2; $y++) {
    $d = [math]::Abs((Lum $t.Px[$y*$t.W+397]) - (Lum $t.Px[$y*$t.W+399]))
    if ($d -gt $seam) { $seam = $d }
  }

  $shadow   = $interior - $topMin
  $light    = $botMax - $interior
  $boundary = [math]::Abs($bandMean - $outMean)

  $fails = @()
  if ($nonOpaque -gt 0) { $fails += "alpha not opaque: $nonOpaque px (an alpha hole renders NOTHING here)" }
  if ($shadow -lt 6)   { $fails += ("no recessed shadow: interior is only {0:0.0} darker than the top bevel (need >=6)" -f $shadow) }
  if ($light -lt 20)   { $fails += ("no catch light: bottom bevel only {0:0.0} brighter than the interior (need >=20)" -f $light) }
  if ($boundary -lt 4) { $fails += ("plate is not distinguishable from the bar surface: boundary {0:0.0} (need >=4)" -f $boundary) }
  if ($seam -gt 2)     { $fails += ("divider seam still crosses the money window: step {0:0.0} luma at x=398 (need <=2)" -f $seam) }

  return [pscustomobject]@{
    Ok=($fails.Count -eq 0); Fails=$fails
    Shadow=[math]::Round($shadow,1); Light=[math]::Round($light,1)
    Boundary=[math]::Round($boundary,1); Seam=[math]::Round($seam,1); NonOpaque=$nonOpaque
  }
}

if ($SelfTest) {
  Write-Output '=== SELF-TEST: the rule must FIRE on the texture that shipped the bug ==='
  if (-not (Test-Path $BaselineReject)) {
    Write-Output "SELFTEST FAIL: baseline (v2.26 pre-plate) texture not found at $BaselineReject"
    Write-Output '  -> cannot prove the rule fires. A gate that has never failed is not a gate.'
    exit 2
  }
  $r = Measure-Plate $BaselineReject
  if ($r.Ok) {
    Write-Output 'SELFTEST FAIL: the v2.26 texture PASSED -- the rule does not detect the bug it exists for'
    exit 2
  }
  Write-Output 'SELFTEST PASS: v2.26 texture correctly REJECTED'
  foreach ($f in $r.Fails) { Write-Output "    - $f" }
  Write-Output ('    metrics: shadow={0} light={1} boundary={2} seam={3}' -f $r.Shadow,$r.Light,$r.Boundary,$r.Seam)
  Write-Output ''
}

$res = Measure-Plate $Texture
$leaf = Split-Path $Texture -Leaf
if ($res.Ok) {
  Write-Output ('PASS  {0}  money plate present (shadow={1} light={2} boundary={3} seam={4} opaque=yes)' -f `
    $leaf, $res.Shadow, $res.Light, $res.Boundary, $res.Seam)
  exit 0
}
Write-Output ("FAIL  {0}" -f $leaf)
foreach ($f in $res.Fails) { Write-Output "      - $f" }
exit 1
