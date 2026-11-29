# RepairConcatenatedModelLines.ps1 - repair INI lines where a concurrent edit lost the "Model ="
# key and glued the preceding ConditionState name onto the model name.
#
# Symptom in-game (this is how it surfaced):
#   "Error parsing INI file 'Data\INI\Object\ukrainefaction.ini' (Line: 'Object Ukr_GLAHoleBase ') "
#   -> the whole mod fails to load and the game exits at boot.
# The engine reports the enclosing OBJECT header, not the damaged line, so it points at the wrong
# place; the real damage is a handful of lines further down that look like:
#
#   ConditionState = SOLD
#   SOLDUKRHOLE            <-- was "Model = UKRHOLE"
#
# Repair policy - deliberately conservative, because another agent's legitimate rewiring of the same
# region is interleaved with the damage:
#   * only lines with NO '=' and not starting with ';' are considered,
#   * if the line contains a UKR token, that token is the model name -> "Model = <token>"
#     (this preserves whatever model the other agent was writing),
#   * otherwise a bare condition word -> "Model = None" (the safe no-art value).
# Every other line is untouched. A numbered .bak is always written, and the script re-reads its own
# output and fails if any bare line survives or any Model= is left without a value.
param(
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$lines = [System.Collections.Generic.List[string]](Get-Content $Ini)
$bk = $Ini + '.bak-concatfix-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
Copy-Item $Ini $bk -Force
"backup: $bk"

$fixed = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  $raw = $lines[$i]
  $t = $raw.Trim()
  if ($t -eq '') { continue }
  if ($t.Contains('=')) { continue }
  if ($t.StartsWith(';')) { continue }
  # only treat it as damage if it looks like a condition word and/or a model token
  $idx = $t.IndexOf('UKR')
  if ($idx -ge 0) {
    $model = $t.Substring($idx)
    if ($model -notmatch '^UKR[A-Za-z0-9_]+$') {
      "  ! line $($i+1): cannot isolate a model name from [$t] - leaving alone"
      continue
    }
    $new = '      Model                = ' + $model
  }
  elseif ($t -match '^(NONE|SOLD|DAMAGED|REALLYDAMAGED|RUBBLE|GARRISONED)(\s+(NIGHT|SNOW))*$') {
    $new = '      Model                = None'
  }
  else {
    continue      # some other bare token; not our damage, do not touch
  }
  "  line {0,6}: [{1}]  ->  [{2}]" -f ($i + 1), $t, $new.Trim()
  if (-not $DryRun) { $lines[$i] = $new }
  $fixed++
}

"lines repaired: $fixed"
if ($DryRun) { 'DRY RUN - nothing written'; exit 0 }

[System.IO.File]::WriteAllLines($Ini, $lines)

# ---- self-verify ----
$after = Get-Content $Ini
$still = 0
for ($i = 0; $i -lt $after.Count; $i++) {
  $t = $after[$i].Trim()
  if ($t -eq '' -or $t.Contains('=') -or $t.StartsWith(';')) { continue }
  if ($t -match '^(NONE|SOLD|DAMAGED|REALLYDAMAGED|RUBBLE|GARRISONED)|^UKR') {
    "STILL BROKEN line $($i+1): [$t]"; $still++
  }
}
$noValue = (Select-String -Path $Ini -Pattern '^\s*Model\s*=\s*$').Count
"post-check: leftover bare lines=$still, empty Model= lines=$noValue"

# every Model= must be followed by something that is not another key
$badVal = 0
foreach ($m in (Select-String -Path $Ini -Pattern '^\s*Model\s*=\s*(\S.*)$')) {
  $v = $m.Matches[0].Groups[1].Value.Trim()
  if ($v -eq '' -or $v -match '^\S+\s*=') { "SUSPECT Model= value at line $($m.LineNumber): [$v]"; $badVal++ }
}
"post-check: suspect Model= values=$badVal"

if ($still -eq 0 -and $noValue -eq 0 -and $badVal -eq 0) {
  'RESULT: PASS - INI structure restored'
  exit 0
}
'RESULT: FAIL - manual review needed'
exit 1
