# AD8-PlaceholderBlindness.ps1 - prove that Check-PlaceholderArt certifies washes and rejects drawings.
#
# THE CLAIM UNDER TEST
#   Check-PlaceholderArt.ps1 decides "is this a placeholder?" from (a) distinct-colour count and
#   (b) dominant-colour percentage. Its self-test validates that rule against a control it builds as
#   a VERTICAL GRADIENT. A gradient is a wash: no structure, no edges, nothing drawn. So the control
#   certifies the class of image the check was supposed to catch, and the rule it validates can never
#   fire on a wash.
#
# THE TEST
#   Build two synthetic 60x48 cells with nothing but the facts needed:
#     A. the tool's own "healthy" control: a vertical gradient (the same construction as line ~81)
#     B. a DRAWN icon: a ring plus a bar, 2 colours, on the background fill
#   Then apply the tool's rule to both and report distinct colours, dominant %, and edge density.
#
#   Expected if the claim is true:  A passes (not flagged), B is flagged as a placeholder.
#   Expected if the claim is false: B passes because it is obviously drawn art.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$CW = 60; $CH = 48

function CellStats([System.Drawing.Bitmap]$bmp) {
  $counts = @{}
  $es = 0.0; $en = 0
  for ($y = 0; $y -lt $CH; $y++) {
    for ($x = 0; $x -lt $CW; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $k = ($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B
      if ($counts.ContainsKey($k)) { $counts[$k]++ } else { $counts[$k] = 1 }
      if ($x -lt ($CW - 1) -and $y -lt ($CH - 1)) {
        $l0 = 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B
        $c2 = $bmp.GetPixel($x+1, $y); $c3 = $bmp.GetPixel($x, $y+1)
        $l1 = 0.2126*$c2.R + 0.7152*$c2.G + 0.0722*$c2.B
        $l2 = 0.2126*$c3.R + 0.7152*$c3.G + 0.0722*$c3.B
        $es += [Math]::Abs($l1-$l0) + [Math]::Abs($l2-$l0); $en++
      }
    }
  }
  $total = $CW * $CH
  $top = ($counts.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1)
  return [pscustomobject]@{
    Distinct = $counts.Count
    DominantPct = [math]::Round(100.0 * $top.Value / $total, 1)
    Edge = if ($en -gt 0) { [math]::Round($es / $en, 2) } else { 0.0 }
  }
}

# the tool's rule, copied verbatim in effect: <=6 distinct, or dominant >= 88% => placeholder
function Test-IsPlaceholder($st) {
  if (-not $st) { return $false }
  if ($st.Distinct -le 6) { return $true }
  if ($st.DominantPct -ge 88) { return $true }
  return $false
}

# ---- A: the tool's own healthy control = vertical gradient (same construction as its line 81)
$grad = New-Object System.Drawing.Bitmap($CW, $CH)
for ($y = 0; $y -lt $CH; $y++) {
  $g = [int](20 + ($y * 4))
  if ($g -gt 255) { $g = 255 }
  $gr = [Math]::Min(255, $g + 40)
  for ($x = 0; $x -lt $CW; $x++) { $grad.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $g, [Math]::Min(255,$g+20), $gr)) }
}

# ---- B: a DRAWN icon - ring plus bar, 2 colours, the shape of a real 60x48 stencil icon
$drawn = New-Object System.Drawing.Bitmap($CW, $CH)
$bg  = [System.Drawing.Color]::FromArgb(255, 9, 11, 13)     # the sheet's flat background
$ink = [System.Drawing.Color]::FromArgb(255, 255, 215, 0)   # flag yellow
for ($y = 0; $y -lt $CH; $y++) { for ($x = 0; $x -lt $CW; $x++) { $drawn.SetPixel($x, $y, $bg) } }
$cx = 30.0; $cy = 24.0; $rOut = 19.0; $rIn = 13.0
for ($y = 0; $y -lt $CH; $y++) {
  for ($x = 0; $x -lt $CW; $x++) {
    $dx = $x - $cx; $dy = $y - $cy
    $r = [Math]::Sqrt($dx*$dx + $dy*$dy)
    if ($r -le $rOut -and $r -ge $rIn) { $drawn.SetPixel($x, $y, $ink) }
  }
}
# a bar through the ring, as a second drawn element
for ($y = 22; $y -le 26; $y++) { for ($x = 12; $x -le 47; $x++) { $drawn.SetPixel($x, $y, $ink) } }

$sa = CellStats $grad
$sb = CellStats $drawn
$fa = Test-IsPlaceholder $sa
$fb = Test-IsPlaceholder $sb

'{0,-46} {1,9} {2,11} {3,8} {4,10}' -f 'control', 'colours', 'dominant%', 'edge/px', 'verdict'
'{0,-46} {1,9} {2,11} {3,8} {4,10}' -f 'the tool''s own "healthy" control (gradient)', $sa.Distinct, $sa.DominantPct, $sa.Edge, $(if($fa){'PLACEHOLDER'}else{'passes'})
'{0,-46} {1,9} {2,11} {3,8} {4,10}' -f 'a drawn icon (ring + bar)', $sb.Distinct, $sb.DominantPct, $sb.Edge, $(if($fb){'PLACEHOLDER'}else{'passes'})
''
$inverted = (-not $fa) -and $fb
'inverted (wash passes, drawing flagged): {0}' -f $inverted
if ($inverted) {
  'RESULT: CONFIRMED - the check flags the drawing and passes the wash.'
  'Root cause: the rule tests colour COUNT, and art with few deliberate colours is exactly what a'
  'stencil icon is. Edge density - the one measure that sees structure - is not consulted at all.'
} else {
  'RESULT: NOT CONFIRMED - the rule separated these two controls. Do not cite the finding.'
}
$grad.Dispose(); $drawn.Dispose()
