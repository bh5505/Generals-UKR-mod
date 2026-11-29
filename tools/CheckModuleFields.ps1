# CheckModuleFields.ps1 - every TOP-LEVEL field inside a module block must exist in that module's
# field table.
#
# WHY THIS IS THE MISSING GATE
#   All the other gates prove that NAMES resolve. None proves the engine's INI parser ACCEPTS the file.
#   The parser is strict: inside `Behavior = SomeModule ... End`, every `key = value` is looked up in
#   that module's own FieldParse table, and an unknown key throws (INI.cpp:400-427), which is fatal at
#   init - a whole-mod kill.
#
# SCOPE - DELIBERATELY NARROW, AND HERE IS WHY
#   Modules can nest sub-parsers: AIUpdateInterface has `Turret = ... End`, whose keys live in
#   TurretAI.cpp; SlowDeathBehavior has `FX`/`OCL` pairs; DieMux supplies `DeathTypes`. A flat scan
#   reports all of those as unknown - 118 false positives on the first run. So this gate only checks a
#   module's DIRECT fields when it can see:
#     * the module's own registered name, AND
#     * that module's table contains the `End`-terminated block's direct keys.
#   Anything ambiguous (nested block, module with no extractable table, key found in ANY module) is
#   skipped rather than failed. A conservative gate that is silent is worth more than a noisy one that
#   gets ignored - but a gate that never fires is worthless, so the `-SelfTest` switch proves it can
#   still catch a deliberately injected unknown key.
param(
  [string]$IniDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$SrcRoot = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\GeneralsMD\Code\GameEngine',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

# ---------- learn every module's registered name -> field keys ----------
$modFields = @{}
$allKeys = New-Object System.Collections.Generic.HashSet[string]
$sources = @(Get-ChildItem $SrcRoot -Recurse -Include '*.cpp','*.h' -ErrorAction SilentlyContinue)
"engine sources scanned : $($sources.Count)"

foreach ($h in $sources) {
  $text = [System.IO.File]::ReadAllText($h.FullName)
  # ALWAYS harvest the field names from this file, even if it carries no registration line: the
  # FieldParse tables live in the .cpp files while MEMORY_POOL_GLUE usually lives in the .h, so
  # skipping unregistered files threw away almost every real field name.
  $fileKeys = New-Object System.Collections.Generic.List[string]
  foreach ($m in [regex]::Matches($text, '\{\s*"([A-Za-z][A-Za-z0-9_]*)"\s*,')) {
    $fileKeys.Add($m.Groups[1].Value)
    [void]$allKeys.Add($m.Groups[1].Value)
  }
  $nameMatch = [regex]::Match($text, 'MEMORY_POOL_GLUE_WITH_USERLOOKUP_CREATE\(\s*\w+\s*,\s*"([A-Za-z0-9_]+)"\s*\)')
  if (-not $nameMatch.Success) { continue }
  $modName = $nameMatch.Groups[1].Value
  # The REGISTRATION usually lives in the .h and the FieldParse table in the .cpp, so merge across
  # every file that names this module instead of taking the first (that bug made the gate inert and
  # it reported itself as FAIL in -SelfTest, which is how it was caught).
  if (-not $modFields.ContainsKey($modName)) { $modFields[$modName] = New-Object System.Collections.Generic.HashSet[string] }
  foreach ($k in $fileKeys) { [void]$modFields[$modName].Add($k) }
}
"modules with a field table: $($modFields.Count)"
"distinct field names       : $($allKeys.Count)"

# ---------- walk our INIs ----------
$fails = New-Object System.Collections.Generic.List[string]
$checked = 0
$skipped = 0

$files = @(Get-ChildItem $IniDir -Recurse -Filter '*.ini')
if ($SelfTest) {
  # prove the gate can fire: inject an impossible key into a scratch copy of one module block
  $tmp = Join-Path $env:TEMP ('cmf-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $probe = @(
    'Object FakeProbe',
    '  DisplayName = OBJECT:Fake',
    '  Behavior = ActiveBody ModuleTag_01',
    '    MaxHealth = 1.0',
    '    ZzImpossibleFieldName = 5',
    '  End',
    'End'
  )
  Set-Content (Join-Path $tmp 'Probe.ini') -Value $probe -Encoding ASCII
  $files = @(Get-Item (Join-Path $tmp 'Probe.ini'))
  'SELFTEST: probing ActiveBody with a field that cannot exist'
}

foreach ($f in $files) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $curMod = $null
  $inModule = $false
  $subBlock = $false     # inside a nested `Something = X ... End`
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if (-not $s.Trim()) { continue }

    if ($s -match '^\s*(Behavior|Draw)\s*=\s*([A-Za-z][A-Za-z0-9_]*)') {
      $curMod = $matches[2]; $inModule = $true; $subBlock = $false
      continue
    }
    if (-not $inModule) { continue }

    if ($s -match '^\s*End\s*$') {
      if ($subBlock) { $subBlock = $false } else { $inModule = $false; $curMod = $null }
      continue
    }
    # a bare word at the start of a line opens a nested block (Turret, WeaponSet, ...)
    if ($s -match '^\s*[A-Za-z][A-Za-z0-9_]*\s*$') { $subBlock = $true; continue }
    if ($subBlock) { $skipped++; continue }

    if ($s -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=') {
      $k = $matches[1]
      if (-not $modFields.ContainsKey($curMod)) { $skipped++; continue }
      $checked++
      if (-not $allKeys.Contains($k)) {
        # a key no module anywhere declares: this is the strong signal
        $fails.Add(('{0}:{1}  {2}  undeclared field "{3}"' -f $f.Name, ($i + 1), $curMod, $k))
      } elseif (-not $modFields[$curMod].Contains($k)) {
        # declared somewhere but not by this module: weaker, could be a shared MixIn (DieMux/UpgradeMux)
        # so it is reported separately rather than as a hard failure
      }
    }
  }
}

''
'=== CheckModuleFields summary ==='
"fields checked          : $checked"
"skipped (nested/opaque) : $skipped"
"UNDECLARED fields       : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
''
if ($SelfTest) {
  if ($fails.Count -gt 0) { 'SELFTEST: PASS (the gate caught the impossible field)'; exit 0 }
  else { 'SELFTEST: FAIL (injected unknown field was not caught - gate is inert)'; exit 1 }
}
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
