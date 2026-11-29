# AD7-frame.ps1 -- per-cell framing census on the button surfaces.
# THE DEFECT CLASS THE DUPLICATE GATE CANNOT SEE: a cell that is distinct, non-blank, and still
# unreadable, because the subject occupies a quarter of the frame and sits in a corner.
# Metrics: subject bbox as % of the cell, ink touching the cell border (= clipped), centre offset.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$OutCsv)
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
        $bts = [System.IO.File]::ReadAllBytes($path)
        $cache[$blk.Tex] = @{
            Px  = (ReadTga $path).Px
            W   = [int]$bts[12] + ([int]$bts[13] -shl 8)
            H   = [int]$bts[14] + ([int]$bts[15] -shl 8)
            Top = [bool]($bts[17] -band 0x20)
        }
    }
    $im = $cache[$blk.Tex]
    $x0 = $blk.L; $y0 = $blk.T; $x1 = $blk.R; $y1 = $blk.B
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $im.W; $y1 = $im.H }
    $cw = $x1 - $x0; $ch = $y1 - $y0
    if ($cw -lt 40 -or $ch -lt 36) { continue }

    $keys = New-Object 'int[]' ($cw * $ch)
    $bgC = @{}
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $y0 + $yy } else { $im.H - 1 - ($y0 + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $im.Px[$sy * $im.W + ($x0 + $xx)]
            $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
            $k = ((($pr -shl 16) -bor ($pg -shl 8)) -bor $pb)
            $keys[$yy * $cw + $xx] = $k
            if ($bgC.ContainsKey($k)) { $bgC[$k]++ } else { $bgC[$k] = 1 }
        }
    }
    $bgKey = ($bgC.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    $bgR = ($bgKey -shr 16) -band 0xFF; $bgG = ($bgKey -shr 8) -band 0xFF; $bgB = $bgKey -band 0xFF

    $minX = $cw; $maxX = -1; $minY = $ch; $maxY = -1
    $ink = 0
    $borderInk = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $k = $keys[$yy * $cw + $xx]
            $pr = ($k -shr 16) -band 0xFF; $pg = ($k -shr 8) -band 0xFF; $pb = $k -band 0xFF
            $d = [Math]::Abs($pr - $bgR) + [Math]::Abs($pg - $bgG) + [Math]::Abs($pb - $bgB)
            if ($d -le 34) { continue }
            $ink++
            if ($xx -lt $minX) { $minX = $xx }
            if ($xx -gt $maxX) { $maxX = $xx }
            if ($yy -lt $minY) { $minY = $yy }
            if ($yy -gt $maxY) { $maxY = $yy }
            if ($xx -le 1 -or $xx -ge ($cw - 2) -or $yy -le 1 -or $yy -ge ($ch - 2)) { $borderInk++ }
        }
    }
    if ($maxX -lt 0) {
        $out += [pscustomobject]@{ Name = $blk.Name; Tex = $blk.Tex; CW = $cw; CH = $ch; SubjPct = 0; BorderPct = 0; FillPct = 0; OffX = 0; OffY = 0 }
        continue
    }
    $bw = $maxX - $minX + 1; $bh = $maxY - $minY + 1
    $cx = ($minX + $maxX) / 2.0; $cy = ($minY + $maxY) / 2.0
    $out += [pscustomobject]@{
        Name      = $blk.Name
        Tex       = $blk.Tex
        CW        = $cw
        CH        = $ch
        SubjPct   = [Math]::Round(100.0 * $bw * $bh / ($cw * $ch), 1)
        FillPct   = [Math]::Round(100.0 * $ink / ($bw * $bh), 1)
        BorderPct = [Math]::Round(100.0 * $borderInk / [Math]::Max(1, $ink), 1)
        OffX      = [Math]::Round(100.0 * ($cx - ($cw - 1) / 2.0) / ($cw / 2.0), 1)
        OffY      = [Math]::Round(100.0 * ($cy - ($ch - 1) / 2.0) / ($ch / 2.0), 1)
    }
}
$out | Export-Csv $OutCsv -NoTypeInformation -Encoding UTF8
"wrote $($out.Count) cells -> $OutCsv" | Out-Host

''
'=== 60x48 BUTTON CELLS: subject occupies what fraction of the frame? ==='
'  SubjPct = subject bounding box as % of the cell.  A well-framed icon: 45-80%.'
'  Under 20% = the subject is a small object lost in a field ("stick figure in a box").'
'  BorderPct = share of ink touching the cell edge: >8% means the cell is CLIPPED.'
'{0,-32} {1,8} {2,8} {3,8} {4,7} {5,7}' -f 'cell', 'subj%', 'fill%', 'border%', 'offX', 'offY'
foreach ($x in ($out | Where-Object { $_.CW -eq 60 } | Sort-Object SubjPct)) {
    $flag = ''
    if ($x.SubjPct -lt 20) { $flag += ' TINY' }
    if ($x.BorderPct -gt 8) { $flag += ' CLIPPED' }
    if ([Math]::Abs($x.OffX) -gt 30 -or [Math]::Abs($x.OffY) -gt 30) { $flag += ' OFFCENTRE' }
    '{0,-32} {1,8} {2,8} {3,8} {4,7} {5,7}{6}' -f $x.Name, $x.SubjPct, $x.FillPct, $x.BorderPct, $x.OffX, $x.OffY, $flag
}
''
'=== 120x96 PORTRAIT CELLS ==='
foreach ($x in ($out | Where-Object { $_.CW -eq 120 } | Sort-Object SubjPct)) {
    $flag = ''
    if ($x.SubjPct -lt 25) { $flag += ' TINY' }
    if ($x.BorderPct -gt 8) { $flag += ' CLIPPED' }
    if ([Math]::Abs($x.OffX) -gt 30 -or [Math]::Abs($x.OffY) -gt 30) { $flag += ' OFFCENTRE' }
    '{0,-32} {1,8} {2,8} {3,8} {4,7} {5,7}{6}' -f $x.Name, $x.SubjPct, $x.FillPct, $x.BorderPct, $x.OffX, $x.OffY, $flag
}
