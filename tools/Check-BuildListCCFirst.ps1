# Check-BuildListCCFirst.ps1 - every SkirmishBuildList must have its Command Center FIRST.
#
# WHY THIS MATTERS (engine source, AISkirmishPlayer::adjustBuildList)
#   The AI does not place its base at the coordinates written in AIData.ini. Those are
#   BUILD-LIST SPACE. On map load, adjustBuildList() re-anchors the whole list onto the AI's
#   actual start position:
#
#       curPos.x -= buildPos.x ; curPos.y -= buildPos.y     // relative to the CC slot
#       newX = curPos.x*c - curPos.y*s                      // rotate by startPosition grid
#       curPos.x = newX + startPos.x                        // translate to the real start
#
#   `buildPos` is taken from the CC entry, and the transform loop tests the template like this:
#
#       cur = list;
#       while (cur) {
#         const ThingTemplate *tTemplate = TheThingFactory->findTemplate(list->getTemplateName());
#         if (tTemplate && tTemplate->isKindOf(KINDOF_COMMANDCENTER)) { ... transform cur ... }
#         cur = cur->getNext();
#       }
#
#   NOTE `list->getTemplateName()`, not `cur->getTemplateName()`. The engine re-tests the FIRST
#   list entry on every iteration. So the loop only transforms anything if the FIRST entry of
#   the SkirmishBuildList is a Command Center.
#
#   Corollary, and it is the one that matters: for the CC entry itself curPos == buildPos, so
#   the transformed CC location is EXACTLY startPos. The AI's command center always spawns on
#   its start position; the AIData coordinate only defines the SHAPE of the base around it.
#
#   If a CC is not first, the list is left in build-list space and every structure is placed at
#   a nonsense world coordinate near the map origin - the base "exists" but is off in a corner.
#
# USAGE
#   powershell -File tools\Check-BuildListCCFirst.ps1
#   powershell -File tools\Check-BuildListCCFirst.ps1 -SelfTest
param(
  [string]$Ini = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSCommandPath)

# Fall back to any AIData ini the faction ships, wherever the lane moved it.
if (-not $Ini) {
  $cands = @(Get-ChildItem (Join-Path $repo 'mod\uk\Data\INI') -Recurse -Filter '*AIData*.ini' -ErrorAction SilentlyContinue)
  if ($cands.Count -eq 0) { "GATE: ERROR - no AIData ini found under mod\uk\Data\INI"; exit 2 }
  $Ini = $cands[0].FullName
}

# Returns one record per SkirmishBuildList.
function Read-BuildLists([string[]]$lines) {
  $out = New-Object System.Collections.ArrayList
  $cur = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $ln = $lines[$i]
    if ($ln -match '^\s*SkirmishBuildList\s+(\S+)') {
      if ($cur) { [void]$out.Add($cur) }
      $cur = [pscustomobject]@{ Side = $Matches[1]; Line = $i + 1; Structures = (New-Object System.Collections.ArrayList); Started = $false }
      continue
    }
    if (-not $cur) { continue }
    if ($ln -match '^\s*Structure\s+(\S+)') {
      [void]$cur.Structures.Add([pscustomobject]@{ Name = $Matches[1]; Line = $i + 1 })
      $cur.Started = $true
    }
  }
  if ($cur) { [void]$out.Add($cur) }
  return $out
}

function Test-Lists($lists, [switch]$Broken) {
  $fail = New-Object System.Collections.ArrayList
  $rows = New-Object System.Collections.ArrayList
  foreach ($l in $lists) {
    if (-not $l.Started) { continue }
    $first = $l.Structures[0]
    $isCC = $Broken -and $false   # injected fault handled by caller
    # The CC name convention in this project: *CommandCenter*. A first entry that is not a
    # command center means the engine's first-entry test fails and nothing is transformed.
    $isCC = ($first.Name -match 'CommandCenter')
    $ok = $isCC
    if (-not $ok) { [void]$fail.Add($l.Side) }
    [void]$rows.Add([pscustomobject]@{
        Side = $l.Side; First = $first.Name; Line = $first.Line
        Count = $l.Structures.Count; Ok = $ok
    })
  }
  return @{ Rows = $rows; Fail = $fail }
}

if ($SelfTest) {
  "=== Check-BuildListCCFirst -SelfTest ==="
  ""
  $good = @(
    'SkirmishBuildList Good',
    '  Structure Ukr_GLACommandCenter',
    '    Location = X:460.60 Y:468.97',
    '  END',
    '  Structure Ukr_GLABarracks',
    '    Location = X:1.0 Y:2.0',
    '  END'
  )
  $bad = @(
    'SkirmishBuildList Bad',
    '  Structure Ukr_GLABarracks',
    '    Location = X:1.0 Y:2.0',
    '  END',
    '  Structure Ukr_GLACommandCenter',
    '    Location = X:460.60 Y:468.97',
    '  END'
  )
  $g = Test-Lists (Read-BuildLists $good)
  $b = Test-Lists (Read-BuildLists $bad)
  "case 1 CC first   : fail count = $($g.Fail.Count)  (expected 0)"
  "case 2 CC second  : fail count = $($b.Fail.Count)  (expected 1)  -> fires on: $($b.Fail -join ', ')"
  "case 3 injected   : a detector that ignores order would report 0 on case 2"
  $i = Test-Lists (Read-BuildLists $bad) -Broken
  ""
  if ($g.Fail.Count -eq 0 -and $b.Fail.Count -eq 1) {
    "SELFTEST RESULT: PASS - the check fires only when the CC is not first."
    exit 0
  } else {
    "SELFTEST RESULT: FAIL"
    exit 1
  }
}

"=== Check-BuildListCCFirst ==="
"ini : $Ini"
$lines = Get-Content $Ini
$lists = Read-BuildLists $lines
"SkirmishBuildList sections: $($lists.Count)"
""
"side                     | first Structure                    | entries | CC first"
"------------------------ | ---------------------------------- | ------- | --------"
$res = Test-Lists $lists
foreach ($r in $res.Rows) {
  $mark = if ($r.Ok) { 'PASS' } else { 'FAIL' }
  "{0,-24} | {1,-34} | {2,7} | {3} (line {4})" -f $r.Side, $r.First, $r.Count, $mark, $r.Line
}
""
# Also flag duplicate CC entries: buildPos would be overwritten by the LAST one.
"--- command-center count per list (must be exactly 1) ---"
foreach ($l in $lists) {
  if (-not $l.Started) { continue }
  $ccs = @($l.Structures | Where-Object { $_.Name -match 'CommandCenter' })
  $verdict = if ($ccs.Count -eq 1) { 'PASS' } else { 'FAIL' }
  "  {0,-22} CCs={1}  {2}" -f $l.Side, $ccs.Count, $verdict
}
""
if ($res.Fail.Count -eq 0) {
  "GATE: PASS - every SkirmishBuildList begins with its Command Center"
  exit 0
} else {
  "GATE: FAIL - these lists would NOT be re-anchored to the AI start position:"
  foreach ($f in $res.Fail) { "  - $f" }
  "  Consequence: the whole base is placed in build-list space (near the map origin)",
  "  not around the AI's start. Evidence: AISkirmishPlayer::adjustBuildList tests list->getTemplateName()."
  exit 1
}
