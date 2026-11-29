# Check-CellFraming.ps1 -- REVIEW RANKER, not a gate. Always exits 0.
#
# WHAT THIS ANSWERS. Check-DuplicateCameos catches two cells that are IDENTICAL.
# Check-PlaceholderArt catches a cell that is FLAT (<=6 colours, or >=88% one dominant fill).
# Neither can see the class the user actually complained about -- "boxy 2 shape nonsense",
# "garbage shapes", "stick figures" -- because those cells are DISTINCT (duplicate gate silent)
# and have 149-1300 colours (placeholder gate silent) and are still unreadable.
#
# WHY IT IS NOT A GATE. Every aggregate I could build fires on retail art that is correct.
# I tried four rules and measured each against the retail tree. All four fail the evidence bar
# ("no false positives on the retail tree; if a rule fires on retail, the rule is wrong"):
#
#   rule    our witness (should flag)        retail counter-example (must NOT flag)   verdict
#   ------  -------------------------------  ----------------------------------------  -------------
#   THIN    UkrSUJermanKell1  stroke 2.88px  SUScudStorm    stroke 2.76px  ink 10.3%   identical
#           ink 14.4%                        (rocket on a gantry: thin legs are correct)
#   EMPTY   UkrSSGLAAmbush    ringShare 61%  SSConvoy_L     ringShare 47%  core 4.4%   overlaps
#           core 10.1%                       (sparse but a real vehicle convoy)
#   MICRO   UkrSSRepair       bbox 13.2%     SNMig          bbox  9.5%               overlaps
#                                             (a jet in side profile: wide + short)
#   opacity SSOLGattling etc. are UNDRAWN    (this one is real, but it is already covered by
#           empty slots, not defects          TexAlphaAudit / DESIGN-LAW L5, not by framing)
#
# Conclusion, and it belongs in the report: **no single aggregate can decide "unreadable"**.
# A drawing that is thin, sparse, or small is sometimes right (a gantry, a convoy, a jet) and
# sometimes wrong (a stick figure, an empty plate, a wrench in a corner). The difference is
# semantic, not statistical. So this tool RANKS cells for a human to look at, in exposure order,
# and never pretends to be a pass/fail gate.
#
# -SelfTest still proves the measurements are correct (it asserts the numbers, not a verdict).
param(
    [switch]$SelfTest,
    [string]$Root = 'C:\Users\libby\Default Project',
    [int]$ThinRun = 300,        # mean horizontal ink run, hundredths of a px (<= 3.00 px = thin)
    [int]$EmptyInterior = 12,   # interior ink %, after excluding a 6px border ring
    [int]$MicroBbox = 20        # subject bbox as % of a 60x48 cell
)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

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
    $ink = 0; $ringInk = 0
    $minX = $cw; $maxX = -1; $minY = $ch; $maxY = -1
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $px[$yy * $cw + $xx]
            $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
            $d = [Math]::Abs($r - $bgR) + [Math]::Abs($g - $bgG) + [Math]::Abs($b - $bgB)
            if ($d -le 34) { continue }
            $mask[$yy * $cw + $xx] = $true
            $ink++
            if ($xx -lt $inset -or $xx -ge ($cw - $inset) -or $yy -lt $inset -or $yy -ge ($ch - $inset)) { $ringInk++ }
            if ($xx -lt $minX) { $minX = $xx }
            if ($xx -gt $maxX) { $maxX = $xx }
            if ($yy -lt $minY) { $minY = $yy }
            if ($yy -gt $maxY) { $maxY = $yy }
        }
    }
    $opaque = 0
    for ($i = 0; $i -lt ($cw * $ch); $i++) { if (((($px[$i] -shr 24)) -band 0xFF) -ge 8) { $opaque++ } }
    $opqPct = 100.0 * $opaque / ($cw * $ch)
    if ($ink -eq 0) {
        $f0 = if ($opqPct -lt 20) { @('UNDRAWN-SLOT') } else { @() }
        return @{ Ink = 0; InkPct = 0; MeanRun = 0; InteriorPct = 0; BboxPct = 0; RingShare = 0; OpaquePct = $opqPct; Flags = $f0 }
    }
    $runs = 0; $runLen = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $cur = 0
        for ($xx = 0; $xx -lt $cw; $xx++) {
            if ($mask[$yy * $cw + $xx]) { $cur++ }
            elseif ($cur -gt 0) { $runs++; $runLen += $cur; $cur = 0 }
        }
        if ($cur -gt 0) { $runs++; $runLen += $cur }
    }
    $meanRun = if ($runs -gt 0) { $runLen / [double]$runs } else { 0 }
    $inN = 0; $inInk = 0
    for ($yy = $inset; $yy -lt ($ch - $inset); $yy++) {
        for ($xx = $inset; $xx -lt ($cw - $inset); $xx++) { $inN++; if ($mask[$yy * $cw + $xx]) { $inInk++ } }
    }
    $interior = if ($inN -gt 0) { 100.0 * $inInk / $inN } else { 0 }
    $bbox = 100.0 * ($maxX - $minX + 1) * ($maxY - $minY + 1) / ($cw * $ch)
    $ringShare = 100.0 * $ringInk / $ink
    if ($opqPct -lt 20) { $flags = @('UNDRAWN-SLOT') }
    else {
        $flags = @()
        if (($meanRun * 100) -le $ThinRun) { $flags += ('THIN {0:N2}px' -f $meanRun) }
        if ($interior -le $EmptyInterior) { $flags += ('EMPTY core {0:N1}%' -f $interior) }
        if ($cw -le 60 -and $bbox -lt $MicroBbox) { $flags += ('MICRO bbox {0:N1}%' -f $bbox) }
    }
    return @{ Ink = $ink; InkPct = 100.0 * $ink / ($cw * $ch); MeanRun = $meanRun; InteriorPct = $interior; BboxPct = $bbox; RingShare = $ringShare; OpaquePct = $opqPct; Flags = $flags }
}

