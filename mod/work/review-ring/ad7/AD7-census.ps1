# AD7-census.ps1 -- per-MappedImage-census: art language, duplicate hash, and quality metrics.
# Writes CSV only. Never prints images. Nothing is upscaled; all sampling is at native size.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$OutCsv)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$lines = [System.IO.File]::ReadAllLines($ini)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
    $L = $lines[$i]
    if ($L -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0; Line = $i + 1 }; continue }
    if ($cur) {
        if ($L -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
        if ($L -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
        }
        if ($L -match '^\s*End\s*$') { $imgs += $cur; $cur = $null }
    }
}
"parsed MappedImage blocks: {0}" -f $imgs.Count | Out-Host

# ---- texture cache -------------------------------------------------------
$cache = @{}
function Get-Tex([string]$name) {
    if ($script:cache.ContainsKey($name)) { return $script:cache[$name] }
    $p = Join-Path $texDir $name
    if (-not (Test-Path $p)) { $script:cache[$name] = $null; return $null }
    $b = [System.IO.File]::ReadAllBytes($p)
    $w = [int]$b[12] + ([int]$b[13] -shl 8)
    $h = [int]$b[14] + ([int]$b[15] -shl 8)
    $t = @{ B = $b; W = $w; H = $h; Px = (ReadTga $p).Px; Top = [bool]($b[17] -band 0x20) }
    $script:cache[$name] = $t
    return $t
}

# ---- art language classifier --------------------------------------------
# Families verified on disk 2026-11-29. A family is a *rendering pipeline*, not a size.
function Get-Language([string]$tex) {
    if ($tex -match '^ukr_cap_')            { return 'CAPTURE' }
    if ($tex -match '^ukr_shot_')           { return 'CAPTURE' }
    if ($tex -match '^ukr_port_')           { return 'GENERATOR' }
    if ($tex -match '^(Zelensky|Hrom|Melnyk)Portrait') { return 'PHOTO+GEN' }
    if ($tex -match '^ukr_ui_cameos')       { return 'STENCIL' }
    if ($tex -match '^ukr_ui_portraits')    { return 'STENCIL' }
    if ($tex -match '^ukr_ui_sci60')        { return 'SCI60' }
    if ($tex -match '^ukr_ui_upg60')        { return 'UPG60' }
    if ($tex -match '^ukr_ui_Ukr')          { return 'GEN-MEDAL' }
    if ($tex -match '^ukr_faction_emblem')  { return 'VECTOR' }
    if ($tex -match '^ukr_ui_factionemblem'){ return 'VECTOR' }
    if ($tex -match '^ukr_ui_gameinfo')     { return 'GENERATED-FLAT' }
    if ($tex -match '^ukr_ui_watermark')    { return 'GENERATED-FLAT' }
    if ($tex -match '^ukr_cb_')             { return 'CHROME' }
    if ($tex -match '^ukr_rank_badges')     { return 'CHROME' }
    if ($tex -match '^ukr_ui_')             { return 'CHROME' }
    return 'RETAIL'
}

