# CheckSkirmishTeams.ps1 - THE INSTANT-WIN GATE.
#
# WHY THIS EXISTS
#   The mod shipped for four cycles with a defect that made every skirmish against a
#   Ukraine AI end on frame 1 ("instant win"), and NO GATE CAUGHT IT. The fix was
#   verified by hand, once. Nothing stopped it from silently regressing - a re-pack, a
#   map re-patch, or a new general added to PlayerTemplate would each break it again with
#   no visible symptom except "the AI never shows up".
#
# THE MECHANISM (see mod\work\INSTANT-WIN-SOLVED.md for the full source trail)
#   SidesList::prepareForMP_or_Skirmish discards map teams when the map's script lists
#   are empty, then re-reads teams from Data\Scripts\SkirmishScripts.scb.
#   ParseTeamsDataChunk only keeps a team whose OWNER string is a known skirmish side.
#   If no team exists for a side, the AI's setDefaultTeam() finds nothing, m_defaultTeam
#   stays null, the Command Center is rebound to the neutral team, and the player is
#   defeated for having no objects.
#
# WHAT THIS GATE CHECKS (four couplings, all required)
#   1. Every Ukraine PlayerTemplate has a team dict in the .scb.
#      PlayerTemplate FactionUkraine -> owner SkirmishUkraine -> dict teamSkirmishUkraine
#   2. Every team name a patched map references actually exists in the .scb.
#      (maps in mod\uk\Maps reference teamSkirmishUkraine<General>)
#   3. The .scb parses cleanly: TOC walk, chunk walk, and a dict walk that ends EXACTLY
#      at the end of the ScriptTeams payload. An off-by-one here is what a bad append
#      looks like, and it silently truncates the team list.
#   4. No duplicate Ukraine team names (a duplicate is a last-one-wins coin flip).
#
# INDEPENDENCE
#   This gate deliberately does NOT call tools\Patch-SkirmishScripts.ps1. A gate that
#   reuses the parser it is checking cannot detect a parser bug - it will agree with
#   itself. The parser below is written separately, from the format description.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckSkirmishTeams.ps1
#   ... -SelfTest      injects a broken .scb/map pair and proves the rules fire
param(
  [string]$Scb          = '',
  [string]$MapDir       = '',
  [string]$TemplateFile = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Scb)          { $Scb          = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $MapDir)       { $MapDir       = Join-Path $root 'mod\uk\Maps' }
if (-not $TemplateFile) { $TemplateFile = Join-Path $root 'mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini' }

$K_TEAMNAME = 102
$K_TEAMOWNER = 103

