# AD7-rank.ps1 -- join the defect census to the EXPOSURE census and produce the ranked fix list.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$OutCsv)
$ErrorActionPreference = 'Stop'
$dir = Join-Path $Root 'mod\work\review-ring\ad7'
$frame = Import-Csv (Join-Path $dir 'AD7-frame.csv')
$stroke = Import-Csv (Join-Path $dir 'AD7-stroke.csv')
$row = Import-Csv (Join-Path $dir 'AD7-row.csv')

# exposure: which surfaces use this image, weighted by how often a player sees that surface
$weight = @{
    'WORKER (every match, opening)'   = 100
    'CC BUILD ROW (every match)'      = 95
    'BARRACKS ROW (every match)'      = 90
    'ARMOUR PLANT ROW (every match)'  = 85
    'OFFICERS HOUSE ROW (every match)' = 80
    'SUB-BUILDING ROW (often)'        = 60
    'POWER TRAY (frequently)'         = 50
    'TECHNICAL ROW (often)'           = 45
    'SCIENCE ROW (once per match)'    = 20
    'OTHER'                           = 10
}
$expo = @{}
foreach ($r in $row) {
    if (-not $r.Image) { continue }
    $w = if ($weight.ContainsKey($r.Surface)) { $weight[$r.Surface] } else { 5 }
    if (-not $expo.ContainsKey($r.Image)) { $expo[$r.Image] = 0 }
    if ($w -gt $expo[$r.Image]) { $expo[$r.Image] = $w }
}

$strokeMap = @{}
foreach ($s in $stroke) { $strokeMap[$s.Name] = $s }
$frameMap = @{}
foreach ($f in $frame) { $frameMap[$f.Name] = $f }

$rows = @()
foreach ($name in $expo.Keys) {
    if (-not $frameMap.ContainsKey($name)) { continue }
    $f = $frameMap[$name]
    $s = $strokeMap[$name]
    $defects = @()
    if ([double]$f.SubjPct -lt 20 -and [int]$f.CW -eq 60) { $defects += 'TINY subject (<20% of frame)' }
    if ([double]$f.BorderPct -gt 8) { $defects += 'CLIPPED at cell edge' }
    if ([Math]::Abs([double]$f.OffX) -gt 30) { $defects += 'OFF-CENTRE X' }
    if ([Math]::Abs([double]$f.OffY) -gt 30) { $defects += 'OFF-CENTRE Y' }
    if ($s) {
        if ([double]$s.InteriorPct -le 12) { $defects += 'EMPTY FRAME (no content inside)' }
        if ([double]$s.MeanRunPx -le 3.0) { $defects += 'THIN INK (stick figure)' }
    }
    if ($defects.Count -eq 0) { continue }
    $rows += [pscustomobject]@{
        Image    = $name
        Expo     = $expo[$name]
        Size     = "$($f.CW)x$($f.CH)"
        Defects  = ($defects -join ' + ')
        N        = $defects.Count
        SubjPct  = $f.SubjPct
        Score    = [Math]::Round($expo[$name] * $defects.Count / 10.0, 1)
    }
}
$rows | Sort-Object Score -Descending | Export-Csv $OutCsv -NoTypeInformation -Encoding UTF8

'=== RANKED: what a player sees, worst first (score = exposure x defects) ==='
'{0,-33} {1,5} {2,7} {3,6}  {4}' -f 'cell', 'expo', 'size', 'subj%', 'defects'
foreach ($x in ($rows | Sort-Object Score -Descending)) {
    '{0,-33} {1,5} {2,7} {3,6}  {4}' -f $x.Image, $x.Expo, $x.Size, $x.SubjPct, $x.Defects
}
''
'=== WHICH CELL IS USED BY WHICH COMMAND (for the report) ==='
$use = @{}
foreach ($r in $row) {
    if (-not $r.Image) { continue }
    if (-not $use.ContainsKey($r.Image)) { $use[$r.Image] = New-Object System.Collections.Generic.List[string] }
    $surfShort = ($r.Surface -split '\(')[0].Trim()
    $k = $r.Command + ' [' + $surfShort + ']'
    if (-not $use[$r.Image].Contains($k)) { $use[$r.Image].Add($k) }
}
foreach ($x in ($rows | Sort-Object Score -Descending)) {
    if ($x.Expo -lt 40) { continue }
    '--- {0}' -f $x.Image
    foreach ($u in $use[$x.Image]) { '      {0}' -f $u }
}
