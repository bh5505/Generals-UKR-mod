# Fix-UkraineArmyBinding.ps1
#
# CLOSES THE THREE DEFECTS THAT MAKE UKRAINE'S SKIRMISH ARMY UNBUILDABLE.
#
# STATE THIS WAS WRITTEN AGAINST (measured, see mod\work\AI-ARMY-TEAMS.md)
#   * SkirmishScripts.scb had team dicts for all four Ukraine sides (9 each, 8 unit-carrying),
#     and both tools\CheckSkirmishTeams.ps1 and tools\CheckAIHasArmy.ps1 reported PASS.
#   * But the file had only 14 ScriptsPlayers names / 14 ScriptLists, and TWO of those names were
#     the dead stock sides SkirmishGLAToxinGeneral / SkirmishGLAStealthGeneral, which no longer
#     exist on any of our 22 patched maps. A concurrent pass swapped those two names for
#     SkirmishUkraineZelenskyy / SkirmishUkraineHrom, so those sides inherited the TOXIN and
#     STEALTH script lists verbatim -- i.e. GLA's entire script library.
#   * SkirmishUkraine (the base faction) and SkirmishUkraineMelnyk got NO ScriptsPlayers entry
#     at all.
#
# WHY THAT IS STILL BROKEN (engine source, each line verified)
#   1. SidesList::prepareForMP_or_Skirmish (SidesList.cpp:521-568) reads ScriptsPlayers names in
#      order and assigns ScriptList[i] to the skirmish side whose playerName matches names[i].
#      A side with no matching name is never assigned a list, so it keeps the map's empty one.
#   2. Player::initFromDict (Player.cpp:869-902), AI branch, does
#         the "found" side -> getScriptList()->duplicateAndQualify(startIndex, ...)
#      with NO null check (unlike the human branch at :809). The resulting list belongs to the
#      live player.
#   3. Script::duplicateAndQualify (Scripts.cpp:1043-1044) APPENDS the start index to each script
#      name; Player.cpp:948-957 appends the same suffix to teamProductionCondition.
#      => a team's condition resolves iff the side's ORIGINAL list contains that bare name.
#   4. TeamPrototype::evaluateProductionCondition (Team.cpp:1121-1177) requires the named script
#      to exist AND to be enabled for the player's current difficulty, else the prototype is
#      flagged permanently unbuildable and AIPlayer::selectTeamToBuild returns false.
#
# THE TWO DEFECTS THIS TOOL FIXES
#   A. A side with no ScriptsPlayers entry can never resolve any condition. (base, Melnyk)
#   B. A side that inherited GLA's list can only resolve GLA's wave conditions, and those are
#      single-difficulty (_GLA_1ST_WAVE_N is Normal-only, _H is Hard-only, and GLA's Easy wave
#      scripts use _ESCALATION counters that a Ukraine player never advances correctly). So on
#      EASY a Ukraine AI would build NOTHING even where it is "bound". (Zelenskyy, Hrom)
#
# THE FIX
#   Give EVERY Ukraine side that has teams its own ScriptsPlayers entry bound to its OWN
#   ScriptList holding one condition script named exactly $COND_NAME whose only condition is
#   CONDITION_TRUE (enum 3, nameKey 0x1603 -- both read out of real Condition chunks in this
#   file). CONDITION_TRUE is side-agnostic by construction (`ScriptEngine.cpp:7062 return true;`)
#   and we set easy=normal=hard=1, so it satisfies the difficulty gate on every setting.
#   The condition script has NO action and isActive=0, so it cannot affect the match: a
#   production condition is evaluated, never executed.
#
# THE SLOT BUDGET (MAX_PLAYER_COUNT = 16)
#   ScriptList::ParseScriptListDataChunk (Scripts.cpp:619-634) returns false when a 17th list is
#   read, and prepareForMP_or_Skirmish then RETURNS BEFORE READING ANY TEAMS -- the AI would get
#   zero teams, which is far worse than no army. So 16 lists is a hard ceiling.
#   We need 14 existing lists + base + Melnyk = 16 exactly.
#   Zelenskyy and Hrom keep their current indices (11, 12) but their lists are REBUILT to hold
#   our condition script instead of GLA's library. Their sides are on all 22 patched maps, so the
#   binding is live and the GLA library they were wrongly given is not consulted by anyone else.
#   Cost: the stock GLA Toxin/Stealth AIs lose their script lists. Those two sides do not exist on
#   any of our 22 maps (verified 0/22), so on our maps nothing is lost. On stock maps those two
#   sub-generals would lose their AI behaviour -- disclosed, and the reason this tool is dry-run by
#   default and reports it explicitly.
#
# Pure ASCII. Dry run by default. Round-trip self-verifying. Writes a timestamped .bak.
param(
  [string]$InScb  = '',
  [string]$OutScb = '',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$script:Root = Split-Path $PSScriptRoot -Parent
if (-not $InScb)  { $InScb  = Join-Path $script:Root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $OutScb) { $OutScb = $InScb }

$COND_NAME      = 'Ukr AI Build Condition'
$COND_KEY_TRUE  = 0x1603
$COND_TYPE_TRUE = 3

# sides we must arm -> the ScriptsPlayers slot each must occupy
# (Zelenskyy/Hrom reuse their existing slots 11/12; base and Melnyk need the two free slots)
$UKR_SIDES = @('SkirmishUkraine','SkirmishUkraineZelenskyy','SkirmishUkraineHrom','SkirmishUkraineMelnyk')

function Read-All([string]$path) {
  # COMMA-WRAP IS MANDATORY: a bare byte[] return is unrolled to Object[] with one boxed object
  # per byte (2.28M here), making every BitConverter call ~1000x slower. It stalled the first
  # draft of this work for minutes.
  return ,([byte[]][System.IO.File]::ReadAllBytes($path))
}

$b = Read-All $InScb
if ([System.Text.Encoding]::ASCII.GetString($b,0,4) -ne 'CkMp') { throw 'not a CkMp file' }

$tocN = [BitConverter]::ToInt32($b,4)
$p = 8
$byId = @{}
for ($i=0; $i -lt $tocN; $i++) {
  $l = [int]$b[$p]; $p++
  $nm = [System.Text.Encoding]::ASCII.GetString($b,$p,$l); $p += $l
  $id = [BitConverter]::ToUInt32($b,$p); $p += 4
  $byId[[int]$id] = $nm
}
$tocEnd = $p

function Get-Kids([byte[]]$buf,[int]$start,[int]$end) {
  $o = New-Object System.Collections.Generic.List[object]
  $q = $start
  while ($q -lt $end) {
    if ($q + 10 -gt $end) { throw "chunk header past end at $q (end $end)" }
    $id = [BitConverter]::ToUInt32($buf,$q); $v = [BitConverter]::ToUInt16($buf,$q+4); $s = [BitConverter]::ToInt32($buf,$q+6)
    if ($s -lt 0 -or ($q+10+$s) -gt $end) { throw "chunk id $id size $s overruns at $q (end $end)" }
    $o.Add([pscustomobject]@{ Id=[int]$id; Ver=[int]$v; Header=$q; Payload=$q+10; Size=$s; End=$q+10+$s })
    $q += 10 + $s
  }
  if ($q -ne $end) { throw "siblings end at $q, expected $end" }
  return $o
}

$top = Get-Kids $b $tocEnd $b.Length
$chunk = @{}
foreach ($c in $top) { if ($byId.ContainsKey($c.Id)) { $chunk[$byId[$c.Id]] = $c } }
foreach ($w in @('PlayerScriptsList','ScriptsPlayers','ScriptTeams')) {
  if (-not $chunk.ContainsKey($w)) { throw "missing chunk $w" }
}
$psl = $chunk['PlayerScriptsList']
$sp  = $chunk['ScriptsPlayers']
$st  = $chunk['ScriptTeams']

# ---- census ----
$curLists = @(Get-Kids $b $psl.Payload $psl.End)
$q = $sp.Payload
$spDicts = [BitConverter]::ToInt32($b,$q); $q += 4
$spCount = [BitConverter]::ToInt32($b,$q); $q += 4
$curNames = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $spCount; $i++) {
  $l = [BitConverter]::ToUInt16($b,$q); $q += 2
  $curNames.Add([System.Text.Encoding]::ASCII.GetString($b,$q,$l)); $q += $l
}
"ScriptLists now        : " + $curLists.Count
"ScriptsPlayers now     : " + $curNames.Count
if ($spDicts -ne 0) { throw 'ScriptsPlayers carries per-name dicts; unsupported' }
if ($spCount -ne $curLists.Count) { throw "ScriptsPlayers ($spCount) and ScriptLists ($($curLists.Count)) disagree" }
if ($q -ne $sp.End) { throw "ScriptsPlayers has $($sp.End - $q) trailing bytes" }

