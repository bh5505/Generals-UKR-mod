# AD7-thin-tune.ps1 -- separate our stick figure from retail's legitimate thin drawing.
# Witness A: UkrSUJermanKell1  (a stick figure -- we want this flagged)
# Witness B: retail SUScudStorm (a rocket gantry -- thin legs are correct; must NOT be flagged)
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

function Probe([string]$texPath, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [string]$label) {
    $bts = [System.IO.File]::ReadAllBytes($texPath)
    $W = [int]$bts[12] + ([int]$bts[13] -shl 8); $H = [int]$bts[14] + ([int]$bts[15] -shl 8)
    $im = ReadTga $texPath
    $top = [bool]($bts[17] -band 0x20)
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $W; $y1 = $H }
    $cw = $x1 - $x0; $ch = $y1 - $y0
    $cell = New-Object 'int[]' ($cw * $ch)
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($top) { $y0 + $yy } else { $H - 1 - ($y0 + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) { $cell[$yy * $cw + $xx] = $im.Px[$sy * $W + ($x0 + $xx)] }
    }
    $bgC = @{}
    for ($i = 0; $i -lt ($cw * $ch); $i++) {
        $v = $cell[$i]
        $k = (((($v -shr 16) -band 0xFF) -shl 16) -bor ((($v -shr 8) -band 0xFF) -shl 8)) -bor ($v -band 0xFF)
        if ($bgC.ContainsKey($k)) { $bgC[$k]++ } else { $bgC[$k] = 1 }
    }
    $bgKey = ($bgC.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    $bgR = ($bgKey -shr 16) -band 0xFF; $bgG = ($bgKey -shr 8) -band 0xFF; $bgB = $bgKey -band 0xFF
    $mask = New-Object 'bool[]' ($cw * $ch)
    $ink = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $cell[$yy * $cw + $xx]
            $d = [Math]::Abs((($v -shr 16) -band 0xFF) - $bgR) + [Math]::Abs((($v -shr 8) -band 0xFF) - $bgG) + [Math]::Abs(($v -band 0xFF) - $bgB)
            if ($d -gt 34) { $mask[$yy * $cw + $xx] = $true; $ink++ }
        }
    }
    $runs = 0; $runLen = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $c = 0
        for ($xx = 0; $xx -lt $cw; $xx++) {
            if ($mask[$yy * $cw + $xx]) { $c++ } elseif ($c -gt 0) { $runs++; $runLen += $c; $c = 0 }
        }
        if ($c -gt 0) { $runs++; $runLen += $c }
    }
    $meanRun = if ($runs -gt 0) { $runLen / [double]$runs } else { 0 }
    # v-runs too: a stick figure drawn as a vertical line has long VERTICAL runs, not horizontal
    $vruns = 0; $vLen = 0
    for ($xx = 0; $xx -lt $cw; $xx++) {
        $c = 0
        for ($yy = 0; $yy -lt $ch; $yy++) {
            if ($mask[$yy * $cw + $xx]) { $c++ } elseif ($c -gt 0) { $vruns++; $vLen += $c; $c = 0 }
        }
        if ($c -gt 0) { $vruns++; $vLen += $c }
    }
    $meanVRun = if ($vruns -gt 0) { $vLen / [double]$vruns } else { 0 }
    $inkPct = 100.0 * $ink / ($cw * $ch)
    # stroke WIDTH estimate: ink / (number of run segments) is the average thickness in one axis;
    # the smaller of the two axes' mean run is the stroke width of a line drawing
    $stroke = [Math]::Min($meanRun, $meanVRun)
    '{0,-30} {1,3}x{2,-3}  ink {3,5:N1}%  runH {4,5:N2}  runV {5,5:N2}  stroke {6,5:N2}  segs {7}' -f `
        $label, $cw, $ch, $inkPct, $meanRun, $meanVRun, $stroke, $runs
}

'=== THIN-RULE TUNING ==='
Probe (Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_cameos.tga') 311 151 371 199 'A UkrSUJermanKell1 (STICK)'
Probe (Join-Path $Root 'mod\work\ui\base\SUUserInterface512_004.tga') 187 1 247 49 'B retail SUScudStorm (thin legs)'
''
'=== locate retail SUScudStorm rect ==='
$retailIni = Join-Path $Root 'mod\work\INIZH\Data\INI\MappedImages\TextureSize_512\SUUserInterface512.INI'
$l = [System.IO.File]::ReadAllLines($retailIni)
$grab = $false
for ($i = 0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match '^\s*MappedImage\s+SUScudStorm\s*$') { $grab = $true; '  ' + $l[$i].Trim() }
    elseif ($grab -and $l[$i] -match '^\s*End\s*$') { break }
    elseif ($grab) { '  ' + $l[$i].Trim() }
}

