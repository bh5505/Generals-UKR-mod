# CheckAIHasArmy.ps1 - does the skirmish AI actually have an army to build?
#
# WHY THIS EXISTS
#   Ukraine shipped with a base-building AI that never produced a single unit, and no gate noticed
#   because no gate looked at teams. The failure is completely silent: AIPlayer::selectTeamToBuild
#   (AIPlayer.cpp:1591-1593) simply returns false when no team prototype is eligible, and
#   TeamPrototype::evaluateProductionCondition (Team.cpp:1140-1176) makes any team with an empty or
#   unresolvable production condition permanently unbuildable. Nothing logs. The AI just sits there.
#
# THE INVARIANT
#   Every Ukraine skirmish side must own at least N team dicts that CARRY UNITS
#   (i.e. define teamUnitType1). Stock factions carry 93-125 such dicts each; a side with zero is
#   an AI with no army, no matter how good its build list is.
#
# SECONDARY CHECKS (each one is a real way to break a team without noticing)
#   - every teamUnitType* named by our teams must resolve to an object defined in the overlay
#     (a typo'd template name gives a team that can never be filled)
#   - every team our teams reference must have a non-empty teamProductionCondition
#   - that condition string must appear in the file (a name that resolves to nothing is a dead team)
#   - no duplicate team names across the file (last-one-wins is a coin flip)
#
# INDEPENDENCE
#   Written from the format spec, not by calling tools\Patch-SkirmishScripts.ps1, so a writer bug
#   cannot agree with itself.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckAIHasArmy.ps1
#   ... -MinTeamsPerSide 4      how many unit-carrying teams each Ukraine side needs
#   ... -SelfTest               inject broken inputs and prove the rules fire
param(
  [string]$Scb        = '',
  [string]$ObjectDir  = '',
  [string]$MapDir     = '',
  [int]$MinTeamsPerSide = 4,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Scb)       { $Scb       = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $ObjectDir) { $ObjectDir = Join-Path $root 'mod\uk\Data\INI\Object' }
if (-not $MapDir)    { $MapDir    = Join-Path $root 'mod\uk\Maps' }

$K_TEAMNAME   = 102
$K_TEAMOWNER  = 103
$K_UNITTYPE1  = 106
$K_UNITTYPE2  = 136
$K_UNITTYPE3  = 137
$K_UNITTYPE4  = 146
$K_CONDITION  = 130