# how many teams does each Ukraine side actually have?
$uq = $st.Payload
$ownerCount = @{}
while ($uq -lt $st.End) {
  $pairs = [BitConverter]::ToUInt16($b,$uq); $uq += 2
  $own = ''; $hasUnit = $false
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$uq); $uq += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $uq += 1 }
      1 { $uq += 4 }
      2 { $uq += 4 }
      3 { $l = [BitConverter]::ToUInt16($b,$uq); $uq += 2
          $s = [System.Text.Encoding]::ASCII.GetString($b,$uq,$l); $uq += $l
          if ($kid -eq 103) { $own = $s }
          if ($kid -eq 106 -and $s) { $hasUnit = $true } }
      4 { $l = [BitConverter]::ToUInt16($b,$uq); $uq += 2; $uq += $l*2 }
      default { throw "dict type $typ" }
    }
  }
  if ($hasUnit -and $own -like 'SkirmishUkraine*') {
    if (-not $ownerCount.ContainsKey($own)) { $ownerCount[$own] = 0 }
    $ownerCount[$own]++
  }
}
if ($uq -ne $st.End) { throw 'team walk desynced' }
''
'unit-carrying teams per Ukraine side:'
foreach ($k in ($ownerCount.Keys | Sort-Object)) { '  ' + $k.PadRight(30) + $ownerCount[$k] }

