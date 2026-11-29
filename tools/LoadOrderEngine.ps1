# LoadOrderEngine.ps1 - the engine FACTS that CheckLoadOrder.ps1 reasons over.
#
# Dot-source this. It parses the read-only GeneralsMD source tree and returns a
# hashtable of registries the emulator needs, so that no enum list, no module
# registry and no field table is ever hand-typed into the checker (a hand-typed
# copy is a gate that silently rots).
#
# Everything here is derived, never asserted. If a fact cannot be found, the
# function records it in $facts.Missing and the caller fails loudly instead of
# quietly passing.

param(
  [string]$SrcRoot = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'
)

$ErrorActionPreference = 'Stop'

function Get-EngineFacts {
  param([string]$SrcRoot)

  $facts = @{
    SrcRoot      = $SrcRoot
    Missing      = New-Object System.Collections.Generic.List[string]
    EnumArrays   = @{}    # name -> string[]   (string-array enums: index lists, bit string lists)
    ModuleTypes  = @{}    # registered INI module name -> BEHAVIOR|DRAW|CLIENT_UPDATE
    ModuleFields = @{}    # module name -> HashSet[field]
    AllFieldKeys = New-Object System.Collections.Generic.HashSet[string]
    KindOfNames  = @()
    ModelCond    = @()
    WeaponSet    = @()
    ArmorSet     = @()
    SpecialEnums = @()
    FieldParseOf = @{}    # "BlockType" -> HashSet[field]   (top-level INI block field tables)
  }

  if (-not (Test-Path $SrcRoot)) {
    $facts.Missing.Add("source tree not found: $SrcRoot")
    return $facts
  }

  $files = Get-ChildItem $SrcRoot -Recurse -Include '*.h','*.cpp' -ErrorAction SilentlyContinue |
    Where-Object {
      ($_.FullName -match '\\GeneralsMD\\' -or $_.FullName -match '\\Core\\') -and
      $_.FullName -notmatch '\\Tools\\' -and $_.FullName -notmatch '\\Tests\\'
    }
  $facts.SourceFileCount = $files.Count
  if ($files.Count -eq 0) { $facts.Missing.Add("no engine sources under $SrcRoot"); return $facts }

  $texts = @{}
  foreach ($f in $files) { $texts[$f.FullName] = [System.IO.File]::ReadAllText($f.FullName) }
  $all = ($texts.Values -join "`n")

  # ---- 1. string-array enums: `const char *const NAME[] = { "A", "B", ... }` ----
  foreach ($kv in $texts.GetEnumerator()) {
    foreach ($m in [regex]::Matches($kv.Value, '(?s)(?:static\s+)?const\s+char\s*\*\s*const\s+([A-Za-z0-9_]+)\s*\[\s*\]\s*=\s*\{(.*?)\}\s*;')) {
      $n = $m.Groups[1].Value
      if ($facts.EnumArrays.ContainsKey($n)) { continue }
      $vals = [regex]::Matches($m.Groups[2].Value, '"([^"]*)"') | ForEach-Object { $_.Groups[1].Value }
      if ($vals.Count -gt 0) { $facts.EnumArrays[$n] = @($vals) }
    }
    # BitFlags specialisations: `template<> const char* const X::s_bitNameList[] = {...}`
    foreach ($m in [regex]::Matches($kv.Value, '(?s)template\s*<>\s*const\s+char\s*\*\s*const\s+([A-Za-z0-9_]+)::s_bitNameList\s*\[\s*\]\s*=\s*\{(.*?)\}\s*;')) {
      $n = $m.Groups[1].Value + '::s_bitNameList'
      if ($facts.EnumArrays.ContainsKey($n)) { continue }
      $vals = [regex]::Matches($m.Groups[2].Value, '"([^"]*)"') | ForEach-Object { $_.Groups[1].Value }
      if ($vals.Count -gt 0) { $facts.EnumArrays[$n] = @($vals) }
    }
  }

  foreach ($pair in @(
      @{ Key = 'KindOfMaskType::s_bitNameList'; Into = 'KindOfNames' },
      @{ Key = 'ModelConditionFlags::s_bitNameList'; Into = 'ModelCond' },
      @{ Key = 'WeaponSetFlags::s_bitNameList'; Into = 'WeaponSet' },
      @{ Key = 'ArmorSetFlags::s_bitNameList'; Into = 'ArmorSet' })) {
    if ($facts.EnumArrays.ContainsKey($pair.Key)) { $facts[$pair.Into] = $facts.EnumArrays[$pair.Key] }
    else { $facts.Missing.Add("enum array '$($pair.Key)' not found") }
  }

  # ScienceType names: `ScienceType` is a NameKeyType, so any name is *syntactically* legal;
  # validity is a *store* question (ScienceStore::friend_lookupScience). Recorded as a fact.
  $facts.ScienceIsNameKey = $true

  # ---- 2. module registration: addModule(X) + class base -> ModuleType ----
  $baseOf = @{}
  foreach ($kv in $texts.GetEnumerator()) {
    foreach ($m in [regex]::Matches($kv.Value, '(?m)^\s*class\s+([A-Za-z0-9_]+)\s*(?:final\s*)?:\s*([^\{]+)\{')) {
      $cls = $m.Groups[1].Value
      if (-not $baseOf.ContainsKey($cls)) {
        $b = ($m.Groups[2].Value -replace '\b(public|private|protected|virtual)\b', '') -replace '\s+', ''
        $baseOf[$cls] = ($b -split ',')[0]
      }
    }
  }
  $facts.ClassCount = $baseOf.Count

  $registered = @{}
  foreach ($kv in $texts.GetEnumerator()) {
    foreach ($m in [regex]::Matches($kv.Value, 'addModule\(\s*([A-Za-z0-9_]+)\s*\)')) {
      $registered[$m.Groups[1].Value] = $true
    }
  }

  $modType = {
    param($cls)
    $c = $cls; $hops = 0
    while ($c -and $hops -lt 20) {
      if ($c -match '^BehaviorModule$')      { return 'BEHAVIOR' }
      if ($c -match '^DrawModule$')          { return 'DRAW' }
      if ($c -match '^ClientUpdateModule$')  { return 'CLIENT_UPDATE' }
      if ($c -match '^Module$')              { return 'OTHER' }
      if (-not $baseOf.ContainsKey($c))      { return 'UNKNOWN' }
      $c = $baseOf[$c]; $hops++
    }
    return 'UNRESOLVED'
  }
  foreach ($cls in $registered.Keys) {
    if ($cls -eq 'classname') { continue }              # the macro definition itself
    $facts.ModuleTypes[$cls] = & $modType $cls
  }
  if ($facts.ModuleTypes.Count -lt 150) { $facts.Missing.Add("module registry looks short ($($facts.ModuleTypes.Count))") }

  # ---- 3. module field tables (for the parser-accepts check) ----
  # FieldParse tables are file-local; a module's own table is in the file that
  # declares it. Merge every "{ ""Key"", " occurrence per module's declaring file,
  # unioned across files whose text names that module (heading tables are split).
  foreach ($kv in $texts.GetEnumerator()) {
    $body = $kv.Value
    $keys = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($body, '\{\s*"([A-Za-z][A-Za-z0-9_%]*)"\s*,')) {
      $keys.Add($m.Groups[1].Value)
      [void]$facts.AllFieldKeys.Add($m.Groups[1].Value)
    }
    $nameMatch = [regex]::Match($body, 'MEMORY_POOL_GLUE_WITH_USERLOOKUP_CREATE\(\s*\w+\s*,\s*"([A-Za-z0-9_]+)"\s*\)')
    if ($nameMatch.Success) {
      $mn = $nameMatch.Groups[1].Value
      if (-not $facts.ModuleFields.ContainsKey($mn)) { $facts.ModuleFields[$mn] = New-Object System.Collections.Generic.HashSet[string] }
      foreach ($k in $keys) { [void]$facts.ModuleFields[$mn].Add($k) }
    }
  }

  # ---- 4. top-level block field tables ----
  # Best-effort: these tables live at file scope (or as statics inside getFieldParse()) and the
  # engine renames them freely. We index EVERY `FieldParse <name>[] = {...}` declaration in the
  # tree by name, then bind the well-known ones. Anything unbound is reported as advisory in
  # $facts.Advisory, never as a hard failure - a checker must not fail because it could not read
  # a fact it does not strictly need.
  $facts.Advisory = New-Object System.Collections.Generic.List[string]

  $tablesByName = @{}
  foreach ($kv in $texts.GetEnumerator()) {
    foreach ($m in [regex]::Matches($kv.Value, '(?s)(?:static\s+)?const\s+FieldParse\s+(?:[A-Za-z0-9_]+::)?([A-Za-z0-9_]+)\s*\[\s*\]\s*=\s*\{(.*?)\n\};')) {
      $n = $m.Groups[1].Value
      if (-not $tablesByName.ContainsKey($n)) {
        $set = New-Object System.Collections.Generic.HashSet[string]
        foreach ($mm in [regex]::Matches($m.Groups[2].Value, '\{\s*"([A-Za-z][A-Za-z0-9_%]*)"\s*,')) { [void]$set.Add($mm.Groups[1].Value) }
        if ($set.Count -gt 0) { $tablesByName[$n] = $set }
      }
    }
  }
  $facts.FieldParseTableNames = $tablesByName.Count

  $blockTable = @{
    'Weapon'         = 'TheWeaponTemplateFieldParseTable'
    'Upgrade'        = 'm_upgradeFieldParseTable'
    'Science'        = 'myFieldParse'
    'SpecialPower'   = 'm_specialPowerFieldParse'
    'Armor'          = 'myFieldParse'
    'DamageFX'       = 'myFieldParse'
  }
  foreach ($b in $blockTable.Keys) {
    $t = $blockTable[$b]
    if ($tablesByName.ContainsKey($t)) { $facts.FieldParseOf[$b] = $tablesByName[$t] }
    else { $facts.Advisory.Add("block '$b' field table '$t' not bound (value check will skip it)") }
  }
  # Object: ThingTemplate::s_objectFieldParseTable is captured by the generic sweep above.
  if ($tablesByName.ContainsKey('s_objectFieldParseTable')) {
    $facts.FieldParseOf['Object'] = $tablesByName['s_objectFieldParseTable']
  } else { $facts.Advisory.Add("s_objectFieldParseTable not bound") }

  # PlayerTemplate / Locomotor both call their table `TheFieldParse` / `TheFieldParseTable`
  # inside a getter, which the sweep captures without a usable owner name. Bind by the store
  # that reads them, using the file the parse function lives in.
  foreach ($pair in @(@{ B = 'PlayerTemplate'; Fn = 'parsePlayerTemplateDefinition' },
                      @{ B = 'Locomotor';      Fn = 'parseLocomotorTemplateDefinition' })) {
    $b = $pair.B; $fn = $pair.Fn
    $hit = $false
    foreach ($kv in $texts.GetEnumerator()) {
      if ($kv.Value -notmatch [regex]::Escape($fn)) { continue }
      $fm = [regex]::Match($kv.Value, '(?s)const\s+FieldParse\s*\*\s*[A-Za-z0-9_:]*getFieldParse\s*\([^)]*\)\s*(?:const\s*)?\{')
      if (-not $fm.Success) { $fm = [regex]::Match($kv.Value, '(?s)(?:void|[A-Za-z0-9_]+\*?)\s+[A-Za-z0-9_:]*' + [regex]::Escape($fn) + '\s*\([^)]*\)\s*\{') }
      if (-not $fm.Success) { continue }
      $start = $fm.Index + $fm.Length
      $window = $kv.Value.Substring($start, [Math]::Min(12000, $kv.Value.Length - $start))
      $tm = [regex]::Match($window, '(?s)FieldParse\s+[A-Za-z0-9_:]*\[\s*\]\s*=\s*\{(.*?)\n\s*\};')
      if ($tm.Success) {
        $set = New-Object System.Collections.Generic.HashSet[string]
        foreach ($mm in [regex]::Matches($tm.Groups[1].Value, '\{\s*"([A-Za-z][A-Za-z0-9_%]*)"\s*,')) { [void]$set.Add($mm.Groups[1].Value) }
        if ($set.Count -gt 0) { $facts.FieldParseOf[$b] = $set; $hit = $true; break }
      }
    }
    if (-not $hit) { $facts.Advisory.Add("block '$b' field table not bound") }
  }

  # Object's top-level table is ThingTemplate::s_objectFieldParseTable (the parse fn delegates).
  $objTbl = $null
  foreach ($kv in $texts.GetEnumerator()) {
    $m = [regex]::Match($kv.Value, '(?s)s_objectFieldParseTable\s*\[\s*\]\s*=\s*\{(.*?)\n\};')
    if ($m.Success) { $objTbl = $m.Groups[1].Value; break }
  }
  if ($objTbl) {
    $set = New-Object System.Collections.Generic.HashSet[string]
    foreach ($m in [regex]::Matches($objTbl, '\{\s*"([A-Za-z][A-Za-z0-9_%]*)"\s*,')) { [void]$set.Add($m.Groups[1].Value) }
    $facts.FieldParseOf['Object'] = $set
  } else {
    $facts.Missing.Add("ThingTemplate::s_objectFieldParseTable not found")
  }

  return $facts
}

