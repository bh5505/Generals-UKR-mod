# AD7-ring.ps1 -- can "empty decorative frame" be separated from "sparse but real illustration"?
# Hypothesis: a placeholder frame's ink is concentrated in the OUTER RING (border + corner
# crosshairs), while a sparse real illustration puts its ink in the interior.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')

function Ring([string]$texPath, [int]$x0, [int]$y0, [int]$x1, [int]$y1, [string]$label) {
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
    $inset = 6
    $ink = 0; $ringInk = 0; $coreInk = 0
    for ($yy = 0; $yy -lt $ch; $yy++) {
        for ($xx = 0; $xx -lt $cw; $xx++) {
            $v = $cell[$yy * $cw + $xx]
            $d = [Math]::Abs((($v -shr 16) -band 0xFF) - $bgR) + [Math]::Abs((($v -shr 8) -band 0xFF) - $bgG) + [Math]::Abs(($v -band 0xFF) - $bgB)
            if ($d -le 34) { continue }
            $ink++
            if ($xx -lt $inset -or $xx -ge ($cw - $inset) -or $yy -lt $inset -or $yy -ge ($ch - $inset)) { $ringInk++ }
            else { $coreInk++ }
        }
    }
    $coreN = ($cw - 2 * $inset) * ($ch - 2 * $inset)
    $ringShare = if ($ink -gt 0) { 100.0 * $ringInk / $ink } else { 0 }
    $corePct = 100.0 * $coreInk / $coreN
    '{0,-32} {1,5} ink{2,6}  ringShare{3,6:N1}%  corePct{4,6:N1}%' -f $label, "${cw}x${ch}", $ink, $ringShare, $corePct
}

'=== OUR SUSPECT "EMPTY FRAME" CELLS (should flag) ==='
$c = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_portraits.tga'
Ring $c 125 101 245 197 'UkrPortrait_Sokol'
Ring $c 249 101 369 197 'UkrPortrait_Vesna'
Ring $c 249 201 369 297 'UkrPortrait_Pidpillia'
$cm = Join-Path $Root 'mod\uk\Art\Textures\ukr_ui_cameos.tga'
Ring $cm 435 1 495 49 'UkrSNInferno'
Ring $cm 311 51 371 99 'UkrSSGLAAmbush'
''
'=== CONTROLS THAT MUST NOT FLAG ==='
Ring $c 1 1 121 97 'UkrPortrait_AidDepot (good)'
Ring $c 1 201 121 297 'UkrPortrait_Barracks (good)'
Ring $cm 1 1 61 49 'UkrSAACommand (good)'
$r = Join-Path $Root 'mod\work\ui\base\SSUserInterface512_001.tga'
Ring $r 367 295 487 391 'retail SSConvoy_L (sparse)'
''
'=== locate retail SSConvoy_L ==='
$l = [System.IO.File]::ReadAllLines((Join-Path $Root 'mod\work\INIZH\Data\INI\MappedImages\TextureSize_512\SSUserInterface512.INI'))
$grab = $false
for ($i = 0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match '^\s*MappedImage\s+SSConvoy_L\s*$') { $grab = $true; '  ' + $l[$i].Trim() }
    elseif ($grab -and $l[$i] -match '^\s*End\s*$') { break }
    elseif ($grab) { '  ' + $l[$i].Trim() }
}