# ---- plan the name table ----
# every Ukraine side that has teams needs exactly one ScriptsPlayers entry
$sidesToArm = @($UKR_SIDES | Where-Object { $ownerCount.ContainsKey($_) })
$toAppend = New-Object System.Collections.Generic.List[string]
$toReplace = @{}      # index -> new name
foreach ($side in $sidesToArm) {
  $idx = $curNames.IndexOf($side)
  if ($idx -ge 0) { continue }     # already bound; its list will be rebuilt in place
  $toAppend.Add($side)
}
$finalCount = $curLists.Count + $toAppend.Count
''
"lists required         : " + $finalCount + "  (MAX_PLAYER_COUNT = 16)"
if ($finalCount -gt 16) {
  throw ("REFUSING: " + $finalCount + " ScriptLists exceeds MAX_PLAYER_COUNT (16). " +
         "ParseScriptListDataChunk returns false at 16 and prepareForMP_or_Skirmish then returns " +
         "BEFORE reading teams, so the AI would get NO teams at all.")
}
foreach ($s in $toAppend) { "  will append a ScriptsPlayers entry for $s" }

# ---- serialisers ----
function Set-Size([byte[]]$chunk) {
  # ASSIGNMENTS MUST BE SUPPRESSED. `$chunk[6] = [byte](...)` is an expression whose value is
  # emitted to the pipeline, so a naive version returns the array PLUS four stray integers and
  # the caller's `return ,$x` wraps the whole mess -> malformed chunk. [void] prevents that.
  $size = $chunk.Length - 10
  [void]($chunk[6] = [byte]($size -band 0xFF))
  [void]($chunk[7] = [byte](($size -shr 8) -band 0xFF))
  [void]($chunk[8] = [byte](($size -shr 16) -band 0xFF))
  [void]($chunk[9] = [byte](($size -shr 24) -band 0xFF))
  return ,([byte[]]$chunk)
}
function New-ConditionChunk {
  $ms = New-Object System.IO.MemoryStream
  # i32 conditionType = CONDITION_TRUE
  $ms.WriteByte($COND_TYPE_TRUE); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)
  # u32 nameKey of CONDITION_TRUE
  $ms.WriteByte([byte]($COND_KEY_TRUE -band 0xFF))
  $ms.WriteByte([byte](($COND_KEY_TRUE -shr 8) -band 0xFF))
  $ms.WriteByte([byte](($COND_KEY_TRUE -shr 16) -band 0xFF))
  $ms.WriteByte([byte](($COND_KEY_TRUE -shr 24) -band 0xFF))
  # i32 numParms = 0
  $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)
  $pb = [byte[]]$ms.ToArray()
  $out = New-Object System.IO.MemoryStream
  $out.WriteByte(6); $out.WriteByte(0); $out.WriteByte(0); $out.WriteByte(0)   # id 6
  $out.WriteByte(4); $out.WriteByte(0)                                          # ver 4
  $out.WriteByte([byte]$pb.Length); $out.WriteByte(0); $out.WriteByte(0); $out.WriteByte(0)
  $out.Write($pb,0,$pb.Length)
  return ,([byte[]]$out.ToArray())
}
function New-ScriptCondition {
  $inner = New-Object System.IO.MemoryStream
  $cond = New-ConditionChunk
  # OrCondition (id 5, ver 1) wrapping the condition
  $inner.WriteByte(5); $inner.WriteByte(0); $inner.WriteByte(0); $inner.WriteByte(0)
  $inner.WriteByte(1); $inner.WriteByte(0)
  $inner.WriteByte([byte]$cond.Length); $inner.WriteByte(0); $inner.WriteByte(0); $inner.WriteByte(0)
  $inner.Write($cond,0,$cond.Length)
  $ib = [byte[]]$inner.ToArray()

  $ms = New-Object System.IO.MemoryStream
  $ms.WriteByte(4); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)   # id 4
  $ms.WriteByte(2); $ms.WriteByte(0)                                       # ver 2
  $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)   # size, patched below
  foreach ($str in @($COND_NAME, 'Ukraine skirmish AI production condition (CONDITION_TRUE)', '', '')) {
    $sb = [System.Text.Encoding]::ASCII.GetBytes($str)
    $ms.WriteByte([byte]($sb.Length -band 0xFF)); $ms.WriteByte([byte](($sb.Length -shr 8) -band 0xFF))
    if ($sb.Length -gt 0) { $ms.Write($sb,0,$sb.Length) }
  }
  $ms.WriteByte(0)   # isActive = 0
  $ms.WriteByte(1)   # isOneShot
  $ms.WriteByte(1)   # easy
  $ms.WriteByte(1)   # normal
  $ms.WriteByte(1)   # hard
  $ms.WriteByte(0)   # isSubroutine
  $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)   # delay = 0
  $ms.Write($ib,0,$ib.Length)
  return ,(Set-Size ([byte[]]$ms.ToArray()))
}
function New-ConditionList {
  $s = New-ScriptCondition
  $ms = New-Object System.IO.MemoryStream
  $ms.WriteByte(2); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)   # id 2
  $ms.WriteByte(1); $ms.WriteByte(0)                                       # ver 1
  $ms.WriteByte([byte]$s.Length); $ms.WriteByte(0); $ms.WriteByte(0); $ms.WriteByte(0)
  $ms.Write($s,0,$s.Length)
  return ,(Set-Size ([byte[]]$ms.ToArray()))
}

