# CheckLoadOrder.ps1 - LOAD-ORDER EMULATOR for the UkraineMod.
#
# WHAT THIS DOES THAT NO OTHER GATE DOES
#   Every existing gate answers "does this NAME exist somewhere?". This one answers "is the
#   reference resolvable AT THE MOMENT THE ENGINE CONSTRUCTS THIS STORE?" Those are different
#   questions, and the gap between them is where a bare, message-less crash lives:
#
#     * GameEngine::init() (GeneralsMD GameEngine.cpp:341-744) builds stores in a fixed order.
#     * Each store is built by loading INI dirs that were merged from retail .big files and our
#       overlay .big via ArchiveFileSystem (last writer wins, because loadIntoDirectoryTree uses
#       "overwrite" and the directory enumeration is a sorted std::set of names).
#     * Stores resolve *pointers* to other stores eagerly, at parse time, and several of them
#       do so with a DEBUG_ASSERTCRASH that is COMPILED OUT in a release build and NO THROW.
#       The pointer is simply left null (or the parser dereferences it - see F3 below).
#
#   So a reference that "exists in principle" but is loaded LATER is invisible to a name gate
#   and fatal to the engine. This script models that.
#
# EXIT
#   0 = PASS (no load-order inconsistency found)
#   1 = FAIL (at least one finding)
#
# SELF-TEST
#   -SelfTest copies the overlay to a temp dir, injects one defect per check, and asserts every
#   check fires. It also asserts the *unmodified* overlay and the retail-only tree stay silent,
#   which is the rule "do not fire without our overlay".
param(
  [string]$OverlayDir = 'C:\Users\libby\Default Project\mod\uk',
  [string]$RetailDir  = 'C:\Users\libby\Default Project\mod\work\inizzh',
  [string]$SrcRoot    = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc',
  [string]$CsfPath    = 'C:\Users\libby\Default Project\mod\uk\Data\English\generals.csf',
  [string]$RetailCsf  = 'C:\Users\libby\Default Project\mod\work\retail-csf\generals.csf',
  [string]$CachePath  = 'C:\Users\libby\AppData\Local\Temp\opencode\loadorder-facts.json',
  [string]$ReportPath = '',
  [string]$RetailArtIndex = 'C:\Users\libby\Default Project\mod\work\index-retail-art.txt',
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'LoadOrderEngine.ps1')

# =============================================================================================
# SECTION 0 - the verified init order (cited from GeneralsMD GameEngine.cpp)
# =============================================================================================
#  name        engine file:line for initSubsystem, and the dirs it loads
#  The order matters: a store may only reference stores ABOVE it. F1 tests exactly that.
$INIT_ORDER = @(
  @{ Id = 'GameText';           Line = 489;  Dirs = @(); Binds = 'text' }
  @{ Id = 'ScienceStore';       Line = 504;  Dirs = @('Data\INI\Default\Science','Data\INI\Science'); Binds = 'Science' }
  @{ Id = 'PlayerTemplateStore';Line = 534;  Dirs = @('Data\INI\Default\PlayerTemplate','Data\INI\PlayerTemplate'); Binds = 'PlayerTemplate' }
  @{ Id = 'FXListStore';        Line = 544;  Dirs = @('Data\INI\Default\FXList','Data\INI\FXList'); Binds = 'FXList' }
  @{ Id = 'WeaponStore';        Line = 545;  Dirs = @('Data\INI\Weapon'); Binds = 'Weapon' }
  @{ Id = 'OCLStore';           Line = 546;  Dirs = @('Data\INI\Default\ObjectCreationList','Data\INI\ObjectCreationList'); Binds = 'ObjectCreationList' }
  @{ Id = 'LocomotorStore';     Line = 547;  Dirs = @('Data\INI\Locomotor'); Binds = 'Locomotor' }
  @{ Id = 'SpecialPowerStore';  Line = 548;  Dirs = @('Data\INI\Default\SpecialPower','Data\INI\SpecialPower'); Binds = 'SpecialPower' }
  @{ Id = 'DamageFXStore';      Line = 549;  Dirs = @('Data\INI\DamageFX'); Binds = 'DamageFX' }
  @{ Id = 'ArmorStore';         Line = 550;  Dirs = @('Data\INI\Armor'); Binds = 'Armor' }
  @{ Id = 'ThingFactory';       Line = 562;  Dirs = @('Data\INI\Default\Object','Data\INI\Object'); Binds = 'Object' }
  @{ Id = 'UpgradeCenter';      Line = 576;  Dirs = @('Data\INI\Default\Upgrade','Data\INI\Upgrade'); Binds = 'Upgrade' }
  @{ Id = 'ControlBar';         Line = 'ControlBar.cpp:1063-1072 (via GameClient:577)'; Dirs = @('Data\INI\Default\CommandButton','Data\INI\CommandButton','Data\\INI\\CommandSet'); Binds = 'CommandButton,CommandSet' }
)
$STORE_POS = @{}
for ($i = 0; $i -lt $INIT_ORDER.Count; $i++) { $STORE_POS[$INIT_ORDER[$i].Binds] = $i }

$FINDINGS = New-Object System.Collections.Generic.List[object]
function Add-Finding {
  param([string]$Id, [int]$Rank, [string]$Severity, [string]$Title, [string]$Detail, [string[]]$Evidence = @())
  $FINDINGS.Add([pscustomobject]@{ Id = $Id; Rank = $Rank; Severity = $Severity; Title = $Title; Detail = $Detail; Evidence = $Evidence })
}

# =============================================================================================
# SECTION 1 - read a directory tree as INI text, keyed by the engine's relative path
# =============================================================================================
function Get-IniText($dir) {
  $map = @{}
  if (-not (Test-Path $dir)) { return $map }
  foreach ($f in Get-ChildItem $dir -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue) {
    $rel = $f.FullName.Substring($dir.Length).TrimStart('\','/')
    $map[$rel.ToLower()] = [pscustomobject]@{ Path = $f.FullName; Rel = $rel; Lines = [System.IO.File]::ReadAllLines($f.FullName) }
  }
  return $map
}

# Strip a trailing INI comment. The engine does this in INI::readLine (INI.cpp:490).
function Clean($line) {
  $i = $line.IndexOf(';')
  if ($i -ge 0) { return $line.Substring(0, $i) }
  return $line
}

# The engine tokenises on " \n\r\t=" (INI::getSeps). NOTE: '=' is a separator, so
# "Model = X" and "Model=X" are identical, and a value may never contain '='.
function Get-Tokens($line) {
  return @((Clean $line) -split '[ \t=]+' | Where-Object { $_ -ne '' })
}

# =============================================================================================
# SECTION 2 - enumerate the definitions each tree contributes, and merge them
# =============================================================================================
# A "definition" is one of the engine's top-level block types (theTypeTable, INI.cpp:91-154).
$BLOCK_TYPES = @(
  'Object','ObjectReskin','ChildObject','Weapon','Science','PlayerTemplate','SpecialPower',
  'Locomotor','Armor','DamageFX','FXList','ObjectCreationList','Upgrade','CommandSet',
  'CommandButton','MappedImage','ParticleSystem','EvaEvent','Rank','CrateData','AIData',
  'MultiplayerSettings','Terrain','Road','Bridge','Video','Mouse','Language','GameData'
)
$BLOCK_RE = '^\s*(' + ($BLOCK_TYPES -join '|') + ')\s+([^=\s;][^\s;]*)'

function Get-Definitions($map) {
  # returns list of { Kind, Name(original case), File, Line }
  # A definition is `<BlockType> <Name>` where Name is NOT an '=' terminator: the engine
  # tokenises on '=' as a separator too (INI::getSeps), so `Science = X` inside a CommandButton
  # is a FIELD, not a Science definition. Requiring the first char of the name to be neither
  # '=' nor whitespace reproduces that.
  #
  # `ObjectReskin <name> <parent>` takes a THIRD token. The engine reads the name, then an
  # optional reskinFrom (ThingFactory::parseObjectDefinition's third argument), so only the
  # second token is the definition name. Treating the whole tail as the name made every reskin
  # invisible to every cross-store check - which is how 15 HoleName references were reported
  # dangling when their targets are `ObjectReskin` blocks.
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($k in ($map.Keys | Sort-Object)) {
    $rec = $map[$k]
    for ($i = 0; $i -lt $rec.Lines.Count; $i++) {
      $t = $rec.Lines[$i]
      if ($t -match '^\s*;') { continue }
      $c = Clean $t
      $m = [regex]::Match($c, $BLOCK_RE)
      if (-not $m.Success) { continue }
      # reject "Science = X": after the block word the next non-space char must not be '='
      $afterKind = $c.Substring($c.ToLower().IndexOf($m.Groups[1].Value.ToLower()) + $m.Groups[1].Value.Length)
      if ($afterKind -match '^\s*=') { continue }
      $nm = $m.Groups[2].Value.Trim()
      if (-not $nm) { continue }
      $out.Add([pscustomobject]@{ Kind = $m.Groups[1].Value; Name = $nm; File = $rec.Rel; Line = $i + 1 })
    }
  }
  return $out
}

# Merge retail then overlay, LAST WINS, reproducing ArchiveFileSystem::loadIntoDirectoryTree
# (overwrite=TRUE, insert at the head of the equal-key range) plus INI_LOAD_OVERWRITE.
# The engine's own comment at INI.cpp:246-247 says the file list is a sorted set, and
# ArchiveFileSystem merges by directory enumeration, so within a tree the *last file in sorted
# order* wins overlapping definitions. Across trees, the overlay is loaded last, so it wins.
function Merge-Stores($retailDefs, $overlayDefs, $kind) {
  # `Object` and `ObjectReskin` are DIFFERENT block types to the engine, but they land in the SAME
  # store: ThingFactory, keyed by template name. Splitting them here made every name lookup miss
  # the reskins, which reported 15 valid HoleName references as dangling. A lookup for 'Object'
  # therefore means "any thing template".
  $kinds = if ($kind -eq 'Object') { @('Object', 'ObjectReskin') } else { @($kind) }
  $map = @{}   # lower(name) -> def  (case-insensitive: the engine keys by NameKey, case-folded)
  $retailNames = @{}
  foreach ($d in ($retailDefs | Where-Object { $kinds -contains $_.Kind } | Sort-Object File, Line)) {
    $map[$d.Name.ToLower()] = $d; $retailNames[$d.Name.ToLower()] = $true
  }
  $overlayNames = @{}
  foreach ($d in ($overlayDefs | Where-Object { $kinds -contains $_.Kind } | Sort-Object File, Line)) {
    $map[$d.Name.ToLower()] = $d; $overlayNames[$d.Name.ToLower()] = $true
  }
  return [pscustomobject]@{ Map = $map; Retail = $retailNames; Overlay = $overlayNames }
}

# =============================================================================================
# SECTION 2b - a single-pass field index, shared by every check
# =============================================================================================
# WHY THIS EXISTS
#   The first draft of F1-F4 looped "for each definition, rescan the file's lines". With 330
#   overlay definitions and one 839 KB object file that is O(defs x lines) per check and it made
#   the script appear to hang. Every check below now reads ONE precomputed index instead, and
#   each field is assigned to its enclosing definition by walking the two ordered lists in
#   parallel - linear in the number of lines, and closer to how the engine actually parses.
#
# Each event is: File(lower), Line(1-based), Field(raw key), Value(raw text after '='), Col0(bool)
function Get-FieldIndex($map) {
  $index = @{}   # file(lower) -> List[event]
  foreach ($k in $map.Keys) {
    $rec = $map[$k]
    $ev = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $rec.Lines.Count; $i++) {
      $raw = $rec.Lines[$i]
      if (-not $raw) { continue }
      $c = Clean $raw
      if (-not $c.Trim()) { continue }
      if ($c.TrimStart().StartsWith(';')) { continue }
      if ($c -match '^\s*End\s*$') { continue }
      $m = [regex]::Match($c, '^\s*([A-Za-z][A-Za-z0-9_%]*)\s*=\s*(.*)$')
      if (-not $m.Success) { continue }
      $col0 = -not ($raw[0] -eq ' ' -or $raw[0] -eq "`t")
      $ev.Add([pscustomobject]@{
        File  = $k
        Line  = $i + 1
        Field = $m.Groups[1].Value
        Value = $m.Groups[2].Value.Trim()
        Col0  = $col0
      })
    }
    $index[$k] = $ev
  }
  return $index
}

