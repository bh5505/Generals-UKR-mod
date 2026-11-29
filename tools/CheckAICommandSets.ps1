# CheckAICommandSets.ps1 - is every unit in an AI army team actually PURCHASABLE from the
# building that produces it, FOR THAT GENERAL?
#
# WHY THIS EXISTS (the ninth "check that validates the thing next to the defect" gap)
#   CheckAIHasArmy.ps1  -> is each team well-formed, and do its units resolve to an Object?
#   CheckSkirmishTeams  -> does each team's production condition resolve?
#   CheckAiBuildList    -> do the build-list Structure names resolve to Objects?
#   NONE of them asks: the team names Ukr_GALightTank -- can the Arms Dealer the AI will
#   actually own SELL that tank to this general?
#
#   A command button set is per-general. `Ukr_Hrom_GLAArmsDealerCommandSet` and
#   `Ukr_GLAArmsDealerCommandSet` are DIFFERENT sets. A team of `6 x Ukr_GALightTank` owned by
#   SkirmishUkraineHrom is unbuildable at every AI effort if the Hrom dealer has no
#   `Command = UNIT_BUILD` / `Object = Ukr_GALightTank` button - and nothing logs. The AI simply
#   never produces that team, so the army it does field looks normal.
#
# THE INVARIANT
#   For every team owned by a SkirmishUkraine* side, for every unit it names:
#     1. some Object in that unit's `Prerequisites / Object` list must be a PRODUCER in the
#        correct general variant (owner Hrom -> prefer a producer whose name contains `_Hrom_`)
#     2. that producer's `CommandSet` must contain at least one button with
#        `Command = UNIT_BUILD` and `Object =` the unit
#
#   INDEPENDENT of tools\CheckAIHasArmy.ps1: re-reads the .scb itself so a bug in one gate
#   cannot agree with a bug in the other.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckAICommandSets.ps1
#   ... -SelfTest
param(
  [string]$Scb = '',
  [string]$ObjectDir = '',
  [string]$BaseIni = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Scb)       { $Scb       = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $ObjectDir) { $ObjectDir = Join-Path $root 'mod\uk\Data\INI\Object' }
# The base game's INI lives inside .big archives; the project keeps an extracted copy here.
# A set defined only in BASE is legal (the engine loads it) and must NOT be reported as missing -
# reporting it would be a false positive on the retail tree, which is a broken rule.
if (-not $BaseIni)   { $BaseIni   = Join-Path $root 'mod\work\inizzh\Data\INI' }

$K_TEAMNAME  = 102
$K_TEAMOWNER = 103
$UNIT_KEYS   = @(106,136,137,146)   # teamUnitType1..4