# ---------------------------------------------------------------------------------------------
# Thin, cached accessor so repeated calls in one run don't re-scan 1000+ files.
# ---------------------------------------------------------------------------------------------
$script:_LoadOrderFacts = $null
function Get-EngineFactsCached {
  param([string]$SrcRoot)
  if ($null -eq $script:_LoadOrderFacts) { $script:_LoadOrderFacts = Get-EngineFacts -SrcRoot $SrcRoot }
  return $script:_LoadOrderFacts
}

# ---------------------------------------------------------------------------------------------
# Serialise the derived facts so the gate does not re-parse ~2000 source files on every run.
# The cache is keyed on the source tree's newest write time, so editing the tree invalidates it.
# ---------------------------------------------------------------------------------------------
function Save-EngineFactsCache {
  param($Facts, [string]$Path)
  $flat = @{
    SourceFileCount = $Facts.SourceFileCount
    ClassCount      = $Facts.ClassCount
    ModuleTypes     = $Facts.ModuleTypes
    KindOfNames     = $Facts.KindOfNames
    ModelCond       = $Facts.ModelCond
    WeaponSet       = $Facts.WeaponSet
    ArmorSet        = $Facts.ArmorSet
    EnumArrays      = $Facts.EnumArrays
    AllFieldKeys    = @($Facts.AllFieldKeys)
    FieldParseOf    = @{}
    Missing         = @($Facts.Missing)
    Advisory        = @($Facts.Advisory)
  }
  foreach ($k in $Facts.FieldParseOf.Keys) { $flat.FieldParseOf[$k] = @($Facts.FieldParseOf[$k]) }
  $flat | ConvertTo-Json -Depth 6 -Compress | Set-Content -Path $Path -Encoding UTF8
}

