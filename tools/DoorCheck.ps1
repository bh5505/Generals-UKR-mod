. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$r = ReadTga 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_utdoor.tga'
$rows = @()
for ($y = 0; $y -lt $r.H; $y++) {
  $c = 0
  for ($x = 0; $x -lt $r.W; $x += 4) {
    $v = $r.Px[$y * $r.W + $x]
    $rr = ($v -shr 16) -band 0xFF
    $bb = $v -band 0xFF
    if (($rr - $bb) -ge 40) { $c++ }
  }
  if ($c -gt 2) { $rows += $y }
}
"yellow rows: first={0} last={1} count={2} (expect ~40..87)" -f $rows[0], $rows[-1], $rows.Count
$mid = $r.Px[64 * $r.W + 64]
"center(64,64)=0x{0:X8} (expect yellow band)" -f $mid
$top = $r.Px[2 * $r.W + 64]
"row2(64,2)=0x{0:X8} (expect steel gray)" -f $top
