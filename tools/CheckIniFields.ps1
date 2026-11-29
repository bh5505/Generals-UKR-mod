# CheckIniFields.ps1 - find field keys we use that the base game never uses for the same BLOCK CONTEXT.
#
# WHY: the engine's INI parser has a strict field table per block. An unknown key inside a block
# is only a DEBUG_CRASH (INI.cpp:1564-1568) - SILENTLY IGNORED in release builds, fatal in debug
# builds - so a field wired at the wrong block level does nothing in-game, invisibly. For any
# block context, the set of keys that appear in retail is a superset-safe whitelist of what the
# parser accepts; any key we use that retail never uses for that same context is a strong suspect.
#
# THE OLD BUG (cycle-004 audit: 105 of 111 findings were false):
#   The old scanner read `^(Object|ObjectReskin)\s+(\S+)` as a BLOCK HEADER - but `Object = X` is
#   also a FIELD ASSIGNMENT in two very common places:
#     1. CommandButton blocks (`Object = Ukr_X` = the object a construct button builds). The
#        scanner opened a phantom "Object" context inside the CommandButton file and then flagged
#        the button's own legal fields (TextLabel / DescriptLabel / ButtonBorderType) against the
#        retail Object table.
#     2. `Prerequisites` nested blocks - where `Object =` is a field of the Prerequisites table
#        (ThingTemplate::parsePrerequisites, ThingTemplate.cpp:687-692: fields exactly
#        { Object, Science }). So `Science =` inside Prerequisites was flagged against the
#        Object table - all 6 audit contexts, all false.
#   Its `End` handling also closed the enclosing block on the FIRST nested `End`, so nested
#   blocks (Prerequisites / UnitSpecificSounds / WeaponSet) were never parsed as nested.
#
# THE REPAIR: a real context-stack parser. Every block opener pushes a context; every End pops
# one; every `Key = value` assignment is attributed to the INNERMOST context and checked against
# the retail field table for THAT context type. Nested blocks therefore get their own tables
# (e.g. 'prerequisites' = {object, science}), and CommandButton files are checked against
# CommandButton fields. Block openers recognised:
#     Kw Name                 (no '=')   e.g. Object Ukr_X, CommandButton Cmd_X
#     Kw                      (single)   e.g. Prerequisites, UnitSpecificSounds, WeaponSet
#     Kw = X ModuleTag_n      (module)   e.g. Behavior = HealSelf ModuleTag_05
#     Kw = arg                (arg-openers: ConditionState / DefaultConditionState /
#                                      TransitionState - the W3D state keywords, which the engine
#                                      parses as fields WITH nested bodies, W3DModelDraw.cpp:1212)
#   AliasConditionState is a ONE-LINE statement (the engine returns immediately after reading the
#   condition set, W3DModelDraw.cpp:1572) - it pushes nothing.
#   Legacy no-'=' field lines (retail style, e.g. FactionBuilding.ini:4664 "Model ABPWRPLANT_A1")
#   are treated as assignments inside a W3D state context, where no nested block can open.
#
# This is a heuristic, not a proof: a rare-but-valid key could be flagged. Every hit lists its
# file:line and context. Context types with no retail table are skipped silently (whitelist
# philosophy: only flag what we can compare), and a skip list excludes whole block types with
# sparse retail representation.
#
# Exit 0 if clean, 1 if any suspect. -SelfTest plants three defects (a bad Object field, a bad
# nested-Prerequisites field) plus the previously-false-positive CommandButton idiom, and asserts
# exactly the planted ones fire.
param(
  [string]$OurDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

# Block types not checked (sparse retail representation or non-Object domains; CommandButton was
# REMOVED from this list in the cycle-004 repair - it is now checked, against CommandButton fields).
$script:SkipBlocks = @('MappedImage','ControlBarScheme','EvaEvent','SideSounds','PlayerTemplate','Science','Rank','SpecialPower','CommandSet','Upgrade','ObjectCreationList','Weapon','Locomotor','Armor','DamageFX','FXList','AIData','SkirmishBuildList','MultiplayerSettings','Terrain','Roads','AudioEvent','DialogEvent','Video','LivingWorld')

# Field keywords that OPEN a nested block even when written with '=' (the W3D state keywords;
# everything else with a value is an assignment unless it carries a ModuleTag).
$script:ArgOpeners = @('conditionstate','defaultconditionstate','transitionstate')

$script:baseKeys = @{}     # context type (lowercase) -> hashtable of field keys (lowercase)

# Authoritative field whitelist from the engine's own field-parse tables. The retail INI scan
# below is only a heuristic: a field the engine accepts but that no retail block happens to use
# is otherwise reported as suspicious. Every `{ "Key", INI::parseX, ... }` row in
# buildFieldParse across the engine source is a legal field name, so collect them once.
$script:engineFields = New-Object 'System.Collections.Generic.HashSet[string]'
function Load-EngineFields {
  param([string]$EngineDir)
  if (-not $EngineDir -or -not (Test-Path $EngineDir)) { return }
  $n = 0
  foreach ($f in (Get-ChildItem $EngineDir -Recurse -Include '*.cpp','*.h' -ErrorAction SilentlyContinue)) {
    try { $txt = [IO.File]::ReadAllText($f.FullName) } catch { continue }
    foreach ($m in [regex]::Matches($txt, '\{\s*"([A-Za-z][A-Za-z0-9_]*)",\s*INI::parse')) {
      [void]$script:engineFields.Add($m.Groups[1].Value.ToLower()); $n++
    }
  }
  if ($n -gt 0) { Write-Output ("engine field whitelist : {0} keys from buildFieldParse tables" -f $script:engineFields.Count) }
}
Load-EngineFields 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'

function Learn-Tables {
  param([string]$Dir)
  foreach ($f in (Get-ChildItem $Dir -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    [void](Scan-File -Path $f.FullName -Learn)
  }
}

function Scan-File {
  param([string]$Path, [switch]$Learn)
  $hits = New-Object System.Collections.Generic.List[string]
  $leaf = [System.IO.Path]::GetFileName($Path)
  $stack = New-Object System.Collections.Generic.List[object]
  $lines = [System.IO.File]::ReadAllLines($Path)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $lineNo = $i + 1
    $stripped = $lines[$i] -replace '\s*;.*$', ''
    if (-not $stripped.Trim()) { continue }

    if ($stripped -match '^\s*End\b') {
      if ($stack.Count -gt 0) { $stack.RemoveAt($stack.Count - 1) }
      continue
    }

    if ($stripped -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=\s*(.+)$') {
      $key = $matches[1]; $val = $matches[2]
      $keyL = $key.ToLower()
      # AliasConditionState: one-line statement, no body - never pushes (W3DModelDraw.cpp:1572).
      if ($keyL -eq 'aliasconditionstate') { continue }
      # module declaration: Kw = ModuleClass ModuleTag_n
      if ($val -match '^\S+\s+Module\S*\s*$') {
        Push-Context -Type $keyL -Learn:$Learn -Stack $stack
        continue
      }
      # arg-opener: the W3D state keywords open a nested block even with '='
      if ($script:ArgOpeners -contains $keyL) {
        Push-Context -Type $keyL -Learn:$Learn -Stack $stack
        continue
      }
      # plain assignment: belongs to the innermost context
      if ($stack.Count -gt 0) {
        $ctx = $stack[$stack.Count - 1]
        if ($Learn) {
          if (-not $script:baseKeys.ContainsKey($ctx.Type)) { $script:baseKeys[$ctx.Type] = @{} }
          $script:baseKeys[$ctx.Type][$keyL] = 1
        } elseif ($ctx.Checked -and $script:baseKeys.ContainsKey($ctx.Type)) {
          $tbl = $script:baseKeys[$ctx.Type]
          if (-not $tbl.ContainsKey($keyL)) {
            # The retail INI scan is a HEURISTIC whitelist: a field the engine accepts but no retail
            # block happens to use will be flagged even though it is perfectly valid. Check the
            # engine's own field tables before reporting. WorkersDetonate (MinefieldBehavior.cpp:82)
            # is exactly this case - a real field with zero retail INI users.
            if ($script:engineFields -and $script:engineFields.Contains($keyL)) { }
            else {
              $hits.Add(('{0}:{1}  {2} [{3}]  key "{4}" never used in a retail {5} block' -f $leaf, $lineNo, $ctx.Name, $ctx.Type, $key, $ctx.Type))
            }
          }
        }
      }
      continue
    }

    # legacy no-'=' field lines: inside a W3D state context there are no nested openers,
    # so "Key value" is a field assignment (retail style, e.g. FactionBuilding.ini:4664 "Model ABPWRPLANT_A1")
    if ($stack.Count -gt 0 -and
        $stripped -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s+(\S+)\s*$' -and
        $stack[$stack.Count - 1].Type -match '^(conditionstate|defaultconditionstate|transitionstate)$') {
      $keyL = $matches[1].ToLower()
      $ctx = $stack[$stack.Count - 1]
      if ($Learn) {
        if (-not $script:baseKeys.ContainsKey($ctx.Type)) { $script:baseKeys[$ctx.Type] = @{} }
        $script:baseKeys[$ctx.Type][$keyL] = 1
      } elseif ($ctx.Checked) {
        $tbl = $script:baseKeys[$ctx.Type]
        if (-not $tbl.ContainsKey($keyL)) {
          if ($script:engineFields -and $script:engineFields.Contains($keyL)) { }
          else {
            $hits.Add(('{0}:{1}  {2} [{3}]  key "{4}" never used in a retail {5} block' -f $leaf, $lineNo, $ctx.Name, $ctx.Type, $matches[1], $ctx.Type))
          }
        }
      }
      continue
    }

    # block opener: "Kw Name" (two tokens) or "Kw" (single token), no '='
    if ($stripped -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s+(\S+)\s*$' -or
        $stripped -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s*$') {
      Push-Context -Type $matches[1].ToLower() -Learn:$Learn -Stack $stack
      continue
    }
  }
  return $hits
}

function Push-Context {
  param([string]$Type, [switch]$Learn, $Stack)
  $checked = $true
  if ($Learn) {
    if (-not $script:baseKeys.ContainsKey($Type)) { $script:baseKeys[$Type] = @{} }
  } else {
    if ($script:SkipBlocks -contains $Type) { $checked = $false }
    if ($Stack.Count -gt 0) { $parent = $Stack[$Stack.Count - 1]; if (-not $parent.Checked) { $checked = $false } }
    if (-not $script:baseKeys.ContainsKey($Type)) { $checked = $false }   # no retail table -> cannot compare
  }
  $Stack.Add([pscustomobject]@{ Type = $Type; Name = $Type; Checked = $checked })
}

# ---------------------------------------------------------------------------
# SELF-TEST: a detector that cannot fail is not a test.
#   FIXOBJ   : legal Object fields + Prerequisites{Object, Science}  -> MUST NOT fire
#   FIXBTN   : a CommandButton with Object=/TextLabel/DescriptLabel/ButtonBorderType
#              and a nested Prerequisites block                      -> MUST NOT fire
#              (this is the exact idiom that produced 105 false findings before the repair)
#   FIXBAD1  : Object top-level field "Frobnicate"                  -> MUST fire  (Object table)
#   FIXBAD2  : field "BogusKey" inside a nested Prerequisites block -> MUST fire
#              (nested parsing; impossible before the repair)
# ---------------------------------------------------------------------------
function Invoke-SelfTest {
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("CheckIniFieldsSelfTest_" + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  try {
@"
Object FixtureGoodObject
  DisplayName = OBJECT:Fixture
  Side = Ukraine
  EditorSorting = INFANTRY
  VisionRange = 100
  Prerequisites
    Object = Ukr_GLABarracks
    Science = SCIENCE_UkrSalvage
  End
  BuildCost = 400
End

CommandButton FixtureGoodButton
  Command = DOZER_CONSTRUCT
  Object = FixtureGoodObject
  Options = NEED_OBJECT
  TextLabel = CONTROLBAR:Fixture
  DescriptLabel = CONTROLBAR:FixtureDesc
  ButtonBorderType = BUILD
  Prerequisites
    Object = Ukr_GLAPalace
  End
End

Object FixtureBadObject
  DisplayName = OBJECT:FixtureBad
  Side = Ukraine
  Frobnicate = 7
  Prerequisites
    Object = Ukr_GLABarracks
    BogusKey = 1
  End
End
"@ | Set-Content -Path (Join-Path $tmp 'Fixture.ini') -Encoding ASCII

    Learn-Tables -Dir $BaseDir
    $hits = @(Scan-File -Path (Join-Path $tmp 'Fixture.ini'))

    $problems = @()
    $bad1 = @($hits | Where-Object { $_ -match 'Frobnicate' -and $_ -match '\[object\]' })
    if ($bad1.Count -ne 1) { $problems += "expected exactly 1 Object-table finding for Frobnicate, got $($bad1.Count)" }
    $bad2 = @($hits | Where-Object { $_ -match 'BogusKey' -and $_ -match '\[prerequisites\]' })
    if ($bad2.Count -ne 1) { $problems += "expected exactly 1 nested-Prerequisites finding for BogusKey, got $($bad2.Count)" }
    $fp = @($hits | Where-Object { $_ -match 'FixtureGood' -or $_ -match 'TextLabel|DescriptLabel|ButtonBorderType' })
    if ($fp.Count -gt 0) { $problems += "false positives on the legal CommandButton/Object fixture: " + ($fp -join ' | ') }
    if ($hits.Count -ne 2) { $problems += "expected exactly 2 findings total, got $($hits.Count): " + ($hits -join ' | ') }

    Write-Host ''
    Write-Host '================ CheckIniFields -SelfTest ================'
    Write-Host "fixture: $tmp"
    Write-Host ''
    Write-Host ("  {0}  Object top-level bad field (Frobnicate) fires" -f $(if ($bad1.Count -eq 1) { 'PASS' } else { 'FAIL' }))
    Write-Host ("  {0}  nested Prerequisites bad field (BogusKey) fires" -f $(if ($bad2.Count -eq 1) { 'PASS' } else { 'FAIL' }))
    Write-Host ("  {0}  CommandButton idiom + Science-in-Prerequisites clean" -f $(if ($fp.Count -eq 0) { 'PASS' } else { 'FAIL' }))
    Write-Host ''
    if ($problems.Count -eq 0) {
      Write-Host 'SELFTEST: PASS - both planted defects caught, attribution fixed'
      Write-Host '========================================================='
      return 0
    }
    Write-Host 'SELFTEST: FAIL'
    foreach ($p in $problems) { Write-Host "  - $p" }
    Write-Host '========================================================='
    return 1
  }
  finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# ---------------------------------------------------------------------------
# MAIN
# ---------------------------------------------------------------------------
if ($SelfTest) {
  exit (Invoke-SelfTest)
}

Learn-Tables -Dir $BaseDir
"block context types learned from retail: $($script:baseKeys.Count)"
$ok = $script:baseKeys['object']
"retail 'Object' field count    : $(if ($ok) { $ok.Count } else { 0 })"
$cb = $script:baseKeys['commandbutton']
"retail 'CommandButton' fields  : $(if ($cb) { $cb.Count } else { 0 })"
$pr = $script:baseKeys['prerequisites']
"retail 'Prerequisites' fields  : $(if ($pr) { ($pr.Keys -join ', ') } else { '(none)' })"

$hits = New-Object System.Collections.Generic.List[string]
$files = 0
foreach ($f in (Get-ChildItem $OurDir -Recurse -Filter '*.ini')) {
  $files++
  foreach ($h in (Scan-File -Path $f.FullName)) { $hits.Add($h) }
}

''
'=== CheckIniFields summary ==='
"our ini files scanned : $files"
"suspicious keys       : $($hits.Count)"
$hits | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($hits.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
