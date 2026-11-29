# AD7-badge.ps1 -- measure the lobby faction badge and the orphan flag asset.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$tex = Join-Path $Root 'mod\uk\Art\Textures'

function Stat([string]$name) {
    $p = Join-Path $tex $name
    if (-not (Test-Path $p)) { "MISSING $name"; return }
    $b = [System.IO.File]::ReadAllBytes($p)
    $im = ReadTga $p
    $w = $im.W; $h = $im.H; $px = $im.Px
    $n = $w * $h
    $blue = 0; $yellow = 0; $olive = 0; $grey = 0; $other = 0; $a0 = 0
    $sr = 0.0; $sg = 0.0; $sb = 0.0
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($v in $px) {
        $a = ($v -shr 24) -band 0xFF
        $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bl = $v -band 0xFF
        if ($a -eq 0) { $a0++; continue }
        $sr += $r; $sg += $g; $sb += $bl
        [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $bl)
        # hue-ish classification
        $mx = [Math]::Max($r, [Math]::Max($g, $bl)); $mn = [Math]::Min($r, [Math]::Min($g, $bl))
        $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
        if ($sat -lt 0.18) { $grey++; continue }
        if ($bl -ge $r -and $bl -ge $g -and $bl -gt 60) { $blue++; continue }
        if ($r -gt $bl -and $g -gt $bl -and ($r + $g) -gt (2 * $bl) -and $r -gt 100 -and $g -gt 90 -and $bl -lt 140) {
            # yellow family: high R, high G, low B
            if ($bl -lt 90) { $yellow++ } else { $olive++ }
            continue
        }
        $other++
    }
    $op = $n - $a0
    if ($op -eq 0) { $op = 1 }
    "{0,-26} {1,4}x{2,-4} bpp{3} desc0x{4:X2}  colours={5}" -f $name, $w, $h, $b[16], $b[17], $set.Count
    "    blue {0,6:P2}  yellow {1,6:P2}  olive {2,6:P2}  grey {3,6:P2}  other {4,6:P2}  alpha0 {5}" -f (($blue + 0.0) / $op), (($yellow + 0.0) / $op), (($olive + 0.0) / $op), (($grey + 0.0) / $op), (($other + 0.0) / $op), $a0
    "    mean RGB ({0:N1}, {1:N1}, {2:N1})" -f ($sr / $op), ($sg / $op), ($sb / $op)
}

'=== BADGE / FLAG ASSETS ==='
Stat 'ukr_ui_gameinfo.tga'
Stat 'ukr_ui_flagwm.tga'
Stat 'ukr_ui_watermark.tga'
''
'=== REFERENCES ==='
$ini = Join-Path $Root 'mod\uk\Data\INI'
foreach ($needle in @('GameinfoUkr', 'ukr_ui_gameinfo', 'ukr_ui_flagwm', 'WatermarkUkr', 'ukr_ui_watermark')) {
    $hits = Get-ChildItem $ini -Recurse -Filter *.ini | Select-String -Pattern $needle -SimpleMatch
    "{0,-20} {1} hit(s)" -f $needle, @($hits).Count
    foreach ($h in $hits) { "      {0}:{1}  {2}" -f (Split-Path $h.Path -Leaf), $h.LineNumber, $h.Line.Trim() }
}