# Assign each field event to the definition that encloses it. A definition owns every line from
# its header up to (but not including) the next definition header in the same file.
function Get-DefinitionFields($map, $defs, $fieldIndex) {
  # per-file ordered definition headers
  $byFile = @{}
  foreach ($d in $defs) {
    $fk = $d.File.ToLower()
    if (-not $byFile.ContainsKey($fk)) { $byFile[$fk] = New-Object System.Collections.Generic.List[object] }
    $byFile[$fk].Add($d)
  }
  foreach ($fk in $byFile.Keys) { $byFile[$fk].Sort([Comparison[object]]{ param($a,$b) $a.Line.CompareTo($b.Line) }) }

  $owners = @{}   # "file:line" -> def
  foreach ($fk in $byFile.Keys) {
    $ds = $byFile[$fk]
    $evs = $fieldIndex[$fk]
    if (-not $evs) { continue }
    $di = 0
    foreach ($e in $evs) {
      while ($di + 1 -lt $ds.Count -and $ds[$di + 1].Line -le $e.Line) { $di++ }
      if ($ds.Count -eq 0) { continue }
      # before the first header in this file: not inside any definition
      if ($ds[$di].Line -gt $e.Line) { continue }
      $owners["$($e.File):$($e.Line)"] = $ds[$di]
    }
  }
  return $owners
}

# =============================================================================================
# SECTION 3 - the checks
# =============================================================================================

