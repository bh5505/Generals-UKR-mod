# AD7-delta.ps1 -- close out the ROUND-6 defect list against the CURRENT tree.
# The brief says 30/37 portraits are stencil and 12 cells are byte-identical; the tree was
# rewritten at 04:17-04:20. This measures which of those are actually still true.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
$dir = Join-Path $Root 'mod\work\review-ring'
$now = Import-Csv (Join-Path $dir 'ad7\AD7-census.csv')
$then = Import-Csv (Join-Path $dir 'AD-needed.csv')

function Find([string]$n) { return $now | Where-Object { $_.Name -eq $n } | Select-Object -First 1 }

'=== ROUND-6 "visible blank" CELLS: fixed or still blank? ==='
foreach ($t in ($then | Where-Object { $_.Reason -eq 'visible blank' })) {
    $c = Find $t.Cell
    if (-not $c) { '{0,-30} NOT IN CURRENT CENSUS' -f $t.Cell; continue }
    $verdict = if ([int]$c.Colours -lt 200) { 'STILL BLANK' } else { 'FIXED' }
    '{0,-30} round6 {1,5} colours  ->  now {2,5} colours   {3}' -f $t.Cell, $t.Colours, $c.Colours, $verdict
}

''
'=== ROUND-6 "visible duplicate" CELLS: fixed? ==='
$groups = $now | Where-Object { $_.Status -eq 'OK' -and [int]$_.Colours -ge 12 } | Group-Object Hash | Where-Object { $_.Count -gt 1 }
'  duplicate groups remaining in the whole tree: {0}' -f $groups.Count
foreach ($g in $groups) { '    {0}x : {1}' -f $g.Count, (($g.Group | ForEach-Object { $_.Name }) -join ' = ') }
'  (the Marauder/Scorpion pair is the deliberate decoy allowance -- both are one mesh, see report)'

''
'=== THE 30/7 PORTRAIT SPLIT: recomputed from the live INI ==='
$port = $now | Where-Object { $_.Name -like 'UkrPortrait_*' -or $_.Name -like 'UkrCap_*' }
'{0,-24} {1,5}' -f 'texture','cells'
$port | Group-Object Tex | Sort-Object Count -Descending | ForEach-Object { '{0,-24} {1,5}' -f $_.Name, $_.Count }
''
$stencil = @($port | Where-Object { $_.Tex -eq 'ukr_ui_portraits.tga' })
$gen = @($port | Where-Object { $_.Tex -like 'ukr_port_*' })
$cap = @($port | Where-Object { $_.Tex -like 'ukr_cap_*' })
'  ratio now: {0} stencil-sheet / {1} generator / {2} captured' -f $stencil.Count, $gen.Count, $cap.Count
'  round-6 ratio was: 30 stencil-sheet / 7 generator'
