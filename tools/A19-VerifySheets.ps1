# A19-VerifySheets.ps1 - numeric verification of the packed TGA sheets.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\DdsOps.ps1')
foreach ($f in @('ukr_cap_cameos.tga', 'ukr_cap_portraits_a.tga')) {
  $r = ReadTga (Join-Path $w ('mod\work\capture\out\' + $f))
  Write-Host ('== {0}: {1}x{2}, px array {3}' -f $f, $r.W, $r.H, $r.Px.Count)
  $cells = @(@(1,1), @(63,1), @(125,1), @(187,1), @(249,1), @(1,51))
  foreach ($c in $cells) {
    $x0 = $c[0]; $y0 = $c[1]
    if ($x0 + 60 -gt $r.W) { continue }
    $lum = 0.0; $op = 0; $n = 0
    for ($y = $y0; $y -lt $y0 + 48; $y += 2) {
      for ($x = $x0; $x -lt $x0 + 60; $x += 2) {
        $p = $r.Px[$y * 512 + $x]
        $a = ($p -shr 24) -band 0xFF
        if ($a -eq 255) { $op++ }
        $lum += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
        $n++
      }
    }
    Write-Host ('  cell ({0},{1}): lum={2:N1} opaque={3}%' -f $x0, $y0, ($lum / $n), [int](100 * $op / $n))
  }
}
