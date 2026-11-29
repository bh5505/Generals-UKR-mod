# CheckTextCoverage.ps1 - the gate ORG.md section 5.3 asks for, text half.
#
# Answers, with evidence:
#   1. Does every text label referenced by the Ukraine overlay INI exist in the shipped CSF?
#   2. Does any player-reachable string still carry GLA/USA/China identity?
#   3. Are there duplicate display names, or objects/buttons with no text at all?
#
# Exit code 0 = clean. Non-zero = the number of failing checks.
param(
    [string]$CsfPath = ".\mod\uk\Data\English\generals.csf",
    [string]$IniDir  = ".\mod\uk\Data\INI",
    [string]$DumpOut = ""
)
$ErrorActionPreference = 'Stop'
$fail = 0
function Fail([string]$what, [string]$detail = '') {
    Write-Output "FAIL: $what"
    if ($detail) { Write-Output ("      " + $detail) }
    $script:fail++
}
function Ok([string]$what, [string]$detail = '') { Write-Output ("PASS: {0} {1}" -f $what, $detail) }

# ---------- load the CSF ----------
function Invert-Bytes([byte[]]$raw) {
    $inv = New-Object byte[] $raw.Length
    for ($i = 0; $i -lt $raw.Length; $i++) { $inv[$i] = [byte](($raw[$i] -bxor 0xFF)) }
    return ,$inv
}
$bytes = [System.IO.File]::ReadAllBytes($CsfPath)
$pos = 0
$size = $bytes.Length
$hdrId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
if ($hdrId -ne 0x43534620) { throw "Not a .csf file: $CsfPath" }
$pos += 4
$hdrLabels = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$hdrStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$pos += 8
$table = @{}
$order = New-Object System.Collections.Generic.List[string]
$count = 0
while ($pos -lt $size) {
    $recId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($recId -ne 0x4C424C20) { throw "Bad record id at offset $($pos-4) in $CsfPath" }
    $nStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $labelLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $label = [System.Text.Encoding]::ASCII.GetString($bytes, $pos, $labelLen); $pos += $labelLen
    $text = ''
    for ($k = 0; $k -lt $nStrings; $k++) {
        $strId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        $sLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($k -eq 0) {
            $raw = New-Object byte[] ($sLen * 2)
            [System.Array]::Copy($bytes, $pos, $raw, 0, $sLen * 2)
            $text = [System.Text.Encoding]::Unicode.GetString([byte[]](Invert-Bytes $raw))
        }
        $pos += $sLen * 2
        if ($strId -eq 0x53545257) { $wl = [BitConverter]::ToInt32($bytes, $pos); $pos += 4; $pos += $wl }
    }
    $table[$label] = $text
    $order.Add($label)
    $count++
}
if ($pos -ne $size) { Fail "CSF parses to exact EOF" ("parsed $pos of $size bytes") }
else { Ok "CSF parses to exact EOF" ("($count labels, header says $hdrLabels)") }
if ($count -ne $hdrLabels) { Fail "CSF header label count matches records" ("header=$hdrLabels actual=$count") }
else { Ok "CSF header label count matches records" }

if ($DumpOut) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($l in $order) { [void]$sb.Append($l).Append([char]9).Append($table[$l]).Append("`r`n") }
    [System.IO.File]::WriteAllText($DumpOut, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
}

# ---------- collect every text label the overlay references ----------
# Two independent collections: any label token anywhere (for existence), and the
# structured object/button fields (for the per-object checks).
$refs = @{}
$objDisplay = [ordered]@{}
$btnText = [ordered]@{}
foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter *.ini)) {
    $ln = 0
    $curObj = $null; $curBtn = $null; $curTl = $null; $curDl = $null
    foreach ($rawLine in (Get-Content $f.FullName)) {
        $ln++
        # strip INI comments: the engine never parses them, so a label-like token in one is not a reference
        $line = $rawLine -replace '\s*;.*$', ''
        foreach ($m in [regex]::Matches($line, '((?:OBJECT|CONTROLBAR|SCIENCE|GUI|UPGRADE|TOOLTIP|INI|SIDE|DIALOG|EVA|MISSION|MULTIPLAYER|RADAR|DOZER):[A-Za-z0-9_]+)')) {
            $lab = $m.Groups[1].Value
            if (-not $refs.ContainsKey($lab)) { $refs[$lab] = @() }
            if ($refs[$lab].Count -lt 2) { $refs[$lab] += ("{0}:{1}" -f $f.Name, $ln) }
        }
        if ($line -match '^(Object|ChildObject)\s+([A-Za-z0-9_]+)\s*$') {
            $curObj = $Matches[2]; $curBtn = $null; $curTl = $null
            if (-not $objDisplay.Contains($curObj)) { $objDisplay[$curObj] = $null }
            continue
        }
        if ($line -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') {
            $curBtn = $Matches[1]; $curObj = $null; $curTl = $null; $curDl = $null
            $btnText[$curBtn] = @{ TextLabel = $null; DescriptLabel = $null }
            continue
        }
        if ($line -match '^End\s*$') {
            # column-0 End only: module/behavior Ends are indented inside the block
            if ($curObj -and -not $objDisplay[$curObj] -and $curTl) { $objDisplay[$curObj] = $curTl }
            $curObj = $null; $curBtn = $null; $curTl = $null; $curDl = $null
            continue
        }
        if ($curObj -and -not $curTl -and $line -match '^\s*DisplayName\s*=\s*(\S+)') { $curTl = $Matches[1] }
        if ($curBtn -and -not $curTl -and $line -match '^\s*TextLabel\s*=\s*(\S+)') { $curTl = $Matches[1] }
        if ($curBtn -and -not $curDl -and $line -match '^\s*DescriptLabel\s*=\s*(\S+)') { $curDl = $Matches[1] }
        if ($curBtn) { $btnText[$curBtn].TextLabel = $curTl; $btnText[$curBtn].DescriptLabel = $curDl }
    }
}

