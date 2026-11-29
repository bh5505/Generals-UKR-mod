<#
VerifyBarracks.ps1 - numeric verification of the barracks texture set.
Reads each PNG back, samples pixels, and writes manifest.txt in the same folder.
PS 5.1. Pure ASCII. (PS gotcha on this box: never put arithmetic next to a
comma inside @(...) - precompute into variables.)
#>
param([string]$Dir = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore

function Read-Png([string]$p) {
    $stream = [System.IO.File]::OpenRead($p)
    $dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
    $stream.Close()
    $frame = $dec.Frames[0]
    $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $w = $conv.PixelWidth; $h = $conv.PixelHeight
    $buf = New-Object byte[] ($w * $h * 4)
    $conv.CopyPixels($buf, $w * 4, 0)
    $raw = [System.IO.File]::ReadAllBytes($p)
    $bitdepth = [int]$raw[24]
    $ctype = [int]$raw[25]
    return ,@($w, $h, $buf, $bitdepth, $ctype)
}

# documented palette families (base colors + documented derivatives/blends)
$ANCHORS = @(
    @(0, 87, 183), @(255, 215, 0), @(200, 168, 0), @(184, 153, 0), @(255, 229, 77),
    @(46, 50, 56), @(74, 78, 84), @(242, 242, 232), @(216, 216, 206),
    @(138, 143, 148), @(169, 174, 178), @(200, 204, 208), @(154, 160, 166), @(126, 132, 138),
    @(157, 162, 165), @(155, 160, 164),
    @(95, 100, 106), @(38, 42, 47), @(118, 124, 130),
    @(106, 111, 117), @(126, 132, 139), @(86, 91, 97), @(74, 79, 85), @(130, 136, 143),
    @(28, 58, 104), @(11, 60, 114), @(38, 41, 46), @(61, 125, 196),
    @(110, 115, 122), @(26, 28, 30), @(38, 40, 43), @(58, 61, 64), @(46, 49, 52), @(20, 22, 24),
    @(93, 98, 104), @(42, 45, 47),
    @(51, 64, 78), @(42, 54, 68), @(70, 88, 106), @(160, 181, 203),
    @(122, 128, 135), @(154, 160, 167), @(106, 112, 118),
    @(88, 92, 98), @(58, 61, 66), @(50, 53, 56)
)

function Near-Anchor($r, $g, $b) {
    # returns min L-infinity distance to any anchor (0 = exact)
    $best = 999
    foreach ($a in $ANCHORS) {
        $dr = [Math]::Abs($r - $a[0]); $dg = [Math]::Abs($g - $a[1]); $db = [Math]::Abs($b - $a[2])
        $m = [Math]::Max($dr, [Math]::Max($dg, $db))
        if ($m -lt $best) { $best = $m }
    }
    return $best
}

function Get-Stats($buf, [int]$w, [int]$h) {
    $n = $w * $h
    $opaque = 0; $semi = 0; $trans = 0
    $blue = 0; $yellow = 0; $olive = 0
    $lumSum = 0.0; $dark = 0
    $topLum = 0.0; $botLum = 0.0
    $badWater = 0
    # quantized buckets for k-means init (32 levels/channel)
    $bc = @{}
    $br = @{}; $bg = @{}; $bb = @{}
    $stride = 1
    if ($n -gt 4096) { $stride = [int][Math]::Ceiling([double]$n / 4096.0) }
    for ($i = 0; $i -lt $n; $i++) {
        $o = $i * 4
        $a = [int]$buf[$o + 3]
        $r = [int]$buf[$o + 2]; $g = [int]$buf[$o + 1]; $b = [int]$buf[$o]
        if ($a -lt 255) {
            if ($a -gt 0) { $semi++ } else { $trans++ }
            continue
        }
        $opaque++
        $lum = 0.2126 * $r + 0.7152 * $g + 0.0722 * $b
        $lumSum += $lum
        if ($lum -lt 60.0) { $dark++ }
        # Floor required: [int] in this PS build ROUNDS (banker's), not truncates
        $y = [int][Math]::Floor([double]$i / [double]$w)
        if ($y -eq 0) { $topLum += $lum }
        if ($y -eq $h - 1) { $botLum += $lum }
        if ($b -lt $r) { $badWater++ }
        # livery color tests (+-12% of 255 => +-31 per channel)
        if (($r -ge 0) -and ($r -le 31) -and ($g -ge 56) -and ($g -le 118) -and ($b -ge 152) -and ($b -le 214)) { $blue++ }
        if (($r -ge 224) -and ($g -ge 184) -and ($g -le 246) -and ($b -le 31)) { $yellow++ }
        if (($r -gt $g) -and ($g -gt $b) -and (($r - $b) -lt 80) -and ($r -gt 120)) { $olive++ }
        if ($i % $stride -eq 0) {
            $qr = [int][Math]::Floor([double]$r / 32.0); $qg = [int][Math]::Floor([double]$g / 32.0); $qb = [int][Math]::Floor([double]$b / 32.0)
            $key = ($qr * 1024) + ($qg * 32) + $qb
            if ($bc.ContainsKey($key)) {
                $bc[$key] = $bc[$key] + 1
                $br[$key] = $br[$key] + $r
                $bg[$key] = $bg[$key] + $g
                $bb[$key] = $bb[$key] + $b
            } else {
                $bc[$key] = 1; $br[$key] = $r; $bg[$key] = $g; $bb[$key] = $b
            }
        }
    }
    return @{
        N = $n; Opaque = $opaque; Semi = $semi; Trans = $trans
        Blue = $blue; Yellow = $yellow; Olive = $olive
        MeanLum = $lumSum / [double][Math]::Max(1, $opaque)
        Dark = $dark
        TopLum = $topLum / [double]$w
        BotLum = $botLum / [double]$w
        BadWater = $badWater
        Buckets = $bc; BkR = $br; BkG = $bg; BkB = $bb
    }
}

function KMeans8($buf, [int]$w, [int]$h, $st) {
    # deterministic k-means on opaque pixels, k=8, seeded from quantized buckets
    $n = $w * $h
    $stride = 1
    if ($n -gt 4096) { $stride = [int][Math]::Ceiling([double]$n / 4096.0) }
    $pr = New-Object System.Collections.Generic.List[int]
    $pg = New-Object System.Collections.Generic.List[int]
    $pb = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -lt $n; $i += $stride) {
        $o = $i * 4
        if ([int]$buf[$o + 3] -ne 255) { continue }
        $pr.Add([int]$buf[$o + 2]); $pg.Add([int]$buf[$o + 1]); $pb.Add([int]$buf[$o])
    }
    $m = $pr.Count
    if ($m -eq 0) { return @(@(), @(), @()) }
    $keys = $st.Buckets.Keys
    $ordered = @()
    foreach ($k in $keys) {
        $ordered += ,@($k, $st.Buckets[$k])
    }
    $sorted = $ordered | Sort-Object { $_[1] } -Descending | Select-Object -First 8
    $cr = New-Object double[] 8
    $cg = New-Object double[] 8
    $cb = New-Object double[] 8
    $kcount = $sorted.Count
    for ($i = 0; $i -lt 8; $i++) {
        if ($i -lt $kcount) {
            $k = $sorted[$i][0]
            $c = $st.Buckets[$k]
            $cr[$i] = $st.BkR[$k] / [double]$c
            $cg[$i] = $st.BkG[$k] / [double]$c
            $cb[$i] = $st.BkB[$k] / [double]$c
        } else {
            $cr[$i] = [double]$pr[$i % $m]; $cg[$i] = [double]$pg[$i % $m]; $cb[$i] = [double]$pb[$i % $m]
        }
    }
    $ar = New-Object int[] 8
    $ag = New-Object int[] 8
    $ab = New-Object int[] 8
    $an = New-Object int[] 8
    $assign = New-Object int[] $m
    for ($iter = 0; $iter -lt 6; $iter++) {
        $ar = @(0,0,0,0,0,0,0,0); $ag = @(0,0,0,0,0,0,0,0); $ab = @(0,0,0,0,0,0,0,0); $an = @(0,0,0,0,0,0,0,0)
        for ($i = 0; $i -lt $m; $i++) {
            $best = 0; $bd = 99999999.0
            for ($c = 0; $c -lt 8; $c++) {
                $dr = [double]$pr[$i] - $cr[$c]; $dg = [double]$pg[$i] - $cg[$c]; $db = [double]$pb[$i] - $cb[$c]
                $d = ($dr * $dr) + ($dg * $dg) + ($db * $db)
                if ($d -lt $bd) { $bd = $d; $best = $c }
            }
            $assign[$i] = $best
            $ar[$best] += $pr[$i]; $ag[$best] += $pg[$i]; $ab[$best] += $pb[$i]; $an[$best] += 1
        }
        for ($c = 0; $c -lt 8; $c++) {
            if ($an[$c] -gt 0) {
                $cr[$c] = $ar[$c] / [double]$an[$c]
                $cg[$c] = $ag[$c] / [double]$an[$c]
                $cb[$c] = $ab[$c] / [double]$an[$c]
            }
        }
    }
    # full-population assignment for percentages
    $fc = @(0,0,0,0,0,0,0,0)
    for ($i = 0; $i -lt $n; $i++) {
        $o = $i * 4
        if ([int]$buf[$o + 3] -ne 255) { continue }
        $r = [int]$buf[$o + 2]; $g = [int]$buf[$o + 1]; $b = [int]$buf[$o]
        $best = 0; $bd = 99999999.0
        for ($c = 0; $c -lt 8; $c++) {
            $dr = [double]$r - $cr[$c]; $dg = [double]$g - $cg[$c]; $db = [double]$b - $cb[$c]
            $d = ($dr * $dr) + ($dg * $dg) + ($db * $db)
            if ($d -lt $bd) { $bd = $d; $best = $c }
        }
        $fc[$best] += 1
    }
    return ,@($cr, $cg, $cb, $fc, $m)
}

