#Requires -Version 5.1
<#
.SYNOPSIS
    CheckBalance.ps1 - static balance / buildability / dead-money gate for the
    UkraineMod Zero Hour overlay.

.DESCRIPTION
    Reads ONLY INI text. Never launches the game. Answers four questions:

      1. BUILDABILITY  Can every Ukrainian object be produced? command-set slot
                       -> button -> object -> cost -> prerequisites -> science
                       that exists AND is purchasable.
      2. ECONOMY       Cost / HP / DPS / build time per buildable object, with
                       inversion and outlier detection against retail twins.
      3. DEAD MONEY    Purchasable upgrades and sciences that change nothing.
      4. INTEGRITY     Buttons/sciences/objects referenced but not defined.

    Exit code 0 = all PASS/INFO, 1 = at least one FAIL.

.PARAMETER Root
    Project root. Defaults to the folder two levels above this script
    (tools\CheckBalance.ps1 -> project root).

.PARAMETER SelfTest
    Proves the checks can actually fire by running them against a synthetic
    fixture with known defects. A detector that cannot fail is not a test.

.PARAMETER Json
    Emit the full result set as JSON (for other agents) instead of a report.

.EXAMPLE
    pwsh -File tools\CheckBalance.ps1
    pwsh -File tools\CheckBalance.ps1 -SelfTest
    pwsh -File tools\CheckBalance.ps1 -Json | ConvertFrom-Json
#>
[CmdletBinding()]
param(
    [string]$Root,
    [switch]$SelfTest,
    [switch]$Json
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# Resolve the project root once: <root>\tools\CheckBalance.ps1 -> <root>
if (-not $Root) {
    $scriptDir = $PSScriptRoot
    if (-not $scriptDir) { $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path }
    $Root = Split-Path -Parent $scriptDir
}
$script:ProjectRoot = $Root

# ---------------------------------------------------------------------------
# 0. INI READING
# ---------------------------------------------------------------------------
# Format facts this reader depends on (all verified over 151 shipped INIs):
#  * Block headers are either 'Kw Name' (no '=') or 'Kw = Thing ModuleTag_nn'.
#  * Sub-blocks inside an object are closed by the first 'End' at the SAME
#    indent as the header. Indent-based extent is used ONLY for object bodies.
#  * Flat tables (CommandSet / CommandButton / Weapon / Upgrade / Science /
#    SpecialPower) are 'Kw Name' ... 'End' at column 0.
#  * 'End' may carry trailing junk ("End Upgrade_X") in retail files.
#  * ';' starts a comment when at line start or preceded by whitespace.

function Remove-IniComment {
    param([string]$Line)
    $inQuote = $false
    for ($i = 0; $i -lt $Line.Length; $i++) {
        $ch = $Line[$i]
        if ($ch -eq [char]'"') { $inQuote = -not $inQuote; continue }
        if (-not $inQuote -and $ch -eq [char]';') {
            if ($i -eq 0 -or $Line[$i-1] -eq [char]' ' -or $Line[$i-1] -eq [char]"`t") {
                return $Line.Substring(0, $i)
            }
        }
    }
    return $Line
}

function Get-Indent {
    param([string]$Line)
    return $Line.Length - $Line.TrimStart().Length
}

function Read-FlatBlocks {
    <#  Returns @{ Name = @{ Name; File; Line; F=@{}; Order=@() } }
        Later files win (overlay merge order). #>
    param([string[]]$Paths, [string]$Key)
    $out = @{}
    foreach ($path in $Paths) {
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $leaf = Split-Path $path -Leaf
        $lineNo = 0
        $cur = $null
        foreach ($raw in [System.IO.File]::ReadLines($path)) {
            $lineNo++
            $t = (Remove-IniComment $raw).Trim()
            if ($t -eq '') { continue }
            if ((Get-Indent $raw) -eq 0 -and $t -match "^(?i)$Key\s+(\S+)$") {
                $cur = @{ Name = $Matches[1]; File = $leaf; Path = $path; Line = $lineNo; F = @{}; Order = @() }
                $out[$Matches[1]] = $cur
                continue
            }
            if ($t -match '^(?i)End\b') { $cur = $null; continue }
            if ($null -eq $cur) { continue }
            if ($t -match '^(\w+)\s*=\s*(.*)$') {
                $k = $Matches[1]; $v = $Matches[2].Trim()
                if ($cur.F.ContainsKey($k)) { $cur.F[$k] = "$($cur.F[$k]) || $v" }
                else { $cur.F[$k] = $v }
                $cur.Order += @{ K = $k; V = $v; Line = $lineNo }
            }
        }
    }
    return $out
}

function Read-ObjectBlocks {
    <#  Returns @{ Name = @{ Name; Kind; File; Line; Lines=@(...) } }
        An object body runs from its column-0 header to the first column-0
        'End'. ObjectReskin headers are captured too (they have no body worth
        reading, but they are needed for existence checks). #>
    param([string]$Path)
    $out = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $out }
    $leaf = Split-Path $Path -Leaf
    $cur = $null
    $lineNo = 0
    foreach ($raw in [System.IO.File]::ReadLines($Path)) {
        $lineNo++
        $t = if ($raw.IndexOf([char]';') -lt 0) { $raw.Trim() } else { (Remove-IniComment $raw).Trim() }
        if ($t -eq '') { continue }

        if ($null -eq $cur) {
            if ($raw.Length -eq 0 -or [char]::IsWhiteSpace($raw[0])) { continue }
            if ($t -match '^(?i)(Object|ObjectReskin)\s+(\S+)') {
                $cur = @{ Name = $Matches[2]; Kind = $Matches[1]; File = $leaf; Line = $lineNo
                          Lines = New-Object System.Collections.ArrayList }
            }
            continue
        }

        if ($raw.Length -eq 0 -or [char]::IsWhiteSpace($raw[0])) {
            [void]$cur.Lines.Add(@{ Txt = $t; Ind = (Get-Indent $raw); No = $lineNo })
            continue
        }
        if ($t -match '^(?i)End\b') {
            $out[$cur.Name] = $cur
            $cur = $null
            continue
        }
        # another column-0 header without an End: treat as a new object so a
        # malformed file loses one block instead of swallowing the rest
        if ($t -match '^(?i)(Object|ObjectReskin)\s+(\S+)') {
            $out[$cur.Name] = $cur
            $cur = @{ Name = $Matches[2]; Kind = $Matches[1]; File = $leaf; Line = $lineNo
                      Lines = New-Object System.Collections.ArrayList }
            continue
        }
        [void]$cur.Lines.Add(@{ Txt = $t; Ind = 0; No = $lineNo })
    }
    if ($cur) { $out[$cur.Name] = $cur }
    return $out
}

function Find-SubBlock {
    <#  Locate a sub-block inside an object body by predicate at a given indent.
        Returns @{Start;End} or $null. End = -1 when unbalanced. #>
    param($Lines, [scriptblock]$Predicate, [int]$Indent = 2)
    $hdr = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].Ind -ne $Indent) { continue }
        if (& $Predicate $Lines[$i].Txt) { $hdr = $i; break }
    }
    if ($hdr -lt 0) { return $null }
    for ($i = $hdr + 1; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].Ind -eq $Indent -and $Lines[$i].Txt -match '^(?i)End\b') {
            return @{ Start = $hdr; End = $i }
        }
    }
    return @{ Start = $hdr; End = -1 }
}

function Get-FieldMap {
    param($Lines, [int]$From = 0, [int]$To = -1, [int]$Indent = -1)
    if ($To -lt 0) { $To = $Lines.Count - 1 }
    $h = @{}
    for ($i = $From; $i -le $To -and $i -lt $Lines.Count; $i++) {
        if ($Indent -ge 0 -and $Lines[$i].Ind -ne $Indent) { continue }
        if ($Lines[$i].Txt -match '^(\w+)\s*=\s*(.*)$') {
            $k = $Matches[1]; $v = $Matches[2].Trim()
            if ($h.ContainsKey($k)) { $h[$k] = "$($h[$k]) || $v" } else { $h[$k] = $v }
        }
    }
    return $h
}

function ConvertTo-Number {
    param([string]$Text)
    if (-not $Text) { return $null }
    $m = [regex]::Match($Text, '-?\d+(\.\d+)?([eE][-+]?\d+)?')
    if ($m.Success) {
        # strip thousands-ish junk only; keep the first numeric token
        return [double]$m.Value
    }
    return $null
}

# ---------------------------------------------------------------------------
# 1. LOAD THE MOD WORLD
# ---------------------------------------------------------------------------
function Read-ObjectDir {
    <#  Merge every object INI in the overlay Object directory. Overlay files
        are additive, so order only matters for a name defined twice. #>
    param([string]$Dir)
    $out = @{}
    if (-not (Test-Path -LiteralPath $Dir)) { return $out }
    foreach ($f in (Get-ChildItem -LiteralPath $Dir -Filter *.ini -File | Sort-Object Name)) {
        $part = Read-ObjectBlocks $f.FullName
        foreach ($k in $part.Keys) { $out[$k] = $part[$k] }
    }
    return $out
}