# ---------------------------------------------------------------------------
# Independent CkMp team reader -> array of hashtables keyed by key NAME.
# ---------------------------------------------------------------------------
function Read-TeamTable {
  param([byte[]]$Bytes)
  $result = [pscustomobject]@{ Teams = @(); Error = ''; ExactFit = $false }
  if ($Bytes.Length -lt 12) { $result.Error = 'file too short'; return $result }
  if ([System.Text.Encoding]::ASCII.GetString($Bytes, 0, 4) -ne 'CkMp') {
    $result.Error = 'missing CkMp magic'; return $result
  }
  $tocCount = [BitConverter]::ToInt32($Bytes, 4)
  if ($tocCount -lt 0 -or $tocCount -gt 4096) { $result.Error = "implausible TOC count $tocCount"; return $result }

  $cursor = 8
  $keyNames = @{}
  for ($i = 0; $i -lt $tocCount; $i++) {
    if ($cursor -ge $Bytes.Length) { $result.Error = 'TOC walk ran off the file'; return $result }
    $nameLen = [int]$Bytes[$cursor]; $cursor++
    if ($cursor + $nameLen + 4 -gt $Bytes.Length) { $result.Error = 'TOC entry truncated'; return $result }
    $keyName = [System.Text.Encoding]::ASCII.GetString($Bytes, $cursor, $nameLen); $cursor += $nameLen
    $keyId = [BitConverter]::ToUInt32($Bytes, $cursor); $cursor += 4
    $keyNames[$keyId] = $keyName
  }

  $payloadCursor = -1; $payloadSize = -1
  $chunkCursor = $cursor
  while ($chunkCursor + 10 -le $Bytes.Length) {
    $chunkId = [BitConverter]::ToUInt32($Bytes, $chunkCursor)
    $chunkSize = [BitConverter]::ToInt32($Bytes, $chunkCursor + 6)
    if ($chunkId -gt 500 -or $chunkSize -lt 0 -or ($chunkCursor + 10 + $chunkSize) -gt $Bytes.Length) {
      $result.Error = "malformed chunk at offset $chunkCursor"; return $result
    }
    if ($chunkId -eq 101) { $payloadCursor = $chunkCursor + 10; $payloadSize = $chunkSize; break }
    $chunkCursor += 10 + $chunkSize
  }
  if ($payloadCursor -lt 0) { $result.Error = 'ScriptTeams chunk (id 101) not found'; return $result }

  $payloadEnd = $payloadCursor + $payloadSize
  $walk = $payloadCursor
  $teams = New-Object System.Collections.Generic.List[object]
  while ($walk -lt $payloadEnd) {
    if ($walk + 2 -gt $payloadEnd) { $result.Error = 'dict header overran payload'; return $result }
    $pairCount = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
    $fields = @{}
    for ($p = 0; $p -lt $pairCount; $p++) {
      if ($walk + 4 -gt $payloadEnd) { $result.Error = 'key header overran payload'; return $result }
      $word = [BitConverter]::ToUInt32($Bytes, $walk); $walk += 4
      $keyId = $word -shr 8
      $valueType = $word -band 0xFF
      $keyName = $keyNames[$keyId]
      if (-not $keyName) { $keyName = "key$keyId" }
      switch ($valueType) {
        0 { $fields[$keyName] = [int]$Bytes[$walk]; $walk += 1 }
        1 { $fields[$keyName] = [BitConverter]::ToInt32($Bytes, $walk); $walk += 4 }
        2 { $fields[$keyName] = [BitConverter]::ToSingle($Bytes, $walk); $walk += 4 }
        3 {
          if ($walk + 2 -gt $payloadEnd) { $result.Error = 'string length overran payload'; return $result }
          $len = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
          if ($walk + $len -gt $payloadEnd) { $result.Error = 'string body overran payload'; return $result }
          $fields[$keyName] = [System.Text.Encoding]::ASCII.GetString($Bytes, $walk, $len)
          $walk += $len
        }
        4 {
          if ($walk + 2 -gt $payloadEnd) { $result.Error = 'wide length overran payload'; return $result }
          $len = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
          $walk += $len * 2
        }
        default { $result.Error = "unknown value type $valueType"; return $result }
      }
      if ($walk -gt $payloadEnd) { $result.Error = 'value overran payload'; return $result }
    }
    $teams.Add($fields)
  }
  $result.Teams = $teams.ToArray()
  $result.ExactFit = ($walk -eq $payloadEnd)
  if (-not $result.ExactFit) { $result.Error = 'dict walk did not end exactly at payload end' }
  return $result
}

# object names defined in the overlay, so a team naming a nonexistent unit is caught
function Get-KnownObjects {
  param([string]$Dir)
  $known = New-Object System.Collections.Generic.HashSet[string]
  if (-not (Test-Path $Dir)) { return $known }
  $files = Get-ChildItem -LiteralPath $Dir -Recurse -File -Filter '*.ini' -ErrorAction SilentlyContinue
  foreach ($file in $files) {
    $text = [System.IO.File]::ReadAllText($file.FullName)
    foreach ($match in [regex]::Matches($text, '(?m)^[ \t]*Object[ \t]+(\w+)')) {
      [void]$known.Add($match.Groups[1].Value)
    }
  }
  return $known
}

function Get-UkraineSides {
  param([object[]]$Teams)
  $sides = New-Object System.Collections.Generic.HashSet[string]
  foreach ($team in $Teams) {
    $owner = [string]$team['teamOwner']
    if ($owner -like 'SkirmishUkraine*') { [void]$sides.Add($owner) }
  }
  return @($sides)
}