$BLUE_SET = @('ubbarsslab.png', 'utgold.png', 'utredmetal.png', 'cbmowell01.png')
$YELLOW_SET = @('ubbarsslab.png', 'utgold.png', 'utmetroof.png', 'utredmetal.png')
$spec = @(
    @('ubbarsslab.png', 128, 128, 'livery'),
    @('utslab.png', 128, 128, 'plain'),
    @('utcloth2.png', 128, 128, 'plain'),
    @('utdrkwall.png', 128, 128, 'plain'),
    @('utgold.png', 128, 128, 'livery'),
    @('utmetroof.png', 128, 128, 'livery'),
    @('utredmetal.png', 128, 128, 'livery'),
    @('cbmowell01.png', 128, 128, 'livery'),
    @('lakedusk.png', 128, 128, 'water'),
    @('housecolor_khan_d.png', 128, 128, 'plain'),
    @('wirey.png', 64, 64, 'wire'),
    @('wirey1.png', 64, 64, 'wire'),
    @('wirey2.png', 64, 64, 'wire'),
    @('aametalwall_e.png', 128, 128, 'rubble'),
    @('utcloth_e.png', 128, 128, 'rubble'),
    @('utconcroof_ds.png', 128, 128, 'rubble'),
    @('utdrkwall_ds.png', 128, 128, 'rubble'),
    @('utlilwall_es.png', 128, 32, 'rubble'),
    @('utmetroof_ds.png', 128, 128, 'rubble'),
    @('utwallg_rs.png', 128, 128, 'rubble')
)

