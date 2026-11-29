# AD-probe5.ps1 -- ASCII hue map of ukr_cb_logo.tga (definitive shape read, no image into context)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$cb = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
$img = ReadTga $cb
$w = $img.W; $h = $img.H; $px = $img.Px

# legend: '#'=gold/bright  'o'=blue  '+'=mid/other  '.'=dark bg  ' '=very dark
function Ch([int]$v) {
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  $lum = ($r * 3 + $g * 6 + $b) / 10
  if (($r -gt 150) -and ($g -gt 110) -and ($b -lt 110) -and ($r -gt ($b + 70))) { return '#' }
  if (($b -gt 90) -and ($b -gt ($r + 40))) { return 'o' }
  if ($lum -gt 70) { return '+' }
  if ($lum -gt 30) { return '.' }
  return ' '
}

"ASCII map ukr_cb_logo.tga  ${w}x${h}   step 2x2   legend #=gold o=blue +=mid .=dark ' '=black"
$hdr = '    '
for ($x = 0; $x -lt $w; $x += 2) { $hdr += [string]([int]($x / 10) % 10) }
$hdr
$hdr2 = '    '
for ($x = 0; $x -lt $w; $x += 2) { $hdr2 += [string]($x % 10) }
$hdr2
for ($y = 0; $y -lt $h; $y += 2) {
  $line = ("{0,-4}" -f $y)
  for ($x = 0; $x -lt $w; $x += 2) { $line += (Ch $px[$y * $w + $x]) }
  if ($line.Trim().Length -gt 0) { $line }
}