# ---------------------------------------------------------------------------
# Independent CkMp team reader. Returns @{ Pairs=@(...); ExactFit=$bool; Error=$str }
# ---------------------------------------------------------------------------
function Read-TeamDicts {
  param([byte[]]$Bytes)
  $out = [pscustomobject]@{ Pairs = @(); ExactFit = $false; Error = '' }
  if ($Bytes.Length -lt 12) { $out.Error = 'file too short'; return $out }
  if ([System.Text.Encoding]::ASCII.GetString($Bytes, 0, 4) -ne 'CkMp') {
    $out.Error = 'missing CkMp magic'; return $out
  }
  $tocCount = [BitConverter]::ToInt32($Bytes, 4)
  if ($tocCount -lt 0 -or $tocCount -gt 4096) { $out.Error = "implausible TOC count $tocCount"; return $out }

  $cursor = 8
  $keyNames = @{}
  for ($i = 0; $i -lt $tocCount; $i++) {
    if ($cursor -ge $Bytes.Length) { $out.Error = 'TOC walk ran off the file'; return $out }
    $nameLen = [int]$Bytes[$cursor]; $cursor++
    if ($cursor + $nameLen + 4 -gt $Bytes.Length) { $out.Error = 'TOC entry truncated'; return $out }
    $keyName = [System.Text.Encoding]::ASCII.GetString($Bytes, $cursor, $nameLen); $cursor += $nameLen
    $keyId = [BitConverter]::ToUInt32($Bytes, $cursor); $cursor += 4
    $keyNames[$keyId] = $keyName
  }

  # locate chunk id 101 (ScriptTeams)
  $payloadCursor = -1
  $payloadSize = -1
  $chunkCursor = $cursor
  while ($chunkCursor + 10 -le $Bytes.Length) {
    $chunkId = [BitConverter]::ToUInt32($Bytes, $chunkCursor)
    $chunkSize = [BitConverter]::ToInt32($Bytes, $chunkCursor + 6)
    if ($chunkId -gt 500 -or $chunkSize -lt 0 -or ($chunkCursor + 10 + $chunkSize) -gt $Bytes.Length) {
      $out.Error = "malformed chunk at offset $chunkCursor (id=$chunkId size=$chunkSize)"; return $out
    }
    if ($chunkId -eq 101) { $payloadCursor = $chunkCursor + 10; $payloadSize = $chunkSize; break }
    $chunkCursor += 10 + $chunkSize
  }
  if ($payloadCursor -lt 0) { $out.Error = 'ScriptTeams chunk (id 101) not found'; return $out }

  $payloadEnd = $payloadCursor + $payloadSize
  $walk = $payloadCursor
  $pairs = New-Object System.Collections.Generic.List[object]
  while ($walk -lt $payloadEnd) {
    if ($walk + 2 -gt $payloadEnd) { $out.Error = 'dict header overran payload'; return $out }
    $pairCount = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
    $teamName = ''
    $teamOwner = ''
    for ($p = 0; $p -lt $pairCount; $p++) {
      if ($walk + 4 -gt $payloadEnd) { $out.Error = 'key/value header overran payload'; return $out }
      $word = [BitConverter]::ToUInt32($Bytes, $walk); $walk += 4
      $keyId = $word -shr 8
      $valueType = $word -band 0xFF
      switch ($valueType) {
        0 { $walk += 1 }                                  # BOOL
        1 { $walk += 4 }                                  # INT
        2 { $walk += 4 }                                  # REAL
        3 {
          if ($walk + 2 -gt $payloadEnd) { $out.Error = 'string length overran payload'; return $out }
          $len = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
          if ($walk + $len -gt $payloadEnd) { $out.Error = 'string body overran payload'; return $out }
          $text = [System.Text.Encoding]::ASCII.GetString($Bytes, $walk, $len)
          if ($keyId -eq $K_TEAMNAME)  { $teamName = $text }
          if ($keyId -eq $K_TEAMOWNER) { $teamOwner = $text }
          $walk += $len
        }
        4 {                                               # WIDE string (len is u16 chars)
          if ($walk + 2 -gt $payloadEnd) { $out.Error = 'wide length overran payload'; return $out }
          $len = [int][BitConverter]::ToUInt16($Bytes, $walk); $walk += 2
          $walk += $len * 2
        }
        default { $out.Error = "unknown dict value type $valueType"; return $out }
      }
      if ($walk -gt $payloadEnd) { $out.Error = 'key/value overran payload'; return $out }
    }
    $pairs.Add([pscustomobject]@{ Name = $teamName; Owner = $teamOwner })
  }

  $out.Pairs = $pairs.ToArray()
  $out.ExactFit = ($walk -eq $payloadEnd)
  if (-not $out.ExactFit) { $out.Error = 'dict walk did not end exactly at payload end (truncated or trailing bytes)' }
  return $out
}

# owners declared by Ukraine PlayerTemplates: FactionUkraine<X> -> SkirmishUkraine<X>
function Get-RequiredOwners {
  param([string]$Path)
  $owners = New-Object System.Collections.Generic.List[string]
  if (-not (Test-Path $Path)) { return $owners.ToArray() }
  $text = [System.IO.File]::ReadAllText($Path)
  foreach ($match in [regex]::Matches($text, '(?m)^[ \t]*PlayerTemplate[ \t]+(\w+)')) {
    $template = $match.Groups[1].Value
    if ($template -match '^Faction(.+)$') { $owners.Add('Skirmish' + $Matches[1]) }
  }
  return $owners.ToArray()
}

