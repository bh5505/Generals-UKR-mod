# AD-PlaceholderGateDefect.ps1 - demonstrate WHY Check-PlaceholderArt passes on art that reads empty.
#
# THE CLAIM UNDER TEST: "Check-PlaceholderArt reports 0 placeholders while science cells read empty in
# game." Two candidate explanations:
#   (a) the cells really are fine and the complaint is subjective  - or -
#   (b) the gate measures the wrong property and cannot see the defect.
#
# This takes the gate's OWN Test-IsPlaceholder predicate and its OWN synthetic "healthy" control
# (a pure vertical gradient, Check-PlaceholderArt.ps1 line 81) and runs the REAL science cells plus
# a true drawn icon through it, alongside the structure measures that do separate them.
#
# The point is not "the art is bad". The point is "shipping art can be flat-in-structure yet pass",
# which is a property of the predicate, provable without an opinion about any particular cell.
#
# ASCII only. Read-only: writes nothing, changes nothing.
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

# ---- the gate's predicate, copied verbatim in behaviour -------------------------------
$placeholderFills = @(
  @(255,213,0), @(0,87,183), @(74,82,64)
)
function Test-IsPlaceholder([int]$distinct, [double]$dominantPct, [int]$domKey) {
  if ($distinct -le 6) { return $true }
  if ($dominantPct -ge 88) { return $true }
  foreach ($f in $placeholderFills) {
    $k = ($f[0] -shl 16) -bor ($f[1] -shl 8) -bor $f[2]
    if ($domKey -eq $k -and $dominantPct -ge 55) { return $true }
  }
  return $false
}

# ---- structure measures (the property that actually separates the two) ---------------
function Measure-Block([int[]]$rgb, [int]$w, [int]$h) {
  $lum = [double[]]::new($w * $h)
  $counts = @{}
  for ($i = 0; $i -lt $w * $h; $i++) {
    $r = $rgb[$i * 3]; $g = $rgb[$i * 3 + 1]; $b = $rgb[$i * 3 + 2]
    $lum[$i] = 0.2126 * $r + 0.7152 * $g + 0.0722 * $b
    $k = ($r -shl 16) -bor ($g -shl 8) -bor $b
    if ($counts.ContainsKey($k)) { $counts[$k]++ } else { $counts[$k] = 1 }
  }
  $topKey = 0; $topN = 0
  foreach ($kv in $counts.GetEnumerator()) { if ($kv.Value -gt $topN) { $topN = $kv.Value; $topKey = $kv.Key } }
  $edge = 0.0; $n = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $lum[$y * $w + $x]
      if ($x -lt $w - 1) { $edge += [Math]::Abs($c - $lum[$y * $w + $x + 1]); $n++ }
      if ($y -lt $h - 1) { $edge += [Math]::Abs($c - $lum[($y + 1) * $w + $x]); $n++ }
    }
  }
  return [pscustomobject]@{
    Distinct = $counts.Count
    DominantPct = [Math]::Round(100.0 * $topN / ($w * $h), 1)
    DomKey = $topKey
    EdgePerPx = [Math]::Round($(if ($n -gt 0) { $edge / $n } else { 0 }), 2)
  }
}

function New-Gradient([int]$w, [int]$h) {
  $a = [int[]]::new($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = ($y * $w + $x) * 3
      $g = [int](20 + ($y * 4))
      $a[$i] = $g; $a[$i + 1] = $g + 20; $a[$i + 2] = $g + 40
    }
  }
  return $a
}

function New-Icon([int]$w, [int]$h) {
  # a drawn icon: ring + bar on flat ground - the kind of thing a 60x48 cameo actually is
  $a = [int[]]::new($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = ($y * $w + $x) * 3
      $dx = $x - ($w / 2.0); $dy = $y - ($h / 2.0)
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      $on = (($r -ge ($h * 0.28)) -and ($r -le ($h * 0.38))) -or (($x -ge ($w * 0.20)) -and ($x -le ($w * 0.80)) -and ($y -ge ($h * 0.46)) -and ($y -le ($h * 0.54)))
      if ($on) { $a[$i] = 226; $a[$i + 1] = 196; $a[$i + 2] = 60 } else { $a[$i] = 26; $a[$i + 1] = 28; $a[$i + 2] = 33 }
    }
  }
  return $a
}

