# AD7-row.ps1 -- resolve every CommandSet slot to the MappedImage a player actually sees.
# This is the ranking surface: a slot in the WORKER row is seen every match; a rank-8 power icon once a game.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv, [string]$OutCsv)
$ErrorActionPreference = 'Stop'
$census = @{}
Import-Csv $Csv | ForEach-Object { $census[$_.Name] = $_ }

# ---- CommandButton: name -> ButtonImage --------------------------------
$btn = @{}
foreach ($f in (Get-ChildItem (Join-Path $Root 'mod\uk\Data\INI\CommandButton') -Filter *.ini)) {
    $cur = $null
    foreach ($L in [System.IO.File]::ReadAllLines($f.FullName)) {
        if ($L -match '^\s*CommandButton\s+(\S+)') { $cur = $matches[1]; continue }
        if ($cur -and $L -match '^\s*ButtonImage\s*=\s*(\S+)') { $btn[$cur] = $matches[1] }
        if ($cur -and $L -match '^\s*TextLabel\s*=\s*(\S+)') { if (-not $btn.ContainsKey($cur)) { } }
        if ($cur -and $L -match '^\s*End\s*$') { $cur = $null }
    }
}
"CommandButtons with ButtonImage: {0}" -f $btn.Count | Out-Host

# ---- CommandSet: name -> ordered slots --------------------------------
function Read-CommandSets([string]$path) {
    $sets = @{}
    $cur = $null
    foreach ($L in [System.IO.File]::ReadAllLines($path)) {
        if ($L -match '^\s*CommandSet\s+([A-Za-z_][A-Za-z0-9_]*)\s*$') { $cur = @{ Name = $matches[1]; Slots = @() }; continue }
        if ($cur -and $L -match '^\s*(\d+)\s*=\s*(\S+)') { $cur.Slots += [pscustomobject]@{ Slot = [int]$matches[1]; Cmd = $matches[2] } }
        if ($cur -and $L -match '^\s*End\s*$') { $sets[$cur.Name] = $cur.Slots; $cur = $null }
    }
    return $sets
}
$sets = Read-CommandSets (Join-Path $Root 'mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini')
"CommandSets parsed: {0}" -f $sets.Count | Out-Host

# ---- surfaces ranked by exposure -------------------------------------
# WORKER row: every match, the first thing you click. 12 slots.
# CC/BARRACKS/ARMSDEALER rows: every match, mid-game.
# rank1/rank3/rank8 science rows: once a match.
$surfaceOf = @{}
foreach ($s in @('Ukr_GLAWorkerCommandSet','Ukr_Zel_GLAWorkerCommandSet','Ukr_Hrom_GLAWorkerCommandSet','Ukr_Melnik_GLAWorkerCommandSet')) { $surfaceOf[$s] = 'WORKER (every match, opening)' }
foreach ($s in @('Ukr_GLACommandCenterCommandSet','Ukr_Zel_GLACommandCenterCommandSet','Ukr_Hrom_GLACommandCenterCommandSet','Ukr_Melnik_GLACommandCenterCommandSet')) { $surfaceOf[$s] = 'CC BUILD ROW (every match)' }
foreach ($s in @('Ukr_GLABarracksCommandSet','Ukr_Melnik_GLABarracksCommandSet')) { $surfaceOf[$s] = 'BARRACKS ROW (every match)' }
foreach ($s in @('Ukr_GLAArmsDealerCommandSet','Ukr_GLAArmsDealerCommandSetDelivered','Ukr_Zel_GLAArmsDealerCommandSet','Ukr_Zel_GLAArmsDealerCommandSetDelivered','Ukr_Hrom_GLAArmsDealerCommandSet','Ukr_Hrom_GLAArmsDealerCommandSetDelivered')) { $surfaceOf[$s] = 'ARMOUR PLANT ROW (every match)' }
foreach ($s in @('Ukr_GLAPalaceCommandSet')) { $surfaceOf[$s] = 'OFFICERS HOUSE ROW (every match)' }
foreach ($s in @('Ukr_GLABlackMarketCommandSet','Ukr_GLASupplyStashCommandSet','Ukr_GLAStingerSiteCommandSet','Ukr_HimarsBatteryCommandSet','Ukr_AirfieldCommandSet','Ukr_AirfieldCommandSetF16','Ukr_PatriotBatteryCommandSet','Ukr_ReconDroneCommandSet','Ukr_HimarsTruckCommandSet')) { $surfaceOf[$s] = 'SUB-BUILDING ROW (often)' }
foreach ($s in @('SpecialPowerShortcutUkraine','Zel_SpecialPowerShortcutUkraine','Hrom_SpecialPowerShortcutUkraine','Melnik_SpecialPowerShortcutUkraine')) { $surfaceOf[$s] = 'POWER TRAY (frequently)' }
foreach ($s in @('Ukraine_SCIENCE_GLA_CommandSetRank8','Ukraine_SCIENCE_Ukr_CommandSetRank1')) { $surfaceOf[$s] = 'SCIENCE ROW (once per match)' }
foreach ($s in @('Ukraine_SCIENCE_Ukr_CommandSetRank3','Ukraine_Zel_SCIENCE_Ukr_CommandSetRank3','Ukraine_SCIENCE_Ukr_CommandSetRank8')) { $surfaceOf[$s] = 'SCIENCE ROW (once per match)' }
if ($sets.ContainsKey('Ukr_TechnicalCommandSet')) { $surfaceOf['Ukr_TechnicalCommandSet'] = 'TECHNICAL ROW (often)' }

