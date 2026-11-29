# CheckW3DDrawRules.ps1 - enforce every rule the W3DModelDraw parser throws on.
#
# WHY THIS IS THE GATE THAT WAS MISSING, AND WHY THE ERROR MESSAGE WAS USELESS
#   `W3DModelDrawModuleData::parseConditionState` (W3DModelDraw.cpp:1418-1750) throws a BARE
#   `INI_INVALID_DATA` in 19 places. A bare ErrorCode is not an INIException, so
#   `GameEngine.cpp`'s `catch (ErrorCode)` (which only handles ERROR_INVALID_D3D) does not print a
#   file/line - it falls through to `catch (...)` and reports the useless
#   "Uncaught Exception during initialization." That is why a completely mechanical INI mistake has
#   cost this project an entire day.
#
# THE MODEL RULE, RE-DERIVED FROM THE ENGINE + THE RETAIL CORPUS (cycle-004 repair)
#   Source of truth: W3DModelDraw.cpp:1418-1696 (parseConditionState) and :1739-1745 (idle check),
#   read directly in the engine source snapshot. Rule facts:
#     * Model = None (any case; parseAsciiStringLC lowercases, AsciiString.cpp:573 isNone() is
#       case-insensitive) CLEARS the name to the empty string - but only AFTER the :1638 emptiness
#       check. So `Model = None` always passes the check, and a state parsed with Model=None ends
#       up with an EMPTY model name.
#     * A state parsed while a DefaultConditionState exists is COPIED from the default state
#       (:1577-1582, :1507-1513) - including the default's (possibly EMPTY) model name.
#     * Then :1638 throws for ANY state whose model name is still empty. Consequences, verified
#       against all 2,048 retail Draw blocks in inizzh\Data\INI\Object (0 violations of every
#       illegal class below; thousands of instances of every legal class):
#
#         LEGAL   state has its own Model= (real or None)                       20,000+ retail
#         LEGAL   state has no Model= and inherits a REAL default model          2,143 retail
#         LEGAL   DefaultConditionState with Model = None                          542 retail
#         ILLEGAL state with no Model= and NO DefaultConditionState                  0 retail  (:1638)
#         ILLEGAL state with no Model= inheriting an EMPTY (None) default            0 retail  (:1638)
#         ILLEGAL DefaultConditionState with no Model= line at all                   0 retail  (:1638)
#         ILLEGAL TransitionState with no Model= and empty/no default                0 retail  (:1638)
#
#   THE OLD BUG (cycle-004 audit, 70 false findings): the old rule 3 fired on every block that had
#   a DefaultConditionState "AND a Conditions=NONE state" - but the state it caught was the
#   DEFAULT STATE ITSELF (the parser gives the default blank conditions; the tool recorded it under
#   canonical key '' and then tripped its own rule). The DefaultConditionState block is not a
#   defect - it is the mechanism that makes model-less states legal. Retail uses exactly that
#   idiom 542+887 times. Rule 3 now fires only where the engine throws (:1617-1620, :1563-1567):
#   an ADDITIONAL state whose condition set is NONE alongside a default.
#
#   ALIAS FACT: AliasConditionState is a ONE-LINE statement. The engine parses it (:1528-1573) and
#   `return`s immediately without initFromINI - it only appends a condition set to the PREVIOUS
#   state. It has no body; following lines belong to the Draw module. Retail uses 12,573 one-line
#   aliases. The tool now treats them as one line (the old body-swallowing treatment desynced
#   block tracking).
#
#   TRANSITION FACT: TransitionStates are stored in m_transitionMap (:1690), NOT in
#   m_conditionStates, and the engine silently overwrites a duplicate transition signature. So
#   transitions do not participate in the duplicate-state check and do not count as pushed states
#   for the DefaultConditionState-must-be-first and first-state-must-be-NONE rules.
#
# ALL RULES IMPLEMENTED (engine line refs)
#   1  only ONE DefaultConditionState per Draw block                      (:1456-1459)
#   2  DefaultConditionState must be the first PUSHED state               (:1468-1471)
#   3  no additional NONE-conditions state alongside a Default            (:1617-1620 / :1563-1567)
#   4  no Default     => every state must carry its own Model=            (:1638-1641)
#   4b Default+None/absent => every state must carry its own Model=       (:1638-1641; a copy of
#                            an empty name is still empty)
#   4c DefaultConditionState itself must carry a Model= line              (:1638-1641)
#   5  no Default => the first PUSHED state must be for NONE              (:1610-1614)
#   6  duplicate condition sets not allowed                               (:1623-1626 / :1556-1560)
#   7  IdleAnimation and Animation must not be mixed in one state         (:1648-1651)
#   8  IdleAnimation requires ONCE/ONCE_BACKWARDS                         (:1654-1657)
#   9  TransitionState must use ONCE/ONCE_BACKWARDS                       (:1678-1681)
#   10 TransitionState must not have TransitionKey/WaitForState           (:1684-1687)
#   10b TransitionState must not use IdleAnimation                        (:1672-1675)
#   11 AliasConditionState must not be the first state                    (:1530-1533)
#   12 state bits must not intersect IgnoreConditionStates                (:1604-1607 / :1550-1553)
#   13 every Draw block must be able to produce an idle state             (:1739-1745)
#
# USAGE
#   CheckW3DDrawRules.ps1                 - scan the mod tree; exit 1 on any finding
#   CheckW3DDrawRules.ps1 -IniDir <dir>   - scan another tree (e.g. the retail corpus)
#   CheckW3DDrawRules.ps1 -SelfTest       - synthetic fixture: 3 planted defects MUST fire,
#                                           the two retail-idiom blocks MUST NOT fire
param(
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

function Canon([string]$s) {
  if (-not $s) { return '' }
  $t = ($s -replace '\s+', ' ').Trim().ToUpper()
  if ($t -eq 'NONE') { return '' }
  # A ConditionState is an unordered SET of bits, so sorting is right there.
  # A TransitionState is an ORDERED PAIR (from, to) - `A B` and `B A` are two DIFFERENT legal
  # transitions, and sorting them together produced 184 bogus duplicate reports on the first run.
  if ($script:stateKind -eq 'transition') { return $t }
  $parts = @($t -split ' ' | Where-Object { $_ } | Sort-Object)
  return ($parts -join ' ')
}

function Fail([string]$msg) { $script:fails.Add($msg) }

function CloseState {
  if (-not $script:inState) { return }
  $script:inState = $false
  $canon = Canon $script:stateName
  $leaf = $script:fileLeaf

  # rule 4c: the DefaultConditionState itself goes through :1638 with nothing to copy from
  if ($script:stateKind -eq 'default' -and -not $script:hasModel) {
    Fail ('{0}:{1}  {2}  DefaultConditionState has NO Model= line (the engine checks the default''s model too, W3DModelDraw.cpp:1638)' -f $leaf, $script:stateLine, $script:obj)
  }
  if ($script:stateKind -eq 'default') {
    $script:defaultModelReal = ($script:hasModel -and $script:modelVal -ine 'None')
  }

  # rule 4 / 4b: :1638 fires for any pushed state whose model name is still empty.
  # Model = None passes the check (isNone clears AFTER it), so only the ABSENCE of Model=
  # matters - and it only matters when there is no real default model to inherit.
  if ($script:stateKind -ne 'default' -and -not $script:hasModel) {
    if (-not $script:hasDefault) {
      Fail ('{0}:{1}  {2}  state "{3}" has NO Model= and the Draw block has NO DefaultConditionState -> THROWS INI_INVALID_DATA (W3DModelDraw.cpp:1638)' -f $leaf, $script:stateLine, $script:obj, $script:stateName)
    } elseif (-not $script:defaultModelReal) {
      Fail ('{0}:{1}  {2}  state "{3}" has NO Model= and the DefaultConditionState''s model is None/absent - nothing is inherited -> THROWS INI_INVALID_DATA (W3DModelDraw.cpp:1638)' -f $leaf, $script:stateLine, $script:obj, $script:stateName)
    }
    # else: inherits the default's real model - the standard retail idiom, LEGAL
  }

  # rule 5: :1610-1614 - no default, no state pushed yet, first ConditionState must be NONE
  if (-not $script:hasDefault -and $script:pushedStates -eq 0 -and $canon -ne '') {
    Fail ('{0}:{1}  {2}  first state is "{3}" but with no DefaultConditionState the first must be NONE (W3DModelDraw.cpp:1613)' -f $leaf, $script:stateLine, $script:obj, $script:stateName)
  }

  # rule 3: :1617-1620 (normal) - an ADDITIONAL NONE-conditions state alongside a default.
  # The DefaultConditionState block itself is exempt (kind 'default'): it IS the NONE state.
  if ($script:stateKind -ne 'default' -and $script:hasDefault -and $canon -eq '') {
    Fail ('{0}:{1}  {2}  explicit NONE-conditions state alongside a DefaultConditionState -> THROWS INI_INVALID_DATA (W3DModelDraw.cpp:1619 "you may not specify both a Default state and a Conditions=None state")' -f $leaf, $script:stateLine, $script:obj)
  }

  # rule 7 / 8
  if ($script:hasIdleAnim -and $script:hasAnim) {
    Fail ('{0}:{1}  {2}  state "{3}" mixes IdleAnimation and Animation (W3DModelDraw.cpp:1650)' -f $leaf, $script:stateLine, $script:obj, $script:stateName)
  }
  if ($script:hasIdleAnim -and $script:animMode -and $script:animMode -notmatch 'ONCE') {
    Fail ('{0}:{1}  {2}  IdleAnimation with AnimationMode={3} (must be ONCE/ONCE_BACKWARDS, W3DModelDraw.cpp:1656)' -f $leaf, $script:stateLine, $script:obj, $script:stateName, $script:animMode)
  }
  # rule 9 / 10 / 10b
  if ($script:stateKind -eq 'transition') {
    if ($script:hasIdleAnim) {
      Fail ('{0}:{1}  {2}  TransitionState uses IdleAnimation (W3DModelDraw.cpp:1674)' -f $leaf, $script:stateLine, $script:obj)
    }
    if ($script:animMode -and $script:animMode -notmatch 'ONCE') {
      Fail ('{0}:{1}  {2}  TransitionState with AnimationMode={3} (must be ONCE/ONCE_BACKWARDS, W3DModelDraw.cpp:1680)' -f $leaf, $script:stateLine, $script:obj, $script:animMode)
    }
    if ($script:hasTransKey) {
      Fail ('{0}:{1}  {2}  TransitionState with a TransitionKey (not allowed, W3DModelDraw.cpp:1686)' -f $leaf, $script:stateLine, $script:obj)
    }
  }
  # rule 6: duplicate condition sets (:1623-1626). Transitions are NOT pushed to
  # m_conditionStates (they live in m_transitionMap and overwrite silently), so they are exempt.
  if ($script:stateKind -ne 'transition') {
    if ($script:conds.ContainsKey($canon)) {
      Fail ('{0}:{1}  {2}  DUPLICATE state "{3}" (first at line {4}, W3DModelDraw.cpp:1625)' -f $leaf, $script:stateLine, $script:obj, $script:stateName, $script:conds[$canon])
    } else { $script:conds[$canon] = $script:stateLine }
  }
  # rule 12
  foreach ($b in $script:ignoreBits) {
    if ($canon -split ' ' | Where-Object { $_ -eq $b }) {
      Fail ('{0}:{1}  {2}  state "{3}" uses "{4}" which is in IgnoreConditionStates (W3DModelDraw.cpp:1606)' -f $leaf, $script:stateLine, $script:obj, $script:stateName, $b)
    }
  }
  if ($script:stateKind -ne 'transition') { $script:pushedStates++ }
  $script:sawAnyState = $true
}

function OpenAlias {
  param([string]$Rest, [int]$LineNo)
  # AliasConditionState is a ONE-LINE statement: the engine parses the condition set off the
  # header and returns immediately (W3DModelDraw.cpp:1572) - no initFromINI, no body.
  $savedKind = $script:stateKind
  $script:stateKind = 'alias'
  $canon = Canon $Rest
  $script:stateKind = $savedKind
  # rule 11: :1530-1533 - m_conditionStates must not be empty
  if ($script:pushedStates -eq 0) {
    Fail ('{0}:{1}  {2}  AliasConditionState as the first state (W3DModelDraw.cpp:1532 "AliasConditionState must refer to the previous state")' -f $script:fileLeaf, $LineNo, $script:obj)
  }
  # rule 3 alias form: :1563-1567
  if ($canon -eq '' -and $script:hasDefault) {
    Fail ('{0}:{1}  {2}  AliasConditionState for NONE alongside a DefaultConditionState -> THROWS INI_INVALID_DATA (W3DModelDraw.cpp:1565)' -f $script:fileLeaf, $LineNo, $script:obj)
  }
  # rule 6 alias form: :1556-1560
  if ($script:conds.ContainsKey($canon)) {
    Fail ('{0}:{1}  {2}  AliasConditionState "{3}" duplicates an existing state (first at line {4}, W3DModelDraw.cpp:1558)' -f $script:fileLeaf, $LineNo, $script:obj, $Rest, $script:conds[$canon])
  } else { $script:conds[$canon] = $LineNo }
  # rule 12 alias form: :1550-1553
  foreach ($b in $script:ignoreBits) {
    if ($canon -split ' ' | Where-Object { $_ -eq $b }) {
      Fail ('{0}:{1}  {2}  AliasConditionState "{3}" uses "{4}" which is in IgnoreConditionStates (W3DModelDraw.cpp:1552)' -f $script:fileLeaf, $LineNo, $script:obj, $Rest, $b)
    }
  }
  $script:sawAnyState = $true
}

function Invoke-Scan {
  param([string]$ScanDir)
  $script:fails = New-Object System.Collections.Generic.List[string]
  $script:drawCount = 0

  foreach ($file in (Get-ChildItem $ScanDir -Recurse -Filter '*.ini')) {
    $lines = [System.IO.File]::ReadAllLines($file.FullName)
    $script:obj = ''
    $script:inDraw = $false
    # per-draw-block state
    $script:hasDefault = $false
    $script:defaultSeen = 0
    $script:pushedStates = 0    # states in m_conditionStates: Default + normal ConditionStates
    $script:conds = @{}         # canonical condition string -> first line (rule 6)
    $script:ignoreBits = @()
    $script:defaultModelReal = $false
    $script:sawAnyState = $false
    $script:drawLine = 0

    # current state accumulator
    $script:inState = $false
    $script:stateName = ''
    $script:stateLine = 0
    $script:hasModel = $false
    $script:modelVal = ''
    $script:hasAnim = $false
    $script:hasIdleAnim = $false
    $script:hasTransKey = $false
    $script:stateKind = ''      # normal | default | transition
    $script:animMode = ''

    $script:fileLeaf = $file.Name
    for ($i = 0; $i -lt $lines.Count; $i++) {
      $s = $lines[$i] -replace '\s*;.*$', ''
      if (-not $s.Trim()) { continue }

      if ($s -match '^(Object|ObjectReskin|ChildObject)\s+(\S+)') {
        CloseState; $script:obj = $matches[2]; $script:inDraw = $false; continue
      }
      if ($s -match '^\s*Draw\s*=\s*W3DModelDraw') {
        CloseState
        # rule 13: a Draw block needs an idle state -> DefaultConditionState or a NONE state
        if ($script:inDraw -and $script:sawAnyState -and -not $script:hasDefault -and -not $script:conds.ContainsKey('')) {
          Fail ('{0}:{1}  {2}  Draw block has no idle state (no DefaultConditionState and no NONE state, W3DModelDraw.cpp:1743)' -f $script:fileLeaf, $script:drawLine, $script:obj)
        }
        $script:inDraw = $true; $script:drawCount++; $script:drawLine = $i + 1
        $script:hasDefault = $false; $script:defaultSeen = 0; $script:pushedStates = 0
        $script:conds = @{}; $script:ignoreBits = @()
        $script:defaultModelReal = $false
        $script:sawAnyState = $false
        continue
      }
      if (-not $script:inDraw) { continue }

      if ($s -match '^\s*IgnoreConditionStates\s*=\s*(.*)$') {
        $script:ignoreBits = @(($matches[1] -replace '\s+',' ').Trim().ToUpper() -split ' ' | Where-Object { $_ -and $_ -ne 'NONE' })
        continue
      }
      if ($s -match '^\s*(DefaultConditionState|ConditionState|AliasConditionState|TransitionState)\b\s*=?\s*(.*)$') {
        CloseState
        $kw = $matches[1]; $rest = $matches[2].Trim()
        if ($kw -eq 'AliasConditionState') {
          OpenAlias -Rest $rest -LineNo ($i + 1)
          $script:inState = $false   # one-line statement: following lines are Draw-module fields
          continue
        }
        $script:inState = $true
        $script:stateLine = $i + 1
        $script:hasModel = $false; $script:modelVal = ''; $script:hasAnim = $false
        $script:hasIdleAnim = $false; $script:hasTransKey = $false; $script:animMode = ''
        switch ($kw) {
          'DefaultConditionState' { $script:stateKind = 'default'; $script:stateName = 'NONE'
            $script:hasDefault = $true; $script:defaultSeen++
            # rule 1 / 2
            if ($script:defaultSeen -gt 1) { Fail ('{0}:{1}  {2}  more than one DefaultConditionState (W3DModelDraw.cpp:1458)' -f $script:fileLeaf, $script:stateLine, $script:obj) }
            if ($script:pushedStates -gt 0) { Fail ('{0}:{1}  {2}  DefaultConditionState is not the first state (W3DModelDraw.cpp:1470)' -f $script:fileLeaf, $script:stateLine, $script:obj) }
          }
          'ConditionState'       { $script:stateKind = 'normal'; $script:stateName = $rest }
          'TransitionState'      { $script:stateKind = 'transition'; $script:stateName = $rest }
        }
        continue
      }
      if ($script:inState) {
        # NOTE: the retail INI style sometimes omits the '=' (e.g. FactionBuilding.ini:4664
        # "Model ABPWRPLANT_A1" in AmericaPowerPlant) - the engine's INI parser accepts it, so
        # the field regexes must too.
        if ($s -match '^\s*End\s*$') { CloseState; continue }
        if ($s -match '^\s*Model\s*=?\s*(\S+)') { $script:hasModel = $true; $script:modelVal = $matches[1]; continue }
        if ($s -match '^\s*IdleAnimation\s*=') { $script:hasIdleAnim = $true; continue }
        if ($s -match '^\s*Animation\s*=') { $script:hasAnim = $true; continue }
        if ($s -match '^\s*AnimationMode\s*=?\s*(\S+)') { $script:animMode = $matches[1].ToUpper(); continue }
        if ($s -match '^\s*TransitionKey\s*=') { $script:hasTransKey = $true; continue }
        continue
      }
      if ($s -match '^\s*End\s*$') {
        CloseState
        $script:inDraw = $false
        continue
      }
    }
    CloseState
    if ($script:inDraw -and $script:sawAnyState -and -not $script:hasDefault -and -not $script:conds.ContainsKey('')) {
      Fail ('{0}:{1}  {2}  Draw block has no idle state (W3DModelDraw.cpp:1743)' -f $script:fileLeaf, $script:drawLine, $script:obj)
    }
  }

  return @{ Fails = $script:fails; DrawCount = $script:drawCount }
}

# ---------------------------------------------------------------------------
# SELF-TEST: a detector that cannot fail is not a test.
# Fixture exercises the exact semantics the repair was derived from:
#   GOOD_A  Default(real model) + state with NO Model  -> retail idiom, MUST NOT fire
#   GOOD_B  Default(Model=None) + explicit Model states -> UkrCmdHQ idiom, MUST NOT fire
#   BAD_A   Default with NO Model line                 -> MUST fire (rule 4c)
#   BAD_B   no Default, second state with no Model     -> MUST fire (rule 4)
#   BAD_C   Default + explicit ConditionState = NONE   -> MUST fire (rule 3) - the true
#           defect behind the old rule-3 wording, vs the 70 false findings it produced
# ---------------------------------------------------------------------------
function Invoke-SelfTest {
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("CheckW3DDrawRulesSelfTest_" + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  try {
    $ini = Join-Path $tmp 'Fixture.ini'
@"
Object FixtureGood_A
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model           = GOODA
    End
    ConditionState    = DAMAGED
      Animation       = GOODA_D.GOODA_D
      AnimationMode   = MANUAL
    End
  End
End

Object FixtureGood_B
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model           = None
      TransitionKey   = DOWN_DEFAULT
    End
    ConditionState    = NIGHT
      Model           = None
      TransitionKey   = DOWN_DEFAULT
    End
  End
End

Object FixtureBad_A
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      TransitionKey   = DOWN_DEFAULT
    End
    ConditionState    = DAMAGED
      Animation       = BAD_A.BADA_D
      AnimationMode   = MANUAL
    End
  End
End

Object FixtureBad_B
  Draw = W3DModelDraw ModuleTag_01
    ConditionState = NONE
      Model         = BADB
    End
    ConditionState  = MOVING
      Animation     = BADB_M.BADB_M
      AnimationMode = LOOP
    End
  End
End

Object FixtureBad_C
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model           = GOODC
    End
    ConditionState    = NONE
      Model           = GOODC
    End
  End
End
"@ | Set-Content -Path $ini -Encoding ASCII

    $r = Invoke-Scan -ScanDir $tmp
    $fails = @($r.Fails)

    $problems = @()
    $expect = @(
      @{ Must = 'fire';  Match = 'FixtureBad_A.*DefaultConditionState has NO Model' }
      @{ Must = 'fire';  Match = 'FixtureBad_B.*state "MOVING" has NO Model' }
      @{ Must = 'fire';  Match = 'FixtureBad_C.*explicit NONE-conditions state alongside a DefaultConditionState' }
    )
    foreach ($e in $expect) {
      $hit = @($fails | Where-Object { $_ -match $e.Match })
      if ($hit.Count -eq 0) { $problems += "expected a finding matching '$($e.Match)' but got none" }
    }
    # precision: the two retail-idiom blocks must be untouched
    $fp = @($fails | Where-Object { $_ -match 'FixtureGood' })
    if ($fp.Count -gt 0) {
      $problems += "false positives on the retail-idiom blocks: " + ($fp -join ' | ')
    }
    # and nothing unexpected anywhere else
    $unexpected = @($fails | Where-Object { $_ -notmatch 'FixtureBad_A|FixtureBad_B|FixtureBad_C' })
    if ($unexpected.Count -gt 0) {
      $problems += "unexpected findings outside the planted defects: " + ($unexpected -join ' | ')
    }

    Write-Host ''
    Write-Host '================ CheckW3DDrawRules -SelfTest ================'
    Write-Host "fixture: $tmp"
    Write-Host ''
    foreach ($e in $expect) {
      $hit = @($fails | Where-Object { $_ -match $e.Match })
      $ok = $hit.Count -gt 0
      Write-Host ("  {0}  {1}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $e.Match)
    }
    Write-Host ("  {0}  no findings on GOOD_A/GOOD_B (retail idioms)" -f $(if ($fp.Count -eq 0) { 'PASS' } else { 'FAIL' }))
    Write-Host ''
    Write-Host ("findings on fixture: {0}" -f $fails.Count)
    if ($problems.Count -eq 0) {
      Write-Host 'SELFTEST: PASS - all planted defects caught, retail idioms clean'
      Write-Host '============================================================'
      return 0
    }
    Write-Host 'SELFTEST: FAIL'
    foreach ($p in $problems) { Write-Host "  - $p" }
    Write-Host '============================================================'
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

$r = Invoke-Scan -ScanDir $IniDir
$fails = $r.Fails
$drawCount = $r.DrawCount

''
'=== CheckW3DDrawRules summary ==='
"Draw blocks: $drawCount"
"FAILURES   : $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