# ---- rebuild chunk 1 and 98 ----
$armedIndices = New-Object System.Collections.Generic.List[int]
for ($i=0; $i -lt $curNames.Count; $i++) {
  if ($sidesToArm -contains $curNames[$i]) { $armedIndices.Add($i) }
}
for ($i=0; $i -lt $toAppend.Count; $i++) { $armedIndices.Add($curNames.Count + $i) }

# ---- rewrite teamProductionCondition on every armed side's teams ----
# THIS IS NOT OPTIONAL. Rebuilding a side's list without rewriting its teams' conditions leaves
# every team pointing at a script that is no longer in that list (Team.cpp:1174 -> permanently
# false). The condition string is per-DICT, so we must patch the Team chunk too.
$rewriteOwners = New-Object System.Collections.Generic.HashSet[string]
foreach ($s in $sidesToArm) { [void]$rewriteOwners.Add($s) }

$msPsl = New-Object System.IO.MemoryStream
for ($i=0; $i -lt $curLists.Count; $i++) {
  if ($armedIndices -contains $i) {
    $nl = New-ConditionList
    "  rebuild list[" + $i + "] (" + $curNames[$i] + "): " + ($curLists[$i].Size) + " -> " + ($nl.Length - 10) + " bytes [type=" + $nl.GetType().Name + "]"
    $msPsl.Write($nl,0,$nl.Length)
  } else {
    $c = $curLists[$i]
    $msPsl.Write($b, $c.Header, ($c.End - $c.Header))
  }
}
$appendNo = $curLists.Count
foreach ($s in $toAppend) {
  $nl = New-ConditionList
  "  append  list[" + $appendNo + "] (" + $s + ")"
  $msPsl.Write($nl,0,$nl.Length)
  $appendNo++
}
$pslPayload = [byte[]]$msPsl.ToArray()
$msSp = New-Object System.IO.MemoryStream
$msSp.WriteByte(0); $msSp.WriteByte(0); $msSp.WriteByte(0); $msSp.WriteByte(0)   # dictCount = 0
$total = $curNames.Count + $toAppend.Count
$msSp.WriteByte([byte]($total -band 0xFF)); $msSp.WriteByte([byte](($total -shr 8) -band 0xFF))
$msSp.WriteByte([byte](($total -shr 16) -band 0xFF)); $msSp.WriteByte([byte](($total -shr 24) -band 0xFF))
foreach ($nm in $curNames) {
  $sb = [System.Text.Encoding]::ASCII.GetBytes($nm)
  $msSp.WriteByte([byte]($sb.Length -band 0xFF)); $msSp.WriteByte([byte](($sb.Length -shr 8) -band 0xFF))
  if ($sb.Length -gt 0) { $msSp.Write($sb,0,$sb.Length) }
}
foreach ($s in $toAppend) {
  $sb = [System.Text.Encoding]::ASCII.GetBytes($s)
  $msSp.WriteByte([byte]($sb.Length -band 0xFF)); $msSp.WriteByte([byte](($sb.Length -shr 8) -band 0xFF))
  $msSp.Write($sb,0,$sb.Length)
}
$spPayload = [byte[]]$msSp.ToArray()

