# AD7-retail-fp.ps1 -- does Check-CellFraming false-positive on the RETAIL tree? It must not.
# Evidence standard: a rule that fires on retail is wrong, not clever.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

# retail GLA cameo/portrait MappedImages + their sheets
$retailIni = Join-Path $Root 'mod\work\INIZH\Data\INI\MappedImages\TextureSize_512\SNUserInterface512.INI'
if (-not (Test-Path $retailIni)) {
    $cands = Get-ChildItem (Join-Path $Root 'mod\work\INIZH\Data\INI\MappedImages') -Recurse -Filter '*.INI' -ErrorAction SilentlyContinue
    'no SUUserInterface512.INI; candidates: {0}' -f ($cands.Count)
    $cands | Select-Object -First 20 | ForEach-Object { '   ' + $_.FullName }
    exit 0
}
"retail INI: $retailIni"

$texDir = Join-Path $Root 'mod\work\ui\base'
$blocks = @(); $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($retailIni)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
        if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
        if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
        }
        if ($ln -match '^\s*End\s*$') { $blocks += $cur; $cur = $null }
    }
}
'retail MappedImage blocks: {0}' -f $blocks.Count

function Measure-Cell([int[]]$px, [int]$cw, [int]$ch, [int]$inset = 6) {
    $bgC = @{}
    for ($i = 0; $i -lt ($cw * $ch); $i++) {
        $v = $px[$i]
        $k = (((($v -shr 16) -band 0xFF) -shl 16) -bor ((($v -shr 8) -band 0xFF) -shl 8)) -bor ($v -band 0xFF)
        if ($bgC.ContainsKey($k)) { $bgC[$k]++ } else { $bgC[$k] = 1 }
    }
    $bgKey = ($bgC.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    $bgR = ($bgKey -shr 16) -band 0xFF; $bgG = ($bgKey -shr 8) -band 0xFF; $bgB = $bgKey -band 0xFF
    $mask = New-Object 'bool[]' ($cw * $ch)
    $ink = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $px[$yy * $cw + $xx]
            $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
            $d = [Math]::Abs($r - $bgR) + [Math]::Abs($g - $bgG) + [Math]::Abs($b - $bgB)
            if ($d -gt 34) { $mask[$yy * $cw + $xx] = $true; $ink++ }
        }
    }
    $opaque2 = 0
    for ($i3 = 0; $i3 -lt ($cw * $ch); $i3++) { if (((($px[$i3] -shr 24)) -band 0xFF) -ge 8) { $opaque2++ } }
    $opq = 100.0 * $opaque2 / ($cw * $ch)
    if ($ink -eq 0) { return @{ MeanRun = 0; InteriorPct = 0; BboxPct = 0; Ink = 0; OpaquePct = $opq } }
    $runs = 0; $runLen = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $cur2 = 0
        for ($xx = 0; $xx -lt $cw; $xx++) {
            if ($mask[$yy * $cw + $xx]) { $cur2++ } elseif ($cur2 -gt 0) { $runs++; $runLen += $cur2; $cur2 = 0 }
        }
        if ($cur2 -gt 0) { $runs++; $runLen += $cur2 }
    }
    $meanRun = if ($runs -gt 0) { $runLen / [double]$runs } else { 0 }
    $inN = 0; $inInk = 0
    for ($yy = $inset; $yy -lt ($ch - $inset); $yy++) {
        for ($xx = $inset; $xx -lt ($cw - $inset); $xx++) { $inN++; if ($mask[$yy * $cw + $xx]) { $inInk++ } }
    }
    $interior = if ($inN -gt 0) { 100.0 * $inInk / $inN } else { 0 }
    $minX = $cw; $maxX = -1; $minY = $ch; $maxY = -1
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            if ($mask[$yy * $cw + $xx]) {
                if ($xx -lt $minX) { $minX = $xx }; if ($xx -gt $maxX) { $maxX = $xx }
                if ($yy -lt $minY) { $minY = $yy }; if ($yy -gt $maxY) { $maxY = $yy }
            }
        }
    }
    $bbox = if ($maxX -ge $minX) { 100.0 * ($maxX - $minX + 1) * ($maxY - $minY + 1) / ($cw * $ch) } else { 0 }
    return @{ MeanRun = $meanRun; InteriorPct = $interior; BboxPct = $bbox; Ink = $ink; OpaquePct = $opq }
}

$cache = @{}
$scored = 0; $fired = 0; $firedList = @()
foreach ($blk in $blocks) {
    if ($blk.Tex -notmatch '\.tga$') { continue }
    if (-not $cache.ContainsKey($blk.Tex)) {
        $p = Join-Path $texDir $blk.Tex
        if (-not (Test-Path $p)) { $cache[$blk.Tex] = $null }
        else {
            $bts = [System.IO.File]::ReadAllBytes($p)
            $cache[$blk.Tex] = @{ Px = (ReadTga $p).Px; W = [int]$bts[12] + ([int]$bts[13] -shl 8); H = [int]$bts[14] + ([int]$bts[15] -shl 8); Top = [bool]($bts[17] -band 0x20) }
        }
    }
    $im = $cache[$blk.Tex]
    if ($null -eq $im) { continue }
    $x0 = $blk.L; $y0 = $blk.T; $x1 = $blk.R; $y1 = $blk.B
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $im.W; $y1 = $im.H }
    $cw = $x1 - $x0; $ch = $y1 - $y0
    if ($cw -lt 40 -or $ch -lt 36) { continue }
    $cell = New-Object 'int[]' ($cw * $ch)
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $y0 + $yy } else { $im.H - 1 - ($y0 + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) { $cell[$yy * $cw + $xx] = $im.Px[$sy * $im.W + ($x0 + $xx)] }
    }
    $m = Measure-Cell $cell $cw $ch
    $scored++
    $why = @()
    if ($m.Ink -gt 0) {
        if ($cw -le 60 -and $m.BboxPct -lt 20) { $why += ('MICRO {0:N1}%' -f $m.BboxPct) }
    }
    if ($why.Count -gt 0) { $fired++; $firedList += ('{0,-34} {1,5}x{2,-4} {3}' -f $blk.Name, $cw, $ch, ($why -join ' + ')) }
}
''
'retail cells scored: {0}   rule FIRED on: {1}  ({2:P1})' -f $scored, $fired, ($fired / [double][Math]::Max(1, $scored))
if ($fired -gt 0) {
    '--- retail cells the rule would flag (each one is a candidate false positive) ---'
    $firedList | ForEach-Object { '   ' + $_ }
}


