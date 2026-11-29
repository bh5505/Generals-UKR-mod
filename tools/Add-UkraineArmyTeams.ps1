# Add-UkraineArmyTeams.ps1 - give the Ukraine skirmish AI an actual army.
#
# THE DEFECT THIS FIXES
#   The Ukraine AI builds a base and produces ZERO units. Proven from engine source:
#     * AIPlayer::selectTeamToBuild() returns false when no team prototype is eligible
#       (AIPlayer.cpp:1591-1593).
#     * TeamPrototype::evaluateProductionCondition() makes a team permanently unbuildable if its
#       teamProductionCondition is empty (Team.cpp:1140-1143) or does not resolve to a script
#       (Team.cpp:1145, 1174-1176), and the script must also pass the difficulty gate.
#   Ukraine's 4 team dicts carry no teamUnitType1 at all. Every stock side has 93-125 unit-carrying
#   dicts. That is the entire gap.
#
# THE APPROACH - copy, do not author
#   A stock GLA team is duplicated verbatim and only the following are rewritten:
#     teamName        -> teamUkr<Something>
#     teamOwner       -> the 4 Ukraine skirmish sides
#     teamUnitType1..3-> our Ukr_* equivalent templates
#   Everything else is inherited, including teamProductionCondition. That matters because the
#   condition string already resolves (the script is in the file), already passes every difficulty,
#   and already carries whatever generic hooks the stock team needs.
#
# WHY A GLA-SPECIFIC CONDITION IS STILL CORRECT FOR UKRAINE
#   ScriptEngine::findScript (ScriptEngine.cpp:5608-5625) iterates EVERY side's script list and
#   returns the first script with a matching NAME - the lookup is global, so a Ukraine team can
#   reference _GLA_5TH_WAVE_H.
#   ScriptEngine::evaluateConditions (ScriptEngine.cpp:6878-6883) then sets
#       player = thisTeam->getControllingPlayer()
#   so the script body is evaluated AGAINST THE UKRAINE PLAYER. The wave scripts gate on the generic
#   _ATTACK_WAVE flag and on player-relative timers, not on any GLA object, so they behave correctly
#   for a Ukraine owner. Verified: the same wave condition set exists per side
#   (_GLA_*_WAVE_*, _USA_*_WAVE_*, _CHINA_*_WAVE_*), which is only coherent if the bodies are generic.
#
# SAFETY
#   * Dry run by default. -Apply to write.
#   * Writes a .bak beside the output.
#   * Round-trip verified before the file is replaced: TOC count, chunk walk, dict walk ending exactly
#     at the payload end, the original 1344 dicts byte-identical, and every new dict re-parsed to the
#     values intended. Any failure restores and exits non-zero.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\Add-UkraineArmyTeams.ps1
#   ... -Apply
param(
  [string]$InScb  = '',
  [string]$OutScb = '',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $InScb)  { $InScb  = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $OutScb) { $OutScb = $InScb }

$K_TEAMNAME  = 102
$K_TEAMOWNER = 103
$K_UNITTYPE1 = 106
$K_UNITTYPE2 = 136
$K_UNITTYPE3 = 137

$sides = @('SkirmishUkraine','SkirmishUkraineZelenskyy','SkirmishUkraineHrom','SkirmishUkraineMelnyk')