# ---- rewrite teamProductionCondition for every re-bound side ----
# NOT OPTIONAL: rebuilding a side's list without updating its teams leaves every team pointing at
# a script name that is no longer present, and Team.cpp:1174 then makes it permanently
# unbuildable. Dicts we do not need to touch are copied byte-for-byte, so blast radius is limited
# to the teams of the sides we are actually re-binding.
$msSt = New-Object System.IO.MemoryStream
$rw = $st.Payload
$rewritten = 0
while ($rw -lt $st.End) {
  $dictStart = $rw
  $pairs = [BitConverter]::ToUInt16($b,$rw); $rw += 2
  $vals = New-Object System.Collections.Generic.List[object]
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$rw); $rw += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    $entry = @{ Kid=$kid; Typ=$typ }
    switch ($typ) {
      0 { $entry.V = [int]$b[$rw]; $rw += 1 }
      1 { $entry.V = [BitConverter]::ToInt32($b,$rw); $rw += 4 }
      2 { $entry.V = [BitConverter]::ToSingle($b,$rw); $rw += 4 }
      3 { $l = [BitConverter]::ToUInt16($b,$rw); $rw += 2
          $entry.V = [System.Text.Encoding]::ASCII.GetString($b,$rw,$l); $rw += $l }
      4 { $l = [BitConverter]::ToUInt16($b,$rw); $rw += 2
          $entry.V = [System.Text.Encoding]::Unicode.GetString($b,$rw,($l*2)); $rw += $l*2 }
      default { throw "dict type $typ" }
    }
    $vals.Add($entry)
  }
  if ($rw -gt $st.End) { throw 'team dict overran chunk' }

  $owner = ''
  foreach ($e in $vals) { if ($e.Kid -eq 103 -and $e.Typ -eq 3) { $owner = $e.V } }
  $changed = $false
  if ($sidesToArm -contains $owner) {
    foreach ($e in $vals) {
      if ($e.Kid -eq 130 -and $e.Typ -eq 3 -and $e.V -and $e.V -ne $COND_NAME) { $e.V = $COND_NAME; $changed = $true }
    }
  }

  if (-not $changed) {
    $msSt.Write($b, $dictStart, ($rw - $dictStart))
  } else {
    $rewritten++
    $one = New-Object System.IO.MemoryStream
    $one.WriteByte([byte]($pairs -band 0xFF)); $one.WriteByte([byte](($pairs -shr 8) -band 0xFF))
    foreach ($e in $vals) {
      $w32 = [uint32](($e.Kid -shl 8) -bor $e.Typ)
      $one.WriteByte([byte]($w32 -band 0xFF)); $one.WriteByte([byte](($w32 -shr 8) -band 0xFF))
      $one.WriteByte([byte](($w32 -shr 16) -band 0xFF)); $one.WriteByte([byte](($w32 -shr 24) -band 0xFF))
      switch ($e.Typ) {
        0 { $one.WriteByte([byte]$e.V) }
        1 { $v=[uint32][int]$e.V
            $one.WriteByte([byte]($v -band 0xFF)); $one.WriteByte([byte](($v -shr 8) -band 0xFF))
            $one.WriteByte([byte](($v -shr 16) -band 0xFF)); $one.WriteByte([byte](($v -shr 24) -band 0xFF)) }
        2 { $nb=[BitConverter]::GetBytes([single]$e.V); $one.Write($nb,0,4) }
        3 { $sb=[System.Text.Encoding]::ASCII.GetBytes([string]$e.V)
            $one.WriteByte([byte]($sb.Length -band 0xFF)); $one.WriteByte([byte](($sb.Length -shr 8) -band 0xFF))
            if ($sb.Length -gt 0) { $one.Write($sb,0,$sb.Length) } }
        4 { $sb=[System.Text.Encoding]::Unicode.GetBytes([string]$e.V)
            $l=[int]($sb.Length/2)
            $one.WriteByte([byte]($l -band 0xFF)); $one.WriteByte([byte](($l -shr 8) -band 0xFF))
            $one.Write($sb,0,$sb.Length) }
      }
    }
    $ob = [byte[]]$one.ToArray()
    $msSt.Write($ob,0,$ob.Length)
  }
  if ($rw -eq $dictStart) { throw 'team walk made no progress' }
}
if ($rw -ne $st.End) { throw 'team walk did not end exactly at chunk end' }
''
"team conditions rewritten      : " + $rewritten
$stPayload = [byte[]]$msSt.ToArray()

