# AD7-badge-dbg.ps1 -- print actual RGB rows of a candidate badge.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$File = 'badge-B.tga')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$p = Join-Path $Root ("mod\work\review-ring\ad7\out\" + $File)
$bts = [System.IO.File]::ReadAllBytes($p)
$w = [int]$bts[12] + ([int]$bts[13] -shl 8)
$h = [int]$bts[14] + ([int]$bts[15] -shl 8)
"$File  ${w}x$h  bpp $($bts[16])  desc 0x$($bts[17].ToString('X2'))  bytes $($bts.Length)"
$im = ReadTga $p
for ($y = 0; $y -lt $h; $y++) {
    $line = ''
    for ($x = 0; $x -lt $w; $x++) {
        $v = $im.Px[$y * $w + $x]
        $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
        $line += ('({0},{1},{2}) ' -f $r, $g, $b)
    }
    'y{0,2}  {1}' -f $y, $line
}
