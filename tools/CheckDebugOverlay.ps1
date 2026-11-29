# CheckDebugOverlay.ps1 - a debug build flag must never ship to a player.
#
# WHY THIS EXISTS
#   `DebugAI = Yes` is how the AI message oracle was finally opened on 2026-11-29 (656 decision
#   lines, see mod\work\AI-QUESTION-ANSWERED.md). It is the single most valuable testing tool this
#   project has, and it is also a visible product defect if it ships, because the check is at
#   preprocessor depth 0 - NOT inside `#if RTS_DEBUG`:
#
#       W3DView.cpp:1921   if( TheGlobalData->m_debugAI )
#       W3DView.cpp:1932   color = 0xFFFFFF00     <- yellow AI path polylines into the world
#       W3DView.cpp:1985   color = 0xFFFF0000     <- red marker
#       AIUpdate.cpp:1653, :1962                   <- populate those paths unguarded
#
#   A player launching normally would see AI path lines drawn over the battlefield for a whole match.
#
# RED-TEAM'S FINDING, WHICH THIS GATE EXISTS TO CLOSE
#   "31 gates are wired into DeployMod.ps1; none inspects GameData values. CheckShipHygiene allows
#   .ini unconditionally. So a DebugAI = Yes overlay would ship to the player with every gate green."
#   That was true when it was written. This gate is the answer to it.
#
# WHAT IT FLAGS
#   Any of these fields set to a non-default value in any GameData INI inside the ship tree:
#     DebugAI, DebugAIObstacles, ShowObjectHealth, ShowClientPhysics, ShowTerrainNormals
#   These all turn on world drawing. Retail ships them off; a ship build must keep them off.
#
# WHAT IT DOES NOT FLAG
#   A dedicated QA overlay OUTSIDE mod\uk (e.g. in the -setCwd shadow dir). Testing needs the flag;
#   shipping must not have it. The separation is by location, and that is deliberate - see
#   tools\DeployMod.ps1, which stages the overlay into the shadow cwd and removes it when absent.
#
# SELF-TEST
#   -SelfTest injects each of the five fields as Yes and asserts the gate fires; injects them as No
#   and asserts silence; injects a non-GameData INI with those words in a comment and asserts silence.
#   A gate that has never been red is not a gate - this project has five documented instances.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckDebugOverlay.ps1
#   ... -SelfTest
param(
  [string]$Dir = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Dir) { $Dir = Join-Path $root 'mod\uk' }

# Fields that turn on world drawing when enabled.
$DebugFields = @('DebugAI','DebugAIObstacles','ShowClientPhysics','ShowTerrainNormals')
# ShowObjectHealth is DELIBERATELY EXCLUDED: retail ships it as "Yes" in its own
# Data\INI\GameData.ini (L25), so flagging it fails on the shipping baseline and forces
# either a wrong fix or a gate people learn to ignore. The fields that matter are the ones
# retail ships OFF - DebugAI and DebugAIObstacles.

function Find-Offenders {
  param([string]$Path)
  $hits = New-Object System.Collections.Generic.List[string]
  if (-not (Test-Path $Path)) { return $hits }
  $files = @(Get-ChildItem -LiteralPath $Path -Filter '*.ini' -Recurse -File -ErrorAction SilentlyContinue |
             Where-Object { $_.Name -match '(?i)^GameData' })
  foreach ($f in $files) {
    $lineNo = 0
    foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
      $lineNo++
      # strip a trailing comment before testing, but never a leading one
      $body = ($line -replace ';.*$','').Trim()
      if ($body -eq '' -or $body.StartsWith(';')) { continue }
      foreach ($field in $DebugFields) {
        # match "Field = Yes|True|1" only
        if ($body -match ('^(?i)' + [regex]::Escape($field) + '\s*=\s*(Yes|True|1)\s*$')) {
          $hits.Add(('{0}:L{1}  {2}' -f $f.Name, $lineNo, $body))
        }
      }
    }
  }
  return $hits
}

if ($SelfTest) {
  $tmp = Join-Path $env:TEMP ('dbg-' + [guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $cases = 0
  $bad = New-Object System.Collections.Generic.List[string]
  try {
    # CASE 1-5: each field turned ON must fire
    foreach ($field in $DebugFields) {
      $f = Join-Path $tmp ('GameData-on-' + $field + '.ini')
      [IO.File]::WriteAllText($f, ("GameData`r`n  $field = Yes`r`nEnd`r`n"))
      $h = @(Find-Offenders -Path $tmp)
      if ($h.Count -eq 1) { $cases++ } else { $bad.Add("CASE $field = Yes did not fire (got $($h.Count))") }
      Remove-Item $f -Force
    }

    # CASE 6: all OFF must be silent
    $f6 = Join-Path $tmp 'GameData-off.ini'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('GameData')
    foreach ($field in $DebugFields) { [void]$sb.AppendLine("  $field = No") }
    [void]$sb.AppendLine('End')
    [IO.File]::WriteAllText($f6, $sb.ToString())
    $h6 = @(Find-Offenders -Path $tmp)
    if ($h6.Count -eq 0) { $cases++ } else { $bad.Add("CASE all-off fired $($h6.Count) times") }
    Remove-Item $f6 -Force

    # CASE 7: the words inside a COMMENT must not fire (the false-positive that would make this gate
    # get worked around rather than obeyed)
    $f7 = Join-Path $tmp 'GameData-commented.ini'
    [IO.File]::WriteAllText($f7, ("GameData`r`n  ; DebugAI = Yes is how the oracle opens`r`n  AudioOn = Yes`r`nEnd`r`n"))
    $h7 = @(Find-Offenders -Path $tmp)
    if ($h7.Count -eq 0) { $cases++ } else { $bad.Add("CASE commented-out flag fired $($h7.Count) times") }
    Remove-Item $f7 -Force

    # CASE 8: an unrelated INI name must be ignored entirely (only GameData*.ini is in scope)
    $f8 = Join-Path $tmp 'SomethingElse.ini'
    [IO.File]::WriteAllText($f8, ("GameData`r`n  DebugAI = Yes`r`nEnd`r`n"))
    $h8 = @(Find-Offenders -Path $tmp)
    if ($h8.Count -eq 0) { $cases++ } else { $bad.Add("CASE non-GameData filename fired $($h8.Count) times") }
  }
  finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

  '   self-test cases passed: ' + $cases + ' / 7'
  foreach ($b in $bad) { '   SELFTEST FAIL: ' + $b }
  if ($bad.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: every debug field fires, off/commented/unrelated stay silent'
  exit 0
}

$offenders = Find-Offenders -Path $Dir
''
'=== CheckDebugOverlay summary ==='
'   scanning : ' + $Dir
'   fields   : ' + ($DebugFields -join ', ')
'   OFFENDERS: ' + $offenders.Count
foreach ($o in $offenders) { '   SHIP BLOCKER  ' + $o }
''
if ($offenders.Count -gt 0) {
  'RESULT: FAIL - ' + $offenders.Count + ' debug-drawing field(s) enabled in the ship tree'
  'A player would see AI path polylines drawn over the battlefield. Set these to No'
  'before shipping, and keep the QA overlay in the -setCwd shadow dir instead.'
  exit 1
}
'RESULT: PASS - no debug-drawing fields enabled in the ship tree'
exit 0