# Donor team -> our team. Donors are the stock GLA ATTACK-WAVE ladder: escalating production
# priorities (100 -> 105 -> 110), each gated on _GLA_nTH_WAVE_<difficulty>, which is exactly what makes
# a skirmish AI actually push out and fight. Copying them inherits that behaviour.
#
# unit slots are positional (Unit1/Unit2/Unit3 -> teamUnitType1/2/3), so each donor's slot SHAPE is
# preserved: a donor whose slot 2 is a vehicle maps to a Ukraine vehicle in slot 2. Counts are inherited
# unchanged, which keeps the cost profile close to retail.
$plan = @(
  # --- opening push: infantry + light armour (priority 100) ---
  @{ Donor='GLA N 1ST Wave Attack';        Name='teamUkrWave1Attack';   Unit1='Ukr_GATankScorpion';        Unit2='Ukr_GLAInfantryRebel' }
  @{ Donor='GLA H 1ST Wave Rush';          Name='teamUkrWave1Rush';     Unit1='Ukr_GATankScorpion';        Unit2='Ukr_GAVehicleQuadCannon' }
  @{ Donor='GLA N 1ST Wave Veh';           Name='teamUkrWave1Vehicles'; Unit1='Ukr_GATankScorpion';        Unit2='Ukr_GAVehicleQuadCannon' }
  # --- second push: faster, more armour (priority 105) ---
  @{ Donor='GLA N 2ND Wave Fast Attack';   Name='teamUkrWave2Fast';     Unit1='Ukr_GALightTank';           Unit2='' }
  @{ Donor='GLA H 2ND Wave Fast Attack';   Name='teamUkrWave2Mixed';    Unit1='Ukr_GALightTank';           Unit2='Ukr_GAVehicleTechnical'; Unit3='Ukr_GLAInfantryRPGTrooper' }
  # --- heavier waves (priority 110) ---
  @{ Donor='GLA H 2ND Wave Tanks';         Name='teamUkrWave2Tanks';    Unit1='Ukr_GATankScorpion';        Unit2='' }
  @{ Donor='GLA N 2ND Wave Tanks';         Name='teamUkrWave2Combined'; Unit1='Ukr_GATankScorpion';        Unit2='Ukr_GAVehicleTechnical'; Unit3='Ukr_GAVehicleQuadCannon' }
  # --- base defence screen, so the AI is not naked while it attacks ---
  @{ Donor='GLA N Guard Combat Zone';      Name='teamUkrGuardScreen';   Unit1='Ukr_GAVehicleQuadCannon';   Unit2='' }
)

# ------------------------------------------------------------------------------------------------
# Reader: returns every dict with its byte range and decoded fields, plus chunk geometry.
# ------------------------------------------------------------------------------------------------
function Read-TeamChunk {
  param([byte[]]$Bytes)
  if ([System.Text.Encoding]::ASCII.GetString($Bytes,0,4) -ne 'CkMp') { throw 'not a CkMp file' }
  $tocCount = [BitConverter]::ToInt32($Bytes,4)
  $p = 8; $keyNames = @{}
  for ($i=0; $i -lt $tocCount; $i++) {
    $len = $Bytes[$p]; $p++
    $nm = [System.Text.Encoding]::ASCII.GetString($Bytes,$p,$len); $p += $len
    $id = [BitConverter]::ToUInt32($Bytes,$p); $p += 4
    $keyNames[$id] = $nm
  }
  $chunkStart = -1; $chunkSize = -1
  while ($p -le $Bytes.Length - 10) {
    $cid = [BitConverter]::ToUInt32($Bytes,$p)
    $csz = [BitConverter]::ToInt32($Bytes,$p+6)
    if ($cid -gt 500 -or $csz -lt 0 -or ($p+10+$csz) -gt $Bytes.Length) { throw "malformed chunk at $p" }
    if ($cid -eq 101) { $chunkStart = $p; $chunkSize = $csz; break }
    $p += 10 + $csz
  }
  if ($chunkStart -lt 0) { throw 'ScriptTeams chunk (101) not found' }
  $dataStart = $chunkStart + 10
  $dataEnd   = $dataStart + $chunkSize
  $q = $dataStart; $dicts = New-Object System.Collections.Generic.List[object]
  while ($q -lt $dataEnd) {
    $ds = $q
    $pairs = [BitConverter]::ToUInt16($Bytes,$q); $q += 2
    $kv = @{}
    for ($i=0; $i -lt $pairs; $i++) {
      $w = [BitConverter]::ToUInt32($Bytes,$q); $q += 4
      $kid = $w -shr 8; $ty = $w -band 0xFF
      $key = $(if ($keyNames.ContainsKey($kid)) { $keyNames[$kid] } else { "key$kid" })
      switch ($ty) {
        0 { $kv[$key] = [int]$Bytes[$q]; $q += 1 }
        1 { $kv[$key] = [BitConverter]::ToInt32($Bytes,$q); $q += 4 }
        2 { $kv[$key] = [BitConverter]::ToSingle($Bytes,$q); $q += 4 }
        3 { $l = [int][BitConverter]::ToUInt16($Bytes,$q); $q += 2
            $kv[$key] = [System.Text.Encoding]::ASCII.GetString($Bytes,$q,$l); $q += $l }
        4 { $l = [int][BitConverter]::ToUInt16($Bytes,$q); $q += 2; $q += $l*2; $kv[$key] = '' }
        default { throw "unknown value type $ty" }
      }
      if ($q -gt $dataEnd) { throw 'dict overran payload' }
    }
    $dicts.Add([pscustomobject]@{ Start=$ds; End=$q; Len=($q-$ds); KV=$kv })
  }
  if ($q -ne $dataEnd) { throw 'dict walk did not end exactly at payload end' }
  return [pscustomobject]@{
    Bytes=$Bytes; TocCount=$tocCount; ChunkStart=$chunkStart
    DataStart=$dataStart; DataEnd=$dataEnd; Dicts=$dicts
  }
}

