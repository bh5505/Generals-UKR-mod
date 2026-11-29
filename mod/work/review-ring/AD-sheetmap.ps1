# AD-sheetmap.ps1 -- dump a UI sheet as ASCII to see the cell grid layout and spot broken cells
param([string]$Tga, [string]$Tag)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
$img = ReadTga $Tga
$w = $img.W; $h = $img.H; $px = $img.Px
"$Tag  ${w}x${h}"

function Ch([int]$v) {
  $a = ($v -shr 24) -band 0xFF
  if ($a -lt 8) { return ' ' }
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  $lum = ($r * 3 + $g * 6 + $b) / 10
  if ($lum -gt 150) { return '#' }
  if ($lum -gt 90) { return '+' }
  if ($lum -gt 45) { return '.' }
  return ','
}
# 4px per char horizontally, 4px per row
$step = 4
$hdr = '     '
for ($x = 0; $x -lt $w; $x += ($step * 10)) { $hdr += ('|' + (' ' * 9)) }
$hdr
for ($y = 0; $y -lt $h; $y += $step) {
  $line = ("{0,-5}" -f $y)
  for ($x = 0; $x -lt $w; $x += $step) { $line += (Ch $px[$y * $w + $x]) }
  $line
}
