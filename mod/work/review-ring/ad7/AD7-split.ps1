# AD7-split.ps1 -- the final answer to "is the control bar one art language or three?"
# Counted on the BUTTON surfaces only, one canonical general, deduplicated by image.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
$dir = Join-Path $Root 'mod\work\review-ring\ad7'
$row = Import-Csv (Join-Path $dir 'AD7-row.csv')
$census = @{}
foreach ($c in (Import-Csv (Join-Path $dir 'AD7-census.csv'))) { $census[$c.Name] = $c }

$skipSets = @(
    'Ukr_GLAWorkerCommandSet','Ukr_Hrom_GLAWorkerCommandSet','Ukr_Melnik_GLAWorkerCommandSet',
    'Ukr_GLACommandCenterCommandSet','Ukr_Hrom_GLACommandCenterCommandSet','Ukr_Melnik_GLACommandCenterCommandSet',
    'Ukr_Melnik_GLABarracksCommandSet',
    'Ukr_GLAArmsDealerCommandSet','Ukr_GLAArmsDealerCommandSetDelivered',
    'Ukr_Hrom_GLAArmsDealerCommandSet','Ukr_Hrom_GLAArmsDealerCommandSetDelivered'
)

function Lang-Of([string]$tex, [string]$name) {
    if (-not $tex) { return 'none' }
    if ($tex -eq 'ukr_ui_cameos.tga')  { return 'stencil-60' }
    if ($tex -eq 'ukr_ui_portraits.tga') { return 'stencil-120' }
    if ($tex -eq 'ukr_ui_sci60.tga')   { return 'sci60' }
    if ($tex -eq 'ukr_ui_upg60.tga')   { return 'upg60' }
    if ($tex -like 'ukr_port_*')       { return 'generator-120' }
    if ($tex -like 'ukr_cap_*')        { return 'capture' }
    if ($tex -like 'ukr_shot_*')       { return 'capture' }
    return 'other'
}

$seen = @{}
$counts = @{}
$detail = @()
foreach ($r in $row) {
    if ($skipSets -contains $r.CommandSet) { continue }
    if ($r.Surface -eq 'OTHER') { continue }
    if (-not $r.Image) { continue }
    if ($seen.ContainsKey($r.Image)) { continue }
    $seen[$r.Image] = $true
    $tex = if ($census.ContainsKey($r.Image)) { $census[$r.Image].Tex } else { '' }
    $wc = if ($census.ContainsKey($r.Image)) { $census[$r.Image].CW } else { '' }
    $lg = Lang-Of $tex $r.Image
    if (-not $counts.ContainsKey($lg)) { $counts[$lg] = 0 }
    $counts[$lg]++
    $detail += [pscustomobject]@{ Image = $r.Image; Lang = $lg; CW = $wc; Surface = $r.Surface; Command = $r.Command }
}
$tot = 0
foreach ($k in $counts.Keys) { $tot += $counts[$k] }

'=== THE BUTTON SURFACE: distinct images, by rendering language ==='
'  (one canonical general; deduplicated by image; TOTAL = {0} distinct pictures)' -f $tot
'{0,-16} {1,6} {2,9}' -f 'language','images','share'
foreach ($k in ($counts.Keys | Sort-Object { -$counts[$_] })) {
    '{0,-16} {1,6} {2,9:P1}' -f $k, $counts[$k], ($counts[$k] / [double]$tot)
}
''
'=== and by the SIZE the engine samples (a 120x96 source rendered into a 60x48 button) ==='
$bySize = @{}
foreach ($d in $detail) { $k = "$($d.CW)"; if (-not $bySize.ContainsKey($k)) { $bySize[$k] = 0 }; $bySize[$k]++ }
foreach ($k in ($bySize.Keys | Sort-Object)) { '  {0,-8} {1,4} images' -f $k, $bySize[$k] }
''
'=== and which LANG sits in a 120x96 portrait slot (the surface the player looks at longest) ==='
$port = Import-Csv (Join-Path $dir 'AD7-census.csv') | Where-Object { $_.CW -eq '120' } | ForEach-Object {
    [pscustomobject]@{ Lang = (Lang-Of $_.Tex $_.Name); N = 1 }
}
$pg = @{}
foreach ($p in $port) { if (-not $pg.ContainsKey($p.Lang)) { $pg[$p.Lang] = 0 }; $pg[$p.Lang]++ }
$pt = 0
foreach ($k in $pg.Keys) { $pt += $pg[$k] }
'  portrait slots: {0} total' -f $pt
foreach ($k in ($pg.Keys | Sort-Object { -$pg[$_] })) { '    {0,-16} {1,4}  ({2:P0})' -f $k, $pg[$k], ($pg[$k] / [double]$pt) }
