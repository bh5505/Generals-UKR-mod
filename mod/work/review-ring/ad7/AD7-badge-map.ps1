# AD7-badge-map.ps1 -- colour-classified ASCII map of the lobby badge. Distinguishes
# "dark olive blob" from "Soviet star" -- different severities.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Tex = 'ukr_ui_gameinfo.tga')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$path = Join-Path (Join-Path $Root 'mod\uk\Art\Textures') $Tex
$bts = [System.IO.File]::ReadAllBytes($path)
$imgW = [int]$bts[12] + ([int]$bts[13] -shl 8)
$imgH = [int]$bts[14] + ([int]$bts[15] -shl 8)
$im = ReadTga $path
$isTop = [bool]($bts[17] -band 0x20)
"$Tex ${imgW}x$imgH   origin " + $(if ($isTop) { 'TOP-DOWN' } else { 'bottom-up' })
'legend:  B=blue  Y=yellow  O=olive  K=dark(grey-sat)  +=light grey  .=mid grey  #=white  space=transparent'
for ($y = 0; $y -lt $imgH; $y++) {
    $line = ''
    for ($x = 0; $x -lt $imgW; $x++) {
        $sy = if ($isTop) { $y } else { $imgH - 1 - $y }
        $v = $im.Px[$sy * $imgW + $x]
        $a = ($v -shr 24) -band 0xFF
        if ($a -lt 8) { $line += ' '; continue }
        $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
        $lum = 0.299 * $r + 0.587 * $g + 0.114 * $b
        $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
        $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
        if ($sat -lt 0.20) {
            if ($lum -gt 175) { $line += '#' } elseif ($lum -gt 110) { $line += '+' } elseif ($lum -gt 55) { $line += '.' } else { $line += 'K' }
            continue
        }
        if ($b -gt ($r + 12) -and $b -gt ($g + 8)) { $line += 'B'; continue }
        if ($r -gt ($b + 40) -and $g -gt ($b + 25)) {
            if ($b -lt 90) { $line += 'Y' } else { $line += 'O' }
            continue
        }
        $line += 'O'
    }
    $line
}
''
'--- row-by-row mean RGB ---'
for ($y = 0; $y -lt $imgH; $y++) {
    $sr = 0.0; $sg = 0.0; $sb = 0.0; $n = 0
    for ($x = 0; $x -lt $imgW; $x++) {
        $sy = if ($isTop) { $y } else { $imgH - 1 - $y }
        $v = $im.Px[$sy * $imgW + $x]
        if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
        $sr += ($v -shr 16) -band 0xFF; $sg += ($v -shr 8) -band 0xFF; $sb += $v -band 0xFF; $n++
    }
    if ($n -gt 0) { 'y{0,3}  ({1,5:N0},{2,5:N0},{3,5:N0})' -f $y, ($sr / $n), ($sg / $n), ($sb / $n) }
}
