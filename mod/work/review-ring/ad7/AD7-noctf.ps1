# AD7-noctf.ps1 -- confirm removing flag blue from the sidebar is a LAYOUT decision, not a
# palette decision. If the cameo cells carry the blue *elsewhere* (the sidebar chrome), then the
# engine blends cell + chrome and the flag colour is on screen even though it is absent from art.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
. (Join-Path $Root 'mod\work\review-ring\ad7\AD7-hue.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'

function Census([string]$name) {
    $p = Join-Path $texDir $name
    if (-not (Test-Path $p)) { '  MISSING ' + $name; return }
    $b = [System.IO.File]::ReadAllBytes($p)
    $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
    $im = ReadTga $p
    $c = @{ 'FLAG-BLUE' = 0; 'FLAG-GOLD' = 0; 'SAND' = 0; 'GREY' = 0; 'OTHER' = 0 }
    $n = 0
    foreach ($v in $im.Px) {
        if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
        $n++
        $c[(Get-HueBucket (($v -shr 16) -band 0xFF) (($v -shr 8) -band 0xFF) ($v -band 0xFF))]++
    }
    if ($n -eq 0) { '  ' + $name + ' : fully transparent'; return }
    '  {0,-24} {1,5}x{2,-5}  blue {3,6:P1}  gold {4,6:P1}  sand {5,6:P1}  grey {6,6:P1}  other {7,6:P1}' -f `
        $name, $w, $h, ($c['FLAG-BLUE'] / [double]$n), ($c['FLAG-GOLD'] / [double]$n), ($c['SAND'] / [double]$n), ($c['GREY'] / [double]$n), ($c['OTHER'] / [double]$n)
}

'=== CONTROL-BAR CHROME (the backdrop the cameo cells sit in) ==='
foreach ($n in @('ukr_cb_base.tga', 'ukr_cb_small.tga', 'ukr_cb_power.tga', 'ukr_cb_levelup.tga', 'ukr_cb_logo.tga', 'ukr_cb_tray.tga', 'ukr_cb_traysmall.tga')) { Census $n }
''
'=== UI SURFACES ==='
foreach ($n in @('ukr_ui_factionpage.tga', 'ukr_ui_watermark.tga', 'ukr_ui_gameinfo.tga', 'ukr_faction_emblem.tga')) { Census $n }
''
'=== the three button ATLASES (all terrain, no chrome) ==='
foreach ($n in @('ukr_ui_cameos.tga', 'ukr_ui_sci60.tga', 'ukr_ui_upg60.tga', 'ukr_ui_portraits.tga')) { Census $n }
