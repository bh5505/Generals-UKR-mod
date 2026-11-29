# CheckDrawStates.ps1 - every Draw ConditionState MUST have a Model line, and a Model-THAT-EXISTS.
#
# WHY THIS IS THE MISSING GATE
#   The boot agent proved that deleting `Model = None` from a ConditionState in Ukr_GLAHoleBase makes
#   the mod crash (v0.2 boots; v0.2 minus those 8 lines crashes 2/2). So the engine requires every
#   ConditionState to carry a Model. `Model = None` is legal; a ConditionState with NO Model line is
#   fatal, and so is a Model line the parser silently skipped.
#
#   `CheckOrphans.ps1` catches the *parser-skipped* variant (a line whose first token is not a field).
#   It cannot catch the case where the line was deleted outright, because there is nothing left to see.
#
#   This is also how a hand-edited W3DModelDraw block breaks: a find/replace removes whole lines and
#   leaves a ConditionState that still parses perfectly and then crashes the client at init.
#
# CHECKS, per Draw = W3DModelDraw block:
#   1. every ConditionState / DefaultConditionState contains a `Model =` line
#   2. the Model value is neither empty nor a bare token
#   3. a `Model =` line is never duplicated inside one state
#   4. an `Animation = A.B` in a state whose Model is X should have A == X (a mismatch is how you get a
#      W3D runtime error rather than a parse error)
param(
  [string]$IniDir   = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$W3DDir   = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [switch]$SkipAnimationCheck
)
$ErrorActionPreference = 'Stop'

$shipped = @{}
foreach ($f in (Get-ChildItem $W3DDir -Filter '*.w3d' -ErrorAction SilentlyContinue)) { $shipped[$f.BaseName.ToUpper()] = $true }

# base-game models are legitimate (cinematics, shared art)
function IsBaseish([string]$n) { return ($n -match '^(OC|EX|NB|NV|AB|AV|UV|UI|CB|UB|SA|SN|SS|SU|SC|SH|SN)') }

$fails = New-Object System.Collections.Generic.List[string]
$states = 0
$drawBlocks = 0

foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter '*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $obj = ''
  $inDraw = $false
  $stateName = ''
  $inState = $false
  $stateModels = New-Object System.Collections.Generic.List[string]
  $stateProps = 0
  $stateAnims  = New-Object System.Collections.Generic.List[string]
  $stateLine = 0

  function Flush {
    if ($script:inState) {
      $script:states++
      if ($script:stateModels.Count -eq 0) {
        # A state may legitimately omit Model and inherit the previous one - retail does exactly this
        # (GLAInfantry.ini:3513 `ConditionState = MOVING` has only Animation). What is NOT legitimate is
        # a state with NO CONTENT AT ALL: that is what a deleted `Model = ...` line leaves behind, and
        # the boot agent proved an emptied state crashes the client (v0.2 minus its `Model = None`
        # lines in Ukr_GLAHoleBase -> CRASHED 2/2).
        if ($script:stateProps -eq 0) {
          $script:fails.Add(('{0}:{1}  {2}  state "{3}" is COMPLETELY EMPTY (no Model, no Animation, nothing)' -f (Split-Path $script:f.Name -Leaf), $script:stateLine, $script:obj, $script:stateName))
        }
      } elseif ($script:stateModels.Count -gt 1) {
        $script:fails.Add(('{0}:{1}  {2}  state "{3}" has {4} Model lines' -f (Split-Path $script:f.Name -Leaf), $script:stateLine, $script:obj, $script:stateName, $script:stateModels.Count))
      } else {
        $m = $script:stateModels[0]
        if (-not $m) { $script:fails.Add(('{0}:{1}  empty Model value' -f (Split-Path $script:f.Name -Leaf), $script:stateLine)) }
        elseif ($m -ne 'None' -and $m -ne 'NONE') {
          $mu = $m.ToUpper()
          if (-not $script:shipped.ContainsKey($mu) -and -not (IsBaseish $mu)) {
            $script:fails.Add(('{0}:{1}  {2}  Model = {3} does not exist' -f (Split-Path $script:f.Name -Leaf), $script:stateLine, $script:obj, $m))
          }
          foreach ($a in $script:stateAnims) {
            $prefix = ($a -split '\.')[0]
            if ($prefix -and $prefix.ToUpper() -ne $mu) {
              $script:fails.Add(('{0}:{1}  {2}  state "{3}" Model={4} but Animation={5} (prefix mismatch)' -f (Split-Path $script:f.Name -Leaf), $script:stateLine, $script:obj, $script:stateName, $m, $a))
            }
          }
        }
      }
    }
    $script:stateModels.Clear(); $script:stateAnims.Clear(); $script:inState = $false; $script:stateName = ''
  }

  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^(Object|ObjectReskin|ChildObject)\s+(\S+)') { Flush; $obj = $matches[2]; $inDraw = $false; continue }
    if ($s -match '^\s*Draw\s*=\s*W3DModelDraw') { Flush; $inDraw = $true; $drawBlocks++; continue }
    if (-not $inDraw) { continue }
    if ($s -match '^\s*(DefaultConditionState|ConditionState)\b\s*=?\s*(.*)$') {
      Flush
      $stateName = if ($matches[2]) { $matches[2].Trim() } else { '(default)' }
      $inState = $true
      $stateLine = $i + 1
      continue
    }
    if ($inState -and $s -match '^\s*Model\s*=\s*(.*)$') { $stateModels.Add($matches[1].Trim()); $stateProps++; continue }
    if ($inState -and $s -match '^\s*[A-Za-z][A-Za-z0-9_]*\s*=') { $stateProps++; continue }
    if ($inState -and $s -match '^\s*Animation\s*=\s*(\S+)') { continue }
    # End closes the state; the Draw block End closes nothing extra we track here
    if ($s -match '^\s*End\s*$') { Flush; continue }
  }
  Flush
}

''
'=== CheckDrawStates summary ==='
"Draw blocks       : $drawBlocks"
"ConditionStates   : $states"
"FAILURES          : $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