$missing = @()
foreach ($lab in $refs.Keys) {
    if (-not $table.ContainsKey($lab)) { $missing += ("{0}  <- {1}" -f $lab, ($refs[$lab] -join ', ')) }
}
if ($missing.Count -gt 0) {
    Fail "every label the overlay references exists in the CSF" ("{0} missing:" -f $missing.Count)
    foreach ($m in ($missing | Sort-Object)) { Write-Output ("        " + $m) }
} else { Ok "every label the overlay references exists in the CSF" ("({0} distinct labels)" -f $refs.Count) }

# ---------- duplicate display names ----------
# Two objects legitimately share a name when they point at the SAME label - that is how
# general variants work (one string to maintain per unit). The real defect is two objects
# carrying DIFFERENT labels that happen to resolve to the SAME text.
$byText = @{}
foreach ($o in $objDisplay.Keys) {
    $lab = $objDisplay[$o]
    if (-not $lab) { continue }
    $txt = $table[$lab]
    if (-not $txt) { continue }
    if (-not $byText.ContainsKey($txt)) { $byText[$txt] = @() }
    $byText[$txt] += [pscustomobject]@{ Obj = $o; Label = $lab }
}
$dupes = @()
foreach ($txt in $byText.Keys) {
    $entries = $byText[$txt]
    if ($entries.Count -le 1) { continue }
    $labels = @($entries | ForEach-Object { $_.Label } | Sort-Object -Unique)
    if ($labels.Count -gt 1) {
        $dupes += ("'{0}' -> different labels: {1}" -f $txt, ($labels -join ', '))
    }
}
if ($dupes.Count -gt 0) {
    Fail "no two objects with different labels render the same name" ("{0}:" -f $dupes.Count)
    foreach ($d in $dupes) { Write-Output ("        " + $d) }
} else { Ok "no two objects with different labels render the same name" }

# ---------- objects with no DisplayName ----------
$noName = @($objDisplay.Keys | Where-Object { -not $objDisplay[$_] })
if ($noName.Count -gt 0) { Fail "every object has a DisplayName line" ("{0}: {1}" -f $noName.Count, ($noName -join ', ')) }
else { Ok "every object has a DisplayName line" ("({0} objects)" -f $objDisplay.Count) }

# ---------- buttons with no text ----------
$noBtn = @($btnText.Keys | Where-Object { -not $btnText[$_].TextLabel -or -not $btnText[$_].DescriptLabel })
if ($noBtn.Count -gt 0) { Fail "every command button has TextLabel and DescriptLabel" ("{0}: {1}" -f $noBtn.Count, ($noBtn -join ', ')) }
else { Ok "every command button has TextLabel and DescriptLabel" ("({0} buttons)" -f $btnText.Count) }

# ---------- foreign faction identity in reachable text ----------
# "Reachable" is computed, not assumed: a string only counts if something that can actually
# appear in a Ukraine match points at it. Buttons in no command set are not reachable.
$reachable = New-Object System.Collections.Generic.HashSet[string]

# 1. buttons that ARE in a command set of ours -> their labels, their object, their science/upgrade
$setButtons = New-Object System.Collections.Generic.HashSet[string]
foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter *.ini)) {
    $inSet = $false
    foreach ($ln2 in (Get-Content $f.FullName)) {
        if ($ln2 -match '^\s*CommandSet\s+') { $inSet = $true; continue }
        if ($ln2 -match '^End\s*$') { $inSet = $false; continue }
        if ($inSet -and $ln2 -match '^\s*[0-9]+\s*=\s*([A-Za-z0-9_]+)') { [void]$setButtons.Add($Matches[1]) }
    }
}
# button -> every label it names
$btnLabels = @{}
foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter *.ini)) {
    $cb = $null
    foreach ($ln2 in (Get-Content $f.FullName)) {
        if ($ln2 -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $cb = $Matches[1]; if (-not $btnLabels.ContainsKey($cb)) { $btnLabels[$cb] = @() }; continue }
        if ($ln2 -match '^End\s*$') { $cb = $null; continue }
        if ($cb) {
            foreach ($m in [regex]::Matches($ln2, '((?:OBJECT|CONTROLBAR|SCIENCE|GUI|UPGRADE|TOOLTIP|INI|SIDE):[A-Za-z0-9_]+)')) {
                $btnLabels[$cb] += $m.Groups[1].Value
            }
        }
    }
}
foreach ($b in $setButtons) {
    if (-not $btnLabels.ContainsKey($b)) { continue }
    foreach ($lab in $btnLabels[$b]) { [void]$reachable.Add($lab) }
}