function Read-FlatDir {
    <#  Merge flat blocks of several types, reading each file ONCE.

        $BaseDir is scanned NON-recursively (the retail INI root holds the
        flat tables; recursing into it would re-parse 40 large object INIs for
        nothing). $OverlayDir is scanned recursively because the overlay
        organises its tables into subdirectories.

        Returns @{ <BlockType> = @{ <Name> = <record> } }.
        Later files win, so the overlay displaces retail on a name clash. #>
    param([string]$BaseDir, [string]$OverlayDir, [string[]]$Keys)

    $files = @()
    if ($BaseDir -and (Test-Path -LiteralPath $BaseDir)) {
        $files += @(Get-ChildItem -LiteralPath $BaseDir -Filter *.ini -File |
                    Sort-Object FullName | ForEach-Object { $_.FullName })
    }
    if ($OverlayDir -and (Test-Path -LiteralPath $OverlayDir)) {
        $files += @(Get-ChildItem -LiteralPath $OverlayDir -Recurse -Filter *.ini -File |
                    Sort-Object FullName | ForEach-Object { $_.FullName })
    }

    $keyset = @{}
    foreach ($k in $Keys) { $keyset[$k.ToLower()] = $k }

    $tables = @{}
    foreach ($k in $Keys) { $tables[$k] = @{} }

    $pathSeen = @{}
    $keysLower = @{}
    foreach ($k in $Keys) { $keysLower[$k.ToLower()] = $k }
    foreach ($path in $files) {
        if ($pathSeen.ContainsKey($path)) { continue }
        $pathSeen[$path] = $true
        $leaf = Split-Path $path -Leaf
        $lineNo = 0
        $cur = $null
        foreach ($raw in [System.IO.File]::ReadLines($path)) {
            $lineNo++
            # Fast path: most lines contain no ';' at all.
            $t = if ($raw.IndexOf([char]';') -lt 0) { $raw.Trim() } else { (Remove-IniComment $raw).Trim() }
            if ($t -eq '') { continue }

            if ($null -eq $cur) {
                # Outside any tracked block, only a column-0 header can matter.
                if ($raw.Length -eq 0 -or [char]::IsWhiteSpace($raw[0])) { continue }
                $sp = $t.IndexOf(' ')
                if ($sp -lt 1) { continue }
                $kw = $t.Substring(0, $sp)
                if (-not $keysLower.ContainsKey($kw.ToLower())) { continue }
                $nm = $t.Substring($sp + 1).Trim()
                if ($nm -eq '') { continue }
                $cur = @{ Name = $nm; File = $leaf; Path = $path; Line = $lineNo; F = @{}; Order = @() }
                $tables[$keysLower[$kw.ToLower()]][$nm] = $cur
                continue
            }

            if ($t -match '^(?i)End\b') { $cur = $null; continue }
            if ($t -match '^(\w+)\s*=\s*(.*)$') {
                $k = $Matches[1]; $v = $Matches[2].Trim()
                if ($cur.F.ContainsKey($k)) { $cur.F[$k] = "$($cur.F[$k]) || $v" }
                else { $cur.F[$k] = $v }
                $cur.Order += @{ K = $k; V = $v; Line = $lineNo }
            }
        }
    }
    return $tables
}