# ---------------------------------------------------------------- SELF TEST (numbers, not verdicts)
if ($SelfTest) {
    '=== SELF TEST: assert the MEASUREMENTS on synthetic cells ==='
    $cw = 60; $ch = 48
    $bg = (255 -shl 24) -bor (20 -shl 16) -bor (22 -shl 8) -bor 26
    $fg = (255 -shl 24) -bor (200 -shl 16) -bor (190 -shl 8) -bor 170
    function New-Cell([string]$kind) {
        $px = New-Object 'int[]' ($cw * $ch)
        for ($i = 0; $i -lt $px.Count; $i++) { $px[$i] = $bg }
        switch ($kind) {
            'thin' { for ($y = 10; $y -lt 38; $y++) { $px[$y * $cw + 30] = $fg }; for ($x = 22; $x -lt 38; $x++) { $px[18 * $cw + $x] = $fg } }
            'empty' {
                for ($x = 2; $x -lt ($cw - 2); $x++) { $px[2 * $cw + $x] = $fg; $px[($ch - 3) * $cw + $x] = $fg }
                for ($y = 2; $y -lt ($ch - 2); $y++) { $px[$y * $cw + 2] = $fg; $px[$y * $cw + ($cw - 3)] = $fg }
            }
            'micro' { for ($y = $ch - 12; $y -lt ($ch - 3); $y++) { for ($x = $cw - 12; $x -lt ($cw - 3); $x++) { $px[$y * $cw + $x] = $fg } } }
            'healthy' { for ($y = 10; $y -lt 38; $y++) { for ($x = 13; $x -lt 47; $x++) { $px[$y * $cw + $x] = $fg } } }
            'undrawn' { for ($i = 0; $i -lt $px.Count; $i++) { $px[$i] = 0 } }   # fully transparent slot
        }
        return $px
    }
    $fails = 0
    foreach ($case in @(
            @{ Kind = 'thin'; Check = 'THIN' },
            @{ Kind = 'empty'; Check = 'EMPTY' },
            @{ Kind = 'micro'; Check = 'MICRO' },
            @{ Kind = 'healthy'; Check = 'NONE' },
            @{ Kind = 'undrawn'; Check = 'UNDRAWN-SLOT' })) {
        $m = Measure-Cell (New-Cell $case.Kind) $cw $ch
        $got = if ($m.Flags.Count -gt 0) { $m.Flags -join ' + ' } else { 'NONE' }
        $ok = if ($case.Check -eq 'NONE') { $m.Flags.Count -eq 0 } else { $got -like ('*' + $case.Check + '*') }
        if (-not $ok) { $fails++ }
        '{0,-9} run={1,6:N2}px core={2,5:N1}% bbox={3,5:N1}% ring={4,5:N1}% opq={5,5:N1}%  -> {6,-34} {7}' -f `
            $case.Kind, $m.MeanRun, $m.InteriorPct, $m.BboxPct, $m.RingShare, $m.OpaquePct, $got, $(if ($ok) { 'OK' } else { 'MISMATCH' })
    }
    ''
    if ($fails -eq 0) { 'RESULT: PASS - all five measurements behave on synthetic input'; exit 0 }
    'RESULT: FAIL - {0} measurement(s) wrong' -f $fails
    exit 1
}

# ---------------------------------------------------------------- rank the live tree
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$hc = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
if (-not (Test-Path $hc)) { 'ERROR - mapped image INI not found'; exit 0 }

$blocks = @(); $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($hc)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
        if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
        if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
        }
        if ($ln -match '^\s*End\s*$') { $blocks += $cur; $cur = $null }
    }
}

# exposure, from the live CommandSets (how often the player has this cell on screen)
$exp = @{}
$rowCsv = Join-Path $Root 'mod\work\review-ring\ad7\AD7-row.csv'
if (Test-Path $rowCsv) {
    $w = @{ 'WORKER (every match, opening)' = 100; 'CC BUILD ROW (every match)' = 95; 'BARRACKS ROW (every match)' = 90
        'ARMOUR PLANT ROW (every match)' = 85; 'OFFICERS HOUSE ROW (every match)' = 80; 'SUB-BUILDING ROW (often)' = 60
        'POWER TRAY (frequently)' = 50; 'TECHNICAL ROW (often)' = 45; 'SCIENCE ROW (once per match)' = 20; 'OTHER' = 10 }
    foreach ($r in (Import-Csv $rowCsv)) {
        if (-not $r.Image) { continue }
        $v = if ($w.ContainsKey($r.Surface)) { $w[$r.Surface] } else { 5 }
        if (-not $exp.ContainsKey($r.Image)) { $exp[$r.Image] = 0 }
        if ($v -gt $exp[$r.Image]) { $exp[$r.Image] = $v }
    }
}

$cache = @{}
$rows = @()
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
    if ($m.Flags.Count -eq 0) { continue }
    $e = if ($exp.ContainsKey($blk.Name)) { $exp[$blk.Name] } else { 0 }
    $rows += [pscustomobject]@{
        Cell = $blk.Name; Tex = $blk.Tex; Size = "${cw}x${ch}"
        Exposure = $e; Flags = ($m.Flags -join ' + ')
        MeanRun = [Math]::Round($m.MeanRun, 2); Interior = [Math]::Round($m.InteriorPct, 1)
        Bbox = [Math]::Round($m.BboxPct, 1); Ring = [Math]::Round($m.RingShare, 1)
    }
}

'=== Check-CellFraming (REVIEW RANKER - this tool never fails a build) ==='
'  Ranking is by EXPOSURE: how often the player has this cell on screen. Look at these.'
'  NOTE: THIN / EMPTY / MICRO each also fire on correct retail art. Read them as "look here",'
'  not as "broken". See the header of this script for the retail counter-examples.'
''
'{0,-32} {1,7} {2,8} {3,30} {4,7} {5,7}' -f 'cell', 'size', 'expo', 'flags', 'run px', 'core%'
foreach ($x in ($rows | Sort-Object { -$_.Exposure })) {
    '{0,-32} {1,7} {2,8} {3,30} {4,7} {5,7}' -f $x.Cell, $x.Size, $x.Exposure, $x.Flags, $x.MeanRun, $x.Interior
}
''
'{0} cell(s) ranked. Reviewer: pick by exposure first - a WORKER row cell (expo 100) is seen' -f $rows.Count
'every single match; a SCIENCE row cell (expo 20) is seen once a game.'
exit 0