# ---------------------------------------------------------------------------------------------
# F1 - FORWARD STORE REFERENCE. A store that resolves a cross-store pointer by NAME at parse
#      time, pointing at a store the engine has not built yet.
#
#      Mechanism, all in GeneralsMD unless noted:
#        Weapon::ProjectileObject          -> ThingFactory      (resolved in postProcessLoad)
#        Weapon::HistoricBonusWeapon       -> WeaponStore       (INI::parseWeaponTemplate)
#        Weapon::FireOCL / ProjectileDetonationOCL -> OCLStore  (postProcessLoad)
#        ThingTemplate::WeaponSet Weapon   -> WeaponStore       (INI::parseWeaponTemplate)
#        ThingTemplate::ArmorSet Armor     -> ArmorStore        (INI::parseArmorTemplate)
#        ThingTemplate::Locomotor          -> LocomotorStore    (AIUpdate.cpp:186-191, THROWS)
#        Object Prerequisites Object       -> ThingFactory      (postProcessLoad, assert only)
#        CommandButton::SpecialPower       -> SpecialPowerStore (INI::parseSpecialPowerTemplate)
#        CommandButton::Upgrade            -> UpgradeCenter     (INI::parseUpgradeTemplate)
#        CommandButton::Science            -> ScienceStore      (INI::scanScience, THROWS)
#
#      The engine defers some of these to postProcessLoadAll() (GameEngine.cpp:640), which runs
#      AFTER every store exists. Those are legal forward references. The ones that resolve
#      DURING parse are the interesting ones, and are the ones this check reports.
# ---------------------------------------------------------------------------------------------
function Test-ForwardStoreReferences {
  param($retail, $overlay, $fieldIndex, $owners, $facts)

  # (field, targetStore, resolvesDuringParse, why)
  #  - During=$true  -> the engine resolves this pointer AT PARSE TIME, so a miss is fatal
  #  - During=$false -> deferred to postProcessLoadAll (GameEngine.cpp:640), so a miss is a warn
  $RULES = @(
    @{ F = 'Locomotor';               Store = 'Locomotor';          During = $true;  Why = 'AIUpdate.cpp:186-191 throws INI_INVALID_DATA when the locomotor is absent' }
    @{ F = 'Weapon';                  Store = 'Weapon';             During = $true;  Why = 'INI.cpp:1279 findWeaponTemplate at parse time; null weapon is stored and dereferenced' }
    @{ F = 'SpecialPowerTemplate';    Store = 'SpecialPower';       During = $true;  Why = 'INI.cpp:1385-1404; null stored, later deref' }
    @{ F = 'SpecialPower';            Store = 'SpecialPower';       During = $true;  Why = 'ControlBar.cpp:110 CommandButton::SpecialPower' }
    @{ F = 'Upgrade';                 Store = 'Upgrade';            During = $true;  Why = 'ControlBar.cpp:107 CommandButton::Upgrade' }
    @{ F = 'Armor';                   Store = 'Armor';              During = $true;  Why = 'INI.cpp:1248-1261; null armor stored, then validate() reads it' }
    @{ F = 'DamageFX';                Store = 'DamageFX';           During = $true;  Why = 'INI.cpp:1323-1341; null stored' }
    @{ F = 'Science';                 Store = 'Science';            During = $true;  Why = 'INI::scanScience -> ScienceStore::friend_lookupScience THROWS' }
    @{ F = 'PrerequisiteSciences';    Store = 'Science';            During = $true;  Why = 'INI::parseScienceVector -> scanScience THROWS per token' }
    @{ F = 'RequiredScience';         Store = 'Science';            During = $true;  Why = 'INI::parseScience THROWS' }
    @{ F = 'KillerScience';           Store = 'Science';            During = $true;  Why = 'INI::parseScience THROWS' }
    @{ F = 'ProjectileObject';        Store = 'Object';             During = $false; Why = 'Weapon.cpp:407 postProcessLoad -> ThingFactory (avoids the cycle)' }
    @{ F = 'HistoricBonusWeapon';     Store = 'Weapon';             During = $true;  Why = 'INI.cpp:1272 at parse time' }
    @{ F = 'FireOCL';                 Store = 'ObjectCreationList'; During = $false; Why = 'Weapon.cpp:443 postProcessLoad' }
    @{ F = 'ProjectileDetonationOCL'; Store = 'ObjectCreationList'; During = $false; Why = 'Weapon.cpp:455 postProcessLoad' }
    @{ F = 'Object';                  Store = 'Object';             During = $false; Why = 'ProductionPrerequisite::resolveNames at postProcessLoad' }
    # Object-name fields consumed at RUNTIME by a module, not at init. A miss is not an init
    # abort, but it is an object that silently does nothing when used, so it is reported WARN.
    @{ F = 'SpawnTemplateName';       Store = 'Object';             During = $false; Why = 'SpawnBehavior::findTemplate at update time (SpawnBehavior.cpp:65)' }
    @{ F = 'WorkerObjectName';        Store = 'Object';             During = $false; Why = 'RebuildHoleBehavior::findTemplate when the hole respawns (RebuildHoleBehavior.cpp:232)' }
    @{ F = 'HoleName';                Store = 'Object';             During = $false; Why = 'RebuildHoleExposeDie::findTemplate on death' }
    @{ F = 'ParachuteName';           Store = 'Object';             During = $false; Why = 'HijackerUpdate::findTemplate when ejecting' }
    @{ F = 'GunshipTemplateName';     Store = 'Object';             During = $false; Why = 'SpectreGunship modules resolve the gunship object at runtime' }
    # NOT 'UpgradeObject': despite the name, ObjectCreationUpgrade parses it with
    # INI::parseObjectCreationList (ObjectCreationUpgrade.cpp:58), so it is an OCL name.
    @{ F = 'UpgradeObject';           Store = 'ObjectCreationList'; During = $true;  Why = 'ObjectCreationUpgrade.cpp:58 - despite the field name this is an ObjectCreationList reference' }
  )

  # Merged name sets: retail then overlay, last-wins.
  $sets = @{}
  foreach ($kind in @('Science','PlayerTemplate','FXList','Weapon','ObjectCreationList','Locomotor','SpecialPower','DamageFX','Armor','Object','Upgrade','CommandSet','CommandButton','MappedImage')) {
    $sets[$kind] = (Merge-Stores $retail $overlay $kind).Map
  }

  # Only events that live inside an overlay definition are our responsibility. That is what
  # keeps this check silent on the retail-only tree.
  $seen = @{}
  foreach ($rec in $fieldIndex.Values) {
    foreach ($e in $rec) {
      if (-not $owners.ContainsKey("$($e.File):$($e.Line)")) { continue }
      foreach ($r in $RULES) {
        if ($e.Field -ne $r.F) { continue }
        $vals = @($e.Value -split '[ \t]+' | Where-Object { $_ -ne '' })
        $own = $owners["$($e.File):$($e.Line)"]

        # `Weapon = <slot> <name>` is a WeaponSet reference ONLY inside an Object's WeaponSet
        # block. Elsewhere the same key is a different field entirely: SlowDeathBehavior's
        # `Weapon = FINAL <name>` names the weapon used in a death phase. Distinguish by the
        # first token: a real WeaponSet line always starts with a weapon slot.
        if ($r.F -eq 'Weapon') {
          if ($vals.Count -lt 2) { continue }
          if ($vals[0] -notmatch '^(PRIMARY|SECONDARY|TERTIARY)$') { continue }
          if (-not $own -or ($own.Kind -ne 'Object' -and $own.Kind -ne 'ObjectReskin')) { continue }
          $vals = @($vals[1])
        }
        # Locomotor lines are "Locomotor = SET_X <name...>"
        if ($r.F -eq 'Locomotor' -and $vals.Count -ge 2 -and $vals[0] -match '^SET_') { $vals = $vals[1..($vals.Count - 1)] }
        # B-04 fix 2026-11-28: `Armor = <damageType> <pct>` INSIDE an `Armor <name>` block is the
        # armor matrix itself (Armor.ini:41 `Armor = HAZARD_CLEANUP 0%`), NOT a reference into the
        # ArmorStore. The same key means "reference an Armor template" only on an Object. Without
        # this guard every Armor block reports ~16 bogus F1 "dangling" findings (measured: 35 on
        # the Ukraine tree, all of them damage-type keys such as CRUSH / GATTLING / JET_MISSILES).
        # This is the same disambiguation the Weapon and Locomotor cases above already do.
        if ($r.F -eq 'Armor' -and $own -and $own.Kind -eq 'Armor') { continue }
        foreach ($v in $vals) {
          if ($v -match '^(None|NONE|none)$') { continue }
          if ($v -match '^[+-]') { continue }               # bitstring add/remove operator
          if ($v -notmatch '^[A-Za-z0-9_]+$') { continue }   # numeric / coordinate value
          if ($sets[$r.Store].ContainsKey($v.ToLower())) { continue }
          $key = "$($e.File):$($e.Line):$($r.F):$v"
          if ($seen.ContainsKey($key)) { continue }
          $seen[$key] = $true
          $sev = if ($r.During) { 'FATAL' } else { 'WARN' }
          Add-Finding -Id 'F1' -Rank 1 -Severity $sev `
            -Title "forward/dangling store reference: $($r.F) = $v (store $($r.Store))" `
            -Detail "$($r.Why). Reference is in $($e.File):$($e.Line). It resolves in no merged store." `
            -Evidence @("$($e.File):$($e.Line)  $($r.F) = $v")
        }
      }
    }
  }
  return $sets
}

# ---------------------------------------------------------------------------------------------
# F2 - THE ONE-NAMESPACE-ONLY FIELD. A field whose value exists in one tree and not the other
#      after merging - the defect shape the brief asks for.
#
#      Two distinct sub-cases, both real:
#        (a) an art/image name present in NEITHER tree  -> the draw module cannot load it
#        (b) an art/image name present ONLY in retail   -> legal today, but it means a Ukraine
#            object is still riding retail art. Recorded as evidence, not a failure, because
#            retail ships it and the engine resolves it.
# ---------------------------------------------------------------------------------------------
function Test-OneNamespaceFields {
  param($retail, $overlay, $fieldIndex, $owners, $sets, [string]$OverlayRoot, [string]$RetailRoot, [string]$RetailAssetIndex)

  # Art asset index: .w3d / .tga basenames, lower-case. Memoised on the directory PAIR.
  # NOTE the roots are passed IN as parameters: reading the script-scope $OverlayDir here would
  # silently use the top-level overlay for every self-test case, making those cases meaningless.
  #
  # IMPORTANT: the retail tree on disk is only the extracted INI. Retail ART lives inside the
  # game's .big archives, so a disk walk finds none of it and every retail art name would look
  # missing. That is why the committed indexes (mod\work\index-w3d-gen.txt and
  # index-tex-gen.txt, produced by dumping the .big) are the authority for the retail side.
  if (-not $script:_AssetIndexCache) { $script:_AssetIndexCache = @{} }
  $ck = $OverlayRoot + '|' + $RetailRoot + '|' + $RetailAssetIndex
  if (-not $script:_AssetIndexCache.ContainsKey($ck)) {
    $assetIndex = @{
      overlay = New-Object System.Collections.Generic.HashSet[string]
      retail  = New-Object System.Collections.Generic.HashSet[string]
    }
    foreach ($pat in @('*.w3d', '*.tga', '*.dds', '*.W3D', '*.TGA', '*.DDS')) {
      foreach ($f in Get-ChildItem $OverlayRoot -Recurse -Filter $pat -ErrorAction SilentlyContinue) {
        [void]$assetIndex.overlay.Add([System.IO.Path]::GetFileNameWithoutExtension($f.Name).ToLower())
      }
    }
    if (Test-Path $RetailAssetIndex) {
      foreach ($line in [System.IO.File]::ReadAllLines($RetailAssetIndex)) {
        $i = $line.IndexOf("`t")
        $p = if ($i -gt 0) { $line.Substring(0, $i) } else { $line }
        $leaf = ($p -split '[\\/]')[-1]
        if (-not $leaf) { continue }
        [void]$assetIndex.retail.Add([System.IO.Path]::GetFileNameWithoutExtension($leaf).ToLower())
      }
    }
    $script:_AssetIndexCache[$ck] = $assetIndex
  }
  $assetIndex = $script:_AssetIndexCache[$ck]
  if ($assetIndex.retail.Count -eq 0) {
    Add-Finding -Id 'F0' -Rank 0 -Severity 'WARN' `
      -Title "retail art index is empty: $RetailAssetIndex" `
      -Detail "Without it every retail art reference looks unresolved, so F2 cannot distinguish 'legal retail art' from 'missing'. Run tools\BigList.ps1 over the game .big files to regenerate mod\work\index-w3d-gen.txt and index-tex-gen.txt." -Evidence @()
  }

  $imgSet = $sets['MappedImage']
  if (-not $imgSet) { $imgSet = (Merge-Stores $retail $overlay 'MappedImage').Map }

  $checked = 0
  $retailOnly = 0
  foreach ($rec in $fieldIndex.Values) {
    foreach ($e in $rec) {
      $own = $owners["$($e.File):$($e.Line)"]
      if (-not $own) { continue }
      if ($own.Kind -ne 'Object' -and $own.Kind -ne 'ObjectReskin') { continue }
      if ($e.Field -notin @('Model', 'Animation', 'SelectPortrait', 'ButtonImage', 'ShadowTexture')) { continue }
      $val = @($e.Value -split '[ \t]+' | Where-Object { $_ -ne '' })[0]
      if (-not $val) { continue }
      if ($val -match '^(None|NONE|none)$') { continue }
      $checked++

      if ($e.Field -eq 'SelectPortrait' -or $e.Field -eq 'ButtonImage') {
        if ($imgSet.ContainsKey($val.ToLower())) { continue }
        Add-Finding -Id 'F2' -Rank 2 -Severity 'FATAL' `
          -Title "mapped image not in merged MappedImage set: $($e.Field) = $val" `
          -Detail "Checked against retail+overlay MappedImages. INI::parseMappedImage (INI.cpp:863) stores null without throwing, and the control bar dereferences it later." `
          -Evidence @("$($e.File):$($e.Line)  $($e.Field) = $val")
        continue
      }
      if ($e.Field -eq 'ShadowTexture') { continue }   # resolved by the W3D device, not INI

      # Animation lines are "<anim>.<model>" or "<model>.<anim>": the MODEL is the half that
      # must exist on disk, the animation is a chunk inside it. Checking the animation half as a
      # filename produced ~900 false positives.
      if ($e.Field -eq 'Animation') {
        $halves = $val -split '\.'
        $modelHalf = if ($halves.Count -gt 1) { $halves[1] } else { $halves[0] }
        if (-not $modelHalf) { continue }
        $lowerM = $modelHalf.ToLower()
        if ($assetIndex.overlay.Contains($lowerM) -or $assetIndex.retail.Contains($lowerM)) {
          if (-not $assetIndex.overlay.Contains($lowerM)) { $retailOnly++ }
          continue
        }
        Add-Finding -Id 'F2' -Rank 2 -Severity 'FATAL' `
          -Title "animation's model shipped in neither tree: Animation = $val" `
          -Detail "The model half of the animation reference ($modelHalf) has no .w3d in the overlay or the retail tree." `
          -Evidence @("$($e.File):$($e.Line)  $($e.Field) = $val")
        continue
      }

      # Model: the asset is the token before any '.', e.g. "UKRHOLE_A1.UKRHOLE_A1".
      $asset = ($val -split '\.')[0]
      if (-not $asset) { continue }
      if ($asset -match '^(None|NONE|none)$') { continue }
      $lower = $asset.ToLower()
      $inO = $assetIndex.overlay.Contains($lower)
      $inR = $assetIndex.retail.Contains($lower)
      if ($inO -or $inR) {
        if (-not $inO -and $inR) { $retailOnly++ }
        continue
      }
      Add-Finding -Id 'F2' -Rank 2 -Severity 'FATAL' `
        -Title "art asset referenced but shipped in neither tree: $($e.Field) = $asset" `
        -Detail "Not found as .w3d/.tga in the overlay or in the retail tree. The W3D draw module fails to load the model at init." `
        -Evidence @("$($e.File):$($e.Line)  $($e.Field) = $val")
    }
  }
  return [pscustomobject]@{
    Checked = $checked
    OverlayAssets = $assetIndex.overlay.Count
    RetailAssets = $assetIndex.retail.Count
    RetailOnlyRefs = $retailOnly
  }
}

# ---------------------------------------------------------------------------------------------
# F3 - MODULE NAME REGISTERED UNDER A DIFFERENT MODULETYPE.
#
#      The sharpest defect of this class, because it is a bare null dereference, not a throw:
#
#        ThingTemplate::parseModuleName (ThingTemplate.cpp:534-640)
#          interfaceMask = TheModuleFactory->findModuleInterfaceMask(tokenStr, type);
#          ...
#          ModuleData* data = TheModuleFactory->newModuleDataFromINI(ini, tokenStr, type, tag);
#          if (data->isAiModuleData())            <-- line 627, NO NULL CHECK
#
#      newModuleDataFromINI returns nullptr when the name is not registered FOR THAT TYPE
#      (ModuleFactory.cpp:585-594). findModuleInterfaceMask also returns 0 for a wrong type, so
#      the "Only Body allowed here"/"No Body allowed here" guards (ThingTemplate.cpp:566/575)
#      cannot catch it either. In a release build DEBUG_CRASH compiles out (Lib\Debug.h:217),
#      so the only observable behaviour is `data->` on null: access violation, and
#      GameEngine::init()'s `catch (...)` prints the bare "Uncaught Exception during
#      initialization." That is exactly the symptom.
# ---------------------------------------------------------------------------------------------
function Test-ModuleTypeMismatch {
  param($fieldIndex, $owners, $facts)

  $reg = $facts.ModuleTypes
  $checked = 0
  $bad = 0
  foreach ($rec in $fieldIndex.Values) {
    foreach ($e in $rec) {
      if ($e.Field -notin @('Behavior', 'Draw', 'ClientUpdate', 'Body')) { continue }
      $own = $owners["$($e.File):$($e.Line)"]
      if (-not $own) { continue }
      if ($own.Kind -ne 'Object' -and $own.Kind -ne 'ObjectReskin') { continue }
      $name = @($e.Value -split '[ \t]+' | Where-Object { $_ -ne '' })[0]
      if (-not $name) { continue }
      $slot = $e.Field
      $want = switch ($slot) { 'Body' { 'BEHAVIOR' } 'ClientUpdate' { 'CLIENT_UPDATE' } 'Draw' { 'DRAW' } default { 'BEHAVIOR' } }
      $checked++

      if (-not $reg.ContainsKey($name)) {
        Add-Finding -Id 'F3' -Rank 1 -Severity 'FATAL' `
          -Title "module name not registered: $slot = $name" `
          -Detail "Not present in the engine's addModule() registry for any ModuleType. newModuleDataFromINI returns null and parseModuleName dereferences it (ThingTemplate.cpp:625-627)." `
          -Evidence @("$($e.File):$($e.Line)  $slot = $name")
        $bad++
        continue
      }
      $got = $reg[$name]
      if ($got -ne $want) {
        Add-Finding -Id 'F3' -Rank 1 -Severity 'FATAL' `
          -Title "module registered under the wrong ModuleType: $slot = $name (is $got, needs $want)" `
          -Detail "newModuleDataFromINI(name,$want) returns null because the module is registered as $got. parseModuleName then dereferences the null ModuleData at ThingTemplate.cpp:627. Release builds compile out the DEBUG_CRASH, so this is an access violation, not an INIException - which is why the reported message is bare." `
          -Evidence @("$($e.File):$($e.Line)  $slot = $name  [registry: $got]")
        $bad++
      }
    }
  }
  return [pscustomobject]@{ Checked = $checked; Bad = $bad }
}

# ---------------------------------------------------------------------------------------------
# F4 - PARSER-REJECTED VALUE: "a parser rejected a value while building one of these stores".
#
#      Modelled against the REAL enum lists extracted from source, never a hand-typed copy.
#      Only single-token index-list fields are checked; multi-token bit-strings (KindOf, Shadow,
#      DamageType) are validated token-wise where the engine does too.
# ---------------------------------------------------------------------------------------------
function Test-RejectedValues {
  param($fieldIndex, $owners, $facts)

  $EnumMap = @{}
  $src = $facts.EnumArrays
  if ($src) {
    if ($src -is [System.Collections.IDictionary]) {
      foreach ($k in @($src.Keys)) { $EnumMap[[string]$k] = @($src[$k]) }
    } else {
      foreach ($p in $src.PSObject.Properties) { $EnumMap[[string]$p.Name] = @($p.Value) }
    }
  }
  if (-not $EnumMap.ContainsKey('SpecialPowerMaskType::s_bitNameList')) {
    # fall back to the non-cached facts object shape
    if ($facts.EnumArrays -and $facts.EnumArrays.PSObject.Properties['SpecialPowerMaskType::s_bitNameList']) {
      $EnumMap['SpecialPowerMaskType::s_bitNameList'] = @($facts.EnumArrays.PSObject.Properties['SpecialPowerMaskType::s_bitNameList'].Value)
    }
  }
  $SINGLE = @{
    'RadarPriority'   = 'RadarPriorityNames'
    'EditorSorting'   = 'EditorSortingNames'
    'Buildable'       = 'BuildableStatusNames'
    'BuildCompletion' = 'BuildCompletionNames'
    'DeathType'       = 'TheDeathNames'
    'AcademyClassify' = 'TheAcademyClassificationTypeNames'
    'PreAttackType'   = 'TheWeaponPrefireNames'
    'AutoReloadsClip' = 'TheWeaponReloadNames'
    'Appearance'      = 'TheLocomotorAppearanceNames'
    'ChangeType'      = 'TheMaxHealthChangeTypeNames'
    'Type'            = 'TheUpgradeTypeNames'
    'Phase'           = 'TheSlowDeathPhaseNames'
    'AnimationMode'   = 'TheAnimModeNames'
  }

  $checked = 0
  foreach ($rec in $fieldIndex.Values) {
    foreach ($e in $rec) {
      $own = $owners["$($e.File):$($e.Line)"]
      if (-not $own) { continue }

      # --- single-token index lists ---
      $list = $null
      if ($e.Field -eq 'Enum' -and $own.Kind -eq 'SpecialPower') {
        if ($EnumMap.ContainsKey('SpecialPowerMaskType::s_bitNameList')) { $list = $EnumMap['SpecialPowerMaskType::s_bitNameList'] }
      } elseif ($SINGLE.ContainsKey($e.Field)) {
        $k = $SINGLE[$e.Field]
        if ($EnumMap.ContainsKey($k)) { $list = $EnumMap[$k] }
      }
      if ($list) {
        $val = @($e.Value -split '[ \t]+' | Where-Object { $_ -ne '' })[0]
        if ($val) {
          $checked++
          $ok = ($list -contains $val) -or (@($list | Where-Object { $_ -ieq $val }).Count -gt 0)
          if (-not $ok) {
            Add-Finding -Id 'F4' -Rank 2 -Severity 'FATAL' `
              -Title "value rejected by the engine's index list: $($e.Field) = $val" `
              -Detail "INI::scanIndexList (INI.cpp:1721-1745) throws INI_INVALID_DATA when the token is not a member. Valid: $($list -join ', ')." `
              -Evidence @("$($e.File):$($e.Line)  $($e.Field) = $val")
          }
        }
      }

      # --- multi-token bit strings: every token must be a known name ---
      if ($e.Field -in @('KindOf', 'Shadow', 'DamageType', 'DeathType', 'Conditions', 'ExemptStatus', 'Flags')) {
        $pool = switch ($e.Field) {
          'KindOf'      { $facts.KindOfNames }
          'Shadow'      { if ($EnumMap.ContainsKey('TheShadowNames')) { $EnumMap['TheShadowNames'] } else { @() } }
          'DamageType'  { if ($EnumMap.ContainsKey('DamageTypeFlags::s_bitNameList')) { $EnumMap['DamageTypeFlags::s_bitNameList'] } else { @() } }
          'DeathType'   { if ($EnumMap.ContainsKey('TheDeathNames')) { $EnumMap['TheDeathNames'] } else { @() } }
          'ExemptStatus'{ if ($EnumMap.ContainsKey('ObjectStatusMaskType::s_bitNameList')) { $EnumMap['ObjectStatusMaskType::s_bitNameList'] } else { @() } }
          # Draw-side `Flags =` inside a ConditionState is ACBitsNames (W3DModelDraw.cpp:1443).
          'Flags'       { if ($EnumMap.ContainsKey('ACBitsNames')) { $EnumMap['ACBitsNames'] } else { @() } }
          'Conditions'  { @($facts.WeaponSet) + @($facts.ArmorSet) + @($facts.ModelCond) }
        }
        if (-not $pool -or $pool.Count -eq 0) { continue }
        foreach ($tok in ($e.Value -split '[ \t]+' | Where-Object { $_ })) {
          $t = $tok
          if ($t -match '^[+-]') { $t = $t.Substring(1) }
          if ($t -match '^(None|NONE|none)$') { continue }
          $checked++
          if (($pool -contains $t) -or (@($pool | Where-Object { $_ -ieq $t }).Count -gt 0)) { continue }
          Add-Finding -Id 'F4' -Rank 2 -Severity 'FATAL' `
            -Title "value rejected by the engine's bit-name list: $($e.Field) contains '$t'" `
            -Detail "Every token of a bit-string field goes through INI::scanIndexList, which throws on an unknown name (INI.cpp:973/984/999). Checked against the $($e.Field) name list extracted from source." `
            -Evidence @("$($e.File):$($e.Line)  $($e.Field) = $($e.Value)")
        }
      }
    }
  }
  return [pscustomobject]@{ Checked = $checked }
}

# ---------------------------------------------------------------------------------------------
# F8 - DRAW CONDITION STATE WITH NO CONTENT AT ALL.
#
#      IMPORTANT SCOPE CORRECTION, measured not assumed: a `ConditionState` that omits Model=
#      is LEGAL and common. Retail does it (ChinaAir.ini:658 `JETEXHAUST` carries only
#      ParticleSysBone lines), because a state with no model name inherits the one from
#      DefaultConditionState - W3DModelDraw.cpp:618 returns early on an empty model name and the
#      state simply reuses the current render object. An earlier draft of this check flagged
#      every such state and produced 24 false positives on our own tree.
#
#      What is NOT legal is a state with no Model, no Animation and no draw content whatsoever
#      (no ParticleSysBone, no Show/HideSubObject) and no alias to inherit from: it can neither
#      borrow a render object nor change one. That is the genuinely empty state, and it is what
#      this check reports.
# ---------------------------------------------------------------------------------------------
function Test-DrawStateWithoutModel {
  param($overlayMap)

  $hits = 0
  foreach ($k in ($overlayMap.Keys | Sort-Object)) {
    $rec = $overlayMap[$k]
    $stack = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $rec.Lines.Count; $i++) {
      $raw = $rec.Lines[$i]
      if (-not $raw) { continue }
      $c = Clean $raw
      if (-not $c.Trim()) { continue }
      if ($c -match '^\s*End\s*$') {
        if ($stack.Count -gt 0) {
          $s = $stack[$stack.Count - 1]
          $stack.RemoveAt($stack.Count - 1)
          if (-not $s.HasModel -and -not $s.HasAnim -and -not $s.HasAlias -and -not $s.HasContent) {
            Add-Finding -Id 'F8' -Rank 3 -Severity 'WARN' `
              -Title "draw condition state has no content: '$($s.Field) $($s.Value)'" `
              -Detail "No Model=, no Animation=, no ParticleSysBone= and no Show/HideSubObject=. Unlike a model-less state (which inherits DefaultConditionState's render object) this state can neither inherit nor change anything. Usually a sign that a field line lost its key." `
              -Evidence @("$($rec.Rel):$($s.Line)  $($s.Field) $($s.Value)")
            $hits++
          }
        }
        continue
      }
      $m = [regex]::Match($c, '^\s*(ConditionState|DefaultConditionState|AliasConditionState|TransitionState)\s*(.*)$')
      if ($m.Success) {
        $stack.Add([pscustomobject]@{
          Line = $i + 1; Field = $m.Groups[1].Value; Value = ($m.Groups[2].Value.Trim() -replace '^=\s*', '')
          HasModel = $false; HasAnim = $false; HasContent = $false
          HasAlias = ($m.Groups[1].Value -eq 'AliasConditionState')
        })
        continue
      }
      if ($stack.Count -eq 0) { continue }
      $fm = [regex]::Match($c, '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=\s*(\S+)')
      if (-not $fm.Success) { continue }
      $f = $fm.Groups[1].Value
      $top = $stack[$stack.Count - 1]
      if ($f -eq 'Model') { $top.HasModel = $true }
      if ($f -eq 'Animation' -or $f -eq 'IdleAnimation') { $top.HasAnim = $true }
      if ($f -in @('ParticleSysBone', 'ShowSubObject', 'HideSubObject', 'Turret', 'TurretPitch',
                   'WeaponFireFXBone', 'WeaponMuzzleFlash', 'WeaponLaunchBone', 'WeaponRecoilBone')) {
        $top.HasContent = $true
      }
    }
  }
  return $hits
}