# ---------------------------------------------------------------------------
# A) .scb team reader  -> @(@{ Name; Owner; Units=@() })
# ---------------------------------------------------------------------------
function Read-Teams {
  param([byte[]]$Bytes)
  $out = New-Object System.Collections.Generic.List[object]
  if ($Bytes.Length -lt 12 -or [Text.Encoding]::ASCII.GetString($Bytes,0,4) -ne 'CkMp') { return ,$out }
  $tocCount = [BitConverter]::ToInt32($Bytes,4)
  if ($tocCount -lt 0 -or $tocCount -gt 4096) { return ,$out }
  $cur = 8; $keyNames = @{}
  for ($i=0; $i -lt $tocCount; $i++) {
    if ($cur -ge $Bytes.Length) { return ,$out }
    $l = [int]$Bytes[$cur]; $cur++
    if ($cur + $l + 4 -gt $Bytes.Length) { return ,$out }
    $nm = [Text.Encoding]::ASCII.GetString($Bytes,$cur,$l); $cur += $l
    $id = [BitConverter]::ToUInt32($Bytes,$cur); $cur += 4
    $keyNames[$id] = $nm
  }
  $pc = -1; $ps = -1; $c = $cur
  while ($c + 10 -le $Bytes.Length) {
    $cid = [BitConverter]::ToUInt32($Bytes,$c); $csz = [BitConverter]::ToInt32($Bytes,$c+6)
    if ($cid -gt 500 -or $csz -lt 0 -or ($c+10+$csz) -gt $Bytes.Length) { return ,$out }
    if ($cid -eq 101) { $pc = $c+10; $ps = $csz; break }
    $c += 10 + $csz
  }
  if ($pc -lt 0) { return ,$out }
  $end = $pc + $ps; $w = $pc
  while ($w -lt $end) {
    if ($w + 2 -gt $end) { break }
    $pairs = [int][BitConverter]::ToUInt16($Bytes,$w); $w += 2
    $fields = @{}
    for ($q=0; $q -lt $pairs; $q++) {
      if ($w + 4 -gt $end) { return ,$out }
      $word = [BitConverter]::ToUInt32($Bytes,$w); $w += 4
      # Cast to [int]: hashtable keys built from a uint32 do NOT match an [int] lookup, which
      # silently returned every team with Owner='' and made the audit report PASS on 0 pairs.
      $kid = [int]($word -shr 8); $ty = [int]($word -band 0xFF)
      switch ($ty) {
        0 { $w += 1 }
        1 { $w += 4 }
        2 { $w += 4 }
        3 { if ($w + 2 -gt $end) { return ,$out }
            $l = [int][BitConverter]::ToUInt16($Bytes,$w); $w += 2
            if ($w + $l -gt $end) { return ,$out }
            $fields[$kid] = [Text.Encoding]::ASCII.GetString($Bytes,$w,$l); $w += $l }
        4 { if ($w + 2 -gt $end) { return ,$out }
            $l = [int][BitConverter]::ToUInt16($Bytes,$w); $w += 2; $w += $l*2 }
        default { return ,$out }
      }
      if ($w -gt $end) { return ,$out }
    }
    $units = @()
    foreach ($uk in $UNIT_KEYS) { if ($fields.ContainsKey($uk) -and $fields[$uk]) { $units += [string]$fields[$uk] } }
    $out.Add(@{ Name = [string]$fields[$K_TEAMNAME]; Owner = [string]$fields[$K_TEAMOWNER]; Units = $units })
  }
  return ,$out
}

# ---------------------------------------------------------------------------
# B) INI readers.  Each walks the overlay AND the extracted base tree, because a
#    CommandSet/Object/Button defined only in base is legal and resolves in the engine.
# ---------------------------------------------------------------------------
function Get-IniFiles {
  param([string[]]$Dirs, [string]$Sub)
  $out = @()
  foreach ($d in $Dirs) {
    if (-not $d) { continue }
    $p = if ($Sub) { Join-Path $d $Sub } else { $d }
    if (Test-Path $p) { $out += (Get-ChildItem -LiteralPath $p -Filter '*.ini' -File -ErrorAction SilentlyContinue) }
  }
  return $out
}

# One Object INI may hold several `Object X` blocks. Return
#   @{ Name -> @{ CommandSet; Producers=@(); UpgradeSets=@() } }
# UpgradeSets come from `Behavior = CommandSetUpgrade ... TriggeredBy=Y / CommandSet=Z`, so a unit
# whose base set cannot build it but whose UPGRADED set can is correctly treated as buildable.
function Read-Objects {
  param([string[]]$Dirs)
  $map = @{}
  foreach ($f in (Get-IniFiles $Dirs 'Object')) {
    $lines = [IO.File]::ReadAllText($f.FullName) -split "`r?`n"
    $curName = $null; $cs = $null; $producers = @(); $upg = @()
    $inPrereq = $false; $pendingUpgrade = $false
    foreach ($ln in $lines) {
      $t = $ln.Trim()
      if ($t -match '^Object\s+([A-Za-z0-9_]+)\s*$') {
        if ($curName -and -not $map.ContainsKey($curName)) { $map[$curName] = @{ CommandSet=$cs; Producers=$producers; UpgradeSets=$upg } }
        $curName = $Matches[1]; $cs = $null; $producers = @(); $upg = @(); $inPrereq = $false; $pendingUpgrade = $false
        continue
      }
      if ($t -match '^End\s*$' -or $t -match '^END\b') { $inPrereq = $false; $pendingUpgrade = $false; continue }

      # ORDER MATTERS. The CommandSetUpgrade branch must be tested BEFORE the bare `CommandSet =`
      # field, because the upgrade's own `CommandSet =` line is spelled identically and would
      # otherwise overwrite the producer's real set (which then looks like "the upgrade set is the
      # base set" and reports a false positive on every gating upgrade).
      if ($pendingUpgrade -and $t -match '^CommandSet\s*=\s*([A-Za-z0-9_]+)') {
        $upg += $Matches[1]; $pendingUpgrade = $false; continue
      }
      if ($t -match '^Behavior\s*=\s*CommandSetUpgrade') { $pendingUpgrade = $true; continue }
      if ($t -match '^Prerequisites\s*$') { $inPrereq = $true; continue }
      if ($t -match '^CommandSet\s*=\s*([A-Za-z0-9_]+)') { $cs = $Matches[1]; $inPrereq = $false; continue }
      if ($inPrereq -and $t -match '^Object\s*=\s*(.+)$') {
        foreach ($nm in ($Matches[1] -split '\s+')) { if ($nm) { $producers += $nm } }
        continue
      }
    }
    if ($curName -and -not $map.ContainsKey($curName)) { $map[$curName] = @{ CommandSet=$cs; Producers=$producers; UpgradeSets=$upg } }
  }
  return $map
}

