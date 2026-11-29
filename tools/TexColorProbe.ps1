# TexColorProbe.ps1 - report average RGB by vertical band, to detect a flag-gradient fill.
param([Parameter(Mandatory=$true)][string]$Path)
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
if ($Path -like '*.tga') { $r = ReadTga $Path; $w = $r.W; $h = $r.H; $px = $r.Px }
else { $r = ReadDds $Path; $w = $r.W; $h = $r.H; $px = $r.Levels[0] }
"file: " + (Split-Path $Path -Leaf) + "  ${w}x${h}"
foreach ($frac in @(0.1, 0.25, 0.5, 0.75, 0.9)) {
  $y = [int]($h * $frac)
  $rs = 0; $gs = 0; $bs = 0
  for ($x = 0; $x -lt $w; $x++) {
    $p = $px[$y * $w + $x]
    $rs += ($p -shr 16) -band 0xFF
    $gs += ($p -shr 8) -band 0xFF
    $bs += $p -band 0xFF
  }
  $rr = [int]($rs / $w); $gg = [int]($gs / $w); $bb = [int]($bs / $w)
  $tag = ''
  if ($bb -gt ($rr + 40) -and $bb -gt ($gg + 30)) { $tag = '  <-- BLUE' }
  if ($rr -gt 180 -and $gg -gt 140 -and $bb -lt 90) { $tag = '  <-- YELLOW' }
  '  v={0:N2} row {1,3}: rgb({2,3},{3,3},{4,3}){5}' -f $frac, $y, $rr, $gg, $bb, $tag
}
