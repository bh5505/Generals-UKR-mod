# AD7-palette.ps1 -- exact colour histogram of a small texture. No image reading.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Tex, [int]$Top = 14)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$path = Join-Path (Join-Path $Root 'mod\uk\Art\Textures') $Tex
$bts = [System.IO.File]::ReadAllBytes($path)
$w = [int]$bts[12] + ([int]$bts[13] -shl 8); $h = [int]$bts[14] + ([int]$bts[15] -shl 8)
$t = ReadTga $path
$hist = @{}
foreach ($v in $t.Px) {
    $a = ($v -shr 24) -band 0xFF
    if ($a -lt 8) { continue }
    $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bl = $v -band 0xFF
    $k = ((($r -shl 16) -bor ($g -shl 8)) -bor $bl)
    if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
}
$tot = 0
foreach ($k in $hist.Keys) { $tot += $hist[$k] }
"$Tex  ${w}x$h   $($hist.Count) colours, $tot opaque px"
'{0,-10} {1,8} {2,7}  {3}' -f 'hex', 'px', 'pct', 'rgb'
$i = 0
foreach ($e in ($hist.GetEnumerator() | Sort-Object Value -Descending)) {
    if ($i -ge $Top) { break }
    $k = $e.Key
    $r = ($k -shr 16) -band 0xFF; $g = ($k -shr 8) -band 0xFF; $bl = $k -band 0xFF
    $hex = '#{0:X6}' -f $k
    '{0} {1,8} {2,7:P2}  ({3},{4},{5})' -f $hex, $e.Value, ($e.Value / [double]$tot), $r, $g, $bl
    $i++
}
''
'--- is it blue-dominant, yellow-dominant, or olive? ---'
$blueN = 0; $yelN = 0; $oliveN = 0; $other = 0
foreach ($e in $hist.GetEnumerator()) {
    $k = $e.Key
    $r = ($k -shr 16) -band 0xFF; $g = ($k -shr 8) -band 0xFF; $bl = $k -band 0xFF
    $c = $e.Value
    if ($bl -gt ($r + 12) -and $bl -gt ($g + 8)) { $blueN += $c; continue }
    if ($r -gt ($bl + 40) -and $g -gt ($bl + 25)) { $yelN += $c; continue }
    if ([Math]::Abs($r - $g) -lt 26 -and $bl -lt ($g - 14) -and $r -gt 40) { $oliveN += $c; continue }
    $other += $c
}
'blue   {0,6:P2}' -f ($blueN / [double]$tot)
'yellow {0,6:P2}' -f ($yelN / [double]$tot)
'olive  {0,6:P2}' -f ($oliveN / [double]$tot)
'other  {0,6:P2}' -f ($other / [double]$tot)