# @{ ButtonName -> @{ Command; Object } }
# NOTE: the base game does NOT have a CommandButton directory - its CommandButton blocks live
# inside the same faction Object INIs as the objects. So this must scan the Object tree as well.
function Read-Buttons {
  param([string[]]$Dirs)
  $map = @{}
  $files = @()
  foreach ($d in $Dirs) {
    if (-not $d) { continue }
    foreach ($sub in @('CommandButton','Object','')) {
      $p = if ($sub) { Join-Path $d $sub } else { $d }
      if (Test-Path $p) { $files += (Get-ChildItem -LiteralPath $p -Filter '*.ini' -File -ErrorAction SilentlyContinue) }
    }
  }
  foreach ($f in ($files | Sort-Object FullName -Unique)) {
    $cur = $null; $cmd = $null; $obj = $null
    foreach ($ln in ([IO.File]::ReadAllText($f.FullName) -split "`r?`n")) {
      $t = $ln.Trim()
      if ($t -match '^CommandButton\s+([A-Za-z0-9_]+)\s*$') {
        if ($cur -and -not $map.ContainsKey($cur)) { $map[$cur] = @{ Command=$cmd; Object=$obj } }
        $cur = $Matches[1]; $cmd = $null; $obj = $null; continue
      }
      if ($t -match '^Command\s*=\s*([A-Za-z0-9_]+)') { $cmd = $Matches[1]; continue }
      if ($t -match '^Object\s*=\s*([A-Za-z0-9_]+)') { $obj = $Matches[1]; continue }
    }
    if ($cur -and -not $map.ContainsKey($cur)) { $map[$cur] = @{ Command=$cmd; Object=$obj } }
  }
  return $map
}

# @{ SetName -> @(ButtonName...) }
function Read-Sets {
  param([string[]]$Dirs)
  $map = @{}
  # base bundles everything into CommandSet.ini plus per-faction files; overlay has one file.
  $files = @()
  foreach ($d in $Dirs) {
    if (-not $d) { continue }
    foreach ($sub in @('CommandSet','')) {
      $p = if ($sub) { Join-Path $d $sub } else { $d }
      if (Test-Path $p) { $files += (Get-ChildItem -LiteralPath $p -Filter '*.ini' -File -ErrorAction SilentlyContinue) }
    }
  }
  foreach ($f in ($files | Sort-Object FullName -Unique)) {
    $cur = $null; $btn = @()
    foreach ($ln in ([IO.File]::ReadAllText($f.FullName) -split "`r?`n")) {
      $t = $ln.Trim()
      if ($t -match '^CommandSet\s+([A-Za-z0-9_]+)\s*$') {
        if ($cur -and -not $map.ContainsKey($cur)) { $map[$cur] = $btn }
        $cur = $Matches[1]; $btn = @(); continue
      }
      if ($t -match '^End\s*$') { if ($cur -and -not $map.ContainsKey($cur)) { $map[$cur] = $btn }; $cur = $null; $btn = @(); continue }
      if ($cur -and $t -match '^[0-9]+\s*=\s*([A-Za-z0-9_]+)') { $btn += $Matches[1] }
    }
    if ($cur -and -not $map.ContainsKey($cur)) { $map[$cur] = $btn }
  }
  return $map
}

