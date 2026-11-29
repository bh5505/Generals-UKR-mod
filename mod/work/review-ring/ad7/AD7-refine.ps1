# AD7-refine.ps1 -- split STENCIL into its two real pipelines, and find images serving >1 button.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv)
$ErrorActionPreference = 'Stop'
$rows = Import-Csv $Csv

function Lang2($r) {
    if ($r.Lang -ne 'STENCIL') { return $r.Lang }
    if ($r.Tex -eq 'ukr_ui_cameos.tga') { return 'STENCIL-60' }
    if ($r.Tex -eq 'ukr_ui_portraits.tga') { return 'STENCIL-120' }
    return 'STENCIL-other'
}
$en = $rows | Where-Object { $_.Status -eq 'OK' } | ForEach-Object {
    $_ | Add-Member -NotePropertyName Lang2 -NotePropertyValue (Lang2 $_) -PassThru
}

'=== ART LANGUAGE, SPLIT BY ACTUAL PIPELINE ==='
$en | Group-Object Lang2 | Sort-Object Count -Descending | ForEach-Object {
    $g = $_.Group
    $avgEdge = ($g | Measure-Object Edge -Average).Average
    $avgCol = ($g | Measure-Object Colours -Average).Average
    $avgSat = ($g | Measure-Object Sat -Average).Average
    '{0,-14} {1,3} cells  edge {2,4:N2}  colours {3,6:N0}  sat {4,4:N2}' -f $_.Name, $_.Count, $avgEdge, $avgCol, $avgSat
}

''
'=== ONE IMAGE, MORE THAN ONE BUTTON (the gate cannot see this: same cell, two jobs) ==='
$map = @{}
foreach ($r in (Import-Csv (Join-Path $Root 'mod\work\review-ring\ad7\AD7-row.csv'))) {
    if (-not $r.Image) { continue }
    if ($r.CommandSet -match '^(Ukr_Hrom_|Ukr_Melnik_|Melnik_|Hrom_|Zel_)') { continue }
    if ($r.CommandSet -in @('Ukr_GLAWorkerCommandSet','Ukr_GLACommandCenterCommandSet','Ukr_Melnik_GLABarracksCommandSet','Ukr_GLAArmsDealerCommandSet','Ukr_GLAArmsDealerCommandSetDelivered','Ukr_Hrom_GLAArmsDealerCommandSet','Ukr_Hrom_GLAArmsDealerCommandSetDelivered')) { continue }
    if (-not $map.ContainsKey($r.Image)) { $map[$r.Image] = New-Object System.Collections.Generic.List[string] }
    $t = $r.Command
    if (-not $map[$r.Image].Contains($t)) { $map[$r.Image].Add($t) }
}
foreach ($k in $map.Keys) {
    if ($map[$k].Count -gt 1) {
        '  {0,-32} -> {1}' -f $k, ($map[$k] -join '  +  ')
    }
}

''
'=== DEGENERATE CELLS (distinct but visually poor) ==='
'  rule: colours < 400 at 60x48, or < 800 at 120x96, or edge < 0.07, or sat < 0.06'
$en | Where-Object {
    ($_.CW -eq 60 -and [int]$_.Colours -lt 400) -or
    ($_.CW -eq 120 -and [int]$_.Colours -lt 900) -or
    ([double]$_.Edge -lt 0.07) -or
    ([double]$_.Sat -lt 0.06)
} | Sort-Object { [double]$_.Edge } | ForEach-Object {
    '  {0,-32} {1,-14} {2}x{3}  cols{4,5}  edge{5,6:N2}  sat{6,5:N2}  fill{7,5}%  {8}' -f $_.Name, $_.Lang2, $_.CW, $_.CH, $_.Colours, [double]$_.Edge, [double]$_.Sat, $_.Fill, $_.Tex
}