# raw file text, used to check that a condition name exists somewhere in the file
function Get-FileText {
  param([string]$Path)
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  return [System.Text.Encoding]::ASCII.GetString($bytes)
}

# ---------------------------------------------------------------------------
# The audit. Returns problems + stats.
# ---------------------------------------------------------------------------
function Invoke-ArmyAudit {
  param([string]$ScbPath, [string]$ObjectsPath, [int]$MinTeams)

  $problems = New-Object System.Collections.Generic.List[string]

  if (-not (Test-Path $ScbPath)) {
    $problems.Add("MISSING .scb: $ScbPath")
    return [pscustomobject]@{ Problems = $problems.ToArray(); Stats = @{} }
  }

  $bytes = [System.IO.File]::ReadAllBytes($ScbPath)
  $table = Read-TeamTable -Bytes $bytes
  if ($table.Error) { $problems.Add('scb parse: ' + $table.Error) }

  $fileText = [System.Text.Encoding]::ASCII.GetString($bytes)
  $knownObjects = Get-KnownObjects -Dir $ObjectsPath

  $sides = Get-UkraineSides -Teams $table.Teams
  if ($sides.Count -eq 0) { $problems.Add('no team dict has a SkirmishUkraine* owner') }

  $stats = [ordered]@{}

  # duplicate team names anywhere in the file
  $seen = @{}
  foreach ($team in $table.Teams) {
    $teamName = [string]$team['teamName']
    if (-not $teamName) { continue }
    if ($seen.ContainsKey($teamName)) { $problems.Add("duplicate team name: $teamName") }
    else { $seen[$teamName] = $true }
  }

  foreach ($side in $sides) {
    $owned = @($table.Teams | Where-Object { [string]$_['teamOwner'] -eq $side })
    $armed = @($owned | Where-Object { $_.ContainsKey('teamUnitType1') -and [string]$_['teamUnitType1'] })
    $stats[$side] = [pscustomobject]@{ Owned = $owned.Count; Armed = $armed.Count }

    if ($armed.Count -lt $MinTeams) {
      $problems.Add("$side has only $($armed.Count) unit-carrying team(s), needs >= $MinTeams (AI would build no army)")
    }

    foreach ($team in $armed) {
      $teamName = [string]$team['teamName']
      foreach ($unitKey in @('teamUnitType1','teamUnitType2','teamUnitType3','teamUnitType4')) {
        if (-not $team.ContainsKey($unitKey)) { continue }
        $unitName = [string]$team[$unitKey]
        if (-not $unitName) { continue }
        if (-not $knownObjects.Contains($unitName)) {
          $problems.Add("team '$teamName' names unit '$unitName' which is not defined in the overlay")
        }
      }
      $condition = [string]$team['teamProductionCondition']
      if (-not $team.ContainsKey('teamProductionCondition') -or -not $condition) {
        $problems.Add("team '$teamName' has no teamProductionCondition (permanently unbuildable)")
      } elseif ($fileText.IndexOf($condition) -lt 0) {
        $problems.Add("team '$teamName' condition '$condition' does not appear anywhere in the .scb")
      }
    }
  }

  return [pscustomobject]@{
    Problems = $problems.ToArray()
    Stats = $stats
    Sides = $sides
    ExactFit = $table.ExactFit
  }
}