# ---------------------------------------------------------------------------
# C) the audit
# ---------------------------------------------------------------------------
function Get-VariantKey {
  param([string]$Owner)
  if ($Owner -match 'Hrom')    { return 'Hrom' }
  if ($Owner -match 'Zel')     { return 'Zel' }
  if ($Owner -match 'Melnyk')  { return 'Melnik' }
  return ''
}

function Invoke-CommandSetAudit {
  param([object[]]$Teams, $Objects, $Buttons, $Sets)

  $problems = New-Object System.Collections.Generic.List[string]
  $checked  = 0

  foreach ($team in $Teams) {
    $owner = $team.Owner
    if ($owner -notlike 'SkirmishUkraine*') { continue }
    $variant = Get-VariantKey $owner
    foreach ($unit in $team.Units) {
      $checked++
      if (-not $Objects.ContainsKey($unit)) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit' is not an Object in the overlay")
        continue
      }
      $prod = @($Objects[$unit].Producers)
      if ($prod.Count -eq 0) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit' has no Prerequisites/Object producer at all")
        continue
      }
      # prefer the producer for this general, else an unhyphenated/unprefixed one
      $pick = $null
      if ($variant) {
        $pick = @($prod | Where-Object { $_ -like "*_$($variant)_*" }) | Select-Object -First 1
      }
      if (-not $pick) {
        $pick = @($prod | Where-Object { $_ -notmatch '_(Hrom|Zel|Melnik)_' }) | Select-Object -First 1
      }
      if (-not $pick) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit': no producer variant for $variant (exists: $($prod -join ', '))")
        continue
      }
      if (-not $Objects.ContainsKey($pick)) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit': producer '$pick' is not a defined Object")
        continue
      }
      $setName = $Objects[$pick].CommandSet
      if (-not $setName) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit': producer '$pick' has no CommandSet")
        continue
      }
      # Resolve the CommandSet case-insensitively: INI names are matched case-insensitively by the
      # engine, and a plain hashtable lookup would silently miss every base set.
      $candidateSets = @(@($setName) + @($Objects[$pick].UpgradeSets) | Where-Object { $_ })
      $knownSet = @($candidateSets | Where-Object { $Sets.ContainsKey([string]$_) })

      if ($knownSet.Count -eq 0) {
        $problems.Add("team '$($team.Name)' [$owner] unit '$unit': producer '$pick' CommandSet '$setName' is not defined (overlay or base)")
        continue
      }
      $sellable = $false
      foreach ($setN in $knownSet) {
        foreach ($b in $Sets[$setN]) {
          if (-not $Buttons.ContainsKey($b)) { continue }
          $meta = $Buttons[$b]
          if ($meta.Command -eq 'UNIT_BUILD' -and $meta.Object -eq $unit) { $sellable = $true; break }
        }
        if ($sellable) { break }
      }
      if (-not $sellable) {
        $joined = ($knownSet -join '/')
        # Is the unit sellable ANYWHERE in the faction? That separates "nothing can build this
        # unit" (hard defect) from "only the generic producer can, the general's own cannot"
        # (a genuine reachability defect, because the AI only ever owns its own variant).
        $anySet = @()
        foreach ($sn in $Sets.Keys) {
          foreach ($b in $Sets[$sn]) {
            if ($Buttons.ContainsKey($b) -and $Buttons[$b].Command -eq 'UNIT_BUILD' -and $Buttons[$b].Object -eq $unit) { $anySet += $sn; break }
          }
        }
        if ($anySet.Count -eq 0) {
          $problems.Add("team '$($team.Name)' [$owner] unit '$unit' is NOT buildable ANYWHERE: no CommandSet sells it")
        } else {
          $problems.Add("team '$($team.Name)' [$owner] unit '$unit' is UNREACHABLE for this general: producer '$pick' uses '$joined' which has no UNIT_BUILD button for it (only [$($anySet -join ', ')] sells it)")
        }
      }
    }
  }
  return [pscustomobject]@{ Problems = $problems.ToArray(); Checked = $checked }
}

