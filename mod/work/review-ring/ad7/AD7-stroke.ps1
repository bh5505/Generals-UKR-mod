# AD7-stroke.ps1 -- the discriminator the duplicate gate cannot compute:
#   mean ink run length. A stick figure and a garbage shape are THIN. A render is a MASS.
# Also reports interior ink (frame excluded), because a decorative placeholder frame
# inflates border-ink and made three empty cells look "full".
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
            Px = (ReadTga $path).Px
            W  = [int]$bts[12] + ([int]$bts[13] -shl 8)
            H  = [int]$bts[14] + ([int]$bts[15] -shl 8)
            Top = [bool]($bts[17] -band 0x20)
        }
    }
    $im = $cache[$blk.Tex]
    $x0 = $blk.L; $y0 = $blk.T; $x1 = $blk.R; $y1 = $blk.B
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $im.W; $y1 = $im.H }
    $cw = $x1 - $x0; $ch = $y1 - $y0
    if ($cw -le 0 -or $ch -le 0) { continue }
    if ($cw -lt 40 -and $ch -lt 40) { continue }   # skip UI chrome / medals

    # modal colour over the whole cell = backdrop
    $bgCount = @{}
    $lum2 = New-Object 'double[]' ($cw * $ch)
    $key2 = New-Object 'int[]' ($cw * $ch)
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($im.Top) { $y0 + $yy } else { $im.H - 1 - ($y0 + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $im.Px[$sy * $im.W + ($x0 + $xx)]
            $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
            $k = ((($pr -shl 16) -bor ($pg -shl 8)) -bor $pb)
            $key2[$yy * $cw + $xx] = $k
            $lum2[$yy * $cw + $xx] = 0.299 * $pr + 0.587 * $pg + 0.114 * $pb
            if ($bgCount.ContainsKey($k)) { $bgCount[$k]++ } else { $bgCount[$k] = 1 }
        }
    }
    $bgKey = ($bgCount.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    $bgR = ($bgKey -shr 16) -band 0xFF; $bgG = ($bgKey -shr 8) -band 0xFF; $bgB = $bgKey -band 0xFF

    # ink mask
    $mask = New-Object 'bool[]' ($cw * $ch)
    $inkTotal = 0
    for ($i = 0; $i -lt ($cw * $ch); $i++) {
        $k = $key2[$i]
        $pr = ($k -shr 16) -band 0xFF; $pg = ($k -shr 8) -band 0xFF; $pb = $k -band 0xFF
        $d = [Math]::Abs($pr - $bgR) + [Math]::Abs($pg - $bgG) + [Math]::Abs($pb - $bgB)
        if ($d -gt 34) { $mask[$i] = $true; $inkTotal++ }
    }

    # mean horizontal run length of ink
    $runs = 0; $runLen = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $curRun = 0
        for ($xx = 0; $xx -lt $cw; $xx++) {
            if ($mask[$yy * $cw + $xx]) { $curRun++ }
            elseif ($curRun -gt 0) { $runs++; $runLen += $curRun; $curRun = 0 }
        }
        if ($curRun -gt 0) { $runs++; $runLen += $curRun }
    }
    $meanRun = if ($runs -gt 0) { [Math]::Round($runLen / [double]$runs, 2) } else { 0 }

    # interior ink: exclude a 6px border, where placeholder frames live
    $inset = 6
    $inN = 0; $inInk = 0
    for ($yy = $inset; $yy -lt ($ch - $inset); $yy++) {
        for ($xx = $inset; $xx -lt ($cw - $inset); $xx++) {
            $inN++
            if ($mask[$yy * $cw + $xx]) { $inInk++ }
        }
    }
    $interior = if ($inN -gt 0) { [Math]::Round(100.0 * $inInk / $inN, 2) } else { 0 }

    # centre-of-mass offset from frame centre, in % of half-width
    $sx = 0.0; $sy2 = 0.0
    for ($yy = 0; $yy -lt $ch; $yy++) { for ($xx = 0; $xx -lt $cw; $xx++) { if ($mask[$yy * $cw + $xx]) { $sx += $xx; $sy2 += $yy } } }
    $cx = if ($inkTotal -gt 0) { $sx / $inkTotal } else { 0 }
    $cy = if ($inkTotal -gt 0) { $sy2 / $inkTotal } else { 0 }
    $offX = [Math]::Round(100.0 * ($cx - ($cw - 1) / 2.0) / ($cw / 2.0), 1)
    $offY = [Math]::Round(100.0 * ($cy - ($ch - 1) / 2.0) / ($ch / 2.0), 1)

    $out += [pscustomobject]@{
        Name = $blk.Name; Tex = $blk.Tex; CW = $cw; CH = $ch
        InkPct = [Math]::Round(100.0 * $inkTotal / ($cw * $ch), 2)
        InteriorPct = $interior
        MeanRunPx = $meanRun
        OffX = $offX; OffY = $offY
    }
}
$out | Export-Csv $OutCsv -NoTypeInformation -Encoding UTF8
"wrote $($out.Count) cells -> $OutCsv" | Out-Host

''
'=== THIN-INK RANKING: the stick-figure / garbage-shape detector ==='
'  meanRun <= 3.0 px  => the "picture" is a line drawing, not a mass  (stick figure)'
'  interior <= 12%    => the cell is a FRAME WITH NOTHING IN IT (placeholder)'
'{0,-34} {1,7} {2,9} {3,10} {4,7} {5,7}' -f 'cell', 'inner%', 'meanRun', 'ink%', 'offX', 'offY'
$sorted = $out | Sort-Object MeanRunPx
foreach ($x in $sorted) {
    $flag = ''
    if ($x.MeanRunPx -le 3.0 -and $x.Name -notmatch '^Ukr?(CB|Rank)') { $flag += ' THIN' }
    if ($x.InteriorPct -le 12) { $flag += ' EMPTY-FRAME' }
    '{0,-34} {1,7} {2,9} {3,10} {4,7} {5,7}{6}' -f $x.Name, $x.InteriorPct, $x.MeanRunPx, $x.InkPct, $x.OffX, $x.OffY, $flag
}
