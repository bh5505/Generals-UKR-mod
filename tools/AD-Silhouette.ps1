# AD-Silhouette.ps1 - silhouette test: after downscale, do two subjects still read as different shapes?
#
# WHY (2026-11-29): at 120x96 detail does not exist. What the eye matches is the BLOB. Four tank
# portraits that differ only in panel lines are four copies of one icon as far as the sidebar is
# concerned. This measures the blob directly.
#
# METHOD: threshold luminance (background is a near-black gradient, subject is lit), build a binary
# mask per image, then report pairwise IoU. IoU > 0.80 = same blob. Also reports mask fill % so a
# "silhouette" that is actually a full-frame gradient cannot score well by accident.
#
# Reads TGAs with ReadTga (DdsOps.ps1) and only the declared cell rect.
param(
  [string[]]$Files = @(),
  [string]$SpecFile = '',
  [int]$CellW = 0,
  [int]$CellH = 0,
  [int]$Threshold = 45
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$list = @()
if ($SpecFile) { foreach ($l in [System.IO.File]::ReadAllLines($SpecFile)) { if ($l.Trim()) { $list += $l.Trim() } } }
foreach ($f in $Files) { $list += ($f -split ',') }

$masks = @()
foreach ($p in $list) {
  if (-not $p) { continue }
  if (-not (Test-Path $p)) { "MISSING $p"; continue }
  $img = ReadTga $p
  $w = $img.W; $h = $img.H
  if ($CellW -gt 0) { $w = $CellW }
  if ($CellH -gt 0) { $h = $CellH }
  $m = New-Object 'bool[]' ($w * $h)
  $on = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $v = $img.Px[$y * $img.W + $x]
      $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
      $l = [int](0.299 * $r + 0.587 * $g + 0.114 * $b)
      if ($l -ge $Threshold) { $m[$y * $w + $x] = $true; $on = $on + 1 }
    }
  }
  $fill = [Math]::Round(100.0 * $on / ($w * $h), 1)
  $masks += [pscustomobject]@{ Name = (Split-Path $p -Leaf); Mask = $m; W = $w; H = $h; Fill = $fill }
}

"=== AD-Silhouette  (threshold L>=$Threshold, cell $CellW x $CellH) ==="
foreach ($m in $masks) { "   {0,-30} fill {1,5}%" -f $m.Name, $m.Fill }
""
"   pairwise IoU (higher = more alike; >0.80 means the eye sees one icon):"
$worst = 0.0
for ($i = 0; $i -lt $masks.Count; $i++) {
  for ($j = $i + 1; $j -lt $masks.Count; $j++) {
    $a = $masks[$i].Mask; $b = $masks[$j].Mask
    $inter = 0; $uni = 0
    for ($k = 0; $k -lt $a.Length; $k++) {
      $x = $a[$k]; $y = $b[$k]
      if ($x -and $y) { $inter = $inter + 1 }
      if ($x -or $y) { $uni = $uni + 1 }
    }
    $iou = 0.0
    if ($uni -gt 0) { $iou = [Math]::Round($inter / $uni, 3) }
    if ($iou -gt $worst) { $worst = $iou }
    $flag = ''
    if ($iou -ge 0.80) { $flag = '   <-- SAME BLOB' }
    "      {0,-28} vs {1,-28} {2,6}{3}" -f $masks[$i].Name, $masks[$j].Name, $iou, $flag
  }
}
""
if ($worst -ge 0.80) { "RESULT: FAIL - worst pair {0} overlaps like one silhouette" -f $worst; exit 1 }
"RESULT: PASS - max pairwise IoU {0} (all silhouettes distinct)" -f $worst
exit 0