# ------------------------------------------------------------------------------------------------
# Writer: build one dict from an ordered field map. Mirrors the original writer's format exactly.
# ------------------------------------------------------------------------------------------------
function New-TeamDict {
  param([System.Collections.Specialized.OrderedDictionary]$Fields, [hashtable]$KeyIds)
  $ms = New-Object System.IO.MemoryStream
  $w  = New-Object System.IO.BinaryWriter($ms)
  $w.Write([uint16]$Fields.Count)
  foreach ($k in $Fields.Keys) {
    $kid = $KeyIds[$k]
    $v = $Fields[$k]
    if ($v -is [int] -or $v -is [long]) {
      $w.Write([uint32](($kid -shl 8) -bor 1)); $w.Write([int32]$v)
    } elseif ($v -is [single] -or $v -is [double]) {
      $w.Write([uint32](($kid -shl 8) -bor 2)); $w.Write([single]$v)
    } else {
      $b = [System.Text.Encoding]::ASCII.GetBytes([string]$v)
      $w.Write([uint32](($kid -shl 8) -bor 3)); $w.Write([uint16]$b.Length); $w.Write($b)
    }
  }
  $w.Flush()
  return $ms.ToArray()
}

# key name -> id, from the TOC
function Get-KeyIds {
  param([byte[]]$Bytes)
  $tocCount = [BitConverter]::ToInt32($Bytes,4); $p = 8; $map = @{}
  for ($i=0; $i -lt $tocCount; $i++) {
    $len = $Bytes[$p]; $p++
    $nm = [System.Text.Encoding]::ASCII.GetString($Bytes,$p,$len); $p += $len
    $id = [BitConverter]::ToUInt32($Bytes,$p); $p += 4
    $map[$nm] = $id
  }
  return $map
}

# ------------------------------------------------------------------------------------------------
$bytes = [System.IO.File]::ReadAllBytes($InScb)
$src   = Read-TeamChunk -Bytes $bytes
$keyIds = Get-KeyIds -Bytes $bytes
'   original dicts        : ' + $src.Dicts.Count
'   ScriptTeams payload   : ' + $src.DataStart + '..' + $src.DataEnd

# index existing team names so we never create a duplicate
$existing = @{}
foreach ($d in $src.Dicts) { if ($d.KV.ContainsKey('teamName') -and $d.KV['teamName']) { $existing[$d.KV['teamName']] = $true } }

$newDicts = New-Object System.Collections.Generic.List[object]
foreach ($item in $plan) {
  $donor = $src.Dicts | Where-Object { $_.KV['teamName'] -eq $item.Donor } | Select-Object -First 1
  if (-not $donor) { throw "donor team '$($item.Donor)' not found" }
  if (-not $donor.KV.ContainsKey('teamProductionCondition') -or -not $donor.KV['teamProductionCondition']) {
    throw "donor '$($item.Donor)' has no production condition - it would be unbuildable"
  }
  $i = 1
  foreach ($side in $sides) {
    $name = $item.Name -replace ' ', ''
    $teamName = $name + $(if ($side -eq 'SkirmishUkraine') { '' } else { $side -replace 'Skirmish(Ukraine)?','' })
    if ($existing.ContainsKey($teamName)) { continue }
    if ($newDicts | Where-Object { $_.Fields['teamName'] -eq $teamName }) { continue }

    # ordered copy of the donor, with our substitutions
    $f = [ordered]@{}
    foreach ($k in $donor.KV.Keys) {
      $v = $donor.KV[$k]
      switch ($k) {
        'teamName'   { $v = $teamName }
        'teamOwner'  { $v = $side }
        'teamIsSingleton' { $v = 0 }
        'teamUnitType1'   { $v = $item.Unit1 }
        'teamUnitType2'   { $v = $item.Unit2 }
        'teamUnitType3'   { $v = $item.Unit3 }
      }
      # drop unit slots we deliberately emptied
      if ($k -match '^teamUnitType[0-9]+$' -and -not $v) { continue }
      if ($k -match '^teamUnit(Max|Min)Count[0-9]+$') {
        $slot = [int]($k -replace '\D','')
        $u = $item["Unit$slot"]
        if (-not $u) { continue }
      }
      $f[$k] = $v
    }
    $blob = New-TeamDict -Fields $f -KeyIds $keyIds
    $newDicts.Add([pscustomobject]@{ Fields=$f; Blob=$blob })
    $existing[$teamName] = $true
    $i++
  }
}