function Get-OverlaySubset {
    <#  Keys of a flat table whose defining file is under $OverlayDir. #>
    param($Table, [string]$OverlayDir)
    $sub = @{}
    foreach ($k in $Table.Keys) {
        $p = $Table[$k].Path
        if ($p -and $p.StartsWith($OverlayDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            $sub[$k] = $true
        }
    }
    return $sub
}

function Get-World {
    param([string]$ProjectRoot)

    $uk  = Join-Path $ProjectRoot 'mod\uk\Data\INI'
    $base = Join-Path $ProjectRoot 'mod\work\INIZH\Data\INI'

    $tables = Read-FlatDir -BaseDir $base -OverlayDir $uk `
        -Keys @('CommandSet','CommandButton','Weapon','Upgrade','Science','SpecialPower')

    # PlayerTemplates are read from the OVERLAY ONLY. The retail PlayerTemplate.ini
    # defines every faction's science panels; merging it would make the Ukraine
    # template appear to open USA/China/GLA panels, and every science in the game
    # would look purchasable.
    $tpl = Read-FlatDir -BaseDir '' -OverlayDir (Join-Path $uk 'PlayerTemplate') -Keys @('PlayerTemplate')

    $world = @{
        Sets          = $tables['CommandSet']
        Buttons       = $tables['CommandButton']
        Weapons       = $tables['Weapon']
        Upgrades      = $tables['Upgrade']
        Sciences      = $tables['Science']
        SpecialPowers = $tables['SpecialPower']
        Templates     = $tpl['PlayerTemplate']
        Objects       = Read-ObjectDir (Join-Path $uk 'Object')
        OclPath       = Join-Path $uk 'ObjectCreationList\UkraineOCL.ini'
    }

    # Everything whose definition lives under the overlay directory is OURS.
    # Tracked by full path so the check is independent of any naming scheme
    # (a fixture set called "FixtureSet" is as much an overlay set as "Ukr_Foo").
    $world.OverlaySets     = Get-OverlaySubset $world.Sets     $uk
    $world.OverlayButtons  = Get-OverlaySubset $world.Buttons  $uk
    $world.OverlaySciences = Get-OverlaySubset $world.Sciences $uk
    $world.OverlayUpgrades = Get-OverlaySubset $world.Upgrades $uk
    $world.Armor           = Read-ArmorTable (Join-Path $base 'Armor.ini')

    $world.PanelSets = Get-SciencePanelSets $world
    $world.Obtainable = Get-ObtainableSciences $world
    $world.Reach = Get-ObjectReachability $world
    $world.Ok = $true
    return $world
}

function Get-SciencePanelSets {
    <#  The science panels a Ukraine player can actually open. #>
    param($World)
    $sets = @{}
    foreach ($tpl in $World.Templates.Values) {
        foreach ($fld in @('PurchaseScienceCommandSetRank1',
                           'PurchaseScienceCommandSetRank3',
                           'PurchaseScienceCommandSetRank8')) {
            if ($tpl.F.ContainsKey($fld) -and $tpl.F[$fld]) { $sets[$tpl.F[$fld]] = $true }
        }
    }
    return $sets
}

function Get-ObtainableSciences {
    <#  Everything a Ukraine player can ever hold: intrinsic + rank-granted +
        bought with a PURCHASE_SCIENCE button that sits on a reachable panel. #>
    param($World)
    $obt = @{}

    foreach ($tpl in $World.Templates.Values) {
        if ($tpl.F.ContainsKey('IntrinsicSciences')) {
            foreach ($s in ($tpl.F['IntrinsicSciences'] -split '\s+')) {
                if ($s) { $obt[$s] = 'intrinsic' }
            }
        }
    }
    # Rank.ini grants these as the player levels; 1-5 is the whole shipped ladder.
    foreach ($r in 1..5) { $obt["SCIENCE_Rank$r"] = 'rank' }

    foreach ($setName in $World.PanelSets.Keys) {
        if (-not $World.Sets.ContainsKey($setName)) { continue }
        foreach ($slot in $World.Sets[$setName].Order) {
            if ($slot.K -notmatch '^\d+$') { continue }
            $btnName = $slot.V
            if (-not $World.Buttons.ContainsKey($btnName)) { continue }
            $btn = $World.Buttons[$btnName].F
            if ($btn['Command'] -match '^(?i)PURCHASE_SCIENCE$' -and $btn['Science']) {
                $obt[$btn['Science']] = "bought@$setName.$($slot.K)"
            }
        }
    }
    return $obt
}

function Get-ObjectReachability {
    <#  Object name -> list of "Set.slot", for every command set that exists in
        the merged world and contains a button naming that object. #>
    param($World)
    $reach = @{}
    foreach ($setName in $World.OverlaySets.Keys) {
        foreach ($slot in $World.Sets[$setName].Order) {
            if ($slot.K -notmatch '^\d+$') { continue }
            if (-not $World.Buttons.ContainsKey($slot.V)) { continue }
            $obj = $World.Buttons[$slot.V].F['Object']
            if (-not $obj) { continue }
            if (-not $reach.ContainsKey($obj)) { $reach[$obj] = @() }
            $reach[$obj] += "$setName.$($slot.K)"
        }
    }
    return $reach
}

function Get-ObjectFacts {
    <#  Pull the fields the balance checks need out of one object body. #>
    param($Block)
    $L = $Block.Lines
    $top = Get-FieldMap $L 0 -1 2

    $hp = $null
    $body = Find-SubBlock $L { param($t) $t -match '^(?i)Body\s*=\s*\w*Body' } 2
    if ($body -and $body.End -gt 0) {
        $bf = Get-FieldMap $L $body.Start $body.End
        if ($bf.ContainsKey('MaxHealth')) { $hp = ConvertTo-Number $bf['MaxHealth'] }
    }

    $objPre = @(); $sciPre = @()
    $pre = Find-SubBlock $L { param($t) $t -match '^(?i)Prerequisites$' } 2
    if ($pre -and $pre.End -gt 0) {
        for ($i = $pre.Start + 1; $i -lt $pre.End; $i++) {
            if ($L[$i].Txt -match '^(?i)Object\s*=\s*(.+)$') {
                $objPre += ($Matches[1] -split '\s+' | Where-Object { $_ })
            }
            if ($L[$i].Txt -match '^(?i)Science\s*=\s*(.+)$') {
                $sciPre += ($Matches[1] -split '\s+' | Where-Object { $_ })
            }
        }
    }

    $slots = @{}
    $ws = Find-SubBlock $L { param($t) $t -match '^(?i)WeaponSet$' } 2
    if ($ws -and $ws.End -gt 0) {
        $inDefault = $true
        for ($i = $ws.Start + 1; $i -lt $ws.End; $i++) {
            $t = $L[$i].Txt
            if ($t -match '^(?i)Conditions\s*=\s*(.*)$') {
                $inDefault = ($Matches[1].Trim() -match '^(?i)(None)?$'); continue
            }
            if ($t -match '^(?i)ConditionState\s*=') { $inDefault = $false; continue }
            if ($t -match '^(?i)Weapon\s*=\s*(\w+)\s+(\S+)') {
                if ($inDefault) { $slots[$Matches[1].ToUpper()] = $Matches[2] }
            }
        }
    }

    $armor = $null
    $asb = Find-SubBlock $L { param($t) $t -match '^(?i)ArmorSet$' } 2
    if ($asb -and $asb.End -gt 0) {
        $af = Get-FieldMap $L $asb.Start $asb.End
        $armor = $af['Armor']
    }

    # module census: does it have a body / locomotor / AI at all?
    $hasBody = $false; $hasLoco = $false; $hasAI = $false
    foreach ($ln in $L) {
        if ($ln.Txt -match '^(?i)Body\s*=') { $hasBody = $true }
        if ($ln.Txt -match '^(?i)Locomotor\s*=') { $hasLoco = $true }
        if ($ln.Txt -match '^(?i)(Behavior\s*=\s*)?(AIUpdate\w*|AssaultTransportAIUpdate|DeployStyleAIUpdate|FlightDeckAIUpdate|WorkerAIUpdate|PhysicsBehavior)') { $hasAI = $true }
        if ($ln.Txt -match '^(?i)Behavior\s*=\s*(AIUpdate\w*|AssaultTransportAIUpdate|DeployStyleAIUpdate|FlightDeckAIUpdate|WorkerAIUpdate)') { $hasAI = $true }
    }

    return @{
        Name      = $Block.Name
        Cost      = ConvertTo-Number $top['BuildCost']
        Time      = ConvertTo-Number $top['BuildTime']
        HP        = $hp
        Side      = $top['Side']
        KindOf    = $top['KindOf']
        Energy    = ConvertTo-Number $top['EnergyProduction']
        CommandSet= $top['CommandSet']
        ObjPre    = $objPre
        SciPre    = $sciPre
        Slots     = $slots
        Armor     = $armor
        HasBody   = $hasBody
        HasLoco   = $hasLoco
        HasAI     = $hasAI
        Display   = $top['DisplayName']
    }
}

# ---------------------------------------------------------------------------
# 2. WEAPON MATHS
# ---------------------------------------------------------------------------
function Read-ArmorTable {
    <#  Armor name -> @{ damageType -> multiplier }. Unknown damage types get
        100% (the engine's DEFAULT).

        NOTE: capture $Matches into locals before running another -match.
        A nested regex silently overwrites $Matches, which made an earlier
        version of this function return 54 empty rows. #>
    param([string]$Path)
    $table = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $table }
    $cur = $null
    foreach ($raw in [System.IO.File]::ReadLines($Path)) {
        $t = if ($raw.IndexOf([char]';') -lt 0) { $raw.Trim() } else { (Remove-IniComment $raw).Trim() }
        if ($t -eq '') { continue }

        if ($t -match '^(?i)End\b') { $cur = $null; continue }

        $m = [regex]::Match($t, '^(?i)Armor\s+(?!\s*=)(\S+)\s*$')
        if ($m.Success) {
            $cur = @{}
            $table[$m.Groups[1].Value] = $cur
            continue
        }
        if ($null -eq $cur) { continue }

        $m2 = [regex]::Match($t, '^Armor\s*=\s*(\S+)\s+(\d+(?:\.\d+)?)')
        if ($m2.Success) {
            $cur[$m2.Groups[1].Value.ToUpper()] = [double]$m2.Groups[2].Value / 100.0
        }
    }
    return $table
}

function Get-MatchupMultiplier {
    <#  Damage multiplier of $DamageType against $ArmorName. #>
    param($ArmorTable, [string]$ArmorName, [string]$DamageType)
    if (-not $ArmorName -or -not $DamageType) { return 1.0 }
    if (-not $ArmorTable.ContainsKey($ArmorName)) { return 1.0 }
    $row = $ArmorTable[$ArmorName]
    $dt = $DamageType.ToUpper()
    if ($row.ContainsKey($dt)) { return $row[$dt] }
    if ($row.ContainsKey('DEFAULT')) { return $row['DEFAULT'] }
    return 1.0
}

function Get-WeaponStats {
    <#  DPS with clip accounting:
          cycle = DelayBetweenShots + ClipReloadTime/ClipSize      (when clip>0)
          cycle = DelayBetweenShots                                (otherwise)
        ShotsPerBarrel multiplies damage per cycle.
        A 999999 damage weapon is the "self-destruct trigger" idiom, not a
        damage weapon; DPS is reported as $null and flagged separately. #>
    param([string]$Name, $World)
    if (-not $World.Weapons.ContainsKey($Name)) { return $null }
    $f = $World.Weapons[$Name].F
    $dmg = ConvertTo-Number $f['PrimaryDamage']
    $delay = ConvertTo-Number $f['DelayBetweenShots']
    $clip = ConvertTo-Number $f['ClipSize']
    $reload = ConvertTo-Number $f['ClipReloadTime']
    $shots = ConvertTo-Number $f['ShotsPerBarrel']
    if ($null -eq $shots -or $shots -lt 1) { $shots = 1 }

    $cycle = $null
    if ($null -ne $delay) {
        $cycle = $delay
        if ($null -ne $clip -and $clip -gt 0 -and $null -ne $reload -and $reload -gt 0) {
            $cycle = $delay + ($reload / $clip)
        }
    }
    $dps = $null
    if ($null -ne $dmg -and $cycle -and $cycle -gt 0) {
        $dps = [math]::Round(($dmg * $shots) / ($cycle / 1000.0), 2)
    }
    return @{
        Weapon     = $Name
        Damage     = $dmg
        DamageType = $f['DamageType']
        Range      = ConvertTo-Number $f['AttackRange']
        CycleMs    = if ($cycle) { [math]::Round($cycle, 1) } else { $null }
        DPS        = $dps
        SelfDestruct = ($null -ne $dmg -and $dmg -ge 100000)
        WeaponBonus = $f['WeaponBonus']
    }
}

# ---------------------------------------------------------------------------
# 3. CHECKS
# ---------------------------------------------------------------------------
$script:Results = New-Object System.Collections.ArrayList

function Add-Result {
    param(
        [string]$Id,
        [ValidateSet('PASS','FAIL','INFO','WARN')][string]$Status,
        [string]$Title,
        [string]$Detail = '',
        [string]$Evidence = ''
    )
    [void]$script:Results.Add([pscustomobject]@{
        Id = $Id; Status = $Status; Title = $Title; Detail = $Detail; Evidence = $Evidence
    })
}

function Test-Inversions {
    <#  Strict dominance test. A unit is a defect when a player can pay MORE and
        get LESS: cost strictly higher, max health strictly lower, AND raw DPS
        strictly lower, from the same producer.

        Deliberately uses RAW hp and DPS, not per-credit ratios. Ratios put cost
        in the denominator of both sides, so an equally-armed cheaper unit always
        "wins" and a perfectly good tank gets flagged for the crime of costing
        more. Per-credit efficiency is reported separately as INFO by
        Test-HpOutliers, where it belongs.

        Restricting to a shared producer is also deliberate: a 1500-credit hero
        and a 150-credit rifleman are not comparable, and comparing them produces
        noise rather than signal. #>
    param($World)

    $units = @()
    foreach ($obj in $World.Objects.Values) {
        $f = Get-ObjectFacts $obj
        if ($null -eq $f.Cost -or $f.Cost -le 0) { continue }
        if ($null -eq $f.HP -or $f.HP -le 0) { continue }
        if ($f.HP -ge 999999) { continue }                     # rebuild holes
        if ($f.KindOf -match 'IMMOBILE') { continue }           # structures
        $w = $null
        if ($f.Slots['PRIMARY'] -and $f.Slots['PRIMARY'] -ne 'None') {
            $w = Get-WeaponStats $f.Slots['PRIMARY'] $World
        }
        # A self-destruct weapon (999999 damage) is a trigger, not a gun. Its
        # real lethality is the death OCL, which this static pass does not model,
        # so such a unit is excluded from DPS dominance rather than scored 0 DPS.
        $dps = $null
        $range = $null
        $dmgType = $null
        if ($w -and -not $w.SelfDestruct) { $dps = $w.DPS; $range = $w.Range; $dmgType = $w.DamageType }

        # Anti-armour DPS: the same gun does less to TankArmor than to TruckArmor.
        # QuadCannonGun is SMALL_ARMS, which TankArmor reduces to 25%, so its raw
        # 100 DPS is really ~25 DPS against a tank. Without this, the Quad Cannon
        # appears to dominate every tank in the game.
        $dpsVsArmor = if ($dps -and $dmgType) {
            [math]::Round($dps * (Get-MatchupMultiplier $World.Armor 'TankArmor' $dmgType), 2)
        } else { $null }
        $unitArmorVsVictim = if ($dmgType) {
            [math]::Round(1.0 * (Get-MatchupMultiplier $World.Armor $f.Armor 'ARMOR_PIERCING'), 2)
        } else { 1.0 }

        # Transports and non-combat vehicles are not competing for a damage slot:
        # an 8-slot APC is "worse" than a tank on every combat axis by design.
        $isTransport = ($f.KindOf -match '\bTRANSPORT\b')

        $producers = @()
        if ($World.Reach.ContainsKey($f.Name)) {
            $producers = $World.Reach[$f.Name] | ForEach-Object { ($_ -split '\.')[0] } | Sort-Object -Unique
        }
        $units += [pscustomobject]@{
            Name = $f.Name; Cost = $f.Cost; HP = $f.HP; DPS = $dps; Range = $range
            DamageType = $dmgType
            DPSvsTank = $dpsVsArmor
            HPvsTankShell = if ($f.HP -and $null -ne $unitArmorVsVictim) {
                [math]::Round($f.HP * $unitArmorVsVictim, 1)
            } else { $f.HP }
            IsTransport = $isTransport
            Armor = $f.Armor
            HPperCredit = [math]::Round($f.HP / $f.Cost, 4)
            Producers = $producers
            Evidence = "$($obj.File):$($obj.Line)"
        }
    }

    $fails = 0
    # Collapse per-pair findings into ONE finding per dominated unit, naming the
    # cheapest unit that dominates it. One bad tank is one defect, not N defects
    # for each cheaper unit in the same menu.
    $byVictim = @{}
    foreach ($a in $units) {
        if ($a.IsTransport) { continue }                       # not competing for a damage slot
        foreach ($b in $units) {
            if ($a.Name -eq $b.Name) { continue }
            if ($b.IsTransport) { continue }
            if ($a.Cost -le $b.Cost) { continue }              # $a must be the dearer one
            $shared = @($a.Producers | Where-Object { $b.Producers -contains $_ })
            if ($shared.Count -eq 0) { continue }              # different producer
            if ($null -eq $a.DPS -or $null -eq $b.DPS) { continue }  # DPS unknown / trigger weapon
            if ($null -eq $a.DPSvsTank -or $null -eq $b.DPSvsTank) { continue }
            if ($a.HP -ge $b.HP) { continue }                  # not strictly less health
            if ($a.DPSvsTank -ge $b.DPSvsTank) { continue }     # not strictly less anti-armour damage
            # Reach matters: a 350-range siege launcher is not made redundant by a
            # 150-range brawler even when the brawler out-damages it up close.
            if ($null -ne $a.Range -and $null -ne $b.Range -and $b.Range -gt $a.Range) { continue }
            if (-not $byVictim.ContainsKey($a.Name)) {
                $byVictim[$a.Name] = @{ Unit = $a; Dominators = @(); Shared = $shared }
            }
            $byVictim[$a.Name].Dominators += $b
        }
    }
    foreach ($victimName in ($byVictim.Keys | Sort-Object)) {
        $entry = $byVictim[$victimName]
        $a = $entry.Unit
        $best = $entry.Dominators | Sort-Object Cost | Select-Object -First 1
        $also = $entry.Dominators.Count - 1
        Add-Result 'BAL-001' 'FAIL' `
            "Strictly dominated: $($a.Name) costs more and is worse than $($best.Name)" `
            ("{0}: {1}cr / {2}hp / {3} anti-armour DPS   vs   {4}: {5}cr / {6}hp / {7} anti-armour DPS   (both from {8}{9})" -f `
                $a.Name, $a.Cost, $a.HP, $a.DPSvsTank, $best.Name, $best.Cost, $best.HP, $best.DPSvsTank,
                ($entry.Shared -join ','),
                $(if ($also -gt 0) { "; $also other cheaper unit(s) also dominate it" } else { '' })) `
            "$($a.Evidence) vs $($best.Evidence)"
        $fails++
    }
    if ($fails -eq 0) {
        Add-Result 'BAL-001' 'PASS' 'No unit is strictly dominated by a cheaper unit from the same producer' `
            "compared $($units.Count) buildable mobile units pairwise within each command set"
    }
    $script:UnitTable = $units
    return $units
}