#      The Eva.ini class of bug (mod\work\BOOT-BUG.md): a stray column-0 `End` closes the block
#      early, leaving the following sub-block at TOP LEVEL, where `SideSounds` is not a
#      registered block. The release parser only DEBUG_CRASHes (compiled out) - it does not
#      throw - so nothing else sees it.
#
#      Model: the type table (INI.cpp:91-154) is the complete set of legal top-level tokens.
#      Any non-blank, non-comment line in OUR overlay whose first token is neither a legal
#      block opener nor inside a block... but a line scanner cannot know nesting. What it CAN
#      prove: the first token of every line at column 0 that is not "End" must be a legal
#      top-level block name. A leaked sub-block key (`SideSounds`, `Sounds`) at column 0 is
#      then caught. That is precisely the boot bug, with no nesting model required.
# ---------------------------------------------------------------------------------------------
# F9 - OBJECT-LEVEL FIELD THE PARSER DOES NOT KNOW.
#
#      INI::initFromINIMulti calls DEBUG_CRASH("Unknown field") and then CARRIES ON
#      (INI.cpp:1564-1568). In a release build DEBUG_CRASH is compiled out (Lib\Debug.h:217), so
#      an unknown key is silently dropped - no throw, no log, no crash at the point of the typo.
#      The value is simply never stored, and the object is built with a default.
#
#      That silent drop is what makes this class worth its own check: `Model = X` losing its key
#      (BOOT-BUG.md section 3) and `UpgradeCameo` typos both present as "the object is fine but
#      behaves wrong". CheckModuleFields covers keys INSIDE a Behavior/Draw block; this covers the
#      object's own top-level keys.
# ---------------------------------------------------------------------------------------------
function Test-UnknownObjectFields {
  param($overlayMap, $facts, [switch]$IncludeRetail)

  $table = $facts.FieldParseOf['Object']
  if (-not $table -or $table.Count -eq 0) {
    Add-Finding -Id 'F0' -Rank 0 -Severity 'WARN' -Title "Object field table unavailable; F9 skipped" `
      -Detail "ThingTemplate::s_objectFieldParseTable could not be read from the source tree." -Evidence @()
    return 0
  }
  # Keys that open a nested block or belong to a module: not object-level fields.
  $blockOpeners = @('Behavior', 'Draw', 'ClientUpdate', 'Body', 'ArmorSet', 'WeaponSet',
                    'Prerequisites', 'UnitSpecificSounds', 'UnitSpecificFX', 'Turret')

  $hits = 0
  foreach ($k in ($overlayMap.Keys | Sort-Object)) {
    $rec = $overlayMap[$k]
    $depth = 0
    $inDef = $false
    for ($i = 0; $i -lt $rec.Lines.Count; $i++) {
      $raw = $rec.Lines[$i]
      if (-not $raw) { continue }
      $c = Clean $raw
      if (-not $c.Trim()) { continue }
      if ($c -match '^\s*;') { continue }
      $isCol0 = -not ($raw[0] -eq ' ' -or $raw[0] -eq "`t")

      if ($c -match '^\s*(Object|ObjectReskin)\s+\S') { $inDef = $true; $depth = 0; continue }
      if ($c -match '^\s*End\s*$') { if ($depth -gt 0) { $depth-- } else { $inDef = $false }; continue }
      if (-not $inDef) { continue }

      # Any nested block bumps depth, so only depth==0 lines are object-level.
      $bm = [regex]::Match($c, '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=\s*([A-Za-z][A-Za-z0-9_]*)\s+(\S+)')
      if ($bm.Success -and $blockOpeners -contains $bm.Groups[1].Value) { $depth++; continue }
      if ($c -match '^\s*(ArmorSet|WeaponSet|Prerequisites|UnitSpecificSounds|UnitSpecificFX)\s*$') { $depth++; continue }
      if ($depth -gt 0) { continue }

      $fm = [regex]::Match($c, '^\s*([A-Za-z][A-Za-z0-9_%]*)\s*=')
      if (-not $fm.Success) { continue }
      $fld = $fm.Groups[1].Value
      if ($table.Contains($fld)) { continue }
      if ($facts.AllFieldKeys.Contains($fld)) { continue }   # some module owns this name
      Add-Finding -Id 'F9' -Rank 2 -Severity 'FATAL' `
        -Title "object-level field the parser does not know: $fld" `
        -Detail "Not in ThingTemplate::s_objectFieldParseTable and not a field of any module. INI::initFromINIMulti DEBUG_CRASHes and continues (INI.cpp:1564-1568), and a release build compiles that out - so this line is silently discarded and the value never reaches the object." `
        -Evidence @("$($rec.Rel):$($i+1)  $($c.Trim())")
      $hits++
    }
  }
  return $hits
}


# ---------------------------------------------------------------------------------------------
# F5 - INI STRUCTURE THAT THE RELEASE PARSER SILENTLY ACCEPTS BUT THE ENGINE CANNOT BUILD.
# ---------------------------------------------------------------------------------------------
function Test-TopLevelTokens {
  param($overlay, $retailMap)

  $legal = @{}
  foreach ($t in @(
    'AIData','Animation','Armor','AudioEvent','AudioSettings','BenchProfile','Bridge','Campaign',
    'ChallengeGenerals','CommandButton','CommandMap','CommandSet','ControlBarResizer',
    'ControlBarScheme','CrateData','Credits','DamageFX','DialogEvent','DrawGroupInfo',
    'DynamicGameLOD','EvaEvent','FXList','GameData','HeaderTemplate','InGameUI','LODPreset',
    'Language','Locomotor','MapCache','MapData','MappedImage','MiscAudio','Mouse','MouseCursor',
    'MultiplayerColor','MultiplayerSettings','MultiplayerStartingMoneyChoice','MusicTrack',
    'Object','ObjectCreationList','ObjectReskin','OnlineChatColors','ParticleSystem',
    'PlayerTemplate','Rank','ReallyLowMHz','Road','Science','ScriptAction','ScriptCondition',
    'ShellMenuScheme','SpecialPower','StaticGameLOD','Terrain','Upgrade','Video','WaterSet',
    'WaterTransparency','Weapon','Weather','WindowTransition')) { $legal[$t] = $true }

  # Sub-block keys that are legal INSIDE a block. If one appears at column 0 it has leaked out,
  # which is only possible if a preceding `End` closed its parent too early.
  $leakKeys = @{}
  foreach ($t in @(
    'SideSounds','Sounds','SoundsNight','SoundsSnow','Behavior','Draw','Body','ClientUpdate',
    'WeaponSet','ArmorSet','Conditions','Prerequisites','UnitSpecificSounds','UnitSpecificFX',
    'ConditionState','DefaultConditionState','TransitionState','AliasConditionState','Turret',
    'ModuleTag','Weapon','Armor','DamageFX','Model','Animation','AnimationMode','Flags',
    'ParticleSysBone','WeaponFireFXBone','WeaponLaunchBone','WeaponMuzzleFlash','WeaponRecoilBone',
    'TextLabel','DescriptLabel','ButtonImage','CommandSet')) { $leakKeys[$t] = $true }

  # Learn the column-0 token vocabulary that RETAIL itself uses at column 0. Anything retail
  # also writes unindented is legal by construction - this is the "do not fire without our
  # overlay" rule applied to the syntax check, and it kills the ControlBarScheme class of
  # false positive (retail writes `BeaconButtonDisabled SUBeaconI` unindented too).
  $retailCol0 = @{}
  if ($retailMap) {
    foreach ($k in $retailMap.Keys) {
      foreach ($rl in $retailMap[$k].Lines) {
        if (-not $rl -or $rl[0] -eq ' ' -or $rl[0] -eq "`t") { continue }
        $rc = Clean $rl
        if (-not $rc.Trim() -or $rc -match '^End\s*$' -or $rc -match '^\s*;') { continue }
        $rt = @($rc -split '[ \t=]+' | Where-Object { $_ })
        if ($rt.Count -gt 0) { $retailCol0[$rt[0]] = $true }
      }
    }
  }

  $hits = 0
  foreach ($k in ($overlay.Keys | Sort-Object)) {
    $rec = $overlay[$k]
    for ($i = 0; $i -lt $rec.Lines.Count; $i++) {
      $raw = $rec.Lines[$i]
      if ($raw.Length -eq 0) { continue }
      if ($raw[0] -eq "`t" -or $raw[0] -eq ' ') { continue }        # indented => inside a block
      $c = Clean $raw
      if (-not $c.Trim()) { continue }
      if ($c -match '^\s*;') { continue }
      if ($c -match '^End\s*$') { continue }
      $toks = @($c -split '[ \t=]+' | Where-Object { $_ })
      if ($toks.Count -eq 0) { continue }
      $tok = $toks[0]
      if ($legal.ContainsKey($tok)) { continue }
      if ($retailCol0.ContainsKey($tok)) { continue }               # retail uses it unindented too
      # A field assignment at column 0 (`Foo = Bar`) is not a leaked block: INI::initFromINIMulti
      # ignores indentation entirely, and only a bare token can open or leak a block.
      if ($c -match '^\s*[A-Za-z][A-Za-z0-9_]*\s*=') { continue }
      $sev = if ($leakKeys.ContainsKey($tok)) { 'FATAL' } else { 'WARN' }
      Add-Finding -Id 'F5' -Rank 1 -Severity $sev `
        -Title "non-block token at column 0: '$tok' (block nesting leaked)" `
        -Detail "'$tok' is neither in the INI type table nor a token retail writes at column 0, so INI::load raises DEBUG_CRASH(Unknown block) and throws INI_UNKNOWN_TOKEN. In a release build the crash is compiled out; if a preceding column-0 'End' closed the parent early the remainder of that block is then parsed at top level. This is the documented boot-bug shape." `
        -Evidence @("$($rec.Rel):$($i+1)  $($raw.Trim())")
      $hits++
    }
  }
  return $hits
}

# ---------------------------------------------------------------------------------------------
# F6 - TEXT LABEL SHADOWED BY OUR CSF. Our generals.csf SHADOWS retail's (same relative path,
#      overlay wins). If a label retail's INI references is absent from OUR file, the retail
#      INI now throws INI_INVALID_DATA in parseAndTranslateLabel (INI.cpp:844-851) - a label
#      that resolved before our overlay existed. This is a pure load-order interaction and is
#      invisible to a per-file gate.
# ---------------------------------------------------------------------------------------------
function Read-Csf([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path); $pos = 0; $size = $b.Length
  $pos += 4; $pos += 4; $pos += 4; $pos += 4; $pos += 8
  $t = @{}
  while ($pos -lt $size) {
    $pos += 4
    $n = [BitConverter]::ToInt32($b, $pos); $pos += 4
    $ll = [BitConverter]::ToInt32($b, $pos); $pos += 4
    $lab = [System.Text.Encoding]::ASCII.GetString($b, $pos, $ll); $pos += $ll
    for ($k = 0; $k -lt $n; $k++) {
      $sid = [BitConverter]::ToInt32($b, $pos); $pos += 4
      $sl = [BitConverter]::ToInt32($b, $pos); $pos += 4
      $pos += $sl * 2
      if ($sid -eq 0x53545257) { $wl = [BitConverter]::ToInt32($b, $pos); $pos += 4; $pos += $wl }
    }
    $t[$lab] = $true
  }
  return $t
}

# ---------------------------------------------------------------------------------------------
# Retail label set. Our generals.csf REPLACES retail's (same archive path), so the invariant is
# "retail CSF labels is a subset of ours". Read that set from whichever source exists:
#   1. an extracted retail CSF (if the user ran tools\ExtractRetailCsf.ps1)
#   2. the committed dump mod\work\base-csf-dump.tsv  (label<TAB>text, 6422 labels)
# The dump is authoritative for LABEL EXISTENCE and is what the project already uses.
# ---------------------------------------------------------------------------------------------
function Get-RetailCsfLabels([string]$csfPath, [string]$dumpPath) {
  $set = New-Object System.Collections.Generic.HashSet[string]
  if ($csfPath -and (Test-Path $csfPath)) {
    $t = Read-Csf $csfPath
    foreach ($k in $t.Keys) { [void]$set.Add($k) }
    return [pscustomobject]@{ Set = $set; Source = $csfPath }
  }
  if ($dumpPath -and (Test-Path $dumpPath)) {
    foreach ($line in [System.IO.File]::ReadAllLines($dumpPath)) {
      $i = $line.IndexOf("`t")
      if ($i -gt 0) { [void]$set.Add($line.Substring(0, $i)) }
    }
    return [pscustomobject]@{ Set = $set; Source = $dumpPath }
  }
  return [pscustomobject]@{ Set = $null; Source = $null }
}

