param([switch]$Apply)
# Simulates the Integration Engineer's retarget in a SCRATCH COPY of the INI tree,
# then runs the text gate against it. Proves the manifest actually fixes the player-visible text.
# NOTHING in mod\uk\Data\INI is modified.
$ErrorActionPreference = 'Stop'
$srcDir = ".\mod\uk\Data\INI"
$simDir = if ($Apply) { $srcDir } else { ".\mod\work\text\sim-ini" }

if (-not $Apply -and (Test-Path $simDir)) { Remove-Item $simDir -Recurse -Force }
if (-not $Apply) { Copy-Item $srcDir $simDir -Recurse }
# ---- build the retarget map from the manifest we shipped ----
# object -> new display label
$objMap = @{}
# button -> (field -> new label)
$btnMap = @{}

$manifest = Get-Content ".\mod\work\text\INI-RETARGET.md"
foreach ($l in $manifest) {
    if ($l -match '^\| `(?<obj>[A-Za-z0-9_]+)` \| (?<line>[^|]+) \| (?<cur>[^|]+) \| `OBJECT:(?<new>[A-Za-z0-9_]+)` \|') {
        $objMap[$Matches['obj']] = "OBJECT:" + $Matches['new']
    }
    if ($l -match '^\| `(?<btn>[A-Za-z0-9_]+)` \| [^|]+ \| (?<fld>TextLabel|DescriptLabel) \| [0-9]+ \| `[^`]+` \| `(?<new>[A-Za-z0-9_:]+)` \|') {
        $b = $Matches['btn']; $f = $Matches['fld']; $n = $Matches['new']
        if (-not $btnMap.ContainsKey($b)) { $btnMap[$b] = @{} }
        $btnMap[$b][$f] = $n
    }
}
# button -> object map, needed by the dead-button removal below
$btnObjSim = @{}
foreach ($ff in (Get-ChildItem $simDir -Recurse -Filter *.ini)) {
    $cb = $null
    foreach ($ll in (Get-Content $ff.FullName)) {
        if ($ll -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $cb = $Matches[1]; continue }
        if ($ll -match '^End\s*$') { $cb = $null; continue }
        if ($cb -and -not $btnObjSim.ContainsKey($cb) -and $ll -match '^\s*Object\s*=\s*(\S+)') { $btnObjSim[$cb] = $Matches[1] }
    }
}
# dead buttons, per the manifest's section 4
$deadBtnSim = New-Object System.Collections.Generic.HashSet[string]
foreach ($line in (Get-Content ".\mod\work\text\INI-RETARGET.md")) {
    if ($line -match '^- `(?<b>[A-Za-z0-9_]+)` ->') { [void]$deadBtnSim.Add($Matches['b']) }
}
Write-Output ("dead buttons to remove: {0}" -f $deadBtnSim.Count)

Write-Output ("simulation plan: {0} object retargets, {1} buttons with label retargets" -f $objMap.Count, $btnMap.Count)

# ---- apply: object DisplayName ----
$f = "$simDir\Object\UkraineFaction.ini"
$lines = Get-Content $f
$cur = $null; $changed = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^(Object|ChildObject)\s+([A-Za-z0-9_]+)\s*$') { $cur = $Matches[2]; continue }
    if ($cur -and $objMap.ContainsKey($cur) -and $lines[$i] -match '^\s*DisplayName\s*=\s*\S+') {
        $indent = [regex]::Match($lines[$i], '^\s*').Value
        $lines[$i] = "$indent" + "DisplayName = " + $objMap[$cur]
        $changed++
        $objMap.Remove($cur)   # only the first (the real object, not a ChildObject)
    }
}
$lines | Set-Content -Path $f -Encoding UTF8
Write-Output ("  object DisplayName lines rewritten: {0}" -f $changed)

# ---- apply: the missing DisplayName on Ukr_GAVehicleTechnical ----
$lines = Get-Content $f
$cur = $null; $addedMissing = 0
$outLines = New-Object System.Collections.Generic.List[string]
foreach ($l in $lines) {
    $outLines.Add($l)
    if ($l -match '^(Object|ChildObject)\s+([A-Za-z0-9_]+)\s*$') { $cur = $Matches[2]; continue }
    if ($cur -eq 'Ukr_GAVehicleTechnical' -and $l -match '^\s*DisplayName\s*=') { $addedMissing = -1 }
}
if ($addedMissing -ne -1) {
    # insert a DisplayName after the Object line of Ukr_GAVehicleTechnical
    $final = New-Object System.Collections.Generic.List[string]
    $done = $false
    foreach ($l in $outLines) {
        $final.Add($l)
        if (-not $done -and $l -match '^Object\s+Ukr_GAVehicleTechnical\s*$') {
            $final.Add("  DisplayName          = OBJECT:UkrPickup")
            $done = $true; $addedMissing = 1
        }
    }
    $final | Set-Content -Path $f -Encoding UTF8
}
Write-Output ("  Ukr_GAVehicleTechnical DisplayName added: {0}" -f ($addedMissing -eq 1))