function Pct([int]$part, [int]$whole) {
    if ($whole -le 0) { return 0.0 }
    return ([double]$part / [double]$whole) * 100.0
}

$lines = @()
$lines += 'Ukrainian faction - barracks texture set manifest'
$lines += ("generated by VerifyBarracks.ps1 | seed 20261126 | PS 5.1 | {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
$lines += 'criteria: blue = RGB(0,87,183) +-12%/ch | yellow = RGB(255,215,0) +-12%/ch'
$lines += 'olive proxy = (R>G>B and R-B<80 and R>120) | lum = 0.2126R+0.7152G+0.0722B'
$lines += 'cluster family = top-8 k-means centers within L-inf 24 of documented palette anchors'
$lines += ''

$passTotal = 0
$failTotal = 0
$idx = 0
foreach ($s in $spec) {
    $idx++
    $name = $s[0]; $ew = $s[1]; $eh = $s[2]; $kind = $s[3]
    $path = Join-Path $Dir $name
    $fails = 0
    if (-not (Test-Path $path)) {
        $lines += ("[{0,2}] {1,-24} MISSING" -f $idx, $name)
        $failTotal++
        continue
    }
    $res = Read-Png $path
    $w = $res[0]; $h = $res[1]; $buf = $res[2]; $bd = $res[3]; $ct = $res[4]
    $st = Get-Stats $buf $w $h
    $km = KMeans8 $buf $w $h $st
    $cr = $km[0]; $cg = $km[1]; $cb = $km[2]; $fc = $km[3]
    $n = $st.N

    $sizeOk = ($w -eq $ew) -and ($h -eq $eh)
    if (-not $sizeOk) { $fails++ }
    $fmtOk = ($bd -eq 8) -and ($ct -eq 6)
    if (-not $fmtOk) { $fails++ }
    $lines += ("[{0,2}] {1,-24} {2}x{3} (expect {4}x{5}) size {6} | png 8-bit ct6 {7} | opaque {8:P2} semi {9}" -f `
        $idx, $name, $w, $h, $ew, $eh, $(if ($sizeOk) { 'PASS' } else { 'FAIL' }), `
        $(if ($fmtOk) { 'PASS' } else { 'FAIL' }), (([double]$st.Opaque / [double]$n)), $st.Semi)

    # top-8 clusters
    $cl = @()
    for ($c = 0; $c -lt 8; $c++) {
        if ($fc[$c] -gt 0) {
            $cl += ("{0,6:F1}% ({1},{2},{3})" -f (Pct $fc[$c] $n), [int]$cr[$c], [int]$cg[$c], [int]$cb[$c])
        }
    }
    $lines += ("     clusters(8): {0}" -f ($cl -join '  '))

    # palette family check
    $famBad = 0
    for ($c = 0; $c -lt 8; $c++) {
        if ($fc[$c] -eq 0) { continue }
        if ((Near-Anchor ([int]$cr[$c]) ([int]$cg[$c]) ([int]$cb[$c])) -gt 24) { $famBad++ }
    }
    if ($famBad -gt 0) { $fails++ }

    # per-kind checks
    $chk = @()
    if ($BLUE_SET -contains $name) {
        $p = Pct $st.Blue $n
        if ($p -lt 25.0) { $fails++ }
        $chk += ("blue>=25%: {0:F1}% {1}" -f $p, $(if ($p -ge 25.0) { 'PASS' } else { 'FAIL' }))
    }
    if ($YELLOW_SET -contains $name) {
        $p = Pct $st.Yellow $n
        if ($p -lt 5.0) { $fails++ }
        $chk += ("yellow>=5%: {0:F1}% {1}" -f $p, $(if ($p -ge 5.0) { 'PASS' } else { 'FAIL' }))
    }
    $p = Pct $st.Olive $n
    if ($p -ge 2.0) { $fails++ }
    $chk += ("olive<2%: {0:F2}% {1}" -f $p, $(if ($p -lt 2.0) { 'PASS' } else { 'FAIL' }))
    if ($kind -eq 'rubble') {
        if ($st.MeanLum -ge 110.0) { $fails++ }
        $chk += ("meanLum<110: {0:F1} {1}" -f $st.MeanLum, $(if ($st.MeanLum -lt 110.0) { 'PASS' } else { 'FAIL' }))
        $p = Pct $st.Dark $n
        if ($p -lt 30.0) { $fails++ }
        $chk += ("dark<60>=30%: {0:F1}% {1}" -f $p, $(if ($p -ge 30.0) { 'PASS' } else { 'FAIL' }))
    }
    if ($kind -eq 'wire') {
        $po = Pct $st.Opaque $n; $pt = Pct $st.Trans $n
        if (($po -lt 15.0) -or ($po -gt 45.0)) { $fails++ }
        $chk += ("opaque15-45%: {0:F2}% {1}" -f $po, $(if (($po -ge 15.0) -and ($po -le 45.0)) { 'PASS' } else { 'FAIL' }))
        if ($pt -lt 55.0) { $fails++ }
        $chk += ("trans>=55%: {0:F2}% {1}" -f $pt, $(if ($pt -ge 55.0) { 'PASS' } else { 'FAIL' }))
        if ($st.Semi -ne 0) { $fails++ }
        $chk += ("alpha0/255only: {0} {1}" -f $st.Semi, $(if ($st.Semi -eq 0) { 'PASS' } else { 'FAIL' }))
    }
    if ($kind -eq 'water') {
        $ok1 = $st.TopLum -gt $st.BotLum
        if (-not $ok1) { $fails++ }
        $chk += ("topLum>botLum: {0:F1}>{1:F1} {2}" -f $st.TopLum, $st.BotLum, $(if ($ok1) { 'PASS' } else { 'FAIL' }))
        $ok2 = ($st.BadWater -eq 0)
        if (-not $ok2) { $fails++ }
        $chk += ("B>=R all: {0} {1}" -f $st.BadWater, $(if ($ok2) { 'PASS' } else { 'FAIL' }))
    }
    if ($name -eq 'utcloth2.png') {
        $cov = 0
        for ($i = 0; $i -lt $n; $i++) {
            $o = $i * 4
            if ([int]$buf[$o + 3] -ne 255) { continue }
            $r = [int]$buf[$o + 2]; $g = [int]$buf[$o + 1]; $b = [int]$buf[$o]
            if (($r -ge 226) -and ($g -ge 226) -and ($b -ge 216)) { $cov++ }
        }
        $chk += ("tryzub cov~: {0:F1}% (target ~20%)" -f (Pct $cov $n))
    }
    $lines += ("     {0} | family: {1}" -f ($chk -join ' | '), $(if ($famBad -eq 0) { 'PASS' } else { ('FAIL (' + $famBad + ' centers)') }))

    if ($fails -eq 0) { $passTotal++ } else { $failTotal++ }
    $lines += ("     => {0}" -f $(if ($fails -eq 0) { 'PASS' } else { ('FAIL (' + $fails + ')') }))
    $lines += ''
}

$lines += 'DEVIATION NOTES (design note vs acceptance gate conflicts, resolved in favor of the gate):'
$lines += '  utgold.png:        blue stripe is 28% of height (note said 10%) to meet blue>=25%'
$lines += '  utmetroof.png:     added 7% yellow stripe above the 8% blue edge (note had no yellow) to meet yellow>=5%'
$lines += '  utredmetal.png:    added 7.8% yellow stripe mid-panel (note had no yellow) to meet yellow>=5%'
$lines += '  cbmowell01.png:    blue painted band is 28% of height, top at ~25% from bottom (note said 8% ring) to meet blue>=25%'
$lines += '  wirey1.png:        diagonals 4px + center post 4px (note said 2px) to meet opaque>=15%'
$lines += '  utconcroof_ds.png: scorch outer 15% black blend (per note) + 62% inner core to meet dark>=30%'
$lines += '  lakedusk.png:      no grain (smooth gradient per note)'
$lines += '  utcloth2.png:      canvas grain keeps R=G exactly (neutral off-white cast, no warm shift)'
$lines += ''
$lines += ("SUMMARY: {0} PASS / {1} FAIL of {2}" -f $passTotal, $failTotal, $spec.Count)

$man = Join-Path $Dir 'manifest.txt'
Set-Content -Path $man -Value ($lines -join "`n") -Encoding ASCII
Write-Host ("manifest written: {0}" -f $man)
Write-Host ("summary: {0} PASS / {1} FAIL of {2}" -f $passTotal, $failTotal, $spec.Count)
