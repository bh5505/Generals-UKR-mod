# AD-chancheck.ps1 -- is ZelenskyPortrait_192.tga a channel-swapped copy of the emblem?
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$a = ReadTga (Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ZelenskyPortrait_192.tga')
$b = ReadTga (Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga')

function Px([int]$v) { return @((($v -shr 16) -band 0xFF), (($v -shr 8) -band 0xFF), ($v -band 0xFF)) }

# sample the 192 at its disc centre and a ring point
"192 tex, raw RGB samples:"
foreach ($pt in @(@(96, 96), @(96, 40), @(96, 150), @(50, 96), @(10, 10))) {
  $v = $a.Px[$pt[1] * $a.W + $pt[0]]
  $c = Px $v
  "   ({0},{1}) = R{2} G{3} B{4}" -f $pt[0], $pt[1], $c[0], $c[1], $c[2]
}

"cb_logo raw RGB samples (known-correct gold #FFD700 and navy #0057B7):"
foreach ($pt in @(@(70, 54), @(70, 30), @(70, 80), @(30, 54))) {
  $v = $b.Px[$pt[1] * $b.W + $pt[0]]
  $c = Px $v
  "   ({0},{1}) = R{2} G{3} B{4}" -f $pt[0], $pt[1], $c[0], $c[1], $c[2]
}

# Test the hypothesis: does swapping R<->B in the 192 reproduce gold/navy?
$goldHits = 0; $navyHits = 0; $goldAfter = 0; $navyAfter = 0
for ($y = 0; $y -lt 192; $y++) {
  for ($x = 0; $x -lt 192; $x++) {
    $c = Px $a.Px[$y * 192 + $x]
    $r = $c[0]; $g = $c[1]; $bl = $c[2]
    if (($r -gt 150) -and ($g -gt 115) -and ($bl -lt 110) -and ($r -gt ($bl + 70))) { $goldHits++ }
    if (($bl -gt 70) -and ($bl -gt ($r + 25))) { $navyHits++ }
    # after swap
    $r2 = $bl; $bl2 = $r
    if (($r2 -gt 150) -and ($g -gt 115) -and ($bl2 -lt 110) -and ($r2 -gt ($bl2 + 70))) { $goldAfter++ }
    if (($bl2 -gt 70) -and ($bl2 -gt ($r2 + 25))) { $navyAfter++ }
  }
}
"as-is : gold=$goldHits  navy=$navyHits"
"swapped: gold=$goldAfter  navy=$navyAfter"
if ($goldAfter -gt ($goldHits * 5)) { "CONCLUSION: yes, R<->B swapped. The 192 files are channel-corrupt." }
else { "CONCLUSION: not a simple R<->B swap." }
