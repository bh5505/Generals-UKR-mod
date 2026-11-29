# AD7-micro-probe.ps1 -- why does MICRO fire on retail SN cells? Are they mis-framed, or is the
# cell mostly empty because a small silhouette legitimately sits on a plate?
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

function Look([string]$texPath, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [string]$label) {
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
    $bgPct = 100.0 * $bgC[$bgKey] / ($cw * $ch)
    $ink = 0; $a0 = 0; $bgHit = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $cell[$yy * $cw + $xx]
            if (((($v -shr 24) -band 0xFF)) -lt 8) { $a0++; continue }
            $d = [Math]::Abs((($v -shr 16) -band 0xFF) - $bgR) + [Math]::Abs((($v -shr 8) -band 0xFF) - $bgG) + [Math]::Abs(($v -band 0xFF) - $bgB)
            if ($d -le 34) { $bgHit++ } else { $ink++ }
        }
    }
    '{0,-28} {1,5} backdrop={2,5:N0}%  alpha0={3,4}  ink={4,5}  ({5:N1}% of cell)' -f $label, "${cw}x${ch}", $bgPct, $a0, $ink, (100.0 * $ink / ($cw * $ch))
}

$sn = Join-Path $Root 'mod\work\ui\base\SNUserInterface512_001.tga'
'=== retail SN cells the rule flagged ==='
$l = [System.IO.File]::ReadAllLines((Join-Path $Root 'mod\work\INIZH\Data\INI\MappedImages\TextureSize_512\SNUserInterface512.INI'))
foreach ($want in @('SSOLGattling', 'SSOLBunker', 'SSNukeTank', 'SSNetHack')) {
    $cur = $null
    foreach ($ln in $l) {
        if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ N = $matches[1] } ; continue }
        if ($cur -and $ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.T = $matches[1] }
        if ($cur -and $ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $cur.L = [int]$matches[1]; $cur.T2 = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
            if ($cur.N -eq $want) {
                $p = Join-Path $Root ('mod\work\ui\base\' + $cur.T)
                Look $p $cur.L $cur.T2 $cur.R $cur.B $cur.N
                break
            }
        }
    }
}
''
'=== and our cell ==='
Look (Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_cameos.tga') 125 101 185 149 'UkrSSRepair (ours)'
Look (Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_cameos.tga') 1 1 61 49 'UkrSAACommand (ours good)'