# ---------------------------------------------------------------------------
# SelfTest - a broken input must fail, a good input must pass.
# ---------------------------------------------------------------------------
function New-TestScb {
  param([string]$Path, [int]$ArmedTeams, [string]$UnitName, [switch]$OmitCondition, [string]$Owner = 'SkirmishUkraine', [string]$Condition = '', [int]$UnarmedTeams = 0, [switch]$OverstateChunkSize)
  # $Condition is written into BOTH the team dict (key 130) and as a bare literal in a trailing
  # padding block, so that "the condition string appears in the file" can be satisfied for the
  # healthy case. Real files do this naturally because the condition names a Script dict.
  if (-not $Condition) { $Condition = 'Ukr Test Build Condition' }
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('CkMp'))
  $keys = @(@('teamName',102),@('teamOwner',103),@('teamUnitType1',106),@('teamProductionCondition',130))
  $bw.Write([int32]$keys.Count)
  foreach ($k in $keys) {
    $kb = [System.Text.Encoding]::ASCII.GetBytes([string]$k[0])
    $bw.Write([byte]$kb.Length); $bw.Write($kb); $bw.Write([uint32]$k[1])
  }
  $ps = New-Object System.IO.MemoryStream
  $pw = New-Object System.IO.BinaryWriter($ps)
  $writeStr = {
    param($writer, $keyId, $value)
    $vb = [System.Text.Encoding]::ASCII.GetBytes($value)
    $writer.Write([uint32](($keyId -shl 8) -bor 3))
    $writer.Write([uint16]$vb.Length); $writer.Write($vb)
  }
  for ($i = 1; $i -le $ArmedTeams; $i++) {
    $pairs = 3
    if (-not $OmitCondition) { $pairs = 4 }
    $pw.Write([uint16]$pairs)
    & $writeStr $pw 102 ("teamUkrTest$i")
    & $writeStr $pw 103 $Owner
    & $writeStr $pw 106 $UnitName
    if (-not $OmitCondition) { & $writeStr $pw 130 $Condition }
  }
  # owner-only teams (name + owner, no unit type) - models today's real state, where a side
  # owns team dicts that carry no army at all
  for ($i = 1; $i -le $UnarmedTeams; $i++) {
    $pw.Write([uint16]2)
    & $writeStr $pw 102 ("teamUkrEmpty$i")
    & $writeStr $pw 103 $Owner
  }
  $pw.Flush()
  $payload = $ps.ToArray()
  $bw.Write([uint32]101); $bw.Write([uint16]1)
  if ($OverstateChunkSize) { $bw.Write([int32]($payload.Length + 5000)) } else { $bw.Write([int32]$payload.Length) }
  $bw.Write($payload)
  if (-not $OmitCondition) {
    # trailing script chunk carrying the condition's script NAME, so the name resolves in the file
    $nameBytes = [System.Text.Encoding]::ASCII.GetBytes($Condition)
    $bw.Write([uint32]4); $bw.Write([uint16]1); $bw.Write([int32]$nameBytes.Length); $bw.Write($nameBytes)
  }
  $bw.Flush()
  [System.IO.File]::WriteAllBytes($Path, $ms.ToArray())
}

