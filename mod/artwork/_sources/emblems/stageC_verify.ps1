Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$ErrorActionPreference = 'Stop'
$out = 'C:\Users\libby\Default Project\mod\artwork\emblems'
$work = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems\work'

function Read-Png([string]$p) {
    $stream = [System.IO.File]::OpenRead($p)
    $dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
    $stream.Close()
    $frame = $dec.Frames[0]
    $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $w = $conv.PixelWidth; $h = $conv.PixelHeight
    $buf = New-Object byte[] ($w * $h * 4)
    $conv.CopyPixels($buf, $w * 4, 0)
    return ,@($w, $h, $buf)
}

$files = @(
    'tryzub_yellow_256.png','tryzub_yellow_128.png','tryzub_yellow_64.png',
    'tryzub_blue_256.png','tryzub_blue_128.png','tryzub_blue_64.png',
    'roundel_256.png','roundel_128.png','roundel_64.png',
    'stencil_128.png','stencil_64.png'
)

$results = @{}
foreach ($f in $files) {
    $p = Join-Path $out $f
    if (-not (Test-Path $p)) { Write-Host ("MISSING: {0}" -f $f); continue }
    $raw = [System.IO.File]::ReadAllBytes($p)
    $ct = $raw[25]  # IHDR color type
    $bitd = $raw[24]
    $res = Read-Png $p
    $W = $res[0]; $H = $res[1]; $buf = $res[2]
    $opaque = 0; $solid = 0
    $L = 0; $R = 0
    $x0 = $W; $y0 = $H; $x1 = -1; $y1 = -1
    $yellow = 0; $blue = 0; $other = 0
    for ($y = 0; $y -lt $H; $y++) {
        $row = $y * $W
        for ($x = 0; $x -lt $W; $x++) {
            $o = ($row + $x) * 4
            $a = [int]$buf[$o + 3]
            if ($a -le 0) { continue }
            $opaque++
            if ($a -eq 255) { $solid++ }
            if ($x -lt [int]($W / 2)) { $L++ } else { $R++ }
            if ($x -lt $x0) { $x0 = $x }
            if ($x -gt $x1) { $x1 = $x }
            if ($y -lt $y0) { $y0 = $y }
            if ($y -gt $y1) { $y1 = $y }
            $chR = [int]$buf[$o + 2]; $chG = [int]$buf[$o + 1]; $chB = [int]$buf[$o]
            if ($chR -ge 200 -and $chG -ge 150 -and $chB -le 120) { $yellow++ }
            elseif ($chB -ge 120 -and $chR -le 120) { $blue++ }
            else { $other++ }
        }
    }
    $cov = $opaque / ($W * $H)
    $symDiff = 0.0
    if (($L + $R) -gt 0) { $symDiff = [Math]::Abs($L - $R) / ((($L + $R) / 2.0)) }
    $bbcx = ($x0 + $x1) / 2.0
    $bbcy = ($y0 + $y1) / 2.0
    $offx = [Math]::Abs($bbcx - $W / 2.0) / $W
    $offy = [Math]::Abs($bbcy - $H / 2.0) / $H
    $isRoundel = $f -like 'roundel_*'
    $centerInfo = ''
    if ($isRoundel) {
        $c = [int]($H / 2) * $W + [int]($W / 2)
        $cA = [int]$buf[$c * 4 + 3]
        $cR = [int]$buf[$c * 4 + 2]; $cG = [int]$buf[$c * 4 + 1]; $cB = [int]$buf[$c * 4]
        $y9 = 0; $t9 = 0
        for ($y = [int]($H / 2) - 4; $y -le [int]($H / 2) + 4; $y++) {
            for ($x = [int]($W / 2) - 4; $x -le [int]($W / 2) + 4; $x++) {
                $o2 = ($y * $W + $x) * 4
                $t9++
                if ($buf[$o2 + 2] -ge 200 -and $buf[$o2 + 1] -ge 150 -and $buf[$o2] -le 120) { $y9++ }
            }
        }
        $cy0 = [int]($H / 2) - 8; $cy1 = [int]($H / 2) + 8; $cx0 = [int]($W / 2) - 8; $cx1 = [int]($W / 2) + 8
        $cyel = 0; $ctot = 0
        for ($y = $cy0; $y -le $cy1; $y++) {
            for ($x = $cx0; $x -le $cx1; $x++) {
                $o2 = ($y * $W + $x) * 4
                $ctot++
                if ($buf[$o2 + 2] -ge 200 -and $buf[$o2 + 1] -ge 150 -and $buf[$o2] -le 120) { $cyel++ }
            }
        }
        $centerInfo = ("center=#{0:X2}{1:X2}{2:X2} a{3}; 9x9 yellow={4:P1}; 17x17 yellow={5:P1}" -f $cR, $cG, $cB, $cA, ($y9 / $t9), ($cyel / $ctot))
    }
    $bbw = ($x1 - $x0 + 1)
    $bbh = ($y1 - $y0 + 1)
    $results[$f] = @{ W=$W; H=$H; Cov=$cov; Solid=$solid/($W*$H); Sym=$symDiff; OffX=$offx; OffY=$offy; Y=$yellow; B=$blue; O=$other; Center=$centerInfo; BbWpct=$bbw/$W; BbHpct=$bbh/$H; CType=$ct; BitDepth=$bitd }
    $line = "{0} {1}x{2} ct{3} cov={4:P2} solid={5:P2} symDiff={6:P2} bbOff=({7:P2},{8:P2}) bbSize={9:P1}x{10:P1} colors Y/B/O={11}/{12}/{13}" -f $f, $W, $H, $ct, $cov, ($solid/($W*$H)), $symDiff, $offx, $offy, ($bbw/$W), ($bbh/$H), $yellow, $blue, $other
    if ($centerInfo -ne '') { $line += " | $centerInfo" }
    Write-Host $line
}

# Save results for manifest generation
$report = @()
foreach ($f in $files) {
    if (-not $results.ContainsKey($f)) { continue }
    $r = $results[$f]
    $report += ("{0}|{1}x{2}|{3:P2}|{4:P2}|{5:P2}|{6:P2}|{7:P2}|{8}|{9}|{10}|{11}|{12:P1}|{13:P1}|{14}" -f $f, $r.W, $r.H, $r.Cov, $r.Solid, $r.Sym, $r.OffX, $r.OffY, $r.Y, $r.B, $r.O, $r.Center, $r.BbWpct, $r.BbHpct, $r.CType)
}
Set-Content -Path (Join-Path $work 'verify_report.txt') -Value ($report -join "`n") -Encoding ASCII
Write-Host 'verification complete'