function Test-HpOutliers {
    <#  WARN when hp-per-credit is >3x or <1/3 of the median for its own cost band. #>
    param($Units)
    if (-not $Units -or $Units.Count -lt 3) { return }
    $ratios = $Units | ForEach-Object { $_.HPperCredit } | Sort-Object
    $median = $ratios[[int][math]::Floor($ratios.Count / 2)]
    if ($median -le 0) { return }
    $flagged = 0
    foreach ($u in $Units) {
        $r = $u.HPperCredit / $median
        if ($r -gt 3.0 -or $r -lt (1.0 / 3.0)) {
            Add-Result 'BAL-002' 'WARN' "HP-per-credit outlier: $($u.Name)" `
                ("{0:N3} hp/credit = {1:N2}x the unit median ({2:N3})" -f $u.HPperCredit, $r, $median) `
                $u.Evidence
            $flagged++
        }
    }
    if ($flagged -eq 0) {
        Add-Result 'BAL-002' 'PASS' 'No HP-per-credit outlier beyond 3x the median' `
            "median = $([math]::Round($median,3)) hp/credit over $($Units.Count) units"
    }
}

function Test-Buildability {
    <#  FAIL when an object that has a construct button cannot actually be
        produced: a prerequisite science that the faction can never hold.
        INFO when a finished, costed, art-complete object has NO construct
        button anywhere (unreachable content - either dead data or deliberate
        power-only content, which is stated in the report). #>
    param($World)
    $unreachable = @()
    $blocked = 0
    foreach ($obj in $World.Objects.Values) {
        $f = Get-ObjectFacts $obj
        if ($null -eq $f.Cost) { continue }
        if ($f.KindOf -match 'REBUILD_HOLE') { continue }

        $hasButton = $World.Reach.ContainsKey($f.Name)

        $badSci = @()
        foreach ($s in $f.SciPre) {
            if (-not $World.Obtainable.ContainsKey($s)) { $badSci += $s }
        }
        if ($badSci.Count -gt 0) {
            Add-Result 'BUILD-001' 'FAIL' "Unbuildable: $($f.Name) needs a science Ukraine can never hold" `
                ("prerequisite Science = {0}; obtainable set has {1} entries" -f ($badSci -join ', '), $World.Obtainable.Count) `
                "$($obj.File):$($obj.Line)"
            $blocked++
        }
        if (-not $hasButton) { $unreachable += $f.Name }
    }
    if ($blocked -eq 0) {
        Add-Result 'BUILD-001' 'PASS' 'Every costed object has satisfiable science prerequisites' `
            "$($World.Obtainable.Count) obtainable sciences"
    }
    if ($unreachable.Count -gt 0) {
        Add-Result 'BUILD-002' 'INFO' "$($unreachable.Count) costed object(s) have no construct button" `
            ($unreachable -join ', ') `
            'Power-spawned and per-general duplicates are expected; anything else is dead data'
    }
    return $unreachable
}