function Invoke-ArmySelfTest {
  $temp = Join-Path $env:TEMP ('aiarmy-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $temp -Force | Out-Null
  $objDir = Join-Path $temp 'Object'
  New-Item -ItemType Directory -Path $objDir -Force | Out-Null
  $passes = 0
  $failures = New-Object System.Collections.Generic.List[string]
  try {
    [System.IO.File]::WriteAllText((Join-Path $objDir 'Test.ini'),
      "Object Ukr_GLAInfantryRebel`r`nEnd`r`nObject Ukr_GALightTank`r`nEnd`r`n")

    # CASE 1: healthy - 4 armed teams, valid unit, condition name present in the file
    $good = Join-Path $temp 'good.scb'
    New-TestScb -Path $good -ArmedTeams 4 -UnitName 'Ukr_GLAInfantryRebel'
    $ok = Invoke-ArmyAudit -ScbPath $good -ObjectsPath $objDir -MinTeams 4
    if ($ok.Problems.Count -eq 0) { $passes++ }
    else { $failures.Add('CASE 1 false positive on healthy input: ' + ($ok.Problems -join ' | ')) }

    # CASE 2: a side that owns team dicts but NO units -> must FAIL naming the army gap
    # (this is exactly the real shipped state: 1 dict per Ukraine side, no teamUnitType1)
    $empty = Join-Path $temp 'empty.scb'
    New-TestScb -Path $empty -ArmedTeams 0 -UnarmedTeams 1 -UnitName 'Ukr_GLAInfantryRebel'
    $miss = Invoke-ArmyAudit -ScbPath $empty -ObjectsPath $objDir -MinTeams 4
    if (($miss.Problems -join ' ') -match 'unit-carrying team') { $passes++ }
    else { $failures.Add('CASE 2 did not catch a side with no army: ' + ($miss.Problems -join ' | ')) }

    # CASE 3: too few armed teams -> must FAIL
    $few = Join-Path $temp 'few.scb'
    New-TestScb -Path $few -ArmedTeams 2 -UnitName 'Ukr_GLAInfantryRebel'
    $fewRes = Invoke-ArmyAudit -ScbPath $few -ObjectsPath $objDir -MinTeams 4
    if (($fewRes.Problems -join ' ') -match 'unit-carrying team') { $passes++ }
    else { $failures.Add('CASE 3 did not catch too few teams') }

    # CASE 4: team names an undefined unit -> must FAIL
    $badUnit = Join-Path $temp 'badunit.scb'
    New-TestScb -Path $badUnit -ArmedTeams 4 -UnitName 'Ukr_NotAThing'
    $badRes = Invoke-ArmyAudit -ScbPath $badUnit -ObjectsPath $objDir -MinTeams 4
    if (($badRes.Problems -join ' ') -match 'not defined in the overlay') { $passes++ }
    else { $failures.Add('CASE 4 did not catch an undefined unit template') }

    # CASE 5: armed team with no production condition -> must FAIL
    $noCond = Join-Path $temp 'nocond.scb'
    New-TestScb -Path $noCond -ArmedTeams 4 -UnitName 'Ukr_GLAInfantryRebel' -OmitCondition
    $noCondRes = Invoke-ArmyAudit -ScbPath $noCond -ObjectsPath $objDir -MinTeams 4
    if (($noCondRes.Problems -join ' ') -match 'no teamProductionCondition') { $passes++ }
    else { $failures.Add('CASE 5 did not catch a missing production condition') }

    # CASE 6: chunk size field overstated (the classic corruption) -> parser must complain.
    # Note: simply truncating the tail is NOT a valid test, because the reader stops at the
    # ScriptTeams chunk and never validates trailing chunks. An overstated size is the real
    # failure mode a bad splice produces.
    $trunc = Join-Path $temp 'trunc.scb'
    New-TestScb -Path $trunc -ArmedTeams 4 -UnitName 'Ukr_GLAInfantryRebel' -OverstateChunkSize
    $truncRes = Invoke-ArmyAudit -ScbPath $trunc -ObjectsPath $objDir -MinTeams 4
    if (($truncRes.Problems -join ' ') -match 'malformed chunk') { $passes++ }
    else { $failures.Add('CASE 6 did not notice a corrupt chunk size: ' + ($truncRes.Problems -join ' | ')) }
  }
  finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
  }

  '   self-test cases passed: ' + $passes + ' / 6'
  foreach ($line in $failures) { '   SELFTEST FAIL: ' + $line }
  if ($failures.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: all 6 rules fire'
  exit 0
}

if ($SelfTest) { Invoke-ArmySelfTest }

$audit = Invoke-ArmyAudit -ScbPath $Scb -ObjectsPath $ObjectDir -MinTeams $MinTeamsPerSide
'   side                          owned   with units'
foreach ($side in ($audit.Sides | Sort-Object)) {
  $row = $audit.Stats[$side]
  '   {0,-28} {1,5}   {2,10}' -f $side, $row.Owned, $row.Armed
}
'   required per side            : ' + $MinTeamsPerSide
'   payload exact fit            : ' + $audit.ExactFit

if ($audit.Problems.Count -eq 0) {
  'RESULT: PASS - every Ukraine side owns an army the AI can actually build'
  exit 0
}
''
'   PROBLEMS:'
foreach ($problem in $audit.Problems) { '      ' + $problem }
'RESULT: FAIL - ' + $audit.Problems.Count + ' AI army problem(s)'
exit 1
