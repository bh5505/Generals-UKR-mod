# AD7-retailbadge.ps1 -- neutral control: census the RETAIL GLA faction badge with the same classifier.
# If retail GLA's badge is also olive, then "2.08% blue / 0% yellow" was measuring the frame,
# not a defect in our asset. If retail is blue/yellow and ours is olive, the defect is ours.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

function Census([string]$path, [int]$L, [int]$T, [int]$R, [int]$B, [string]$label) {
    $bts = [System.IO.File]::ReadAllBytes($path)
    $w = [int]$bts[12] + ([int]$bts[13] -shl 8)
    $h = [int]$bts[14] + ([int]$bts[15] -shl 8)
    $imgd = ReadTga $path
    $isTop = [bool]($bts[17] -band 0x20)
    $cw = $R - $L; $ch = $B - $T
    $blue = 0; $yellow = 0; $olive = 0; $grey = 0; $other = 0; $a0 = 0
    $hist = @{}
    $sr = 0.0; $sg = 0.0; $sb = 0.0; $n = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        $sy = if ($isTop) { $T + $yy } else { $h - 1 - ($T + $yy) }
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $imgd.Px[$sy * $w + ($L + $xx)]
            $a = ($v -shr 24) -band 0xFF
            if ($a -lt 8) { $a0++; continue }
            $n++
            $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
            $sr += $pr; $sg += $pg; $sb += $pb
            $k = ((($pr -shl 16) -bor ($pg -shl 8)) -bor $pb)
            if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
            $mx = [Math]::Max($pr, [Math]::Max($pg, $pb)); $mn = [Math]::Min($pr, [Math]::Min($pg, $pb))
            $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
            if ($sat -lt 0.18) { $grey++; continue }
            if ($pb -gt ($pr + 12) -and $pb -gt ($pg + 8)) { $blue++; continue }
            if ($pr -gt ($pb + 40) -and $pg -gt ($pb + 25)) { $yellow++; continue }
            if ([Math]::Abs($pr - $pg) -lt 26 -and $pb -lt ($pg - 14)) { $olive++; continue }
            $other++
        }
    }
    if ($n -eq 0) { "$label : no opaque pixels"; return }
    ''
    "--- $label  ($cw x $ch)  colours=$($hist.Count)  opaque=$n  alpha0=$a0"
    '    blue {0,6:P2}   yellow {1,6:P2}   olive {2,6:P2}   grey {3,6:P2}   other {4,6:P2}' -f ($blue / [double]$n), ($yellow / [double]$n), ($olive / [double]$n), ($grey / [double]$n), ($other / [double]$n)
    '    mean RGB ({0:N1}, {1:N1}, {2:N1})' -f ($sr / $n), ($sg / $n), ($sb / $n)
    $i = 0
    foreach ($e in ($hist.GetEnumerator() | Sort-Object Value -Descending)) {
        if ($i -ge 6) { break }
        $k = $e.Key
        '      #{0:X6}  {1,4} px  ({2},{3},{4})' -f $k, $e.Value, (($k -shr 16) -band 0xFF), (($k -shr 8) -band 0xFF), ($k -band 0xFF)
        $i++
    }
}

$retail = Join-Path $Root 'mod\work\ui\base\scsmshelluserinterface512_001.tga'
'=== RETAIL CONTROL (base game sheet) ==='
Census $retail 391 415 415 437 'RETAIL GameinfoGLA badge'
Census $retail 85 424 109 446 'RETAIL GameinfoCHINA badge'

''
'=== OURS ==='
$gameinfo = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_gameinfo.tga'
Census $gameinfo 0 0 24 22 'MINE GameinfoUkr (ukr_ui_gameinfo.tga)'

$flag = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_flagwm.tga'
Census $flag 0 0 160 96 'ORPHAN ukr_ui_flagwm.tga (160x96)'