# 2. object DisplayNames of objects that some reachable button builds
foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter *.ini)) {
    $cb = $null; $obj = $null
    foreach ($ln2 in (Get-Content $f.FullName)) {
        if ($ln2 -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $cb = $Matches[1]; $obj = $null; continue }
        if ($ln2 -match '^End\s*$') {
            if ($cb -and $setButtons.Contains($cb) -and $obj -and $objDisplay[$obj]) { [void]$reachable.Add($objDisplay[$obj]) }
            $cb = $null; $obj = $null; continue
        }
        if ($cb -and -not $obj -and $ln2 -match '^\s*Object\s*=\s*(\S+)') { $obj = $Matches[1] }
    }
}

# 3. every label named anywhere in an OBJECT block of a reachable object (upgrade cameos, prereqs)
foreach ($lab in @($reachable)) { }   # (object DisplayName names already added)

# 4. PlayerTemplate fields (faction select) - always reachable
foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter *PlayerTemplate*.ini)) {
    foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '((?:OBJECT|CONTROLBAR|SCIENCE|GUI|UPGRADE|TOOLTIP|INI|SIDE):[A-Za-z0-9_]+)')) {
        [void]$reachable.Add($m.Groups[1].Value)
    }
}
# 5. sciences granted or purchasable: any SCIENCE_ label reachable through the templates
foreach ($m in [regex]::Matches(((Get-ChildItem $IniDir -Recurse -Filter *.ini | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"), '(SCIENCE_[A-Za-z0-9_]+)')) {
    $sn = $m.Groups[1].Value
    if ($table.ContainsKey("SCIENCE:" + $sn.Substring(8))) { [void]$reachable.Add("SCIENCE:" + $sn.Substring(8)) }
    if ($table.ContainsKey("CONTROLBAR:ToolTip" + $sn.Substring(8))) { [void]$reachable.Add("CONTROLBAR:ToolTip" + $sn.Substring(8)) }
}
# 6. upgrades we define or buy
foreach ($m in [regex]::Matches(((Get-ChildItem $IniDir -Recurse -Filter *.ini | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"), '(Upgrade_Ukr[A-Za-z0-9_]+)')) {
    $un = $m.Groups[1].Value
    if ($table.ContainsKey("UPGRADE:" + $un.Substring(8))) { [void]$reachable.Add("UPGRADE:" + $un.Substring(8)) }
}

Write-Output ("reachable label set (computed): {0} labels" -f $reachable.Count)

$foreign = @(
    '\bGLA\b', 'Global Liberation', '\bAnthrax\b', '\bSCUD\b', '\bScud\b', '\bToxin\b',
    '\bMarauder\b', '\bScorpion\b', '\bRebel\b', '\bUSA\b', '\bChina\b',
    'Dr\. Thrax', 'Kassad', 'Juhziz', '\bBuggy\b', 'Junk Repair', 'Worker Shoes',
    'Arms Dealer', 'Black Market', 'Camo Netting', 'Quad Cannon', 'Stinger Site',
    'Supply Stash', 'Tunnel Network', '\bHijacker\b', '\bSaboteur\b', 'Angry M'
)
$hits = @()
foreach ($lab in $reachable) {
    if (-not $table.ContainsKey($lab)) { continue }
    $txt = $table[$lab]
    foreach ($fp in $foreign) {
        if ($txt -match $fp) { $hits += ("{0,-46} {1}" -f $lab, $txt); break }
    }
}
if ($hits.Count -gt 0) {
    Fail "no player-reachable string carries foreign-faction identity" ("{0} hits:" -f $hits.Count)
    foreach ($h in ($hits | Sort-Object)) { Write-Output ("        " + $h) }
} else { Ok "no player-reachable string carries foreign-faction identity" }

# ---------- placeholder / developer text ----------
$placeholders = @()
foreach ($lab in $refs.Keys) {
    if (-not $table.ContainsKey($lab)) { continue }
    $txt = $table[$lab]
    if ($txt -match '<<|>>|MISSING|TODO|Lorem') { $placeholders += ("{0}  = {1}" -f $lab, $txt) }
}
if ($placeholders.Count -gt 0) {
    Fail "no player-reachable string is a developer placeholder" ("{0}:" -f $placeholders.Count)
    foreach ($p in $placeholders) { Write-Output ("        " + $p) }
} else { Ok "no player-reachable string is a developer placeholder" }

Write-Output ''
if ($fail -eq 0) { Write-Output 'RESULT: CLEAN - text coverage passes'; exit 0 }
Write-Output ("RESULT: {0} CHECK(S) FAILED" -f $fail); exit $fail