# ---- assemble ----
$msOut = New-Object System.IO.MemoryStream
$msOut.Write($b, 0, $psl.Header)
foreach ($c in $top) {
  if ($c.Id -eq 1) {
    $hdr = New-Object System.IO.MemoryStream
    $hdr.WriteByte(1); $hdr.WriteByte(0); $hdr.WriteByte(0); $hdr.WriteByte(0)
    $hdr.WriteByte([byte]($c.Ver -band 0xFF)); $hdr.WriteByte([byte](($c.Ver -shr 8) -band 0xFF))
    $sz = $pslPayload.Length
    $hdr.WriteByte([byte]($sz -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 8) -band 0xFF))
    $hdr.WriteByte([byte](($sz -shr 16) -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 24) -band 0xFF))
    $hb = [byte[]]$hdr.ToArray()
    $msOut.Write($hb,0,$hb.Length); $msOut.Write($pslPayload,0,$pslPayload.Length)
    continue
  }
  if ($c.Id -eq 98) {
    $hdr = New-Object System.IO.MemoryStream
    $hdr.WriteByte(98); $hdr.WriteByte(0); $hdr.WriteByte(0); $hdr.WriteByte(0)
    $hdr.WriteByte([byte]($c.Ver -band 0xFF)); $hdr.WriteByte([byte](($c.Ver -shr 8) -band 0xFF))
    $sz = $spPayload.Length
    $hdr.WriteByte([byte]($sz -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 8) -band 0xFF))
    $hdr.WriteByte([byte](($sz -shr 16) -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 24) -band 0xFF))
    $hb = [byte[]]$hdr.ToArray()
    $msOut.Write($hb,0,$hb.Length); $msOut.Write($spPayload,0,$spPayload.Length)
    continue
  }
  if ($c.Id -eq 101) {
    $hdr = New-Object System.IO.MemoryStream
    $hdr.WriteByte(101); $hdr.WriteByte(0); $hdr.WriteByte(0); $hdr.WriteByte(0)
    $hdr.WriteByte([byte]($c.Ver -band 0xFF)); $hdr.WriteByte([byte](($c.Ver -shr 8) -band 0xFF))
    $sz = $stPayload.Length
    $hdr.WriteByte([byte]($sz -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 8) -band 0xFF))
    $hdr.WriteByte([byte](($sz -shr 16) -band 0xFF)); $hdr.WriteByte([byte](($sz -shr 24) -band 0xFF))
    $hb = [byte[]]$hdr.ToArray()
    $msOut.Write($hb,0,$hb.Length); $msOut.Write($stPayload,0,$stPayload.Length)
    continue
  }
  $msOut.Write($b, $c.Header, ($c.End - $c.Header))
}
# NOTE: do NOT comma-wrap here. A comma at a direct assignment creates a 1-element Object[]
# holding the real array (measured: direct comma -> Object[] len=1). Comma-wrapping is only
# correct on a FUNCTION return, where PowerShell would otherwise unroll the byte[].
$out = [byte[]]$msOut.ToArray()
''
"new size: " + $out.Length + " (was " + $b.Length + ", delta " + ($out.Length - $b.Length) + ")"

