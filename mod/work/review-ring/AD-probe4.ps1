# AD-probe4.ps1 -- horizontal/vertical profile through roundel centre + emblem crop plan
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$cb = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
$img = ReadTga $cb
$w = $img.W; $px = $img.Px

function Desc([int]$v) {
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  return ("{0},{1},{2}" -f $r, $g, $b)
}

"Horizontal profile at y=54 (through centre), x=14..126 step 4:"
$line = ''
for ($x = 14; $x -le 126; $x += 4) { $line += $x.ToString() + '=' + (Desc $px[54 * $w + $x]) + '  ' }
$line

""
"Vertical profile at x=70 (through centre), y=10..100 step 3:"
$line = ''
for ($y = 10; $y -le 100; $y += 3) { $line += $y.ToString() + '=' + (Desc $px[$y * $w + 70]) + '  ' }
$line

""
# Is the wide extent at y=54 (x22..118) background-ish at the edges, or real art?
"edge probe y=54: x18..26 then x114..122"
$line = ''
for ($x = 18; $x -le 26; $x++) { $line += $x.ToString() + '=' + (Desc $px[54 * $w + $x]) + ' ' }
$line
$line = ''
for ($x = 114; $x -le 122; $x++) { $line += $x.ToString() + '=' + (Desc $px[54 * $w + $x]) + ' ' }
$line

""
"top probe x=70: y12..22 and bottom y88..98"
$line = ''
for ($y = 12; $y -le 22; $y++) { $line += $y.ToString() + '=' + (Desc $px[$y * $w + 70]) + ' ' }
$line
$line = ''
for ($y = 88; $y -le 98; $y++) { $line += $y.ToString() + '=' + (Desc $px[$y * $w + 70]) + ' ' }
$line