# team names referenced by patched maps
function Get-MapTeamNames {
  param([string]$Dir)
  $names = New-Object System.Collections.Generic.HashSet[string]
  if (-not (Test-Path $Dir)) { return @() }
  $mapFiles = Get-ChildItem -LiteralPath $Dir -Recurse -File -ErrorAction SilentlyContinue |
              Where-Object { $_.Extension -eq '.map' }
  foreach ($mapFile in $mapFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($mapFile.FullName)
    $ascii = [System.Text.Encoding]::ASCII.GetString($bytes)
    foreach ($match in [regex]::Matches($ascii, 'teamSkirmishUkraine[A-Za-z0-9]*')) {
      [void]$names.Add($match.Value)
    }
  }
  return @($names)
}

# ---------------------------------------------------------------------------
# The audit itself. Returns a list of problem strings; empty list == PASS.
# ---------------------------------------------------------------------------
function Invoke-TeamAudit {
  param([string]$ScbPath, [string]$MapsPath, [string]$TemplatePath)
  $problems = New-Object System.Collections.Generic.List[string]

  if (-not (Test-Path $ScbPath)) { $problems.Add("MISSING .scb: $ScbPath"); return $problems.ToArray() }

  $bytes = [System.IO.File]::ReadAllBytes($ScbPath)
  $read = Read-TeamDicts -Bytes $bytes
  if ($read.Error) { $problems.Add("scb parse: " + $read.Error) }

  $dictionary = @{}
  $duplicates = New-Object System.Collections.Generic.List[string]
  foreach ($pair in $read.Pairs) {
    if (-not $pair.Name) { continue }
    if ($dictionary.ContainsKey($pair.Name)) { $duplicates.Add($pair.Name) }
    else { $dictionary[$pair.Name] = $pair.Owner }
  }
  foreach ($dup in ($duplicates | Select-Object -Unique)) {
    $problems.Add("duplicate team dict: $dup")
  }

  $requiredOwners = Get-RequiredOwners -Path $TemplatePath
  if ($requiredOwners.Count -eq 0) { $problems.Add("no Ukraine PlayerTemplate found in $TemplatePath") }

  foreach ($owner in $requiredOwners) {
    $expectedTeam = 'team' + $owner
    if (-not $dictionary.ContainsKey($expectedTeam)) {
      $problems.Add("no team dict '$expectedTeam' (owner '$owner') - this side's AI will be defeated on frame 1")
    }
  }

  $mapTeams = Get-MapTeamNames -Dir $MapsPath
  if ($mapTeams.Count -eq 0) {
    $problems.Add("no patched map references any teamSkirmishUkraine* team under $MapsPath")
  }
  foreach ($mapTeam in $mapTeams) {
    if (-not $dictionary.ContainsKey($mapTeam)) {
      $problems.Add("map references '$mapTeam' but the .scb has no such team")
    }
  }

  return [pscustomobject]@{
    Problems = $problems.ToArray()
    TeamCount = $dictionary.Count
    Owners = $requiredOwners
    MapTeams = $mapTeams
    ExactFit = $read.ExactFit
  }
}