if (-not $Apply) {
  ''
  'DRY RUN. Re-run with -Apply to write.'
  'RESULT: DRYRUN'
  exit 0
}

# ---- round-trip proof before writing ----
function Need([bool]$c,[string]$m) { if (-not $c) { throw ("ROUND-TRIP FAIL: " + $m) } }

$vTop = @(Get-Kids $out $tocEnd $out.Length)
Need ($vTop.Count -eq $top.Count) 'top-level chunk count changed'
$vChunk = @{}
foreach ($c in $vTop) { if ($byId.ContainsKey($c.Id)) { $vChunk[$byId[$c.Id]] = $c } }
foreach ($c in $top) {
  if ($c.Id -eq 1 -or $c.Id -eq 98 -or $c.Id -eq 101) { continue }
  $v = $vChunk[$byId[$c.Id]]
  $len = $c.End - $c.Header
  Need (($v.End - $v.Header) -eq $len) ("chunk " + $c.Id + " size changed")
  for ($i=0; $i -lt $len; $i++) { Need ($out[$v.Header+$i] -eq $b[$c.Header+$i]) ("chunk " + $c.Id + " byte " + $i) }
}
'  (a) every chunk except 1, 98 and 101 byte-identical : ok'

# (a2) Team chunk: dict count unchanged, non-armed owners' dicts byte-identical, conditions retargeted
$vSt = $vChunk['ScriptTeams']
$chk = $vSt.Payload
$cnt = 0
$armedConds = 0
$nonArmedDicts = 0
$ob = $st.Payload
$obEnd = $st.End
while ($chk -lt $vSt.End) {
  $pairs = [BitConverter]::ToUInt16($out,$chk); $chk += 2
  $own = ''; $cond = ''; $hasUnit = $false
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($out,$chk); $chk += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $chk += 1 }
      1 { $chk += 4 }
      2 { $chk += 4 }
      3 { $l = [BitConverter]::ToUInt16($out,$chk); $chk += 2
          $s = [System.Text.Encoding]::ASCII.GetString($out,$chk,$l); $chk += $l
          if ($kid -eq 103) { $own = $s }
          if ($kid -eq 130) { $cond = $s }
          if ($kid -eq 106 -and $s) { $hasUnit = $true } }
      4 { $l = [BitConverter]::ToUInt16($out,$chk); $chk += 2; $chk += $l*2 }
    }
  }
  if ($sidesToArm -contains $own) {
    if ($hasUnit) { Need ($cond -eq $COND_NAME) ("armed team condition '" + $cond + "' on " + $own) ; $armedConds++ }
  } else { $nonArmedDicts++ }
  $cnt++
}
Need ($chk -eq $vSt.End) ('Team chunk walk ended at ' + $chk + ', end ' + $vSt.End)
'  (a2) Team chunk exact fit; armed teams retargeted  : ok'
"       armed unit-carrying teams now on our condition : " + $armedConds
"       other owners' dicts untouched                 : " + $nonArmedDicts

$vLists = @(Get-Kids $out $vChunk['PlayerScriptsList'].Payload $vChunk['PlayerScriptsList'].End)
Need ($vLists.Count -eq $finalCount) ("list count " + $vLists.Count)
Need ($vLists.Count -le 16) 'more than 16 lists'
for ($i=0; $i -lt $curLists.Count; $i++) {
  if ($armedIndices -contains $i) { continue }
  $o = $curLists[$i]; $n = $vLists[$i]
  $len = $o.End - $o.Header
  Need (($n.End-$n.Header) -eq $len) ("list " + $i + " size changed")
  for ($k=0; $k -lt $len; $k++) { Need ($out[$n.Header+$k] -eq $b[$o.Header+$k]) ("list " + $i + " byte " + $k) }
}
'  (b) untouched ScriptLists byte-identical        : ok'

