# AD7-families.ps1 -- is the 60x48 sheet ONE art language? Split by provenance and measure.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$rows = @(Import-Csv $Csv | Where-Object { $_.Status -eq 'OK' })

# the 9 cells the round-7 batch replaced (from mod\work\round7\install-map.txt)
$script:r7 = @('ukr_upg_mig','ukr_unit_recon','UkrSURebel','UkrSUSaboteur','UkrSUWorker','UkrSUHijacker','UkrSAScout','UkrSASpGunship','UkrSUGPS01')

function Get-Fam($r) {
    if ($r.Tex -eq 'ukr_ui_cameos.tga') {
        if ($script:r7 -contains $r.Name) { return 'CAMEO round7-crop' }
        return 'CAMEO stencil'
    }
    if ($r.Tex -eq 'ukr_ui_sci60.tga') { return 'SCI60' }
    if ($r.Tex -eq 'ukr_ui_upg60.tga') { return 'UPG60' }
    if ($r.Tex -eq 'ukr_ui_portraits.tga') { return 'PORTRAIT stencil' }
    if ($r.Tex -like 'ukr_port_*') { return 'PORTRAIT generator' }
    return 'other'
}

'=== IS THE 60x48 SURFACE ONE LANGUAGE? ==='
'{0,-22} {1,5} {2,8} {3,8} {4,9} {5,8}' -f 'family', 'n', 'edge', 'sat', 'colours', 'meanL'
foreach ($grp in ($rows | Group-Object { Get-Fam $_ } | Sort-Object Name)) {
    $a = $grp.Group
    '{0,-22} {1,5} {2,8:N2} {3,8:N2} {4,9:N0} {5,8:N1}' -f $grp.Name, $grp.Count,
        ($a | Measure-Object Edge -Average).Average,
        ($a | Measure-Object Sat -Average).Average,
        ($a | Measure-Object Colours -Average).Average,
        ($a | Measure-Object Mean -Average).Average
}

''
'=== COLOUR HUE CENSUS PER FAMILY (share of opaque px) ==='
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

function Hue-Census($cells) {
    $blue = 0; $yel = 0; $oli = 0; $grey = 0; $oth = 0
    foreach ($c in $cells) {
        if (-not $rects.ContainsKey($c.Name)) { continue }
        $rc = $rects[$c.Name]
        $p = Join-Path $texDir $c.Tex
        $bts = [System.IO.File]::ReadAllBytes($p)
        $w = [int]$bts[12] + ([int]$bts[13] -shl 8)
        $h = [int]$bts[14] + ([int]$bts[15] -shl 8)
        $im = ReadTga $p
        $isTop = [bool]($bts[17] -band 0x20)
        for ($yy = $rc.T; $yy -lt $rc.B; $yy++) {
            $sy = if ($isTop) { $yy } else { $h - 1 - $yy }
            for ($xx = $rc.L; $xx -lt $rc.R; $xx++) {
                $v = $im.Px[$sy * $w + $xx]
                if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
                $r = ($v -shr 16) -band 0xFF; $gg = ($v -shr 8) -band 0xFF; $bb = $v -band 0xFF
                $mx = [Math]::Max($r, [Math]::Max($gg, $bb)); $mn = [Math]::Min($r, [Math]::Min($gg, $bb))
                $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
                if ($sat -lt 0.18) { $grey++; continue }
                if ($bb -gt ($r + 12) -and $bb -gt ($gg + 8)) { $blue++; continue }
                if ($r -gt ($bb + 40) -and $gg -gt ($bb + 25)) { $yel++; continue }
                if ([Math]::Abs($r - $gg) -lt 26 -and $bb -lt ($gg - 14)) { $oli++; continue }
                $oth++
            }
        }
    }
    $tot = $blue + $yel + $oli + $grey + $oth
    if ($tot -eq 0) { return $null }
    return @{ blue = $blue / [double]$tot; yellow = $yel / [double]$tot; olive = $oli / [double]$tot; grey = $grey / [double]$tot; other = $oth / [double]$tot }
}

foreach ($fam in @('CAMEO stencil','CAMEO round7-crop','SCI60','UPG60','PORTRAIT stencil')) {
    $cells = @($rows | Where-Object { (Get-Fam $_) -eq $fam })
    if ($cells.Count -eq 0) { continue }
    $h = Hue-Census $cells
    if ($null -eq $h) { continue }
    '{0,-20} blue {1,6:P1}  yellow {2,6:P1}  olive {3,6:P1}  grey {4,6:P1}  other {5,6:P1}' -f $fam, $h.blue, $h.yellow, $h.olive, $h.grey, $h.other
}

''
'=== the 9 round-7 cells, individually ==='
'{0,-30} {1,7} {2,7} {3,8}' -f 'cell','sat','edge','colours'
foreach ($n in $script:r7) {
    $c = $rows | Where-Object { $_.Name -eq $n } | Select-Object -First 1
    if ($c) { '{0,-30} {1,7} {2,7} {3,8}' -f $c.Name, $c.Sat, $c.Edge, $c.Colours }
}

''
'=== saturation control: untouched stencil cells vs the round-7 crops ==='
foreach ($fam in @('CAMEO stencil','CAMEO round7-crop')) {
    $v = @($rows | Where-Object { (Get-Fam $_) -eq $fam } | ForEach-Object { [double]$_.Sat } | Sort-Object)
    if ($v.Count -lt 2) { continue }
    '{0,-20} n={1,3}  min={2:N2}  median={3:N2}  max={4:N2}' -f $fam, $v.Count, $v[0], $v[[int]($v.Count / 2)], $v[$v.Count - 1]
}