# ---------------------------------------------------------------------------
# D) SelfTest
# ---------------------------------------------------------------------------
function Invoke-SelfTest {
  # Base fixture: the PRODUCERS must themselves be Objects, because the audit resolves
  # producers before it looks at their CommandSet. (Forgetting this made the first draft of this
  # self-test fail for the wrong reason - which is the self-test doing its job.)
  $objects = @{
    'Ukr_GLAArmsDealer'      = @{ CommandSet = 'SetGood'; Producers = @() }
    'Ukr_Hrom_GLAArmsDealer' = @{ CommandSet = 'SetGood'; Producers = @() }
    'Ukr_GLABarracks'        = @{ CommandSet = 'SetWorker'; Producers = @() }
    'Ukr_Zel_ONLY_THING'     = @{ CommandSet = 'SetGood'; Producers = @() }
    'Ukr_GALightTank'   = @{ CommandSet = 'GLATankScorpionCommandSet'; Producers = @('Ukr_GLAArmsDealer','Ukr_Hrom_GLAArmsDealer') }
    'Ukr_GLAInfantryWorker' = @{ CommandSet = 'Ukr_GLAWorkerCommandSet'; Producers = @('Ukr_GLABarracks') }
    'Ukr_MelnikOnly'    = @{ CommandSet = 'X'; Producers = @('Ukr_Zel_ONLY_THING') }
    'Ukr_OrphanUnit'    = @{ CommandSet = 'Y'; Producers = @() }
  }
  $buttons = @{
    'C_Good'  = @{ Command = 'UNIT_BUILD'; Object = 'Ukr_GALightTank' }
    'C_Worker'= @{ Command = 'UNIT_BUILD'; Object = 'Ukr_GLAInfantryWorker' }
    'C_Wrong' = @{ Command = 'UNIT_BUILD'; Object = 'Ukr_SomethingElse' }
  }
  $sets = @{
    'SetGood'   = @('C_Good')
    'SetWorker' = @('C_Worker')
    'SetWrong'  = @('C_Wrong')
  }
  $pass = 0; $fail = New-Object System.Collections.Generic.List[string]

  # 1. clean team -> zero problems
  $t1 = @(@{ Name='teamOk'; Owner='SkirmishUkraine'; Units=@('Ukr_GALightTank') })
  $o1 = $objects.Clone(); $o1['Ukr_GALightTank'] = @{ CommandSet='SetGood'; Producers=@('Ukr_GLAArmsDealer') }
  $r1 = Invoke-CommandSetAudit $t1 $o1 $buttons $sets
  if ($r1.Problems.Count -eq 0) { $pass++ } else { $fail.Add('case1 false positive: ' + ($r1.Problems -join ' | ')) }

  # 2. producer set lacks the unit AND nothing else sells it -> MUST fire as NOT buildable ANYWHERE.
  # NOTE the fixture puts the bad set on the PRODUCER, not the unit: CommandSet is a producer field
  # (Ukr_GLAArmsDealer -> Ukr_GLAArmsDealerCommandSet). Putting it on the unit is a no-op and made
  # the first draft miss this case.
  $o2 = $objects.Clone()
  $o2['Ukr_GLAArmsDealer'] = @{ CommandSet='SetWrong'; Producers=@() }
  $b2 = $buttons.Clone(); $b2['C_Wrong'] = @{ Command='UNIT_BUILD'; Object='Ukr_UnrelatedThing' }
  $sets2 = @{ 'SetWrong' = @('C_Wrong') }
  $r2 = Invoke-CommandSetAudit $t1 $o2 $b2 $sets2
  if (($r2.Problems -join ' ') -match 'NOT buildable ANYWHERE') { $pass++ } else { $fail.Add('case2 did not catch an unsellable unit: ' + ($r2.Problems -join ' | ')) }

  # 3. general variant chosen when present -> Hrom team must FAIL even though the base set works
  $o3 = @{
    'Ukr_GALightTank' = @{ CommandSet='SetGood'; Producers=@('Ukr_GLAArmsDealer','Ukr_Hrom_GLAArmsDealer') }
    'Ukr_Hrom_GLAArmsDealer' = @{ CommandSet='SetWrong'; Producers=@() }
    'Ukr_GLAArmsDealer'      = @{ CommandSet='SetGood';  Producers=@() }
  }
  $t3 = @(@{ Name='teamHrom'; Owner='SkirmishUkraineHrom'; Units=@('Ukr_GALightTank') })
  $r3 = Invoke-CommandSetAudit $t3 $o3 $buttons $sets
  if (($r3.Problems -join ' ') -match 'UNREACHABLE for this general') { $pass++ } else { $fail.Add('case3 did not prefer the general variant: ' + ($r3.Problems -join ' | ')) }

  # 4. same team, non-Hrom general -> PASS (proves the variant matters, not just the name)
  $t4 = @(@{ Name='teamPlain'; Owner='SkirmishUkraine'; Units=@('Ukr_GALightTank') })
  $r4 = Invoke-CommandSetAudit $t4 $o3 $buttons $sets
  if ($r4.Problems.Count -eq 0) { $pass++ } else { $fail.Add('case4 non-Hrom should pass: ' + ($r4.Problems -join ' | ')) }

  # 5. no producer variant for the general -> MUST fire
  $t5 = @(@{ Name='teamM'; Owner='SkirmishUkraineMelnik'; Units=@('Ukr_MelnikOnly') })
  $r5 = Invoke-CommandSetAudit $t5 $objects $buttons $sets
  if (($r5.Problems -join ' ') -match 'no producer variant') { $pass++ } else { $fail.Add('case5 did not catch a missing general variant') }

  # 6. unit with no producers at all -> MUST fire
  $t6 = @(@{ Name='teamO'; Owner='SkirmishUkraine'; Units=@('Ukr_OrphanUnit') })
  $r6 = Invoke-CommandSetAudit $t6 $objects $buttons $sets
  if (($r6.Problems -join ' ') -match 'no Prerequisites/Object producer') { $pass++ } else { $fail.Add('case6 did not catch a producerless unit') }

  # 7. undefined producer object -> MUST fire
  $o7 = @{ 'Ukr_GALightTank' = @{ CommandSet='SetGood'; Producers=@('Ukr_GhostDealer') } }
  $r7 = Invoke-CommandSetAudit $t1 $o7 $buttons $sets
  if (($r7.Problems -join ' ') -match 'not a defined Object') { $pass++ } else { $fail.Add('case7 did not catch an undefined producer') }

  # 8. team owned by a non-Ukraine side -> ignored entirely
  $t8 = @(@{ Name='teamGLA'; Owner='SkirmishGLA'; Units=@('Ukr_OrphanUnit') })
  $r8 = Invoke-CommandSetAudit $t8 $objects $buttons $sets
  if ($r8.Problems.Count -eq 0 -and $r8.Checked -eq 0) { $pass++ } else { $fail.Add('case8 non-Ukraine team was audited') }

  '   self-test cases passed: ' + $pass + ' / 8'
  foreach ($x in $fail) { '   SELFTEST FAIL: ' + $x }
  if ($fail.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: all 8 rules fire'
  exit 0
}

# ================================ main ================================
if ($SelfTest) { Invoke-SelfTest }

if (-not (Test-Path $Scb)) { 'RESULT: FAIL - missing ' + $Scb; exit 1 }
$dirs    = @((Join-Path $root 'mod\uk\Data\INI'), $BaseIni)
$teams   = Read-Teams ([IO.File]::ReadAllBytes($Scb))
$objects = Read-Objects $dirs
$buttons = Read-Buttons $dirs
$sets    = Read-Sets $dirs

'   teams in .scb               : ' + $teams.Count
'   Objects (overlay + base)    : ' + $objects.Count
'   CommandButtons              : ' + $buttons.Count
'   CommandSets                 : ' + $sets.Count

$audit = Invoke-CommandSetAudit $teams $objects $buttons $sets
'   unit/team pairs checked     : ' + $audit.Checked
''
# A zero-pair PASS is indistinguishable from a real one. An earlier version of this gate reported
# "PASS - every unit is buildable" while checking NOTHING, because of an int/uint32 hashtable key
# mismatch. Never let that shape exist again: 0 pairs is N/A, not PASS.
if ($audit.Checked -eq 0) {
  'RESULT: N/A - no SkirmishUkraine* team names a unit, so nothing was auditable.'
  exit 0
}
if ($audit.Problems.Count -eq 0) {
  'RESULT: PASS - every AI army-team unit is buildable from its own general''s producer command set'
  exit 0
}
'   PROBLEMS:'
foreach ($p in $audit.Problems) { '      ' + $p }
'RESULT: FAIL - ' + $audit.Problems.Count + ' command-set gap(s)'
exit 1
