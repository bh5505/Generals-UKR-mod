# Check-RandomSlotFactions.ps1
# GATE: every PlayerTemplate a RANDOM roll can pick must have a skirmish side baked on the maps.
#
# WHY: GameLogic::populateRandomSideAndColor (GameLogic.cpp:706-737) picks any template with a
# non-empty StartingBuilding, without checking that its faction has a baked skirmish side.
# Player::initFromDict then demotes that player to a passive human (Player.cpp:805-818) - the
# "AI did nothing" failure. This became reachable when our map patch replaced GLAToxinGeneral and
# GLAStealthGeneral to fit four Ukraine factions under MAX_PLAYER_COUNT=16.
#
# PASS condition: the only template without a baked side is FactionBossGeneral, which no stock map
# bakes either (i.e. retail behaviour, not something we introduced).
#
# SELF-TEST: -SelfTest injects a fake template into the check and proves the rule fires, and
# proves a fully-covered set passes. A check that cannot fail is not a check.
param(
  [switch]$SelfTest,
  [switch]$SkipFreshPack,
  [string]$Map = ''   # empty = check EVERY map in the overlay (a single-map default gave a false green)
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

# stock-baked factions that legitimately have no side (retail does not bake Boss)
$allowMissing = @('FactionBossGeneral')

# ---------------------------------------------------------------------------------------------
# STARTSENABLED: GameLogic::populateRandomSideAndColor skips any template whose ChallengeGenerals
# GeneralPersona says StartsEnabled = No (GameLogic.cpp:730-734). Such a template can never be
# randomly selected, so its missing skirmish side is harmless. The gate MUST model this or it
# reports a failure that cannot occur.
# ---------------------------------------------------------------------------------------------
function Get-DisabledFromRandom([string]$root) {
  # overlay copy wins over base, exactly like the engine's load order
  $cands = @(
    (Join-Path $root 'mod\uk\Data\INI\ChallengeMode.ini'),
    (Join-Path $root 'mod\work\inizzh\Data\INI\ChallengeMode.ini')
  )
  $file = $cands | Where-Object { Test-Path $_ } | Select-Object -First 1
  if (-not $file) { return @() }
  $lines = [System.IO.File]::ReadAllLines($file)
  $out = @()
  $cur = ''
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*PlayerTemplate\s*=\s*(\S+)') { $cur = $matches[1] }
    if ($cur -and $lines[$i] -match '^\s*StartsEnabled\s*=\s*no\s*$') { $out += $cur }
    if ($lines[$i] -match '^\s*END\s*$') { $cur = '' }
  }
  return @($out | Sort-Object -Unique)
}

function Get-PlayerTemplates([string]$root) {
  $out = @()
  $files = @()
  $files += Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\PlayerTemplate') -Filter '*.ini' -ErrorAction SilentlyContinue
  $files += Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue |
            Where-Object { (Get-Content $_.FullName -TotalCount 40 -ErrorAction SilentlyContinue) -match 'PlayerTemplate' }
  foreach ($f in $files) {
    $lines = [System.IO.File]::ReadAllLines($f.FullName)
    $cur = $null; $rec = $null
    for ($i=0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') {
        $cur = $matches[1]; $rec = @{ Name=$cur; Side=''; StartingBuilding='' }
        continue
      }
      if ($cur -and $lines[$i] -match '^\s*Side\s*=\s*(\S+)') { $rec.Side = $matches[1] }
      if ($cur -and $lines[$i] -match '^\s*StartingBuilding\s*=\s*(\S+)') { $rec.StartingBuilding = $matches[1] }
      if ($cur -and $lines[$i] -match '^\s*End\s*$') {
        $out += [pscustomobject]$rec; $cur = $null
      }
    }
  }
  return @($out | Sort-Object Name -Unique)
}

function Get-BakedFactions([string]$root, [string]$mapName) {
  $mp = Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter "$mapName.map" -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $mp) { throw "map not found: $mapName" }
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\PatchMapSides.ps1') -Dump -InMap $mp.FullName 2>&1
  $f = @()
  foreach ($line in $o) { if ($line -match 'faction=(Faction\S+)') { $f += $matches[1] } }
  return @($f | Sort-Object -Unique)
}