# ---- per-cell metrics ----------------------------------------------------
$rows = @()
foreach ($im in $imgs) {
    if ($im.Tex -notmatch '\.tga$') { continue }
    $t = Get-Tex $im.Tex
    if (-not $t) { $rows += [pscustomobject]@{ Name = $im.Name; Tex = $im.Tex; Lang = Get-Language $im.Tex; CW = 0; CH = 0; Status = 'TEX-MISSING' }; continue }
    $cw = $im.R - $im.L; $ch = $im.B - $im.T
    if ($cw -le 0 -or $ch -le 0) { $rows += [pscustomobject]@{ Name = $im.Name; Tex = $im.Tex; Lang = Get-Language $im.Tex; CW = $cw; CH = $ch; Status = 'BAD-RECT' }; continue }
    if ($im.R -gt $t.W -or $im.B -gt $t.H) { $rows += [pscustomobject]@{ Name = $im.Name; Tex = $im.Tex; Lang = Get-Language $im.Tex; CW = $cw; CH = $ch; Status = 'OOB' }; continue }

    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    $md5in = New-Object System.Collections.Generic.List[byte]
    $a0 = 0; $op = 0
    $sumL = 0.0; $sumL2 = 0.0
    $edges = 0
    $silh = 0
    $satSum = 0.0
    $prevRow = New-Object 'int[]' $cw
    $curRow = New-Object 'int[]' $cw
    $white = 0; $black = 0
    for ($y = 0; $y -lt $ch; $y++) {
        $sy = if ($t.Top) { $im.T + $y } else { $t.H - 1 - ($im.T + $y) }
        for ($x = 0; $x -lt $cw; $x++) {
            $v = $t.Px[$sy * $t.W + ($im.L + $x)]
            $a = ($v -shr 24) -band 0xFF
            $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bl = $v -band 0xFF
            if ($a -lt 8) { $a0++ }
            $lum = 0.299 * $r + 0.587 * $g + 0.114 * $bl
            $sumL += $lum; $sumL2 += ($lum * $lum)
            [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $bl)
            $mx = [Math]::Max($r, [Math]::Max($g, $bl)); $mn = [Math]::Min($r, [Math]::Min($g, $bl))
            if ($mx -gt 0) { $satSum += ($mx - $mn) / [double]$mx }
            if ($lum -gt 200) { $white++ } elseif ($lum -lt 40) { $black++ }
            $curRow[$x] = [int]$lum
            $lab = [byte]($r -shl 0); $lag = [byte]$g; $lal = [byte]$bl
            $md5in.Add($lab); $md5in.Add($lag); $md5in.Add($lal)
            if ($y -gt 0 -and [Math]::Abs($curRow[$x] - $prevRow[$x]) -gt 14) { $edges++ }
            if ($x -gt 0 -and [Math]::Abs([int]($v -shr 16 -band 0xFF) - [int](($t.Px[$sy * $t.W + ($im.L + $x - 1)] -shr 16) -band 0xFF)) -gt 14) { $edges++ }
            if ($a -gt 8) { $silh++ }
        }
        $tmp = $prevRow; $prevRow = $curRow; $curRow = $tmp
    }
    $n = $cw * $ch
    $mean = $sumL / $n
    $sd = [Math]::Sqrt([Math]::Max(0, ($sumL2 / $n) - ($mean * $mean)))
    # edge density = edges per pixel (2 comparisons per px)
    $edge = $edges / (2.0 * $n)
    $arr = $md5in.ToArray()
    $hash = [System.BitConverter]::ToString([System.Security.Cryptography.MD5]::Create().ComputeHash($arr)).Replace('-', '')
    $rows += [pscustomobject]@{
        Name = $im.Name; Tex = $im.Tex; Lang = (Get-Language $im.Tex)
        CW = $cw; CH = $ch
        Colours = $set.Count
        Mean = [Math]::Round($mean, 1)
        Sd = [Math]::Round($sd, 1)
        Edge = [Math]::Round($edge, 2)
        Sat = [Math]::Round($satSum / $n, 3)
        WhitePct = [Math]::Round(100.0 * $white / $n, 2)
        BlackPct = [Math]::Round(100.0 * $black / $n, 2)
        Alpha0 = $a0
        Fill = [Math]::Round(100.0 * $silh / $n, 1)
        Hash = $hash
        Line = $im.Line
        Status = 'OK'
    }
}

$rows | Export-Csv -Path $OutCsv -NoTypeInformation -Encoding UTF8
"wrote {0} rows -> {1}" -f $rows.Count, $OutCsv | Out-Host

''
'=== ART LANGUAGE SPLIT (all MappedImage cells) ==='
$rows | Where-Object { $_.Status -eq 'OK' } | Group-Object Lang | Sort-Object Count -Descending |
    ForEach-Object { '{0,-16} {1,4} cells' -f $_.Name, $_.Count } | Out-Host
''
'=== DUPLICATE GROUPS (reproducing the gate, at native rects) ==='
$ok = @($rows | Where-Object { $_.Status -eq 'OK' -and $_.Colours -ge 12 })
'{0} cells in scope, {1} distinct images' -f $ok.Count, (@($ok | Group-Object Hash).Count) | Out-Host
$ok | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending |
    ForEach-Object { '  {0}x : {1}' -f $_.Count, (($_.Group | ForEach-Object { $_.Name }) -join ' = ') } | Out-Host