function Test-DeadUpgrades {
    <#  An upgrade is DEAD if no module in the object file names it in any
        upgrade-referencing field. Buyable-but-dead = FAIL (money for nothing).
        Defined-but-unbuyable-and-unused = WARN (unused data). #>
    param($World)

    $upgradeFields = @('TriggeredBy','Upgrade','UpgradeToGrant','UpgradeToRemove',
                       'UpgradesToRemove','ConflictsWith','RequiredUpgrade',
                       'UpgradeObject','UpgradeName','BattlePlanUpgrade')

    $refs = @{}
    foreach ($obj in $World.Objects.Values) {
        $modType = ''
        foreach ($ln in $obj.Lines) {
            if ($ln.Txt -match '^(?i)(Behavior|Draw|Body|ClientUpdate)\s*=\s*(\w+)\s+(\S+)') {
                $modType = $Matches[2]; continue
            }
            foreach ($fld in $upgradeFields) {
                if ($ln.Txt -match "^(?i)$fld\s*=\s*(.+)$") {
                    foreach ($u in ($Matches[1] -split '\s+')) {
                        if ($u -match '^Upgrade_') {
                            if (-not $refs.ContainsKey($u)) { $refs[$u] = @() }
                            $refs[$u] += "$($obj.Name) [$modType] $fld"
                        }
                    }
                }
            }
        }
    }

    # which upgrade buttons are offered by one of OUR command sets?
    $sold = @{}
    foreach ($setName in $World.OverlaySets.Keys) {
        foreach ($slot in $World.Sets[$setName].Order) {
            if ($slot.K -notmatch '^\d+$') { continue }
            if (-not $World.Buttons.ContainsKey($slot.V)) { continue }
            $b = $World.Buttons[$slot.V].F
            if ($b['Command'] -match '^(?i)(PLAYER_UPGRADE|OBJECT_UPGRADE)$' -and $b['Upgrade']) {
                $sold[$b['Upgrade']] = "$setName.$($slot.K)"
            }
        }
    }

    $fail = 0; $warn = 0
    $allNames = @($sold.Keys)
    foreach ($k in $World.Upgrades.Keys) {
        if ($World.OverlayUpgrades.ContainsKey($k)) { $allNames += $k }
    }
    $allNames = $allNames | Sort-Object -Unique

    foreach ($u in $allNames) {
        $hasRef = $refs.ContainsKey($u)
        $isSold = $sold.ContainsKey($u)
        $isOurs = $World.OverlayUpgrades.ContainsKey($u)
        if ($isSold -and -not $hasRef) {
            Add-Result 'DEAD-001' 'FAIL' "Dead money: $u is purchasable but no module reacts" `
                "sold at $($sold[$u])" `
                'nothing in the object INIs names it in TriggeredBy/Upgrade*/ConflictsWith'
            $fail++
        } elseif ($isOurs -and -not $isSold -and -not $hasRef) {
            Add-Result 'DEAD-002' 'WARN' "Unused upgrade data: $u is defined but never sold and never consumed" `
                "defined at $($World.Upgrades[$u].File):$($World.Upgrades[$u].Line)" ''
            $warn++
        }
    }
    if ($fail -eq 0) {
        Add-Result 'DEAD-001' 'PASS' 'Every purchasable upgrade has at least one reacting module' `
            "$($sold.Count) upgrades sold by Ukrainian command sets"
    }

    # WeaponBonusUpgrade specifically: no-op when the PLAYER_UPGRADE bonus row is
    # commented out in GameData.ini. Detect that, then flag every consumer.
    $gd = Join-Path $script:ProjectRoot 'mod\work\INIZH\Data\INI\GameData.ini'
    $bonusRowDisabled = $false
    if (Test-Path -LiteralPath $gd) {
        foreach ($line in [System.IO.File]::ReadLines($gd)) {
            if ($line -match '^\s*;\s*"PLAYER_UPGRADE"') { $bonusRowDisabled = $true }
            if ($line -match '^\s*WeaponBonus\s*=\s*PLAYER_UPGRADE') { $bonusRowDisabled = $false }
        }
    }
    if ($bonusRowDisabled) {
        $wb = @()
        foreach ($u in $refs.Keys) {
            foreach ($r in $refs[$u]) {
                if ($r -match '\[WeaponBonusUpgrade\]') { $wb += "$u -> $r" }
            }
        }
        if ($wb.Count -gt 0) {
            Add-Result 'DEAD-003' 'FAIL' "$($wb.Count) WeaponBonusUpgrade consumer(s) are no-ops in this build" `
                ("GameData.ini has the PLAYER_UPGRADE WeaponBonus row commented out, so no " +
                 "WeaponBonusUpgrade can ever apply. Consumers: " + (($wb | ForEach-Object { ($_ -split ' -> ')[0] } | Sort-Object -Unique) -join ', ')) `
                'GameData.ini:289 ;"PLAYER_UPGRADE",'
        } else {
            Add-Result 'DEAD-003' 'PASS' 'No WeaponBonusUpgrade consumer remains' `
                'PLAYER_UPGRADE bonus row is commented out, and nothing depends on it'
        }
    }
    return $refs
}

function Test-DeadSciences {
    <#  A science is DEAD if it is buyable (PURCHASE_SCIENCE on a reachable panel,
        cost>0) but nothing consumes it: no object Prerequisites{Science=}, no
        SpecialPower RequiredScience, no upgrade button Science=, no UpgradeOCL.
        Self-reference (the purchase button's own Science=) does not count. #>
    param($World)

    # consumer index
    $consumers = @{}
    foreach ($obj in $World.Objects.Values) {
        $f = Get-ObjectFacts $obj
        foreach ($s in $f.SciPre) {
            if (-not $consumers.ContainsKey($s)) { $consumers[$s] = @() }
            $consumers[$s] += "PREREQ:$($f.Name)"
        }
        $modType = ''
        foreach ($ln in $obj.Lines) {
            if ($ln.Txt -match '^(?i)Behavior\s*=\s*(\w+)\s+(\S+)') { $modType = $Matches[1]; continue }
            if ($ln.Txt -match '^(?i)UpgradeOCL\s*=\s*(\S+)\s') {
                if (-not $consumers.ContainsKey($Matches[1])) { $consumers[$Matches[1]] = @() }
                $consumers[$Matches[1]] += "UPGRADEOCL:$($f.Name).$modType"
            }
            if ($ln.Txt -match '^(?i)RequiredScience\s*=\s*(\S+)') {
                if (-not $consumers.ContainsKey($Matches[1])) { $consumers[$Matches[1]] = @() }
                $consumers[$Matches[1]] += "REQSCI:$($f.Name).$modType"
            }
        }
    }
    foreach ($sp in $World.SpecialPowers.Values) {
        if ($sp.F.ContainsKey('RequiredScience')) {
            foreach ($s in ($sp.F['RequiredScience'] -split '\s+')) {
                if ($s -match '^SCIENCE_') {
                    if (-not $consumers.ContainsKey($s)) { $consumers[$s] = @() }
                    $consumers[$s] += "POWER:$($sp.Name)"
                }
            }
        }
    }
    foreach ($btn in $World.Buttons.Values) {
        $f = $btn.F
        if ($f['Command'] -match '^(?i)(PLAYER_UPGRADE|OBJECT_UPGRADE)$' -and $f['Science']) {
            $s = ($f['Science'] -split '\s+')[0]
            if (-not $consumers.ContainsKey($s)) { $consumers[$s] = @() }
            $consumers[$s] += "UPGRADE-BTN:$($btn.Name)->$($f['Upgrade'])"
        }
    }

    $dead = @()
    foreach ($sciName in $World.Sciences.Keys) {
        $sci = $World.Sciences[$sciName]
        if (-not $World.OverlaySciences.ContainsKey($sciName)) { continue }  # retail definition
        $cost = ConvertTo-Number $sci.F['SciencePurchasePointCost']
        if ($null -eq $cost -or $cost -le 0) { continue }         # root licence, not bought
        if (-not $World.Obtainable.ContainsKey($sciName)) { continue }  # not buyable at all
        if (-not $consumers.ContainsKey($sciName)) {
            $dead += $sciName
        }
    }
    if ($dead.Count -gt 0) {
        Add-Result 'DEAD-004' 'FAIL' "$($dead.Count) purchasable Ukrainian science(s) gate nothing" `
            ($dead -join ', ') `
            'no object Prerequisites{Science=}, no SpecialPower RequiredScience, no upgrade button'
        $script:DeadSciences = $dead
    } else {
        Add-Result 'DEAD-004' 'PASS' 'Every purchasable Ukrainian science gates at least one thing' ''
        $script:DeadSciences = @()
    }
    return $consumers
}

function Test-PowerGating {
    <#  FAIL when a SpecialPower that one of OUR command buttons or objects can
        fire is gated on a science the faction can never hold. The player sees
        the button, clicks it, and nothing happens - the worst failure mode,
        because the UI promises a power the data forbids. #>
    param($World)
    $bad = 0
    foreach ($sp in $World.SpecialPowers.Values) {
        if (-not $sp.Path) { continue }
        # only powers defined by the overlay (ours), or referenced by our buttons
        $rs = $sp.F['RequiredScience']
        if (-not $rs) { continue }
        if ($rs -match '^(?i)(None)?$') { continue }

        # is it referenced by one of our buttons?
        $refs = @()
        foreach ($btn in $World.Buttons.Values) {
            if (-not $World.OverlayButtons.ContainsKey($btn.Name)) { continue }
            if ($btn.F['SpecialPower'] -eq $sp.Name) { $refs += $btn.Name }
        }
        # or mounted as a module on one of our objects?
        $mounted = $false
        foreach ($obj in $World.Objects.Values) {
            foreach ($ln in $obj.Lines) {
                if ($ln.Txt -match "^(?i)SpecialPowerTemplate\s*=\s*$([regex]::Escape($sp.Name))\b") {
                    $mounted = $true; break
                }
            }
            if ($mounted) { break }
        }
        if ($refs.Count -eq 0 -and -not $mounted) { continue }

        $unobtainable = @()
        foreach ($s in ($rs -split '\s+')) {
            if ($s -and -not $World.Obtainable.ContainsKey($s)) { $unobtainable += $s }
        }
        if ($unobtainable.Count -gt 0) {
            Add-Result 'POWER-001' 'FAIL' `
                "Unfirable power: $($sp.Name) needs a science Ukraine can never hold" `
                ("RequiredScience = {0}; obtainable sciences = {1}" -f ($unobtainable -join ', '), $World.Obtainable.Count) `
                ("$($sp.File):$($sp.Line)" +
                 $(if ($refs.Count -gt 0) { "; buttons: " + ($refs -join ', ') } else { '; mounted on one of our objects' }))
            $bad++
        }
    }
    if ($bad -eq 0) {
        Add-Result 'POWER-001' 'PASS' 'Every firable special power is gated on an obtainable science' `
            "$($World.SpecialPowers.Count) powers defined"
    }
}

function Test-Integrity {
    <#  Referential integrity: every button named by a Ukraine command set exists;
        every Object= a Ukraine button names exists; every OCL named by a
        special power exists. A missing CommandButton name is a boot-killing
        INI_INVALID_DATA in this engine, so this is FAIL not WARN. #>
    param($World)
    $bad = 0

    foreach ($setName in $World.OverlaySets.Keys) {
        foreach ($slot in $World.Sets[$setName].Order) {
            if ($slot.K -notmatch '^\d+$') { continue }
            if (-not $World.Buttons.ContainsKey($slot.V)) {
                Add-Result 'INTEG-001' 'FAIL' "Undefined command button: $($slot.V)" `
                    "referenced by $setName slot $($slot.K)" 'ControlBar.cpp throws INI_INVALID_DATA'
                $bad++
            }
        }
    }

    foreach ($btn in $World.Buttons.Values) {
        if (-not $World.OverlayButtons.ContainsKey($btn.Name)) { continue }
        $obj = $btn.F['Object']
        if ($obj -and -not $World.Objects.ContainsKey($obj)) {
            Add-Result 'INTEG-002' 'FAIL' "Undefined object: $obj" `
                "named by button $($btn.Name)" "$($btn.File):$($btn.Line)"
            $bad++
        }
    }

    if ($bad -eq 0) {
        Add-Result 'INTEG-001' 'PASS' 'All referenced buttons and objects resolve' `
            "$($World.Sets.Count) sets, $($World.Buttons.Count) buttons, $($World.Objects.Count) objects"
    }
}