# ---------------------------------------------------------------------------
# SelfTest: build a deliberately broken pair and prove the rules fire, then a good
# pair and prove they do not. A check that has never failed is not a check.
# ---------------------------------------------------------------------------
function New-TestScb {
  param([string]$Path, [string[]]$Owners, [switch]$DuplicateFirst)
  $stream = New-Object System.IO.MemoryStream
  $writer = New-Object System.IO.BinaryWriter($stream)
  $writer.Write([System.Text.Encoding]::ASCII.GetBytes('CkMp'))
  $keys = @(@('teamName', 102), @('teamOwner', 103), @('teamIsSingleton', 104), @('exportWithScript', 105))
  $writer.Write([int32]$keys.Count)
  foreach ($key in $keys) {
    $keyBytes = [System.Text.Encoding]::ASCII.GetBytes([string]$key[0])
    $writer.Write([byte]$keyBytes.Length); $writer.Write($keyBytes); $writer.Write([uint32]$key[1])
  }
  $payloadStream = New-Object System.IO.MemoryStream
  $payloadWriter = New-Object System.IO.BinaryWriter($payloadStream)
  $allOwners = @($Owners)
  if ($DuplicateFirst -and $Owners.Count -gt 0) { $allOwners = @($Owners) + @($Owners[0]) }
  foreach ($owner in $allOwners) {
    $payloadWriter.Write([uint16]4)
    $nameBytes = [System.Text.Encoding]::ASCII.GetBytes('team' + $owner)
    $payloadWriter.Write([uint32]((102 -shl 8) -bor 3)); $payloadWriter.Write([uint16]$nameBytes.Length); $payloadWriter.Write($nameBytes)
    $ownerBytes = [System.Text.Encoding]::ASCII.GetBytes($owner)
    $payloadWriter.Write([uint32]((103 -shl 8) -bor 3)); $payloadWriter.Write([uint16]$ownerBytes.Length); $payloadWriter.Write($ownerBytes)
    $payloadWriter.Write([uint32]((104 -shl 8) -bor 0)); $payloadWriter.Write([byte]1)
    $payloadWriter.Write([uint32]((105 -shl 8) -bor 0)); $payloadWriter.Write([byte]1)
  }
  $payloadWriter.Flush()
  $payload = $payloadStream.ToArray()
  $writer.Write([uint32]101); $writer.Write([uint16]1); $writer.Write([int32]$payload.Length); $writer.Write($payload)
  $writer.Flush()
  [System.IO.File]::WriteAllBytes($Path, $stream.ToArray())
}