# ---- emit ------------------------------------------------------------
$out = @()
foreach ($sn in $sets.Keys) {
    $surf = if ($surfaceOf.ContainsKey($sn)) { $surfaceOf[$sn] } else { 'OTHER' }
    foreach ($sl in $sets[$sn]) {
        $img = if ($btn.ContainsKey($sl.Cmd)) { $btn[$sl.Cmd] } else { '' }
        $c = if ($img -and $census.ContainsKey($img)) { $census[$img] } else { $null }
        $out += [pscustomobject]@{
            Surface   = $surf
            CommandSet = $sn
            Slot      = $sl.Slot
            Command   = $sl.Cmd
            Image     = $img
            Lang      = if ($c) { $c.Lang } else { 'MISSING' }
            CW        = if ($c) { $c.CW } else { 0 }
            CH        = if ($c) { $c.CH } else { 0 }
            Colours   = if ($c) { $c.Colours } else { 0 }
            Edge      = if ($c) { $c.Edge } else { 0 }
            Sat       = if ($c) { $c.Sat } else { 0 }
            Hash      = if ($c) { $c.Hash } else { '' }
        }
    }
}
$out | Export-Csv $OutCsv -NoTypeInformation -Encoding UTF8
"wrote $($out.Count) slot rows -> $OutCsv" | Out-Host

''
'=== LANGUAGE BY SURFACE (what a player sees per row) ==='
foreach ($g in ($out | Group-Object Surface | Sort-Object Name)) {
    $blend = ($g.Group | Group-Object Lang | Sort-Object Count -Descending | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join '  '
    '{0,-36} {1}' -f $g.Name, $blend
}
''
'=== THE WORKER ROW, SLOT BY SLOT (the first 12 pictures of every match) ==='
$w = $out | Where-Object { $_.Surface -like 'WORKER*' -and $_.CommandSet -eq 'Ukr_GLAWorkerCommandSet' } | Sort-Object Slot
foreach ($r in $w) { '  {0,2}  {1,-42} {2,-18} {3,-10} {4,4}col edge{5}' -f $r.Slot, $r.Command, $r.Image, $r.Lang, $r.Colours, $r.Edge }
''
'=== MISSING / RETAIL LEAKS IN ANY ROW ==='
$out | Where-Object { $_.Lang -eq 'MISSING' -or $_.Lang -eq 'RETAIL' } | Sort-Object Surface, Slot |
    ForEach-Object { '  {0,-34} s{1,-3} {2,-46} {3,-10} {4}' -f $_.Surface, $_.Slot, $_.Command, $_.Lang, $_.Image }