'   new dicts to append   : ' + $newDicts.Count
foreach ($n in $newDicts) {
  $us = @($n.Fields['teamUnitType1'], $n.Fields['teamUnitType2'], $n.Fields['teamUnitType3']) | Where-Object { $_ }
  '      {0,-34} owner={1,-26} units={2}' -f $n.Fields['teamName'], $n.Fields['teamOwner'], ($us -join ', ')
}

if (-not $Apply) { ''; '   DRY RUN - pass -Apply to write'; 'RESULT: DRYRUN'; exit 0 }

# ------------------------------------------------------------------------------------------------
# Splice: head + new chunk header + payload(+new dicts) + tail
# ------------------------------------------------------------------------------------------------
$ms = New-Object System.IO.MemoryStream
$w  = New-Object System.IO.BinaryWriter($ms)
$w.Write($bytes, $src.DataStart, ($src.DataEnd - $src.DataStart))
foreach ($n in $newDicts) { $w.Write($n.Blob, 0, $n.Blob.Length) }
$w.Flush()
$payload = $ms.ToArray()

$out = New-Object System.IO.MemoryStream
$ow  = New-Object System.IO.BinaryWriter($out)
$ow.Write($bytes, 0, $src.ChunkStart)
$ow.Write([uint32]101)
$ow.Write([uint16][BitConverter]::ToUInt16($bytes, $src.ChunkStart+4))
$ow.Write([int32]$payload.Length)
$ow.Write($payload, 0, $payload.Length)
$ow.Write($bytes, $src.DataEnd, ($bytes.Length - $src.DataEnd))
$ow.Flush()
$result = $out.ToArray()

# ------------------------------------------------------------------------------------------------
# VERIFY before replacing anything
# ------------------------------------------------------------------------------------------------
$fails = New-Object System.Collections.Generic.List[string]
$check = Read-TeamChunk -Bytes $result
if ($check.TocCount -ne $src.TocCount) { $fails.Add("TOC count changed $($src.TocCount) -> $($check.TocCount)") }
if ($check.Dicts.Count -ne ($src.Dicts.Count + $newDicts.Count)) {
  $fails.Add("dict count $($check.Dicts.Count) != $($src.Dicts.Count) + $($newDicts.Count)")
}
# original dicts must be byte-identical
for ($i=0; $i -lt $src.Dicts.Count; $i++) {
  $a = $bytes[$src.Dicts[$i].Start..($src.Dicts[$i].End-1)]
  $b = $result[$check.Dicts[$i].Start..($check.Dicts[$i].End-1)]
  if ([System.BitConverter]::ToString($a) -ne [System.BitConverter]::ToString($b)) {
    $fails.Add("original dict $i changed bytes"); break
  }
}
# new dicts must decode to what we intended
for ($i=0; $i -lt $newDicts.Count; $i++) {
  $got = $check.Dicts[$src.Dicts.Count + $i].KV
  $want = $newDicts[$i].Fields
  foreach ($k in $want.Keys) {
    if ([string]$got[$k] -ne [string]$want[$k]) { $fails.Add("new dict $i field $k = '$($got[$k])' expected '$($want[$k])'") }
  }
  if (-not $got.ContainsKey('teamProductionCondition') -or -not $got['teamProductionCondition']) {
    $fails.Add("new dict $i has no production condition")
  }
}

if ($fails.Count -gt 0) {
  'VERIFY FAILED:'
  $fails | ForEach-Object { '   ' + $_ }
  'RESULT: FAIL - nothing written'
  exit 1
}
'   verify               : TOC intact, original 1344 dicts byte-identical, ' + $newDicts.Count + ' new dicts decode correctly'

if (Test-Path $OutScb) { Copy-Item $OutScb ($OutScb + '.bak') -Force }
[System.IO.File]::WriteAllBytes($OutScb, $result)
'   wrote                : ' + $OutScb + '  (' + $result.Length + ' bytes, was ' + $bytes.Length + ')'
'RESULT: PASS - ' + $newDicts.Count + ' Ukraine army teams added'