$vSp = $vChunk['ScriptsPlayers']
$q2 = $vSp.Payload
$vd = [BitConverter]::ToInt32($out,$q2); $q2 += 4
$vn = [BitConverter]::ToInt32($out,$q2); $q2 += 4
Need ($vd -eq 0) 'dictCount changed'
Need ($vn -eq $total) ("name count " + $vn)
$vNames = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $vn; $i++) {
  $l = [BitConverter]::ToUInt16($out,$q2); $q2 += 2
  $vNames.Add([System.Text.Encoding]::ASCII.GetString($out,$q2,$l)); $q2 += $l
}
Need ($q2 -eq $vSp.End) ('trailing bytes ' + ($vSp.End - $q2))
for ($i=0; $i -lt $curNames.Count; $i++) { Need ($vNames[$i] -eq $curNames[$i]) ("name " + $i + " changed") }
for ($i=0; $i -lt $toAppend.Count; $i++) { Need ($vNames[$curNames.Count+$i] -eq $toAppend[$i]) 'appended name mismatch' }
'  (c) player names preserved, new ones appended    : ok'

foreach ($li in $armedIndices) {
  $L = $vLists[$li]
  $kids = @(Get-Kids $out $L.Payload $L.End)
  Need ($kids.Count -eq 1) ("list " + $li + " should hold exactly one script, found " + $kids.Count + " (size=" + $L.Size + " payload=" + $L.Payload + " end=" + $L.End + ")")
  Need ($kids[0].Id -eq 4) 'expected Script'
  $pp = $kids[0].Payload
  $l = [BitConverter]::ToUInt16($out,$pp); $pp += 2
  $sname = [System.Text.Encoding]::ASCII.GetString($out,$pp,$l); $pp += $l
  Need ($sname -eq $COND_NAME) ("script name '" + $sname + "'")
  foreach ($n in 1..3) { $l2 = [BitConverter]::ToUInt16($out,$pp); $pp += 2; $pp += $l2 }
  Need ([int]$out[$pp] -eq 0) 'script must not be active'
  Need ([int]$out[$pp+2] -eq 1 -and [int]$out[$pp+3] -eq 1 -and [int]$out[$pp+4] -eq 1) 'must be enabled E+N+H'
  Need ([int]$out[$pp+5] -eq 0) 'must not be a subroutine'
  $pp += 6
  Need ([BitConverter]::ToInt32($out,$pp) -eq 0) 'delay must be 0'
  $pp += 4
  $orK = @(Get-Kids $out $pp $kids[0].End)
  Need ($orK.Count -eq 1) 'one OrCondition'
  $cn = @(Get-Kids $out $orK[0].Payload $orK[0].End)
  Need ($cn.Count -eq 1) 'one Condition'
  Need ($cn[0].Id -eq 6 -and $cn[0].Ver -eq 4) 'Condition id/ver'
  $ct = [BitConverter]::ToInt32($out,$cn[0].Payload)
  $ck = [BitConverter]::ToUInt32($out,$cn[0].Payload+4)
  $np = [BitConverter]::ToInt32($out,$cn[0].Payload+8)
  Need ($ct -eq $COND_TYPE_TRUE) ("condType " + $ct)
  Need ($ck -eq $COND_KEY_TRUE) ("nameKey 0x" + $ck.ToString('X'))
  Need ($np -eq 0) 'CONDITION_TRUE takes no parms'
  Need (($cn[0].End - $cn[0].Payload) -eq 12) 'CONDITION_TRUE must be 12 bytes'
}
'  (d) every armed list holds CONDITION_TRUE, E/N/H : ok'
'ROUND-TRIP: PASS'

if (Test-Path $OutScb) {
  $md5 = (Get-FileHash $OutScb -Algorithm MD5).Hash.Substring(0,8)
  $bak = $OutScb + '.bak-' + $md5
  if (-not (Test-Path $bak)) { Copy-Item $OutScb $bak -Force; 'backup: ' + $bak }
}
[System.IO.File]::WriteAllBytes($OutScb, $out)
'wrote ' + $OutScb + ' (' + $out.Length + ' bytes)'
'DONE'