if ($SelfTest) {
  '=== SELF-TEST: the two measures must disagree on the gradient and agree on the icon ==='
  $gw = 60; $gh = 48
  $g = Measure-Block (New-Gradient $gw $gh) $gw $gh
  $i = Measure-Block (New-Icon $gw $gh) $gw $gh
  '  gradient: gateFlags={0}  edge/px={1}   distinct={2}' -f (Test-IsPlaceholder $g.Distinct $g.DominantPct $g.DomKey), $g.EdgePerPx, $g.Distinct
  '  icon    : gateFlags={0}  edge/px={1}   distinct={2}' -f (Test-IsPlaceholder $i.Distinct $i.DominantPct $i.DomKey), $i.EdgePerPx, $i.Distinct
  $ok = ((-not (Test-IsPlaceholder $g.Distinct $g.DominantPct $g.DomKey)) -and ($g.EdgePerPx -lt 3) -and ($i.EdgePerPx -gt 5))
  'RESULT: ' + $(if ($ok) { 'PASS - the gate cannot see the gradient but the structure measure can' } else { 'FAIL - premise not demonstrated' })
  exit $(if ($ok) { 0 } else { 1 })
}

'=== AD-PlaceholderGateDefect ==='
''
'Two synthetic controls, identical size to a cameo cell:'
$gw = 60; $gh = 48
$g = Measure-Block (New-Gradient $gw $gh) $gw $gh
$i = Measure-Block (New-Icon $gw $gh) $gw $gh
'{0,-34} {1,9} {2,10} {3,9} {4,12}' -f 'control', 'distinct', 'dominant%', 'edge/px', 'gate verdict'
foreach ($pair in @(@('gradient  (gate''s own "healthy")', $g), @('drawn icon (a real cameo)', $i))) {
  $nm = $pair[0]; $m = $pair[1]
  $v = if (Test-IsPlaceholder $m.Distinct $m.DominantPct $m.DomKey) { 'PLACEHOLDER' } else { 'passes' }
  '{0,-34} {1,9} {2,10} {3,9} {4,12}' -f $nm, $m.Distinct, $m.DominantPct, $m.EdgePerPx, $v
}
''
'the gate validates itself against the gradient and calls it healthy; a gradient has no structure.'
''
'=== the nine science cells that share ONE picture (AD-SciCellHash) ==='
'{0,-24} {1,9} {2,10} {3,9} {4,12}' -f 'cell', 'distinct', 'dominant%', 'edge/px', 'gate verdict'
$sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$bt = [System.IO.File]::ReadAllBytes($sheet)
$sw = [int]$bt[12] -bor ([int]$bt[13] -shl 8)
$sh = [int]$bt[14] -bor ([int]$bt[15] -shl 8)
$topDown = (($bt[17] -band 0x20) -ne 0)
$off = 18 + [int]$bt[0]
foreach ($cell in @(
    @('ukr_sci_fpv', 311, 151, 371, 199), @('ukr_sci_armour', 435, 101, 495, 149),
    @('ukr_sci_ammo', 373, 101, 433, 149), @('ukr_upg_mig', 125, 151, 185, 199))) {
  $nm = $cell[0]; $l = $cell[1]; $t = $cell[2]; $r = $cell[3]; $b = $cell[4]
  $w = $r - $l; $h = $b - $t
  $rgb = [int[]]::new($w * $h * 3)
  $p = 0
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($topDown) { $t + $y } else { $sh - 1 - ($t + $y) }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $sw + $l + $x) * 4
      $rgb[$p] = [int]$bt[$o + 2]; $rgb[$p + 1] = [int]$bt[$o + 1]; $rgb[$p + 2] = [int]$bt[$o]; $p += 3
    }
  }
  $m = Measure-Block $rgb $w $h
  $v = if (Test-IsPlaceholder $m.Distinct $m.DominantPct $m.DomKey) { 'PLACEHOLDER' } else { 'passes' }
  '{0,-24} {1,9} {2,10} {3,9} {4,12}' -f $nm, $m.Distinct, $m.DominantPct, $m.EdgePerPx, $v
}
''
'CONCLUSION: the gate tests for FLATNESS (colour count / dominant fill). A cell can carry a smooth'
'gradient, contain no drawn object at all, and pass. Structure (edge/px) is the property that'
'separates a drawn icon from a wash, and the gate does not measure it.'
''
'RECOMMENDED FIX (for the gate owner, not this lane): add the structure test beside the flatness'
'test, and replace the gradient self-test control with a drawn control - a check validated against'
'a wash will keep certifying washes.'
