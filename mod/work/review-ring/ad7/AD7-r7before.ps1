# AD7-r7before.ps1 -- what did the 9 round-7 cells look like BEFORE the batch?
# Compares the pre-batch backup against the shipped sheet, at the same rects.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$before = Join-Path $Root 'mod\work\round7\backup-cameos.AFTER-BATCH1-PRE-AUTOFRAME.tga'
$after = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_cameos.tga'
"before: $before  exists=" + (Test-Path $before)

$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$rects = @{}
$cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $rects[$cur] = @{ L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur -and $ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $rects[$cur].L = [int]$matches[1]; $rects[$cur].T = [int]$matches[2]; $rects[$cur].R = [int]$matches[3]; $rects[$cur].B = [int]$matches[4]
    }
    if ($cur -and $ln -match '^\s*End\s*$') { $cur = $null }
}

function CellStat([string]$path, $rc, [string]$label) {
    $bts = [System.IO.File]::ReadAllBytes($path)
    $w = [int]$bts[12] + ([int]$bts[13] -shl 8)
    $h = [int]$bts[14] + ([int]$bts[15] -shl 8)
    $im = ReadTga $path
    $isTop = [bool]($bts[17] -band 0x20)
    $cols = New-Object 'System.Collections.Generic.HashSet[int]'
    $sumSat = 0.0; $sumL = 0.0; $n = 0
    for ($yy = $rc.T; $yy -lt $rc.B; $yy++) {
        $sy = if ($isTop) { $yy } else { $h - 1 - $yy }
        for ($xx = $rc.L; $xx -lt $rc.R; $xx++) {
            $v = $im.Px[$sy * $w + $xx]
            $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b = $v -band 0xFF
            [void]$cols.Add((($r -shl 16) -bor ($g -shl 8)) -bor $b)
            $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
            if ($mx -gt 0) { $sumSat += ($mx - $mn) / [double]$mx }
            $sumL += 0.299 * $r + 0.587 * $g + 0.114 * $b
            $n++
        }
    }
    return [pscustomobject]@{ Label = $label; Colours = $cols.Count; Sat = [Math]::Round($sumSat / $n, 2); Mean = [Math]::Round($sumL / $n, 1) }
}

$r7 = @('ukr_upg_mig','ukr_unit_recon','UkrSURebel','UkrSUSaboteur','UkrSUWorker','UkrSUHijacker','UkrSAScout','UkrSASpGunship','UkrSUGPS01')
'{0,-22} {1,-8} {2,8} {3,6} {4,7}' -f 'cell','when','colours','sat','meanL'
foreach ($nm in $r7) {
    if (-not $rects.ContainsKey($nm)) { continue }
    $rc = $rects[$nm]
    $b = CellStat $before $rc 'BEFORE'
    $a = CellStat $after  $rc 'AFTER '
    '{0,-22} {1,-8} {2,8} {3,6} {4,7}' -f $nm, 'BEFORE', $b.Colours, $b.Sat, $b.Mean
    '{0,-22} {1,-8} {2,8} {3,6} {4,7}' -f '',       'AFTER',  $a.Colours, $a.Sat, $a.Mean
    ''
}
