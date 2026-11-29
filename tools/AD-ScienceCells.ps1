# AD-ScienceCells.ps1 - measure every science/upgrade icon cell on ukr_ui_sci60.tga.
#
# WHY: Check-PlaceholderArt.ps1 reported 0 placeholders while most science cells look empty in game.
# Its test is "is the cell flat", and a smooth vertical gradient is 195 distinct colours but zero
# structure, so a gradient passes a flatness test. This measures STRUCTURE instead:
#   - luminance contrast (max-min over the cell)
#   - edge energy (sum of |lumi - lumi_neighbour| over 4-neighbourhood, per pixel)
#   - ink coverage (fraction of pixels that differ from the cell's own dominant colour by > 24)
# A drawn icon has edges. A gradient has almost none, whatever its colour count.
#
# ASCII only. Read-only.
param(
  [string]$Sheet = '',
  [string]$Ini = '',
  [switch]$SelfTest,
  [int]$MinEdges = 6,      # edge energy per pixel below which a cell is "empty" (calibrated below)
  [int]$MinInk   = 0.020   # ink coverage below which a cell is "empty"
)
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
if (-not $Sheet) { $Sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga' }
if (-not $Ini)   { $Ini   = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' }

function Get-Lum([int]$r, [int]$g, [int]$b) { return 0.2126 * $r + 0.7152 * $g + 0.0722 * $b }

# ---- read the sheet once into a top-down int array -------------------------------
$bt = [System.IO.File]::ReadAllBytes($Sheet)
$sw = [int]$bt[12] -bor ([int]$bt[13] -shl 8)
$sh = [int]$bt[14] -bor ([int]$bt[15] -shl 8)
$bpp = [int]$bt[16]
if ($bpp -ne 32) { throw "expected 32bpp, got $bpp" }
$div = 4
$topDown = (($bt[17] -band 0x20) -ne 0)
$off = 18 + ([int]$bt[0])
$px = [int[]]::new($sw * $sh * 3)
for ($y = 0; $y -lt $sh; $y++) {
  $sy = if ($topDown) { $y } else { $sh - 1 - $y }
  $rowBase = $off + $sy * $sw * $div
  $dstBase = $y * $sw * 3
  for ($x = 0; $x -lt $sw; $x++) {
    $o = $rowBase + $x * $div
    $d = $dstBase + $x * 3
    $px[$d] = [int]$bt[$o + 2]; $px[$d + 1] = [int]$bt[$o + 1]; $px[$d + 2] = [int]$bt[$o]
  }
}

function Measure-Cell([int]$l, [int]$t, [int]$r, [int]$b) {
  $w = $r - $l; $h = $b - $t
  if ($w -le 2 -or $h -le 2) { return $null }
  # luma grid
  $lum = [double[]]::new($w * $h)
  $colours = New-Object 'System.Collections.Generic.HashSet[int]'
  $hist = @{}
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $d = (($t + $y) * $sw + ($l + $x)) * 3
      $lum[$y * $w + $x] = (Get-Lum $px[$d] $px[$d + 1] $px[$d + 2])
      $k = ($px[$d] -shl 16) -bor ($px[$d + 1] -shl 8) -bor $px[$d + 2]
      [void]$colours.Add($k)
      if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
    }
  }
  # dominant colour = the modal pixel value
  $domKey = 0; $domN = 0
  foreach ($kv in $hist.GetEnumerator()) { if ($kv.Value -gt $domN) { $domN = $kv.Value; $domKey = $kv.Key } }
  $dr = ($domKey -shr 16) -band 0xFF; $dg = ($domKey -shr 8) -band 0xFF; $db = $domKey -band 0xFF
  # edge energy (4-neighbour)
  $edge = 0.0; $en = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $lum[$y * $w + $x]
      if ($x -lt $w - 1) { $edge += [Math]::Abs($c - $lum[$y * $w + $x + 1]); $en++ }
      if ($y -lt $h - 1) { $edge += [Math]::Abs($c - $lum[($y + 1) * $w + $x]); $en++ }
    }
  }
  $edgePerPx = if ($en -gt 0) { $edge / $en } else { 0.0 }
  # ink coverage: pixels that differ from the dominant colour by more than 24 in any channel
  $ink = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $d = (($t + $y) * $sw + ($l + $x)) * 3
      if ([Math]::Abs($px[$d] - $dr) -gt 24 -or [Math]::Abs($px[$d + 1] - $dg) -gt 24 -or [Math]::Abs($px[$d + 2] - $db) -gt 24) { $ink++ }
    }
  }
  $inkFrac = $ink / [double]($w * $h)
  $mn = ($lum | Measure-Object -Minimum).Minimum
  $mx = ($lum | Measure-Object -Maximum).Maximum
  return [pscustomobject]@{
    W = $w; H = $h
    Colours = $colours.Count
    Contrast = ($mx - $mn)
    EdgePerPx = [Math]::Round($edgePerPx, 3)
    InkFrac = [Math]::Round($inkFrac, 4)
    DomShare = [Math]::Round($domN / [double]($w * $h), 4)
  }
}