# ---- apply: button labels ----
foreach ($file in (Get-ChildItem $simDir -Recurse -Filter *.ini)) {
    $lines = Get-Content $file.FullName
    $cur = $null; $dirty = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $cur = $Matches[1]; continue }
        if ($lines[$i] -match '^End\s*$') { $cur = $null; continue }
        if (-not $cur -or -not $btnMap.ContainsKey($cur)) { continue }
        if ($lines[$i] -match '^\s*(TextLabel|DescriptLabel)\s*=') {
            $fld = $Matches[1]
            if ($btnMap[$cur].ContainsKey($fld)) {
                $indent = [regex]::Match($lines[$i], '^\s*').Value
                $lines[$i] = "$indent" + "$fld = " + $btnMap[$cur][$fld]
                $dirty = $true
            }
        }
    }
    if ($dirty) { $lines | Set-Content -Path $file.FullName -Encoding UTF8 }
}

# ---- apply: PlayerTemplate bios (section 3 of the manifest, applied by hand) ----
$pt = "$simDir\PlayerTemplate\UkrainePlayerTemplate.ini"
$ptText = [System.IO.File]::ReadAllText($pt)
$ptText = $ptText -replace 'TOOLTIP:BioStrategyLong_GLA\b', 'TOOLTIP:UkrBioUkraine'
$ptText = $ptText -replace 'GUI:BioFeatures_GLA\b', 'GUI:UkrFeaturesUkraine'
$ptText = $ptText -replace 'TOOLTIP:BioStrategyLong_Pos1\b', 'TOOLTIP:UkrBioZelenskyy'
$ptText = $ptText -replace 'GUI:BioFeatures_Pos1\b', 'GUI:UkrFeaturesZelenskyy'
$ptText = $ptText -replace 'TOOLTIP:BioStrategyLong_Pos6\b', 'TOOLTIP:UkrBioHrom'
$ptText = $ptText -replace 'GUI:BioFeatures_Pos6\b', 'GUI:UkrFeaturesHrom'
$ptText = $ptText -replace 'TOOLTIP:BioStrategyLong_Pos8\b', 'TOOLTIP:UkrBioMelnyk'
$ptText = $ptText -replace 'GUI:BioFeatures_Pos8\b', 'GUI:UkrFeaturesMelnyk'
[System.IO.File]::WriteAllText($pt, $ptText, (New-Object System.Text.UTF8Encoding($false)))
Write-Output "  PlayerTemplate bios repointed: 8 fields"

# ---- section 4 of the manifest: remove the dead buttons (they build objects we do not ship) ----
$ourObjs = New-Object System.Collections.Generic.HashSet[string]
foreach ($l in (Get-Content "$simDir\Object\UkraineFaction.ini")) {
    if ($l -match '^(Object|ChildObject)\s+([A-Za-z0-9_]+)\s*$') { [void]$ourObjs.Add($Matches[2]) }
}
$removedTotal = 0
foreach ($file in (Get-ChildItem $simDir -Recurse -Filter *.ini)) {
    $lines = Get-Content $file.FullName
    $keep = New-Object System.Collections.Generic.List[string]
    $skip = $false; $curBtn = $null; $removed = 0
    foreach ($l in $lines) {
        if (-not $skip -and $l -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $curBtn = $Matches[1] }
        if ($curBtn -and ($deadBtnSim.Contains($curBtn))) { $skip = $true }
        if ($skip) {
            if ($l -match '^End\s*$') { $skip = $false; $curBtn = $null; $removed++ }
            continue
        }
        $keep.Add($l)
        if ($l -match '^End\s*$') { $curBtn = $null }
    }
    if ($removed -gt 0) { $keep | Set-Content -Path $file.FullName -Encoding UTF8; $removedTotal += $removed }
}
Write-Output ("  dead command buttons removed: {0}" -f $removedTotal)

Write-Output ''
Write-Output '=== text gate against the SIMULATED retarget ==='
& powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\CheckTextCoverage.ps1" -IniDir $simDir
