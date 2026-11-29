# AD7-surfaces.ps1 -- partition the census by the surface a player actually looks at.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv)
$ErrorActionPreference = 'Stop'
$rows = Import-Csv $Csv

$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($ini)

# ---- which cells are used as ButtonImage vs SelectPortrait -----------------
$cbDir = Join-Path $Root 'mod\uk\Data\INI\CommandButton'
$objDir = Join-Path $Root 'mod\uk\Data\INI\Object'
function AllImageRefs([string]$dir) {
    $h = @{}
    Get-ChildItem $dir -Filter *.ini -Recurse | ForEach-Object {
        [System.IO.File]::ReadAllLines($_.FullName) | ForEach-Object {
            if ($_ -match '^\s*ButtonImage\s*=\s*(\S+)') { $h[$matches[1]] = 'BUTTON' }
            if ($_ -match '^\s*SelectPortrait\s*=\s*(\S+)') { $h[$matches[1]] = 'PORTRAIT' }
            if ($_ -match '^\s*(?:UnitImage|SpecialPowerImage)\s*=\s*(\S+)') { $h[$matches[1]] = 'BUTTON' }
        }
    }
    return $h
}
$refs = @{}
foreach ($k in (AllImageRefs $cbDir).Keys) { $refs[$k] = (AllImageRefs $cbDir)[$k] }
$all = AllImageRefs $cbDir
$all2 = AllImageRefs $objDir
foreach ($k in $all.Keys) { $refs[$k] = $all[$k] }
foreach ($k in $all2.Keys) { $refs[$k] = $all2[$k] }

'=== FACTION VEHICLE/BUILD ROW (the sidebar the player stares at) ==='
'cell                              lang       size    cols  edge   sat   hash8      used-as'
foreach ($r in ($rows | Where-Object { $_.Colours -ne '' -and [int]$_.Colours -ge 12 })) {
    $u = if ($refs.ContainsKey($r.Name)) { $refs[$r.Name] } else { '' }
    "$($r.Name.PadRight(33)) $($r.Lang.PadRight(10)) $($r.CW)x$($r.CH) $([int]$r.Colours.ToString().PadLeft(5)) $($r.Edge.PadLeft(5)) $($r.Sat.PadLeft(5)) $($r.Hash.Substring(0,8)) $u"
}