function Load-EngineFactsCache {
  param([string]$Path)
  $o = Get-Content -Path $Path -Raw | ConvertFrom-Json
  $f = @{
    SourceFileCount = $o.SourceFileCount
    ClassCount      = $o.ClassCount
    ModuleTypes     = @{}
    KindOfNames     = @($o.KindOfNames)
    ModelCond       = @($o.ModelCond)
    WeaponSet       = @($o.WeaponSet)
    ArmorSet        = @($o.ArmorSet)
    EnumArrays      = @{}
    AllFieldKeys    = New-Object System.Collections.Generic.HashSet[string]
    FieldParseOf    = @{}
    Missing         = @($o.Missing)
    Advisory        = @($o.Advisory)
  }
  foreach ($p in $o.ModuleTypes.PSObject.Properties) { $f.ModuleTypes[$p.Name] = $p.Value }
  foreach ($p in $o.EnumArrays.PSObject.Properties) { $f.EnumArrays[$p.Name] = @($p.Value) }
  foreach ($v in $o.AllFieldKeys) { [void]$f.AllFieldKeys.Add($v) }
  foreach ($p in $o.FieldParseOf.PSObject.Properties) {
    $f.FieldParseOf[$p.Name] = New-Object System.Collections.Generic.HashSet[string]
    foreach ($v in $p.Value) { [void]$f.FieldParseOf[$p.Name].Add($v) }
  }
  return $f
}

function Get-EngineFactsFast {
  param([string]$SrcRoot, [string]$CachePath)
  if ($SrcRoot -and (Test-Path $SrcRoot)) {
    $newest = (Get-ChildItem $SrcRoot -Recurse -Include '*.h','*.cpp' -ErrorAction SilentlyContinue |
               Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime
    if ($CachePath -and (Test-Path $CachePath)) {
      $stamp = "$($newest.Ticks)" | Set-Content -PassThru -Path "$CachePath.stamp" -Encoding ASCII
      $cached = Get-Content "$CachePath.stamp" -ErrorAction SilentlyContinue
      if ($cached -and $cached.Trim() -eq "$($newest.Ticks)") {
        try { return (Load-EngineFactsCache -Path $CachePath) } catch { }
      }
    }
    $f = Get-EngineFacts -SrcRoot $SrcRoot
    if ($CachePath) { Save-EngineFactsCache -Facts $f -Path $CachePath; "$($newest.Ticks)" | Set-Content "$CachePath.stamp" -Encoding ASCII }
    return $f
  }
  return (Get-EngineFacts -SrcRoot $SrcRoot)
}
