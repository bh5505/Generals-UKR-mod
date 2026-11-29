# AD-AsciiCell.ps1 - dump a rectangle of a TGA as ASCII luma art. Tiny, decisive, no images.
# Used to confirm what a MappedImage cell actually contains without loading a picture.
# NOTE: PS 5.1 variable names are CASE-INSENSITIVE, so the param names are deliberately
# distinct from the loop counters ($Rx/$Ry vs $x/$y). The first version used $X/$Y and
# the loops silently rewrote the origin, producing garbage.
param(
  [string]$Tex  = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [int]$Rx = 0,
  [int]$Ry = 0,
  [int]$Rw = 60,
  [int]$Rh = 48,
  [int]$StepX = 1,
  [int]$StepY = 1,
  [switch]$Colour
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$p = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $root $Tex }
$b = [IO.File]::ReadAllBytes($p)
$sw = [int]$b[12] + 256*[int]$b[13]
$shh = [int]$b[14] + 256*[int]$b[15]
$d = [int]($b[16]/8)
$top = [bool]($b[17] -band 0x20)
$off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }
'{0}  {1}x{2}  bpp={3} topdown={4}   rect x={5} y={6} w={7} h={8} step {9},{10}' -f `
  (Split-Path $p -Leaf),$sw,$shh,($d*8),$top,$Rx,$Ry,$Rw,$Rh,$StepX,$StepY
'legend: " " <12  . <24  : <40  - <60  = <80  + <100  * <130  # <170  @ >=170'
$ramp = @(' ','.',':','-','=','+','*','#','@')
$yEnd = [Math]::Min($shh, $Ry + $Rh)
$xEnd = [Math]::Min($sw,  $Rx + $Rw)
$hi = 1; $lo = 255
for ($yy = $Ry; $yy -lt $yEnd; $yy += $StepY) {
  $line = ''
  $syy = if ($top) { $yy } else { $shh - 1 - $yy }
  for ($xx = $Rx; $xx -lt $xEnd; $xx += $StepX) {
    $o = $off + (($syy * $sw) + $xx) * $d
    $l = 0.299*$b[$o+2] + 0.587*$b[$o+1] + 0.114*$b[$o]
    if ($l -gt $hi) { $hi = $l }
    if ($l -lt $lo) { $lo = $l }
    $idx = 0
    if ($l -ge 12) { $idx = 1 }
    if ($l -ge 24) { $idx = 2 }
    if ($l -ge 40) { $idx = 3 }
    if ($l -ge 60) { $idx = 4 }
    if ($l -ge 80) { $idx = 5 }
    if ($l -ge 100) { $idx = 6 }
    if ($l -ge 130) { $idx = 7 }
    if ($l -ge 170) { $idx = 8 }
    $line += $ramp[$idx]
  }
  '{0,4} |{1}|' -f $yy, $line
}
'  luma range in rect: {0:N0} .. {1:N0}' -f $lo, $hi
if ($Colour) {
  ''
  '  distinct colours in rect (top 12 by count):'
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  for ($yy = $Ry; $yy -lt $yEnd; $yy += $StepY) {
    $syy = if ($top) { $yy } else { $shh - 1 - $yy }
    for ($xx = $Rx; $xx -lt $xEnd; $xx += $StepX) {
      $o = $off + (($syy * $sw) + $xx) * $d
      $k = ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
      if ($set.ContainsKey($k)) { $set[$k] = $set[$k] + 1 } else { $set[$k] = 1 }
    }
  }
  '  total distinct: {0}' -f $set.Count
  $pairs = @()
  foreach ($kv in $set.GetEnumerator()) { $pairs += [pscustomobject]@{ RGB=$kv.Key; N=$kv.Value } }
  $tot = ($pairs | Measure-Object -Property N -Sum).Sum
  foreach ($pp in ($pairs | Sort-Object N -Descending | Select-Object -First 12)) {
    '    #{0:X6}  {1,6} px  {2,5:P1}' -f $pp.RGB, $pp.N, ($pp.N/$tot)
  }
}