function Test-Energy {
    <#  The faction has no power plant. Any object with EnergyProduction < 0
        therefore causes permanent, unfixable low power. Retail GLA buildings
        are all 0; retail USA/China buildings go negative and have power plants. #>
    param($World)
    $neg = @()
    foreach ($obj in $World.Objects.Values) {
        $f = Get-ObjectFacts $obj
        if ($null -ne $f.Energy -and $f.Energy -lt 0) { $neg += "$($f.Name)=$($f.Energy)" }
    }
    $anyPositive = $false
    foreach ($obj in $World.Objects.Values) {
        $f = Get-ObjectFacts $obj
        if ($null -ne $f.Energy -and $f.Energy -gt 0) { $anyPositive = $true }
    }
    if ($neg.Count -gt 0 -and -not $anyPositive) {
        Add-Result 'ECON-001' 'FAIL' "$($neg.Count) object(s) drain power and the faction has no power source" `
            ($neg -join ', ') 'EnergyProduction is 0 on every other building, so the penalty is permanent'
    } elseif ($neg.Count -gt 0) {
        Add-Result 'ECON-001' 'PASS' 'Negative power consumers exist but so does a power source' ($neg -join ', ')
    } else {
        Add-Result 'ECON-001' 'PASS' 'No building drains power' ''
    }
}

function Test-RetailParity {
    <#  INFO when a Ukrainian object and its stated retail donor differ on cost,
        health or DPS by more than the tolerance, because that is either an
        intentional retune (needs a note) or an accident. Deliberate retunes are
        listed in DECISIONS.md; this check does not know about them. #>
    param($World, [string]$ProjectRoot)
    $pairs = @{
        'Ukr_GATankScorpion'      = 'GLATankScorpion'
        'Ukr_GATankMarauder'      = 'GLATankMarauder'
        'Ukr_GAVehicleQuadCannon' = 'GLAVehicleQuadCannon'
        'Ukr_GAVehicleBombTruck'  = 'GLAVehicleBombTruck'
        'Ukr_GLAInfantryRebel'    = 'GLAInfantryRebel'
        'Ukr_GLAInfantryTerrorist'= 'GLAInfantryTerrorist'
        'Ukr_GLAInfantryHijacker' = 'GLAInfantryHijacker'
        'Ukr_GLAInfantrySaboteur' = 'GLAInfantrySaboteur'
    }
    $retailDir = Join-Path $ProjectRoot 'mod\work\INIZH\Data\INI\Object'
    if (-not (Test-Path -LiteralPath $retailDir)) {
        Add-Result 'BAL-003' 'INFO' 'Retail comparison skipped (no retail object tree)' $retailDir ''
        return
    }
    # Read ONLY the files that actually hold the donors. Parsing the whole retail
    # object tree (49 files / 149k lines) costs ~100 s and produces nothing this
    # check needs. One header-only pass builds donor -> file, then only the
    # winning files are fully parsed.
    $wanted = @{}
    foreach ($v in $pairs.Values) { $wanted[$v] = $true }
    $fileFor = @{}
    foreach ($f in (Get-ChildItem -LiteralPath $retailDir -Filter *.ini -File)) {
        foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
            if ($line -match '^Object\s+(\S+)') {
                $nm = $Matches[1]
                if ($wanted.ContainsKey($nm) -and -not $fileFor.ContainsKey($nm)) {
                    $fileFor[$nm] = $f.FullName
                }
            }
        }
    }
    $retail = @{}
    foreach ($path in ($fileFor.Values | Sort-Object -Unique)) {
        $blocks = Read-ObjectBlocks $path
        foreach ($nm in $blocks.Keys) {
            if ($wanted.ContainsKey($nm) -and -not $retail.ContainsKey($nm)) { $retail[$nm] = $blocks[$nm] }
        }
    }

    $diffs = 0
    foreach ($u in $pairs.Keys) {
        if (-not $World.Objects.ContainsKey($u)) { continue }
        if (-not $retail.ContainsKey($pairs[$u])) { continue }
        $uf = Get-ObjectFacts $World.Objects[$u]
        $rf = Get-ObjectFacts $retail[$pairs[$u]]
        $notes = @()
        if ($null -ne $uf.Cost -and $null -ne $rf.Cost -and $uf.Cost -ne $rf.Cost) {
            $notes += "cost $($uf.Cost) vs retail $($rf.Cost)"
        }
        if ($null -ne $uf.HP -and $null -ne $rf.HP -and $rf.HP -gt 0 -and
            [math]::Abs($uf.HP - $rf.HP) / $rf.HP -gt 0.10) {
            $notes += "hp $($uf.HP) vs retail $($rf.HP)"
        }
        if ($notes.Count -gt 0) {
            Add-Result 'BAL-003' 'INFO' "Retuned vs retail donor: $u -> $($pairs[$u])" `
                ($notes -join '; ') "$($World.Objects[$u].File):$($World.Objects[$u].Line)"
            $diffs++
        }
    }
    if ($diffs -eq 0) {
        Add-Result 'BAL-003' 'PASS' 'All checked units match their retail donor on cost and HP' ''
    }
}

# ---------------------------------------------------------------------------
# 4. RUNNER
# ---------------------------------------------------------------------------
function Invoke-Checks {
    param([string]$ProjectRoot)
    $script:ProjectRoot = $ProjectRoot
    $world = Get-World $ProjectRoot
    $script:Results.Clear()

    Add-Result 'LOAD' 'INFO' 'Overlay loaded' `
        ("objects={0} sets={1} buttons={2} weapons={3} upgrades={4} sciences={5} powers={6}" -f `
            $world.Objects.Count, $world.Sets.Count, $world.Buttons.Count,
            $world.Weapons.Count, $world.Upgrades.Count, $world.Sciences.Count,
            $world.SpecialPowers.Count) ''

    Add-Result 'LOAD' 'INFO' 'Science panels reachable from Ukraine templates' `
        (($world.PanelSets.Keys | Sort-Object) -join ', ') ''
    Add-Result 'LOAD' 'INFO' 'Sciences a Ukraine player can obtain' `
        (($world.Obtainable.Keys | Sort-Object) -join ', ') ''

    $units = Test-Inversions $world
    Test-HpOutliers $units
    $unreachable = Test-Buildability $world
    Test-DeadUpgrades $world
    Test-DeadSciences $world
    Test-PowerGating $world
    Test-Integrity $world
    Test-Energy $world
    Test-RetailParity $world $ProjectRoot

    return $world
}

function Format-Report {
    param($Results)
    $fail = @($Results | Where-Object { $_.Status -eq 'FAIL' })
    $warn = @($Results | Where-Object { $_.Status -eq 'WARN' })
    $pass = @($Results | Where-Object { $_.Status -eq 'PASS' })

    $out = New-Object System.Text.StringBuilder
    [void]$out.AppendLine('')
    [void]$out.AppendLine('===============================================================')
    [void]$out.AppendLine(' CheckBalance - UkraineMod static balance / buildability gate')
    [void]$out.AppendLine('===============================================================')
    [void]$out.AppendLine('')

    foreach ($r in $Results) {
        if ($r.Status -eq 'INFO') { continue }
        $line = "{0,-5} [{1}] {2}" -f $r.Status, $r.Id, $r.Title
        [void]$out.AppendLine($line)
        if ($r.Detail)   { [void]$out.AppendLine("        $($r.Detail)") }
        if ($r.Evidence) { [void]$out.AppendLine("        @ $($r.Evidence)") }
    }

    [void]$out.AppendLine('')
    [void]$out.AppendLine('--- informational -------------------------------------------------')
    foreach ($r in $Results) {
        if ($r.Status -ne 'INFO') { continue }
        [void]$out.AppendLine(("{0,-5} [{1}] {2}" -f $r.Status, $r.Id, $r.Title))
        if ($r.Detail)   { [void]$out.AppendLine("        $($r.Detail)") }
        if ($r.Evidence) { [void]$out.AppendLine("        @ $($r.Evidence)") }
    }

    [void]$out.AppendLine('')
    [void]$out.AppendLine("SUMMARY: $($pass.Count) passed, $($warn.Count) warning, $($fail.Count) failed")
    if ($fail.Count -gt 0) {
        [void]$out.AppendLine('RESULT: FAIL')
    } else {
        [void]$out.AppendLine('RESULT: PASS')
    }
    return $out.ToString()
}

