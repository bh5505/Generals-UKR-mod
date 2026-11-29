# AD7-pitch.ps1 -- derive the TRUE cell pitch of a sheet from its own ink, then compare with the
# pitch the MappedImage Coords actually use. If they differ, every cell on the sheet is mis-framed
# by an amount that grows along the row -- a single systemic defect, not 47 individual ones.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$TexName = 'ukr_ui_cameos.tga')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$path = Join-Path (Join-Path $Root 'mod\uk\Art\Textures') $TexName
$bts = [System.IO.File]::ReadAllBytes($path)
$imgW = [int]$bts[12] + ([int]$bts[13] -shl 8)
$imgH = [int]$bts[14] + ([int]$bts[15] -shl 8)
$t = ReadTga $path
$isTop = [bool]($bts[17] -band 0x20)
"$TexName  ${imgW} x $imgH   origin " + $(if ($isTop) { 'TOP-DOWN' } else { 'bottom-up' })

function Lum([int]$x, [int]$y) {
    $sy = if ($script:isTop) { $y } else { $script:imgH - 1 - $y }
    return $script:t.Px[$sy * $script:imgW + $x]
}

# modal colour of the whole sheet = backdrop
$hist = @{}
for ($y = 0; $y -lt $imgH; $y += 1) {
    for ($x = 0; $x -lt $imgW; $x += 1) {
        $v = Lum $x $y
        $k = (((($v -shr 16) -band 0xFF) -shl 16) -bor ((($v -shr 8) -band 0xFF) -shl 8)) -bor ($v -band 0xFF)
        if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
    }
}
$bgKey = ($hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
'backdrop = #{0:X6}  ({1} px of {2})' -f $bgKey, $hist[$bgKey], ($imgW * $imgH) | Out-Host
$bgR = ($bgKey -shr 16) -band 0xFF; $bgG = ($bgKey -shr 8) -band 0xFF; $bgB = $bgKey -band 0xFF

# column ink profile: how many rows in this column differ from backdrop
$colInk = New-Object 'int[]' $imgW
$rowInk = New-Object 'int[]' $imgH
for ($y = 0; $y -lt $imgH; $y++) {
    for ($x = 0; $x -lt $imgW; $x++) {
        $v = Lum $x $y
        $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
        $d = [Math]::Abs($pr - $bgR) + [Math]::Abs($pg - $bgG) + [Math]::Abs($pb - $bgB)
        if ($d -gt 34) { $colInk[$x]++; $rowInk[$y]++ }
    }
}

# find column gutters: runs of near-empty columns
''
'=== COLUMN GUTTERS (columns with < 5 ink rows = the gaps between cells) ==='
$gutters = @()
$inGutter = $false; $gs = 0
for ($x = 0; $x -lt $imgW; $x++) {
    $isEmpty = ($colInk[$x] -lt 5)
    if ($isEmpty -and -not $inGutter) { $inGutter = $true; $gs = $x }
    if (-not $isEmpty -and $inGutter) {
        $inGutter = $false
        if (($x - $gs) -ge 1) { $gutters += [pscustomobject]@{ Start = $gs; End = $x - 1; Width = $x - $gs } }
    }
}
if ($inGutter) { $gutters += [pscustomobject]@{ Start = $gs; End = $imgW - 1; Width = $imgW - $gs } }
$gutters | ForEach-Object { '  gutter x{0,4}..{1,-4} width {2}' -f $_.Start, $_.End, $_.Width }

''
'=== ROW GUTTERS ==='
$rgutters = @()
$inG = $false; $gs2 = 0
for ($y = 0; $y -lt $imgH; $y++) {
    $isEmpty = ($rowInk[$y] -lt 5)
    if ($isEmpty -and -not $inG) { $inG = $true; $gs2 = $y }
    if (-not $isEmpty -and $inG) {
        $inG = $false
        if (($y - $gs2) -ge 1) { $rgutters += [pscustomobject]@{ Start = $gs2; End = $y - 1; Width = $y - $gs2 } }
    }
}
if ($inG) { $rgutters += [pscustomobject]@{ Start = $gs2; End = $imgH - 1; Width = $imgH - $gs2 } }
$rgutters | ForEach-Object { '  gutter y{0,4}..{1,-4} width {2}' -f $_.Start, $_.End, $_.Width }

''
'=== DERIVED PITCH vs DECLARED PITCH ==='
$cleanG = @($gutters | Where-Object { $_.Width -le 8 })
if ($cleanG.Count -ge 3) {
    $starts = @($cleanG | Where-Object { $_.Start -gt 0 } | ForEach-Object { $_.Start })
    'first cell origin = {0}' -f ($gutters[0].End + 1)
    $centres = @($cleanG | ForEach-Object { ($_.Start + $_.End) / 2.0 })
    $deltas = @()
    for ($i = 1; $i -lt $centres.Count; $i++) { $deltas += [Math]::Round($centres[$i] - $centres[$i - 1], 1) }
    'gutter-centre deltas: {0}' -f ($deltas -join ', ')
    if ($deltas.Count -gt 0) {
        $avg = ($deltas | Measure-Object -Average).Average
        'MEAN COLUMN PITCH FROM ART = {0:N2} px' -f $avg
    }
}
$cleanR = @($rgutters | Where-Object { $_.Width -le 8 })
if ($cleanR.Count -ge 3) {
    $centresR = @($cleanR | ForEach-Object { ($_.Start + $_.End) / 2.0 })
    $deltasR = @()
    for ($i = 1; $i -lt $centresR.Count; $i++) { $deltasR += [Math]::Round($centresR[$i] - $centresR[$i - 1], 1) }
    'row gutter-centre deltas: {0}' -f ($deltasR -join ', ')
    if ($deltasR.Count -gt 0) { 'MEAN ROW PITCH FROM ART = {0:N2} px' -f (($deltasR | Measure-Object -Average).Average) }
}
'DECLARED PITCH (from INI) = 62 x 50  (Left deltas 62, Top deltas 50)'
