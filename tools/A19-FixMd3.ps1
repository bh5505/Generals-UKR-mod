# A19-FixMd3.ps1 - final residual '?' repairs in ARCHITECT-SWEEP-005.md.
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\work\ARCHITECT-SWEEP-005.md'
$c = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::ASCII)
$ar = '-->'
$c = $c.Replace('within ?15 of', 'within 15 of')
$c = $c.Replace('Ukr_Zel_?', 'Ukr_Zel_*').Replace('Ukr_Hrom_?', 'Ukr_Hrom_*').Replace('Ukr_Melnik_?', 'Ukr_Melnik_*')
$c = $c.Replace('ARC01?ARC02', 'ARC01->ARC02').Replace('MESH02?MESH02', 'MESH02->MESH02')
$c = $c.Replace('ARC02?ARC03', 'ARC02->ARC03').Replace('HOUSECOLOR02?HOUSECOLOR02', 'HOUSECOLOR02->HOUSECOLOR02')
$c = $c.Replace('MESH01?MESH01', 'MESH01->MESH01').Replace('ROOTTRANSFORM?ROOTTRANSFORM', 'ROOTTRANSFORM->ROOTTRANSFORM')
$c = $c.Replace('ARC02?ARC03', 'ARC02->ARC03')
$c = $c.Replace('(4.51, ?9.109, 9.715)', '(4.51, -9.109, 9.715)')
$c = $c.Replace('((4.397, 8.01) -- (1.029, ?8.632))', '((4.397, 8.01) vs (1.029, -8.632))')
$c = $c.Replace('every later pivot shifted ?1.', 'every later pivot shifted -1.')
$c = $c.Replace('UVBMBTRUK_D ?', ('UVBMBTRUK_D ' + $ar))
[System.IO.File]::WriteAllText($p, $c, [System.Text.Encoding]::ASCII)
Write-Host 'fixed'