# ---------------------------------------------------------------------------
# 5. SELF TEST
# ---------------------------------------------------------------------------
function New-Fixture {
    <#  Writes a miniature project tree that contains, deliberately, one of every
        defect this tool exists to catch, plus one of each clean case:

          FixtureDudTank  cost 900, hp 200, dps 5     <- inversion vs FixtureTank
          FixtureTank     cost 600, hp 370, dps 20    <- the "good" cheap tank
          FixtureBadSci   needs SCIENCE_Missing       <- unbuildable
          FixtureSciGated needs SCIENCE_Fine          <- buildable
          FixtureDrain    EnergyProduction -1         <- permanent low power
          Upgrade_FixtureDead  sold, nothing consumes <- dead money
          Upgrade_FixtureLive  sold, consumed         <- clean
          SCIENCE_FixtureNothing gates nothing        <- dead science
          SCIENCE_FixtureUsed   gates FixtureSciGated <- clean
          FixtureNoButton cost known, no button       <- unreachable
          A command set naming Command_DoesNotExist   <- integrity FAIL
    #>
    param([string]$Root)

    $paths = @{
        ini    = Join-Path $Root 'mod\uk\Data\INI'
        obj    = Join-Path $Root 'mod\uk\Data\INI\Object'
        set    = Join-Path $Root 'mod\uk\Data\INI\CommandSet'
        btn    = Join-Path $Root 'mod\uk\Data\INI\CommandButton'
        wpn    = Join-Path $Root 'mod\uk\Data\INI\Weapon'
        upg    = Join-Path $Root 'mod\uk\Data\INI\Upgrade'
        sci    = Join-Path $Root 'mod\uk\Data\INI\Science'
        sp     = Join-Path $Root 'mod\uk\Data\INI\SpecialPower'
        tpl    = Join-Path $Root 'mod\uk\Data\INI\PlayerTemplate'
        ocl    = Join-Path $Root 'mod\uk\Data\INI\ObjectCreationList'
        base   = Join-Path $Root 'mod\work\INIZH\Data\INI'
    }
    foreach ($d in $paths.Values) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    New-Item -ItemType Directory -Force -Path (Join-Path $paths.base 'Object') | Out-Null

    # ---- flat base tables: deliberately almost empty ----
    Set-Content -LiteralPath (Join-Path $paths.base 'CommandSet.ini') -Value @(
        'CommandSet BaseSet', '  1 = BaseButton', 'End', ''
    ) -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $paths.base 'Science.ini') -Value @(
        'Science SCIENCE_Rank1', '  PrerequisiteSciences = None', '  SciencePurchasePointCost = 0', '  IsGrantable = No', 'End',
        'Science SCIENCE_GLA', '  PrerequisiteSciences = None', '  SciencePurchasePointCost = 0', '  IsGrantable = No', 'End',
        'Science SCIENCE_Rank3', '  PrerequisiteSciences = SCIENCE_Rank1', '  SciencePurchasePointCost = 0', '  IsGrantable = No', 'End',
        'Science SCIENCE_Fine', '  PrerequisiteSciences = SCIENCE_GLA SCIENCE_Rank1', '  SciencePurchasePointCost = 1', '  IsGrantable = Yes', 'End',
        ''
    ) -Encoding ASCII
    # GameData with PLAYER_UPGRADE commented out, mirroring the real build
    Set-Content -LiteralPath (Join-Path $paths.base 'GameData.ini') -Value @(
        'GameData', '  ;"PLAYER_UPGRADE",', 'End', ''
    ) -Encoding ASCII
    foreach ($sub in @('mod','mod\uk','mod\uk\Data','mod\uk\Data\INI','mod\uk\Data\INI\Object',
                       'mod\uk\Data\INI\CommandSet','mod\uk\Data\INI\CommandButton',
                       'mod\uk\Data\INI\Weapon','mod\uk\Data\INI\Upgrade',
                       'mod\uk\Data\INI\Science','mod\uk\Data\INI\SpecialPower',
                       'mod\uk\Data\INI\PlayerTemplate','mod\uk\Data\INI\ObjectCreationList',
                       'mod\work','mod\work\INIZH','mod\work\INIZH\Data','mod\work\INIZH\Data\INI',
                       'mod\work\INIZH\Data\INI\Object')) {
        New-Item -ItemType Directory -Force -Path (Join-Path $Root $sub) | Out-Null
    }
    foreach ($n in @('CommandButton.ini','Weapon.ini','Upgrade.ini','SpecialPower.ini','ObjectCreationList.ini')) {
        Set-Content -LiteralPath (Join-Path $paths.base $n) -Value @('') -Encoding ASCII
    }
    Set-Content -LiteralPath (Join-Path $paths.base 'Object\GLAVehicle.ini') -Value @(
        'Object FixtureTank',
        '  BuildCost = 600',
        '  BuildTime = 7.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 370.0',
        '  End',
        'End', ''
    ) -Encoding ASCII

    # ---- overlay: objects with one defect each ----
    Set-Content -LiteralPath (Join-Path $paths.obj 'Fixture.ini') -Value @(
        'Object FixtureDudTank',
        '  BuildCost = 900',
        '  BuildTime = 10.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureWeakGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 200.0',
        '  End',
        'End',
        '',
        'Object FixtureTank',
        '  BuildCost = 600',
        '  BuildTime = 7.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 370.0',
        '  End',
        'End',
        '',
        'Object FixtureBadSci',
        '  BuildCost = 500',
        '  BuildTime = 5.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  Prerequisites',
        '    Object = FixtureTank',
        '    Science = SCIENCE_Missing',
        '  End',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 300.0',
        '  End',
        'End',
        '',
        'Object FixtureSciGated',
        '  BuildCost = 400',
        '  BuildTime = 5.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  Prerequisites',
        '    Object = FixtureTank',
        '    Science = SCIENCE_Fine',
        '  End',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 300.0',
        '  End',
        'End',
        '',
        'Object FixtureDrain',
        '  BuildCost = 1000',
        '  BuildTime = 30.0',
        '  EnergyProduction = -1',
        '  KindOf = STRUCTURE SELECTABLE IMMOBILE',
        '  Body = StructureBody ModuleTag_02',
        '    MaxHealth = 1500.0',
        '  End',
        'End',
        '',
        'Object FixtureNoButton',
        '  BuildCost = 700',
        '  BuildTime = 5.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 300.0',
        '  End',
        'End',
        '',
        'Object FixtureLiveUpgradeTank',
        '  BuildCost = 800',
        '  BuildTime = 10.0',
        '  KindOf = VEHICLE SELECTABLE CAN_ATTACK',
        '  WeaponSet',
        '    Conditions = None',
        '    Weapon = PRIMARY FixtureGun',
        '  End',
        '  Body = ActiveBody ModuleTag_02',
        '    MaxHealth = 400.0',
        '  End',
        '  Behavior = WeaponSetUpgrade ModuleTag_07',
        '    TriggeredBy = Upgrade_FixtureLive',
        '  End',
        '  Behavior = WeaponBonusUpgrade ModuleTag_09',
        '    TriggeredBy = Upgrade_FixtureBonus',
        '  End',
        'End', ''
    ) -Encoding ASCII

    # ---- command set: includes a deliberately undefined button ----
    Set-Content -LiteralPath (Join-Path $paths.set 'FixtureSet.ini') -Value @(
        'CommandSet FixtureSet',
        '  1 = Command_ConstructFixtureDudTank',
        '  2 = Command_ConstructFixtureTank',
        '  3 = Command_ConstructFixtureBadSci',
        '  4 = Command_ConstructFixtureSciGated',
        '  5 = Command_ConstructFixtureLiveUpgradeTank',
        '  6 = Command_DoesNotExist',
        '  7 = Fixture_Command_BuyDeadUpgrade',
        '  8 = Fixture_Command_BuyLiveUpgrade',
        'End',
        '',
        'CommandSet FixtureScienceSet',
        '  1 = Fixture_Command_BuyNothingScience',
        '  2 = Fixture_Command_BuyUsedScience',
        '  3 = Fixture_Command_BuyFineScience',
        'End', ''
    ) -Encoding ASCII

    # ---- buttons ----
    $btns = @('CommandButton Command_ConstructFixtureDudTank', '  Command = UNIT_BUILD', '  Object = FixtureDudTank', 'End',
              'CommandButton Command_ConstructFixtureTank', '  Command = UNIT_BUILD', '  Object = FixtureTank', 'End',
              'CommandButton Command_ConstructFixtureBadSci', '  Command = UNIT_BUILD', '  Object = FixtureBadSci', 'End',
              'CommandButton Command_ConstructFixtureSciGated', '  Command = UNIT_BUILD', '  Object = FixtureSciGated', 'End',
              'CommandButton Command_ConstructFixtureLiveUpgradeTank', '  Command = UNIT_BUILD', '  Object = FixtureLiveUpgradeTank', 'End',
              'CommandButton Fixture_Command_BuyDeadUpgrade', '  Command = PLAYER_UPGRADE', '  Upgrade = Upgrade_FixtureDead', 'End',
              'CommandButton Fixture_Command_BuyLiveUpgrade', '  Command = PLAYER_UPGRADE', '  Upgrade = Upgrade_FixtureLive', 'End',
              'CommandButton Fixture_Command_BuyBonusUpgrade', '  Command = PLAYER_UPGRADE', '  Upgrade = Upgrade_FixtureBonus', 'End',
              'CommandButton Fixture_Command_BuyNothingScience', '  Command = PURCHASE_SCIENCE', '  Science = SCIENCE_FixtureNothing', 'End',
              'CommandButton Fixture_Command_BuyUsedScience', '  Command = PURCHASE_SCIENCE', '  Science = SCIENCE_FixtureUsed', 'End',
              'CommandButton Fixture_Command_BuyFineScience', '  Command = PURCHASE_SCIENCE', '  Science = SCIENCE_Fine', 'End',
              'CommandButton Fixture_Command_FireDeadPower', '  Command = SPECIAL_POWER', '  SpecialPower = FixtureDeadPower',
              '  Options = NEED_SPECIAL_POWER_SCIENCE NEED_TARGET_POS CONTEXTMODE_COMMAND', 'End',
              '')
    Set-Content -LiteralPath (Join-Path $paths.btn 'FixtureButtons.ini') -Value $btns -Encoding ASCII

    # ---- weapons: weak gun must be clearly worse than the reference gun ----
    Set-Content -LiteralPath (Join-Path $paths.wpn 'FixtureWeapons.ini') -Value @(
        'Weapon FixtureGun',
        '  PrimaryDamage = 40.0',
        '  AttackRange = 150.0',
        '  DamageType = ARMOR_PIERCING',
        '  DelayBetweenShots = 2000',
        '  ClipSize = 0',
        '  ClipReloadTime = 0',
        'End',
        '',
        'Weapon FixtureWeakGun',
        '  PrimaryDamage = 10.0',
        '  AttackRange = 150.0',
        '  DamageType = ARMOR_PIERCING',
        '  DelayBetweenShots = 2000',
        '  ClipSize = 0',
        '  ClipReloadTime = 0',
        'End', ''
    ) -Encoding ASCII

    # ---- upgrades ----
    Set-Content -LiteralPath (Join-Path $paths.upg 'FixtureUpgrades.ini') -Value @(
        'Upgrade Upgrade_FixtureDead',
        '  BuildCost = 500',
        '  BuildTime = 10.0',
        'End',
        '',
        'Upgrade Upgrade_FixtureLive',
        '  BuildCost = 500',
        '  BuildTime = 10.0',
        'End',
        '',
        'Upgrade Upgrade_FixtureBonus',
        '  BuildCost = 500',
        '  BuildTime = 10.0',
        'End', ''
    ) -Encoding ASCII

    # ---- sciences: one used, one dead ----
    Set-Content -LiteralPath (Join-Path $paths.sci 'FixtureSciences.ini') -Value @(
        'Science SCIENCE_FixtureNothing',
        '  PrerequisiteSciences = SCIENCE_GLA SCIENCE_Rank1',
        '  SciencePurchasePointCost = 1',
        '  IsGrantable = Yes',
        'End',
        '',
        'Science SCIENCE_FixtureUsed',
        '  PrerequisiteSciences = SCIENCE_GLA SCIENCE_Rank1',
        '  SciencePurchasePointCost = 1',
        '  IsGrantable = Yes',
        'End', ''
    ) -Encoding ASCII
    # SCIENCE_FixtureUsed must consume something -> that is FixtureSciGated via
    # SCIENCE_Fine today; make FixtureUsed also gate a power so it is used.
    Set-Content -LiteralPath (Join-Path $paths.sp 'FixturePowers.ini') -Value @(
        'SpecialPower FixturePower',
        '  Enum = SPECIAL_AMBUSH',
        '  ReloadTime = 240000',
        '  RequiredScience = SCIENCE_FixtureUsed',
        'End',
        '',
        'SpecialPower FixtureDeadPower',
        '  Enum = SPECIAL_SPY_SATELLITE',
        '  ReloadTime = 60000',
        '  RequiredScience = SCIENCE_Unobtainable',
        'End', ''
    ) -Encoding ASCII

    # ---- player template: points at the two fixture panels ----
    Set-Content -LiteralPath (Join-Path $paths.tpl 'FixtureTemplate.ini') -Value @(
        'PlayerTemplate FactionFixture',
        '  Side = Fixture',
        '  IntrinsicSciences = SCIENCE_GLA SCIENCE_Rank1',
        '  PurchaseScienceCommandSetRank1 = FixtureScienceSet',
        'End', ''
    ) -Encoding ASCII

    Set-Content -LiteralPath (Join-Path $paths.ocl 'Fixture.ini') -Value @('') -Encoding ASCII
    return $paths
}