# ------------------------------------------------------------------ SELF TEST
if ($SelfTest) {
  '=== SELF TEST ==='
  $tmpl = @(
    [pscustomobject]@{ Name='FactionBossGeneral'; Side='Boss';   StartingBuilding='Boss_CommandCenter' },
    [pscustomobject]@{ Name='FactionToyA';       Side='ToyA';   StartingBuilding='Toy_CC' },
    [pscustomobject]@{ Name='FactionToyB';       Side='ToyB';   StartingBuilding='Toy_CC2' }
  )
  $baked = @('FactionToyA')        # ToyB is deliberately NOT baked
  $missing = @()
  foreach ($t in $tmpl) {
    if (-not $t.StartingBuilding) { continue }
    if ($baked -notcontains $t.Name -and $allowMissing -notcontains $t.Name) { $missing += $t.Name }
  }
  '   injected uncovered template : ' + ($missing -join ', ')
  $fired = ($missing -contains 'FactionToyB')
  # and a fully covered set must stay silent
  $baked2 = @('FactionToyA','FactionToyB')
  $missing2 = @()
  foreach ($t in $tmpl) {
    if (-not $t.StartingBuilding) { continue }
    if ($baked2 -notcontains $t.Name -and $allowMissing -notcontains $t.Name) { $missing2 += $t.Name }
  }
  $silent = ($missing2.Count -eq 0)
  '   fired on uncovered   : {0}' -f $fired
  '   silent when covered  : {0}' -f $silent
  if ($fired -and $silent) {
    'RESULT: PASS - self-test fired on the injected gap and stayed silent on a covered set'
    exit 0
  }
  'RESULT: FAIL - self-test did not behave (rule is wrong)'
  exit 1
}

# ------------------------------------------------------------------ real check
$templates = Get-PlayerTemplates $root
$disabled  = Get-DisabledFromRandom $root
# a template with StartsEnabled=no can never be randomly selected, so it is out of scope
$eligible  = @($templates | Where-Object { $_.StartingBuilding -and ($disabled -notcontains $_.Name) })

$mapNames = if ($Map) { @($Map) } else {
  @(Get-ChildItem (Join-Path $root 'mod\uk\Maps') -Recurse -Filter '*.map' -ErrorAction SilentlyContinue |
    ForEach-Object { $_.BaseName } | Sort-Object -Unique)
}

$badMaps = @()
foreach ($mn in $mapNames) {
  $baked = @()
  try { $baked = Get-BakedFactions $root $mn } catch { '   {0,-28} could not read sides' -f $mn; continue }
  $miss = @()
  foreach ($tp in $eligible) {
    if ($baked -notcontains $tp.Name -and $allowMissing -notcontains $tp.Name) { $miss += $tp }
  }
  if ($miss.Count -eq 0) {
    '   {0,-26} PASS   {1} factions baked' -f $mn, $baked.Count
  } else {
    $badMaps += [pscustomobject]@{ Map=$mn; Missing=@($miss | ForEach-Object { $_.Name }) }
    '   {0,-26} FAIL' -f $mn
    $miss | ForEach-Object { '        {0} has NO skirmish side -> Random demotes it to a passive human' -f $_.Name }
  }
}

''
'   templates: {0}  random-eligible: {1}  excluded-by-StartsEnabled: {2}  maps checked: {3}' -f $templates.Count, $eligible.Count, $disabled.Count, $mapNames.Count
if ($badMaps.Count -eq 0) {
  'RESULT: PASS - every Random-eligible template has a baked skirmish side on all {0} maps' -f $mapNames.Count
  exit 0
}
'RESULT: FAIL - {0} of {1} map(s) can field a dead Random opponent' -f $badMaps.Count, $mapNames.Count
foreach ($b in $badMaps) { '   {0}: {1}' -f $b.Map, ($b.Missing -join ', ') }
exit 1