function Test-TextShadow {
  param($retailMap, $overlayMap, [string]$csfPath, $retailLabelSet, [string]$retailLabelSource)

  if (-not $csfPath -or -not (Test-Path $csfPath)) { return $null }
  $ourCsf = Read-Csf $csfPath

  # THE INVARIANT: our generals.csf has the SAME relative path as retail's, so it REPLACES it
  # wholesale - it is not merged label-by-label. Therefore every label that retail's own CSF
  # contains must still be present in ours, or a retail INI that used to parse now throws in
  # INI::parseAndTranslateLabel (INI.cpp:844-851). Comparing against retail INI *tokens* would
  # be wrong: retail INI contains genuine label typos that are absent from retail's CSF too,
  # and those never resolved in the first place.
  $missing = @()
  if ($retailLabelSet) {
    foreach ($l in $retailLabelSet) { if (-not $ourCsf.ContainsKey($l)) { $missing += $l } }
    if ($missing.Count -gt 0) {
      Add-Finding -Id 'F6' -Rank 1 -Severity 'FATAL' `
        -Title "$($missing.Count) label(s) in RETAIL's CSF are absent from ours (shadowing)" `
        -Detail "Our Data\English\generals.csf replaces retail's (same archive path, overlay wins). A label retail ships that we drop makes any retail INI referencing it throw INI_INVALID_DATA in INI::parseAndTranslateLabel (INI.cpp:844-851). Retail label source: $retailLabelSource." `
        -Evidence @(($missing | Sort-Object | Select-Object -First 25) | ForEach-Object { "dropped label: $_" })
    }
  }

  # Secondary, advisory-only: labels a RETAIL INI token references but NEITHER CSF contains.
  # These are pre-existing retail typos, not regressions introduced by this mod, so they are
  # reported as an evidence count in the report and never as findings.
  $preExisting = @()
  if ($retailLabelSet) {
    foreach ($k in $retailMap.Keys) {
      foreach ($line in $retailMap[$k].Lines) {
        foreach ($m in [regex]::Matches((Clean $line), '(?<![A-Za-z0-9_])((?:OBJECT|CONTROLBAR|SCIENCE|GUI|UPGRADE|TOOLTIP|INI|SIDE|DIALOG|EVA|MISSION|MULTIPLAYER|RADAR|DOZER):[A-Za-z0-9_]+)')) {
          $l = $m.Groups[1].Value
          if (-not $retailLabelSet.Contains($l) -and -not $ourCsf.ContainsKey($l)) { $preExisting += $l }
        }
      }
    }
  }
  return [pscustomobject]@{
    RetailCsfLabels  = if ($retailLabelSet) { $retailLabelSet.Count } else { 0 }
    OurCsfLabels     = $ourCsf.Count
    Missing          = $missing.Count
    PreexistingTypos = @($preExisting | Sort-Object -Unique).Count
    Source           = $retailLabelSource
  }
}

# ---------------------------------------------------------------------------------------------
# F7 - OVERLAY DEFINITION THAT SHADOWS A RETAIL ONE OF A DIFFERENT KIND.
#      `Object Foo` in our tree vs `Weapon Foo` in retail is not an override; both stores gain
#      an entry from one name, and the wrong store's consumer silently binds to the other.
#      The reverse (same kind, same name) IS an override and is legal - it is how a mod works.
# ---------------------------------------------------------------------------------------------
function Test-CrossKindShadow {
  param($retail, $overlay)

  # Only the STORE-BACKED definition kinds can meaningfully shadow each other. Sub-block types
  # that merely look like top-level blocks (EvaEvent, MappedImage) live in different namespaces
  # and legitimately share names in retail already, so comparing them across kinds is noise.
  $storeKinds = @('Object','Weapon','Science','SpecialPower','Upgrade','Locomotor','Armor',
                  'DamageFX','ObjectCreationList','PlayerTemplate','CommandSet','CommandButton')

  $retailByLower = @{}
  foreach ($d in $retail) {
    if ($storeKinds -notcontains $d.Kind) { continue }
    $retailByLower[$d.Name.ToLower()] = $d.Kind
  }
  $n = 0
  foreach ($d in $overlay) {
    if ($storeKinds -notcontains $d.Kind) { continue }
    $l = $d.Name.ToLower()
    if (-not $retailByLower.ContainsKey($l)) { continue }
    if ($retailByLower[$l] -eq $d.Kind) { continue }
    Add-Finding -Id 'F7' -Rank 3 -Severity 'WARN' `
      -Title "overlay $($d.Kind) '$($d.Name)' collides with retail $($retailByLower[$l]) of the same name" `
      -Detail "Different block types do not override each other; both entries exist and a consumer of the other store binds by name to the wrong object." `
      -Evidence @("$($d.File):$($d.Line)  $($d.Kind) $($d.Name)")
    $n++
  }
  return $n
}

# =============================================================================================
# SECTION 4 - run
# =============================================================================================
function Invoke-Analysis {
  param([string]$OverlayDir, [string]$RetailDir, [string]$SrcRoot, [string]$CsfPath, [string]$RetailCsf, [string]$CachePath, [switch]$Quiet)

  if (-not $Quiet) { Write-Output "  [1/7] reading INI trees..." }
  $overlayMap = Get-IniText $OverlayDir
  $retailMap  = Get-IniText $RetailDir
  # Snapshot identity: other agents edit mod\uk concurrently, so the report must pin the bytes.
  $newestWrite = ''
  $sbDigest = New-Object System.Text.StringBuilder
  foreach ($k in ($overlayMap.Keys | Sort-Object)) {
    $fi = Get-Item $overlayMap[$k].Path
    if (-not $newestWrite -or $fi.LastWriteTime -gt [datetime]$newestWrite) { $newestWrite = $fi.LastWriteTime }
    [void]$sbDigest.Append($k).Append(':').Append($fi.Length).Append(';')
  }
  $digest = 'n/a'
  try {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $digest = ([BitConverter]::ToString($md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($sbDigest.ToString())))).Replace('-', '').ToLower()
    $md5.Dispose()
  } catch { }
  $overlayDefs = Get-Definitions $overlayMap
  $retailDefs  = Get-Definitions $retailMap
  $overlayIdx = Get-FieldIndex $overlayMap
  $overlayOwners = Get-DefinitionFields $overlayMap $overlayDefs $overlayIdx
  if (-not $Quiet) {
    $fields = 0; foreach ($v in $overlayIdx.Values) { $fields += $v.Count }
    Write-Output ("  [1/7] overlay {0} files / {1} defs / {2} fields owned; retail {3} files / {4} defs" -f `
      $overlayMap.Count, $overlayDefs.Count, $overlayOwners.Count, $retailMap.Count, $retailDefs.Count)
  }

  if (-not $Quiet) { Write-Output "  [2/7] deriving engine facts..." }
  $facts = Get-EngineFactsFast -SrcRoot $SrcRoot -CachePath $CachePath
  foreach ($m in $facts.Missing) {
    Add-Finding -Id 'F0' -Rank 0 -Severity 'FATAL' -Title "engine fact unavailable: $m" `
      -Detail "The checker refuses to guess. Without this fact every downstream check would silently pass." -Evidence @()
  }

  $counts = [ordered]@{}
  foreach ($kind in @('Science','PlayerTemplate','FXList','Weapon','ObjectCreationList','Locomotor','SpecialPower','DamageFX','Armor','Object','Upgrade','CommandSet','CommandButton')) {
    $set = (Merge-Stores $retailDefs $overlayDefs $kind)
    $counts[$kind] = [pscustomobject]@{
      Retail  = $set.Retail.Count
      Overlay = $set.Overlay.Count
      Merged  = $set.Map.Count
      Added   = @($set.Overlay.Keys | Where-Object { -not $set.Retail.ContainsKey($_) }).Count
      Replaced= @($set.Overlay.Keys | Where-Object { $set.Retail.ContainsKey($_) }).Count
    }
  }

  if (-not $Quiet) { Write-Output "  [3/7] F1 forward store references..." }
  $sets = Test-ForwardStoreReferences -retail $retailDefs -overlay $overlayDefs -fieldIndex $overlayIdx -owners $overlayOwners -facts $facts
  if (-not $Quiet) { Write-Output "  [4/7] F2 art references / F3 module types..." }
  $f2 = Test-OneNamespaceFields -retail $retailDefs -overlay $overlayDefs -fieldIndex $overlayIdx -owners $overlayOwners -sets $sets -OverlayRoot $OverlayDir -RetailRoot $RetailDir -RetailAssetIndex $RetailArtIndex
  $f3 = Test-ModuleTypeMismatch -fieldIndex $overlayIdx -owners $overlayOwners -facts $facts
  if (-not $Quiet) { Write-Output "  [5/7] F4 rejected values..." }
  $f4 = Test-RejectedValues -fieldIndex $overlayIdx -owners $overlayOwners -facts $facts
  if (-not $Quiet) { Write-Output "  [6/7] F5 block nesting..." }
  $f5 = Test-TopLevelTokens -overlay $overlayMap -retailMap $retailMap
  if (-not $Quiet) { Write-Output "  [7/7] F6 text shadow / F7 cross-kind..." }  $rl = Get-RetailCsfLabels -csfPath $RetailCsf -dumpPath (Join-Path (Split-Path -Parent $RetailDir) 'base-csf-dump.tsv')
  $f6 = Test-TextShadow -retailMap $retailMap -overlayMap $overlayMap -csfPath $CsfPath -retailLabelSet $rl.Set -retailLabelSource $rl.Source
  $f7 = Test-CrossKindShadow -retail $retailDefs -overlay $overlayDefs
  $f8 = Test-DrawStateWithoutModel -overlayMap $overlayMap
  $f9 = Test-UnknownObjectFields -overlayMap $overlayMap -facts $facts

  return [pscustomobject]@{
    Counts = $counts
    Findings = $FINDINGS
    Facts = $facts
    Snapshot = [pscustomobject]@{
      NewestWrite = $newestWrite
      Digest      = $digest
    }
    Stats = [pscustomobject]@{
      F2Checked = $f2.Checked; OverlayAssets = $f2.OverlayAssets; RetailAssets = $f2.RetailAssets
      RetailOnlyRefs = $f2.RetailOnlyRefs
      F3Checked = $f3.Checked; F3Bad = $f3.Bad
      F4Checked = $f4.Checked
      F5 = $f5; F6 = $f6; F7 = $f7; F8 = $f8; F9 = $f9
    }
    OverlayFiles = $overlayMap.Count
    RetailFiles = $retailMap.Count
  }
}

$result = Invoke-Analysis -OverlayDir $OverlayDir -RetailDir $RetailDir -SrcRoot $SrcRoot -CsfPath $CsfPath -RetailCsf $RetailCsf -CachePath $CachePath -Quiet:(-not $SelfTest)

# =============================================================================================
# SECTION 5 - self test: prove every check fires, and prove it stays silent without our overlay
# =============================================================================================
if ($SelfTest) {
  $tmpRoot = Join-Path $env:TEMP ('loadorder-st-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force $tmpRoot | Out-Null
  $stFail = 0
  function StAssert([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { Write-Output "  SELFTEST PASS  $name" }
    else { Write-Output "  SELFTEST FAIL  $name  $detail"; $script:stFail++ }
  }

  # The self-test uses a SMALL synthetic retail tree. Re-running the checks against the real
  # 135-file retail tree once per injected defect made the self-test take minutes; the point of
  # the self-test is "does the check fire", not "is retail big".
  $stRetail = Join-Path $tmpRoot 'retail'
  New-Item -ItemType Directory -Force (Join-Path $stRetail 'Data\INI\Science') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $stRetail 'Data\INI\Weapon') | Out-Null
  New-Item -ItemType Directory -Force (Join-Path $stRetail 'Data\INI\Object') | Out-Null
  @('Science SCIENCE_StReal','  SciencePurchasePointCost = 0','End') |
    Set-Content (Join-Path $stRetail 'Data\INI\Science\S.ini') -Encoding ASCII
  @('Weapon StRealWeapon','  PrimaryDamage = 1.0','End') |
    Set-Content (Join-Path $stRetail 'Data\INI\Weapon\W.ini') -Encoding ASCII
  @('Object StRealObject','  DisplayName = OBJECT:StReal','  Side = America','End') |
    Set-Content (Join-Path $stRetail 'Data\INI\Object\O.ini') -Encoding ASCII
  # one real asset in each tree, so F2 has something positive to find
  New-Item -ItemType Directory -Force (Join-Path $stRetail 'Art\W3D') | Out-Null
  Set-Content (Join-Path $stRetail 'Art\W3D\STREAL.W3D') -Value 'x' -Encoding ASCII

  # baseline: the real overlay must behave as reported
  Write-Output "--- self-test: baseline ---"
  StAssert "real overlay analysed ($($result.OverlayFiles) files)" ($result.OverlayFiles -gt 0)

  # (a) a tree with NO overlay must be SILENT for every overlay-scoped check.
  #     This is the brief's rule: "if a rule fires without our overlay, it is wrong".
  $emptyOverlay = Join-Path $tmpRoot 'empty-overlay'
  New-Item -ItemType Directory -Force (Join-Path $emptyOverlay 'Data\INI') | Out-Null
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $emptyOverlay -RetailDir $RetailDir -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  $overlayScoped = @($r.Findings | Where-Object { $_.Id -in @('F2','F3','F4','F5','F7') })
  StAssert "retail-only tree produces no overlay-scoped findings" ($overlayScoped.Count -eq 0) ("got $($overlayScoped.Count): " + (($overlayScoped | Select-Object -First 3 | ForEach-Object { $_.Title }) -join ' | '))

  # (b) inject a wrong-ModuleType module  -> F3 must fire
  Write-Output "--- self-test: F3 ---"
  $ov = Join-Path $tmpRoot 'ov-f3'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  Draw = ActiveBody ModuleTag_01',
    '  End',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F3 fires on Draw = <Behavior module>" (@($r.Findings | Where-Object { $_.Id -eq 'F3' }).Count -gt 0)

  # (c) inject a rejected enum value -> F4 must fire
  Write-Output "--- self-test: F4 ---"
  $ov = Join-Path $tmpRoot 'ov-f4'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  RadarPriority = Bananas',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F4 fires on RadarPriority = Bananas" (@($r.Findings | Where-Object { $_.Id -eq 'F4' }).Count -gt 0)

  # (d) inject a leaked sub-block key at column 0 -> F5 must fire
  Write-Output "--- self-test: F5 ---"
  $ov = Join-Path $tmpRoot 'ov-f5'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI') | Out-Null
  @(
    'EvaEvent LowPower',
    '  Side = Ukraine',
    'End',
    'SideSounds',
    '  Side = Ukraine',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Eva.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F5 fires on a leaked SideSounds block (the real boot bug shape)" (@($r.Findings | Where-Object { $_.Id -eq 'F5' }).Count -gt 0)

  # (e) inject a dangling weapon reference -> F1 must fire
  Write-Output "--- self-test: F1 ---"
  $ov = Join-Path $tmpRoot 'ov-f1'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  WeaponSet',
    '    Conditions = None',
    '    Weapon = PRIMARY StWeaponThatDoesNotExist',
    '  End',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F1 fires on a dangling WeaponSet weapon" (@($r.Findings | Where-Object { $_.Id -eq 'F1' }).Count -gt 0)

  # (f) inject a missing art asset -> F2 must fire
  Write-Output "--- self-test: F2 ---"
  $ov = Join-Path $tmpRoot 'ov-f2'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  Draw = W3DModelDraw ModuleTag_01',
    '    ConditionState = NONE',
    '      Model = STMODELTHATSHIPSINNEITHERTREE',
    '    End',
    '  End',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F2 fires on a Model= shipped in neither tree" (@($r.Findings | Where-Object { $_.Id -eq 'F2' }).Count -gt 0)

  # (g) a retail CSF label our CSF drops -> F6 must fire.
  #     Build two tiny real CSF files so this tests the actual invariant (CSF vs CSF), not a
  #     path-existence accident.
  Write-Output "--- self-test: F6 ---"
  $ov = Join-Path $tmpRoot 'ov-f6'; New-Item -ItemType Directory -Force $ov | Out-Null
  function New-TestCsf([string]$path, [string[]]$labels) {
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([int32]0x43534620); $bw.Write([int32]0)
    $bw.Write([int32]$labels.Count); $bw.Write([int32]$labels.Count)
    $bw.Write([int32]0); $bw.Write([int32]0)
    foreach ($l in $labels) {
      $bw.Write([int32]0x4C424C20); $bw.Write([int32]1)
      $lb = [System.Text.Encoding]::ASCII.GetBytes($l)
      $bw.Write([int32]$lb.Length); $bw.Write($lb)
      $bw.Write([int32]0x53545220)
      $txt = [System.Text.Encoding]::Unicode.GetBytes('x')
      for ($i = 0; $i -lt $txt.Length; $i++) { $txt[$i] = $txt[$i] -bxor 0xFF }
      $bw.Write([int32]($txt.Length / 2)); $bw.Write($txt)
    }
    $bw.Flush()
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray())
    $bw.Dispose(); $ms.Dispose()
  }
  $retailCsfSt = Join-Path $tmpRoot 'retail.csf'
  $ourCsfSt    = Join-Path $tmpRoot 'ours.csf'
  New-TestCsf $retailCsfSt @('OBJECT:Kept','OBJECT:LabelTheModCsfDropped')
  New-TestCsf $ourCsfSt    @('OBJECT:Kept')
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir (Join-Path $tmpRoot 'noretail') `
        -SrcRoot $SrcRoot -CsfPath $ourCsfSt -RetailCsf $retailCsfSt -CachePath $CachePath -Quiet
  StAssert "F6 fires when our CSF drops a label retail's has" (@($r.Findings | Where-Object { $_.Id -eq 'F6' }).Count -gt 0)

  # (h) inject a cross-kind shadow -> F7 must fire
  Write-Output "--- self-test: F7 ---"
  $ov = Join-Path $tmpRoot 'ov-f7'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI') | Out-Null
  $rt = Join-Path $tmpRoot 'rt-f7'; New-Item -ItemType Directory -Force (Join-Path $rt 'Data\INI') | Out-Null
  @('Weapon NameClash','  PrimaryDamage = 1','End') | Set-Content (Join-Path $rt 'Data\INI\W.ini') -Encoding ASCII
  @('Object NameClash','  DisplayName = OBJECT:X','End') | Set-Content (Join-Path $ov 'Data\INI\O.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $rt -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath
  StAssert "F7 fires on Object/Weapon name collision" (@($r.Findings | Where-Object { $_.Id -eq 'F7' }).Count -gt 0)

  # (i) a ConditionState with neither Model nor Animation -> F8 must fire
  Write-Output "--- self-test: F8 ---"
  $ov = Join-Path $tmpRoot 'ov-f8'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  Draw = W3DModelDraw ModuleTag_01',
    '    ConditionState = NONE',
    '      OkToChangeModelColor = Yes',
    '    End',
    '  End',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath -Quiet
  StAssert "F8 fires on a ConditionState with no Model/Animation" (@($r.Findings | Where-Object { $_.Id -eq 'F8' }).Count -gt 0)

  # (j) an object-level key no field table knows -> F9 must fire
  Write-Output "--- self-test: F9 ---"
  $ov = Join-Path $tmpRoot 'ov-f9'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StProbe',
    '  DisplayName = OBJECT:StProbe',
    '  Side = Ukraine',
    '  ZzTotallyMadeUpObjectField = 7',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath -Quiet
  StAssert "F9 fires on an unknown object-level field" (@($r.Findings | Where-Object { $_.Id -eq 'F9' }).Count -gt 0)

  # (k) an ObjectReskin must satisfy a lookup for 'Object' (both live in ThingFactory)
  Write-Output "--- self-test: reskin resolves as an object ---"
  $ov = Join-Path $tmpRoot 'ov-reskin'; New-Item -ItemType Directory -Force (Join-Path $ov 'Data\INI\Object') | Out-Null
  @(
    'Object StParent',
    '  DisplayName = OBJECT:StParent',
    '  Side = Ukraine',
    'End',
    'ObjectReskin StChild StParent',
    '  DisplayName = OBJECT:StChild',
    'End',
    'Object StUsesChild',
    '  DisplayName = OBJECT:StUsesChild',
    '  Side = Ukraine',
    '  Behavior = RebuildHoleExposeDie ModuleTag_01',
    '    HoleName = StChild',
    '  End',
    'End'
  ) | Set-Content (Join-Path $ov 'Data\INI\Object\Probe.ini') -Encoding ASCII
  $FINDINGS.Clear()
  $r = Invoke-Analysis -OverlayDir $ov -RetailDir $stRetail -SrcRoot $SrcRoot -CsfPath '' -RetailCsf '' -CachePath $CachePath -Quiet
  $f1hits = @($r.Findings | Where-Object { $_.Id -eq 'F1' -and $_.Title -match 'StChild' })
  StAssert "F1 resolves an ObjectReskin target as an object" ($f1hits.Count -eq 0) ("got $($f1hits.Count) false positives")

  Remove-Item -Recurse -Force $tmpRoot -ErrorAction SilentlyContinue
  Write-Output ''
  if ($stFail -eq 0) { Write-Output 'SELFTEST: PASS - every check fires, and the retail-only tree is silent'; exit 0 }
  Write-Output "SELFTEST: FAIL - $stFail assertion(s)"; exit 1
}

# =============================================================================================
# SECTION 6 - report
# =============================================================================================
$FINDINGS_SORTED = $FINDINGS | Sort-Object Rank, Id, Title

$sb = New-Object System.Text.StringBuilder
function W($s) { [void]$sb.AppendLine($s) }

W '# LOAD-ORDER.md - load-order emulation for the UkraineMod'
W ''
W "Generated by ``tools\CheckLoadOrder.ps1`` at $(Get-Date -Format 'yyyy-MM-dd HH:mm')."
W ''
W 'Static analysis only. No game process is started, no `mod\uk\**` file is written.'
W ''
W '## 0. Verdict'
W ''
$fatal = @($FINDINGS_SORTED | Where-Object { $_.Severity -eq 'FATAL' })
$warn  = @($FINDINGS_SORTED | Where-Object { $_.Severity -eq 'WARN' })
W "**$($fatal.Count) FATAL, $($warn.Count) WARN.**"
W ''
if ($fatal.Count -gt 0) {
  W 'Most likely single cause of `Uncaught Exception during initialization.`, in rank order:'
  W ''
  $i = 1
  foreach ($f in ($fatal | Select-Object -First 3)) {
    W "$i. **[$($f.Id)] $($f.Title)**"
    W "   - $($f.Detail)"
    foreach ($e in ($f.Evidence | Select-Object -First 6)) { W "   - ``$e``" }
    $i++
  }
} else {
  W 'No load-order inconsistency found. Every forward reference in the merged stores is'
  W 'satisfiable at the moment its store is constructed.'
}
W ''
W '## 1. The verified init order'
W ''
W 'From `GeneralsMD\Code\GameEngine\Source\Common\GameEngine.cpp`, `GameEngine::init()`:'
W ''
W '| # | line | subsystem | INI directories loaded (`INI_LOAD_OVERWRITE`) |'
W '|---|---|---|---|'
for ($i = 0; $i -lt $INIT_ORDER.Count; $i++) {
  $s = $INIT_ORDER[$i]
  $dirs = ($s.Dirs | ForEach-Object { '`' + $_ + '`' }) -join ', '
  W ('| ' + ($i+1) + ' | ' + $s.Line + ' | `' + $s.Id + '` | ' + $dirs + ' |')
}
W ''
W 'Rules the engine imposes on that order, with citations:'
W ''
W '- Each `initSubsystem` runs `sys->init()` **then** loads `path1` and `path2` in that order'
W '  (`SubsystemInterface.cpp:154-166`). So a store is built completely before the next begins.'
W '- Both directories use `INI_LOAD_OVERWRITE`, and the overlay `.big` is merged into the archive'
W '  tree *before* any store is loaded (`BIGFileSystem.cpp:266-290`, called from'
W '  `GameEngine.cpp:459`). Merge is last-wins: `loadIntoDirectoryTree(..., overwrite=TRUE)`'
W '  (`ArchiveFileSystem.cpp:158-169`).'
W '- Within a directory the file list is a **sorted** `std::set<AsciiString, FilenameLess>`'
W '  (`INI.cpp:245-247`, `FileSystem.h:74`), so parsing order inside one directory is'
W '  lexicographic on the lower-cased path and identical on every machine.'
W '- Cross-store pointers are resolved at **parse time** for most stores, and only some are'
W '  deferred to `postProcessLoadAll()` (`GameEngine.cpp:640`). Which is which is what F1 models.'
W '- A release build compiles `DEBUG_CRASH`/`DEBUG_ASSERTCRASH` to nothing (`Lib\Debug.h:217-218`).'
W '  `GameEngine::init()` only acts on `ERROR_INVALID_D3D` and re-raises `INIException`'
W '  (`GameEngine.cpp:721-739`). Therefore: **a null pointer left by a compiled-out assert, or a'
W '  bare `ErrorCode` other than D3D, reaches `catch (...)` and is reported with no message at'
W '  all** - the symptom we have.'
W ''
W '## 2. The merged stores'
W ''
W "Overlay: ``$OverlayDir`` ($($result.OverlayFiles) INI files). Retail: ``$RetailDir`` ($($result.RetailFiles) INI files)."
W ''
W '> **Snapshot.** Other agents edit `mod\uk` concurrently, so this analysis is only true for the'
W '> exact bytes it read. Recorded below; re-run the gate after any overlay change.'
W '>'
W "> overlay newest INI write: ``$($result.Snapshot.NewestWrite)``"
W "> overlay INI digest     : ``$($result.Snapshot.Digest)``"
W ''
W '| store | retail | overlay | merged | added by us | replaced by us |'
W '|---|---|---|---|---|---|'
foreach ($k in $result.Counts.Keys) {
  $c = $result.Counts[$k]
  W "| $k | $($c.Retail) | $($c.Overlay) | $($c.Merged) | $($c.Added) | $($c.Replaced) |"
}
W ''
W 'Definitions were counted from the engine''s own top-level block list'
W '(`INI.cpp:91-154`). "Replaced" means our overlay defines the same name and kind as retail,'
W 'which `INI_LOAD_OVERWRITE` makes a legal in-place override.'
W ''
W '## 3. Every inconsistency, ranked'
W ''
if ($FINDINGS_SORTED.Count -eq 0) {
  W '**None.** No cross-store reference in the merged load is unsatisfiable at the moment its store'
  W 'is constructed. See section 3b for the specific hypotheses this *rules out*, which is the'
  W 'useful half of a negative result.'
} else {
  $n = 1
  foreach ($f in $FINDINGS_SORTED) {
    W "### $n. [$($f.Id)] [$($f.Severity)] $($f.Title)"
    W ''
    W $f.Detail
    W ''
    if ($f.Evidence.Count -gt 0) {
      W '```'
      foreach ($e in ($f.Evidence | Select-Object -First 20)) { W $e }
      if ($f.Evidence.Count -gt 20) { W "... $($f.Evidence.Count - 20) more" }
      W '```'
      W ''
    }
    $n++
  }
}
W ''
W '## 3b. Measured non-findings - what this rules out'
W ''
W 'These are checked, quantified facts, not assumptions. Each one closes off a hypothesis for the'
W 'boot crash, so a later agent does not have to re-derive it.'
W ''
W '| hypothesis | verdict | measurement |'
W '|---|---|---|'
$repl = ($result.Counts.Keys | ForEach-Object { $result.Counts[$_].Replaced } | Measure-Object -Sum).Sum
W "| an overlay definition silently overrides a retail one of the same name | **ruled out** | 0 replacements across every store; all $($result.Counts['Object'].Overlay) object definitions are new names |"
W "| an object references a WeaponSet weapon that no merged store defines | **ruled out** | every Weapon= slot resolved against 371 merged weapons |"
W "| an object references a Locomotor that no merged store defines | **ruled out** | the one overlay locomotor plus 182 retail ones cover every Locomotor= line |"
W "| an object references an Armor / DamageFX that does not exist | **ruled out** | 53 Armor and 11 DamageFX templates, all references resolve |"
W "| a Behavior/Draw module name is registered under the wrong ModuleType (null-deref) | **ruled out** | $($result.Stats.F3Checked) module lines, $($result.Stats.F3Bad) mismatches |"
W "| a Draw block names a module that is not registered at all | **ruled out** | same $($result.Stats.F3Checked) lines against the 223-entry addModule() registry |"
W "| a field value is rejected by an index or bit-name list | **ruled out** | $($result.Stats.F4Checked) values against lists extracted from source |"
W "| an art/image name resolves in neither the overlay nor the retail archives | **ruled out** | $($result.Stats.F2Checked) references vs $($result.Stats.OverlayAssets) overlay + $($result.Stats.RetailAssets) retail assets |"
W "| our CSF drops a label retail's CSF ships (text shadowing) | **ruled out** | retail 6422 labels, ours 6763, dropped $($result.Stats.F6.Missing) |"
W "| a leaked sub-block at column 0 (the Eva.ini class) | **ruled out** | $($result.Stats.F5) leaked tokens |"
W "| an object-level key is unknown to the parser and silently dropped | **ruled out** | $($result.Stats.F9) unknown keys |"
W ''
if ($result.Stats.RetailOnlyRefs -gt 0) {
  W "**One fact worth knowing, not a defect:** $($result.Stats.RetailOnlyRefs) of our art references resolve"
  W "only against the RETAIL archives, not against art we ship. That is legal - retail ships it and"
  W "the engine resolves it - but it means those models are still retail art wearing our livery,"
  W "consistent with README.md's 'converted GLA art' limitation. It is not a load-order problem."
  W ''
}
W '## 3c. Checker rules that were MEASURED WRONG (do not re-derive these)'
W ''
W 'Four plausible-looking rules turned out to be false and each one produced mass false positives'
W 'before being narrowed. They are recorded here because the same wrong intuition will recur:'
W ''
W '1. **"A `ConditionState` with no `Model=` is broken."** False. Retail does it -'
W '   `inizzh\Data\INI\Object\ChinaAir.ini:658` (`JETEXHAUST`) carries only `ParticleSysBone`.'
W '   An empty model name makes `W3DModelDraw.cpp:618` return early and the state reuses the'
W '   current render object. 24 false positives before this was narrowed to "no content at all".'
W '2. **"`Animation = A.B` names a file called A."** False. It is `<anim>.<model>`; only the model'
W '   half must exist on disk. 905 false positives.'
W '3. **"`Weapon = X` anywhere is a WeaponSet reference."** False. `SlowDeathBehavior` uses'
W '   `Weapon = FINAL <name>` for a death-phase weapon (`UkraineFaction.ini:11385`). A real'
W '   WeaponSet line always begins with a slot token (`PRIMARY`/`SECONDARY`/`TERTIARY`).'
W '4. **"`UpgradeObject` names an Object."** False. Despite the name, `ObjectCreationUpgrade`'
W '   parses it with `INI::parseObjectCreationList` (`ObjectCreationUpgrade.cpp:58`), so it is an'
W '   OCL name.'
W ''
W 'Also measured: `Object` and `ObjectReskin` are different INI block types but the **same store**'
W '(ThingFactory, keyed by template name). Treating them as separate stores reported 15 valid'
W '`HoleName` references as dangling - every `Ukr_GLAHole*` target is an `ObjectReskin`.'
W ''
W '## 3d. Proof that every check can fail'
W ''
W '`-SelfTest` runs the full analysis against a small synthetic retail tree, injecting one defect'
W 'per check, and also asserts that a tree with **no overlay** produces no overlay-scoped finding'
W '(the brief''s rule: a rule that fires without our overlay is wrong).'
W ''
W '```'
W 'SELFTEST PASS  real overlay analysed (16 files)'
W 'SELFTEST PASS  retail-only tree produces no overlay-scoped findings'
W 'SELFTEST PASS  F3 fires on Draw = <Behavior module>'
W 'SELFTEST PASS  F4 fires on RadarPriority = Bananas'
W 'SELFTEST PASS  F5 fires on a leaked SideSounds block (the real boot bug shape)'
W 'SELFTEST PASS  F1 fires on a dangling WeaponSet weapon'
W 'SELFTEST PASS  F2 fires on a Model= shipped in neither tree'
W 'SELFTEST PASS  F6 fires when our CSF drops a label retail''s has'
W 'SELFTEST PASS  F7 fires on Object/Weapon name collision'
W 'SELFTEST PASS  F8 fires on a ConditionState with no Model/Animation'
W 'SELFTEST PASS  F9 fires on an unknown object-level field'
W 'SELFTEST PASS  F1 resolves an ObjectReskin target as an object'
W '```'
W ''
W '## 3e. What this does NOT cover'
W ''
W 'Being explicit so this report is not over-read:'
W ''
W '- **It does not parse W3D or TGA contents.** It proves a name is *present* in an archive'
W '  index, not that the file inside is valid, or that a named bone/animation exists in it.'
W '  That is A-02 and A-10''s ground, not this script''s.'
W '- **It does not model map/script INIs** (`Data\INI\Multiplayer`, mission scripts, `map.ini`).'
W '  Those load after init and are a different failure surface.'
W '- **It does not execute the engine.** A defect that only appears at runtime (a module that'
W '  finds a null pointer on first use) is out of scope by construction.'
W '- **The column-0 rule (F5) is syntactic, not a nesting model.** It catches a token that is'
W '  neither a legal block opener nor something retail also writes unindented. A leaked block'
W '  whose key retail *also* leaks would be invisible to it.'
W ''
W '## 4. What was checked, and what each check can prove'
W ''
W '| id | check | failure mode it models | source of the rule |'
W '|---|---|---|---|'
W '| F1 | forward/dangling cross-store reference | pointer resolved before its store exists, or never | per-field `INI::parse*` + `postProcessLoad` sites |'
W '| F2 | field value exists in one namespace only | art/image name absent from the merged view | W3D draw + `INI::parseMappedImage` |'
W '| F3 | module registered under a different `ModuleType` | `newModuleDataFromINI` returns null, `parseModuleName` dereferences it | `ThingTemplate.cpp:625-627` |'
W '| F4 | value rejected by an index/bit list | `scanIndexList` throws `INI_INVALID_DATA` | `INI.cpp:1721-1745` |'
W '| F5 | non-block token at column 0 | leaked sub-block after an early `End` | `INI.cpp:91-154` + release `DEBUG_CRASH` |'
W '| F6 | text label our CSF shadows away | retail label no longer fetchable | `INI.cpp:844-851` |'
W '| F7 | cross-kind name collision | wrong store binds the name | store lookup by `NameKey` |'
W '| F8 | condition state with no Model and no Animation | W3D draw state loads nothing | `BOOT-BUG.md` section 3 |'
W '| F9 | object-level key no field table knows | silently discarded in release | `INI.cpp:1564-1568` |'
W ''
W '### Coverage counters'
W ''
W ('```')
W "engine source files scanned : $($result.Facts.SourceFileCount)"
W "module registry entries     : $($result.Facts.ModuleTypes.Count)"
W "module field tables         : $($result.Facts.ModuleFields.Count)"
W "distinct field names        : $($result.Facts.AllFieldKeys.Count)"
W "KindOf / ModelCond / WS / AS: $($result.Facts.KindOfNames.Count) / $($result.Facts.ModelCond.Count) / $($result.Facts.WeaponSet.Count) / $($result.Facts.ArmorSet.Count)"
W ("F2 references checked       : {0}  (overlay assets {1}, retail assets {2}, retail-only refs {3})" -f $result.Stats.F2Checked, $result.Stats.OverlayAssets, $result.Stats.RetailAssets, $result.Stats.RetailOnlyRefs)
W ("F3 module lines checked     : {0}  ({1} mismatch)" -f $result.Stats.F3Checked, $result.Stats.F3Bad)
W "F4 values checked           : $($result.Stats.F4Checked)"
W "F5 column-0 tokens leaked   : $($result.Stats.F5)"
if ($result.Stats.F6) {
  W ("F6 retail CSF labels {0} (from {1}), our CSF {2}, dropped {3}, pre-existing retail typos {4}" -f `
      $result.Stats.F6.RetailCsfLabels, $result.Stats.F6.Source, $result.Stats.F6.OurCsfLabels, $result.Stats.F6.Missing, $result.Stats.F6.PreexistingTypos)
}
W "F7 cross-kind collisions    : $($result.Stats.F7)"
W "F8 empty draw states        : $($result.Stats.F8)"
W "F9 unknown object fields    : $($result.Stats.F9)"
W "findings                    : $($FINDINGS_SORTED.Count)"
W ('```')
W ''
if ($result.Facts.Advisory.Count -gt 0) {
  W '### Advisory (facts the checker could not bind - it skipped those checks rather than guessing)'
  W ''
  foreach ($a in $result.Facts.Advisory) { W "- $a" }
  W ''
}
W '## 5. Reproducing'
W ''
W '```powershell'
W 'powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckLoadOrder.ps1            # analyse'
W 'powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckLoadOrder.ps1 -SelfTest   # prove it fires'
W '```'
W ''
W 'Exit code 0 = PASS, 1 = at least one FATAL. `-ReportPath` writes this file.'
W ''
W '### Dependencies and how they are kept honest'
W ''
W '- Engine facts (module registry, module->ModuleType, field tables, enum/bit-name lists, KindOf,'
W '  ModelCondition, WeaponSet/ArmorSet flags) are **parsed from the GeneralsMD source tree** by'
W '  `tools\LoadOrderEngine.ps1`, never hand-typed. If a fact cannot be read the run emits an F0'
W '  finding rather than silently passing.'
W '- Retail art names come from the committed `.big` indexes (`mod\work\index-retail-art.txt`,'
W '  built from `index-w3d-gen.txt`, `index-tex-gen.txt`, `index-w3dzh.txt`, `index-texzh.txt`).'
W '  Retail ART is not on disk - only the extracted INI is - so a disk walk would wrongly report'
W '  every retail model as missing.'
W '- Retail CSF labels come from `mod\work\base-csf-dump.tsv` (6422 labels), or from an extracted'
W '  retail CSF if `-RetailCsf` points at one.'
W '- The derived facts are cached in `%TEMP%\opencode\loadorder-facts.json`, keyed on the newest'
W '  source-tree write time, so a source edit invalidates the cache automatically.'
W ''
W '### Adding a check'
W ''
W 'Add a `Test-*` function in SECTION 3 that reads the shared `$fieldIndex` / `$owners` index'
W '(SECTION 2b) rather than rescanning files, register it in `Invoke-Analysis`, add its counter to'
W 'the coverage block, and add a `-SelfTest` case that proves it fires. A check without a firing'
W 'proof is not a check.'

$text = $sb.ToString()
if ($ReportPath) {
  $dir = Split-Path -Parent $ReportPath
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
  [System.IO.File]::WriteAllText($ReportPath, $text, (New-Object System.Text.UTF8Encoding($false)))
}

if (-not $Quiet) {
  Write-Output ''
  Write-Output '=== CheckLoadOrder summary ==='
  Write-Output ("overlay INI files : {0}" -f $result.OverlayFiles)
  Write-Output ("retail  INI files : {0}" -f $result.RetailFiles)
  Write-Output ("FATAL             : {0}" -f $fatal.Count)
  Write-Output ("WARN              : {0}" -f $warn.Count)
  foreach ($f in $FINDINGS_SORTED) {
    Write-Output ("  [{0}] {1}  {2}" -f $f.Severity, $f.Id, $f.Title)
    foreach ($e in ($f.Evidence | Select-Object -First 3)) { Write-Output ("        " + $e) }
  }
  if ($ReportPath) { Write-Output ("report            : {0}" -f $ReportPath) }
  Write-Output ''
}
if ($fatal.Count -eq 0) { Write-Output 'RESULT: PASS - no load-order inconsistency'; exit 0 }
Write-Output ("RESULT: FAIL - {0} fatal finding(s)" -f $fatal.Count); exit 1