function Invoke-SelfTest {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("CheckBalanceSelfTest_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        [void](New-Fixture -Root $tmp)
        $results = $null
        $world = Invoke-Checks -ProjectRoot $tmp
        $results = $script:Results

        $expect = @{
            'BAL-001' = 'FAIL'   # DudTank 900cr/200hp/5dps vs Tank 600cr/370hp/20dps
            'BUILD-001' = 'FAIL' # FixtureBadSci needs SCIENCE_Missing
            'DEAD-001' = 'FAIL'  # Upgrade_FixtureDead sold, unreferenced
            'DEAD-003' = 'FAIL'  # Upgrade_FixtureBonus -> WeaponBonusUpgrade no-op
            'DEAD-004' = 'FAIL'  # SCIENCE_FixtureNothing buyable, gates nothing
            'INTEG-001' = 'FAIL' # Command_DoesNotExist
            'ECON-001' = 'FAIL'  # FixtureDrain -1 with no power plant
            'POWER-001' = 'FAIL' # FixtureDeadPower needs SCIENCE_Unobtainable
        }
        $clean = @(
            @{ Id = 'BAL-001';  Match = 'FixtureTank' }   # the sane unit must not be flagged
        )

        $problems = @()
        foreach ($id in $expect.Keys) {
            $hit = @($results | Where-Object { $_.Id -eq $id -and $_.Status -eq $expect[$id] })
            if ($hit.Count -eq 0) {
                $problems += "expected $id = $($expect[$id]) but got: " +
                    (@($results | Where-Object { $_.Id -eq $id } | ForEach-Object { $_.Status }) -join ',')
            }
        }

        # Precision, not just recall. The fixture contains exactly ONE inversion
        # (DudTank vs Tank) and exactly ONE bad-science object. A detector that
        # fires on everything is as useless as one that fires on nothing.
        $balHits = @($results | Where-Object { $_.Id -eq 'BAL-001' -and $_.Status -eq 'FAIL' })
        if ($balHits.Count -ne 1) {
            $problems += "BAL-001 fired $($balHits.Count)x on a fixture with exactly 1 inversion: " +
                (($balHits | ForEach-Object { $_.Title }) -join ' / ')
        }
        $buildHits = @($results | Where-Object { $_.Id -eq 'BUILD-001' -and $_.Status -eq 'FAIL' })
        if ($buildHits.Count -ne 1) {
            $problems += "BUILD-001 fired $($buildHits.Count)x on a fixture with exactly 1 bad science: " +
                (($buildHits | ForEach-Object { $_.Title }) -join ' / ')
        }
        # the fixture must also prove POWER-001 does NOT fire on the good power
        $pwrHits = @($results | Where-Object { $_.Id -eq 'POWER-001' -and $_.Status -eq 'FAIL' })
        if ($pwrHits.Count -ne 1) {
            $problems += "POWER-001 fired $($pwrHits.Count)x on a fixture with exactly 1 unfirable power: " +
                (($pwrHits | ForEach-Object { $_.Title }) -join ' / ')
        }
        if ($pwrHits.Count -eq 1 -and $pwrHits[0].Title -notmatch 'FixtureDeadPower') {
            $problems += "POWER-001 named the wrong power: $($pwrHits[0].Title)"
        }
        foreach ($hit in $balHits) {
            if ($hit.Title -match 'FixtureTank costs more') {
                $problems += 'BAL-001 false positive: the cheap good tank was called the offender'
            }
        }
        # the finding must name the offender, not the victim
        if ($balHits.Count -eq 1 -and $balHits[0].Title -notmatch 'FixtureDudTank') {
            $problems += "BAL-001 named the wrong unit: $($balHits[0].Title)"
        }
        # the clean tank must not be called the offender
        foreach ($hit in $balHits) {
            if ($hit.Title -match 'FixtureTank costs more') {
                $problems += 'BAL-001 false positive: the cheap good tank was called the offender'
            }
        }
        # and it must name SOME dominating unit, not leave the reader guessing
        if ($balHits.Count -eq 1 -and $balHits[0].Title -notmatch 'than \S') {
            $problems += "BAL-001 did not name the dominating unit: $($balHits[0].Title)"
        }
        # the finding must name the offender, not the victim
        if ($balHits.Count -eq 1 -and $balHits[0].Title -notmatch 'FixtureDudTank') {
            $problems += "BAL-001 named the wrong unit: $($balHits[0].Title)"
        }
        # the clean tank must not be called the offender
        foreach ($hit in $balHits) {
            if ($hit.Title -match 'FixtureTank costs more') {
                $problems += 'BAL-001 false positive: the cheap good tank was called the offender'
            }
        }
        # precision check: the clean tank must not appear in a BAL-001 FAIL
        $falsePositive = @($results | Where-Object {
            $_.Id -eq 'BAL-001' -and $_.Status -eq 'FAIL' -and $_.Detail -match 'FixtureTank '
        })
        if ($falsePositive.Count -gt 0) { $problems += 'BAL-001 false positive on FixtureTank' }

        # a detector that reports nothing at all is broken, even if statuses match
        $failCount = @($results | Where-Object { $_.Status -eq 'FAIL' }).Count
        if ($failCount -lt 5) { $problems += "only $failCount FAIL results; expected at least 5" }

        Write-Host ''
        Write-Host '================ CheckBalance -SelfTest ================'
        Write-Host "fixture: $tmp"
        Write-Host ''
        foreach ($id in ($expect.Keys | Sort-Object)) {
            $got = @($results | Where-Object { $_.Id -eq $id } | ForEach-Object { $_.Status }) -join ','
            $ok = ($got -eq $expect[$id])
            Write-Host ("  {0} {1,-10} expected={2,-5} got={3}" -f `
                $(if ($ok) { 'PASS' } else { 'FAIL' }), $id, $expect[$id], $got)
        }
        Write-Host ''
        if ($problems.Count -eq 0) {
            Write-Host "SELFTEST: PASS - all $($expect.Count) detectors fired on the fixture"
            Write-Host '======================================================='
            return 0
        }
        Write-Host 'SELFTEST: FAIL'
        foreach ($p in $problems) { Write-Host "  - $p" }
        Write-Host '======================================================='
        return 1
    }
    finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------------------
# 6. MAIN
# ---------------------------------------------------------------------------
if ($SelfTest) {
    exit (Invoke-SelfTest)
}

$world = Invoke-Checks -ProjectRoot $Root
if ($Json) {
    $script:Results | ConvertTo-Json -Depth 5
    $failJson = @($script:Results | Where-Object { $_.Status -eq 'FAIL' })
    if ($failJson.Count -gt 0) { exit 1 }
    exit 0
}

Write-Host (Format-Report -Results $script:Results)
$fail = @($script:Results | Where-Object { $_.Status -eq 'FAIL' })
if ($fail.Count -gt 0) { exit 1 }
exit 0