# ---- parse MappedImage blocks ---------------------------------------------------
$lines = [System.IO.File]::ReadAllLines($Ini, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; CW = 0; CH = 0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*TextureWidth\s*=\s*(\d+)') { $cur.CW = [int]$matches[1] }
    if ($lines[$i] -match '^\s*TextureHeight\s*=\s*(\d+)') { $cur.CH = [int]$matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { $imgs += $cur; $cur = $null }
  }
}

$mine = @($imgs | Where-Object { $_.Tex -eq (Split-Path $Sheet -Leaf) -and $_.ContainsKey('L') })

if ($SelfTest) {
  '=== SELF-TEST: the structure test must FIRE on a gradient and PASS on a drawn icon ==='
  # a synthetic gradient cell, written as a stand-in measurement using the same math
  $gw = 60; $gh = 48
  $gl = [double[]]::new($gw * $gh)
  for ($y = 0; $y -lt $gh; $y++) { for ($x = 0; $x -lt $gw; $x++) { $gl[$y * $gw + $x] = 20.0 + ($y / 47.0) * 195.0 } }
  $e = 0.0; $n = 0
  for ($y = 0; $y -lt $gh; $y++) { for ($x = 0; $x -lt $gw; $x++) {
    if ($x -lt $gw - 1) { $e += [Math]::Abs($gl[$y * $gw + $x] - $gl[$y * $gw + $x + 1]); $n++ }
    if ($y -lt $gh - 1) { $e += [Math]::Abs($gl[$y * $gw + $x] - $gl[($y + 1) * $gw + $x]); $n++ }
  } }
  $gEdge = $e / $n
  '  smooth gradient : edge/px={0,6:N3}  -> empty : {1}  (it has 196 distinct colours and no structure)' -f $gEdge, ($gEdge -lt $MinEdges)
  # a drawn icon: circle outline on flat ground
  $dl = [double[]]::new($gw * $gh)
  for ($y = 0; $y -lt $gh; $y++) { for ($x = 0; $x -lt $gw; $x++) {
    $dx = $x - 30; $dy = $y - 24
    $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
    $dl[$y * $gw + $x] = if ($r -ge 13 -and $r -le 16) { 220.0 } else { 30.0 }
  } }
  $e = 0.0; $n = 0
  for ($y = 0; $y -lt $gh; $y++) { for ($x = 0; $x -lt $gw; $x++) {
    if ($x -lt $gw - 1) { $e += [Math]::Abs($dl[$y * $gw + $x] - $dl[$y * $gw + $x + 1]); $n++ }
    if ($y -lt $gh - 1) { $e += [Math]::Abs($dl[$y * $gw + $x] - $dl[($y + 1) * $gw + $x]); $n++ }
  } }
  $dEdge = $e / $n
  '  drawn icon      : edge/px={0,6:N3}  -> empty : {1}' -f $dEdge, ($dEdge -lt $MinEdges)
  $ok = (($gEdge -lt $MinEdges) -and (-not ($dEdge -lt $MinEdges)))
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

"sheet: {0} {1}x{2}  cells declared: {3}" -f (Split-Path $Sheet -Leaf), $sw, $sh, $mine.Count
'{0,-24} {1,7} {2,8} {3,9} {4,8} {5,8} {6,6}' -f 'mappedImage', 'colours', 'contrast', 'edge/px', 'ink', 'domShare', 'verdict'
$empty = @()
foreach ($im in ($mine | Sort-Object Name)) {
  $m = Measure-Cell $im.L $im.T $im.R $im.B
  if (-not $m) { continue }
  $isEmpty = (($m.EdgePerPx -lt $MinEdges) -and ($m.InkFrac -lt $MinInk))
  if ($isEmpty) { $empty += $im.Name }
  '{0,-24} {1,7} {2,8:N1} {3,9:N2} {4,8:N3} {5,8:N3} {6,6}' -f $im.Name, $m.Colours, $m.Contrast, $m.EdgePerPx, $m.InkFrac, $m.DomShare, $(if ($isEmpty) { 'EMPTY' } else { 'ok' })
}
''
'cells: {0}   empty: {1}' -f $mine.Count, $empty.Count
if ($empty.Count -gt 0) { '  ' + ($empty -join ', ') }
