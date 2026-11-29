# AD7-ink.ps1 -- ink-coverage census. A stick figure has almost no ink; a real render fills the frame.
# This is the measurement that catches "stick figures" and "garbage shapes", which the
# duplicate gate is structurally blind to (two different bad pictures are not duplicates).
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv, [string]$OutCsv)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$blocks = @(); $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
        if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
        if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
        }
        if ($ln -match '^\s*End\s*$') { $blocks += $cur; $cur = $null }
    }
}

$cache = @{}
$out = @()
foreach ($blk in $blocks) {
    if ($blk.Tex -notmatch '\.tga$') { continue }
    if (-not $cache.ContainsKey($blk.Tex)) {
        $path = Join-Path $texDir $blk.Tex
        if (-not (Test-Path $path)) { continue }
        $bytes = [System.IO.File]::ReadAllBytes($path)
        $cache[$blk.Tex] = @{
            Px = (ReadTga $path).Px
            W  = [int]$bytes[12] + ([int]$bytes[13] -shl 8)
            H  = [int]$bytes[14] + ([int]$bytes[15] -shl 8)
            Top = [bool]($bytes[17] -band 0x20)
        }
    }
    $im = $cache[$blk.Tex]
    $left = $blk.L; $topY = $blk.T; $right = $blk.R; $bot = $blk.B
    if ($right -le 0 -and $bot -le 0) { $left = 0; $topY = 0; $right = $im.W; $bot = $im.H }
    $cw = $right - $left; $ch = $bot - $topY
    if ($cw -le 0 -or $ch -le 0) { continue }

    # background = the MODAL colour over the whole cell. (Sampling only the border is wrong:
    # a placeholder cell draws a decorative frame there, and the frame then reads as "content",
    # which is how three near-empty cells scored 95% ink on the first pass.)
    $bgCount = @{}
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $topY + $yy } else { $im.H - 1 - ($topY + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $im.Px[$sy * $im.W + ($left + $xx)]
            $k = (((($v -shr 16) -band 0xFF) -shl 16) -bor ((($v -shr 8) -band 0xFF) -shl 8)) -bor ($v -band 0xFF)
            if ($bgCount.ContainsKey($k)) { $bgCount[$k]++ } else { $bgCount[$k] = 1 }
        }
    }
    $bg = ($bgCount.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    $bgR = ($bg -shr 16) -band 0xFF; $bgG = ($bg -shr 8) -band 0xFF; $bgB = $bg -band 0xFF

    $ink = 0; $strong = 0; $n = $cw * $ch
    $minX = $cw; $maxX = -1; $minY = $ch; $maxY = -1
    $inkSum = 0.0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $topY + $yy } else { $im.H - 1 - ($topY + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $im.Px[$sy * $im.W + ($left + $xx)]
            $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
            $d = [Math]::Abs($pr - $bgR) + [Math]::Abs($pg - $bgG) + [Math]::Abs($pb - $bgB)
            if ($d -gt 30) {
                $ink++
                if ($d -gt 110) { $strong++ }
                if ($xx -lt $minX) { $minX = $xx }; if ($xx -gt $maxX) { $maxX = $xx }
                if ($yy -lt $minY) { $minY = $yy }; if ($yy -gt $maxY) { $maxY = $yy }
            }
        }
    }
    $bboxArea = 0
    if ($maxX -ge $minX -and $maxY -ge $minY) { $bboxArea = ($maxX - $minX + 1) * ($maxY - $minY + 1) }
    $fill = if ($bboxArea -gt 0) { 100.0 * $ink / $bboxArea } else { 0 }

    $out += [pscustomobject]@{
        Name = $blk.Name; Tex = $blk.Tex; CW = $cw; CH = $ch
        InkPct = [Math]::Round(100.0 * $ink / $n, 2)
        StrongPct = [Math]::Round(100.0 * $strong / $n, 2)
        BBoxW = if ($maxX -ge $minX) { $maxX - $minX + 1 } else { 0 }
        BBoxH = if ($maxY -ge $minY) { $maxY - $minY + 1 } else { 0 }
        BBoxFillPct = [Math]::Round($fill, 1)
    }
}
$out | Export-Csv $OutCsv -NoTypeInformation -Encoding UTF8
"wrote $($out.Count) cells -> $OutCsv" | Out-Host

$big = @($out | Where-Object { $_.CW -ge 100 })
''
'=== STICK-FIGURE TEST: 120x96 portrait surface, ranked by ink coverage ==='
'  a real render fills 25-70% of the frame with ink and its bbox fills 35%+'
'  a stick figure: ink < 8%, bbox fill < 25%'
'{0,-34} {1,6} {2,6} {3,6} {4,6} {5,9}' -f 'cell', 'ink%', 'strong%', 'bboxW', 'bboxH', 'bboxFill%'
foreach ($x in ($big | Sort-Object InkPct)) {
    '{0,-34} {1,6} {2,6} {3,6} {4,6} {5,9}' -f $x.Name, $x.InkPct, $x.StrongPct, $x.BBoxW, $x.BBoxH, $x.BBoxFillPct
}