function Invoke-SelfTest {
  $temp = Join-Path $env:TEMP ('skirmgteams-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $temp -Force | Out-Null
  $passes = 0
  $failures = New-Object System.Collections.Generic.List[string]
  try {
    $templatePath = Join-Path $temp 'UkrainePlayerTemplate.ini'
    $templates = @(
      'PlayerTemplate FactionUkraine',
      'PlayerTemplate FactionUkraineZelenskyy',
      'PlayerTemplate FactionUkraineHrom',
      'PlayerTemplate FactionUkraineMelnyk'
    )
    [System.IO.File]::WriteAllText($templatePath, ($templates -join "`r`n") + "`r`n")

    $mapDir = Join-Path $temp 'Maps'
    New-Item -ItemType Directory -Path $mapDir -Force | Out-Null
    $mapBody = 'map teams: teamSkirmishUkraine teamSkirmishUkraineZelenskyy teamSkirmishUkraineHrom teamSkirmishUkraineMelnyk'
    [System.IO.File]::WriteAllText((Join-Path $mapDir 'Test.map'), $mapBody)

    $goodScb = Join-Path $temp 'good.scb'
    New-TestScb -Path $goodScb -Owners @('SkirmishUkraine', 'SkirmishUkraineZelenskyy', 'SkirmishUkraineHrom', 'SkirmishUkraineMelnyk')

    # CASE 1: healthy input must PASS (no false positive)
    $ok = Invoke-TeamAudit -ScbPath $goodScb -MapsPath $mapDir -TemplatePath $templatePath
    if ($ok.Problems.Count -eq 0) { $passes++ }
    else { $failures.Add('CASE 1 false positive on healthy input: ' + ($ok.Problems -join ' | ')) }

    # CASE 2: one side missing -> must FAIL and name that side
    $missingScb = Join-Path $temp 'missing.scb'
    New-TestScb -Path $missingScb -Owners @('SkirmishUkraine', 'SkirmishUkraineZelenskyy', 'SkirmishUkraineHrom')
    $miss = Invoke-TeamAudit -ScbPath $missingScb -MapsPath $mapDir -TemplatePath $templatePath
    if ($miss.Problems.Count -gt 0 -and (($miss.Problems -join ' ') -match 'SkirmishUkraineMelnyk')) { $passes++ }
    else { $failures.Add('CASE 2 did not catch a missing side (Melnyk): ' + ($miss.Problems -join ' | ')) }

    # CASE 3: duplicate team -> must FAIL
    $dupScb = Join-Path $temp 'dup.scb'
    New-TestScb -Path $dupScb -Owners @('SkirmishUkraine', 'SkirmishUkraineZelenskyy', 'SkirmishUkraineHrom', 'SkirmishUkraineMelnyk') -DuplicateFirst
    $dup = Invoke-TeamAudit -ScbPath $dupScb -MapsPath $mapDir -TemplatePath $templatePath
    if (($dup.Problems -join ' ') -match 'duplicate team dict') { $passes++ }
    else { $failures.Add('CASE 3 did not catch a duplicate team dict') }

    # CASE 4: map references a team the scb lacks -> must FAIL
    $lonelyDir = Join-Path $temp 'MapsExtra'
    New-Item -ItemType Directory -Path $lonelyDir -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $lonelyDir 'Extra.map'), 'teams: teamSkirmishUkraineBudka')
    $extra = Invoke-TeamAudit -ScbPath $goodScb -MapsPath $lonelyDir -TemplatePath $templatePath
    if (($extra.Problems -join ' ') -match 'teamSkirmishUkraineBudka') { $passes++ }
    else { $failures.Add('CASE 4 did not catch a map referencing an unknown team') }

    # CASE 5: truncated payload -> parser must complain, not silently truncate
    $truncScb = Join-Path $temp 'trunc.scb'
    $goodBytes = [System.IO.File]::ReadAllBytes($goodScb)
    $cut = New-Object byte[] ($goodBytes.Length - 3)
    [Array]::Copy($goodBytes, $cut, $cut.Length)
    [System.IO.File]::WriteAllBytes($truncScb, $cut)
    $trunc = Invoke-TeamAudit -ScbPath $truncScb -MapsPath $mapDir -TemplatePath $templatePath
    if ($trunc.Problems.Count -gt 0) { $passes++ }
    else { $failures.Add('CASE 5 did not notice a truncated payload') }
  }
  finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
  }

  '   self-test cases passed: ' + $passes + ' / 5'
  foreach ($line in $failures) { '   SELFTEST FAIL: ' + $line }
  if ($failures.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  if ($passes -lt 5)          { 'RESULT: FAIL - self-test incomplete'; exit 1 }
  'RESULT: PASS - self-test: all 5 rules fire and healthy input passes'
  exit 0
}

if ($SelfTest) { Invoke-SelfTest }

$audit = Invoke-TeamAudit -ScbPath $Scb -MapsPath $MapDir -TemplatePath $TemplateFile
'   team dicts in .scb      : ' + $audit.TeamCount
'   payload exact fit       : ' + $(if ($audit.ExactFit) { 'yes' } else { 'NO' })
'   Ukraine sides required  : ' + $audit.Owners.Count
foreach ($owner in $audit.Owners) { '      ' + $owner }
'   team names in maps      : ' + $audit.MapTeams.Count
foreach ($teamName in ($audit.MapTeams | Sort-Object)) { '      ' + $teamName }

if ($audit.Problems.Count -eq 0) {
  'RESULT: PASS - every Ukraine side has a skirmish team dict and every map team resolves'
  exit 0
}
''
'   PROBLEMS:'
foreach ($problem in $audit.Problems) { '      ' + $problem }
'RESULT: FAIL - ' + $audit.Problems.Count + ' instant-win risk(s)'
exit 1
