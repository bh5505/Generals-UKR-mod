# Resolve-TeamConditions.ps1
#
# THE REAL TEST of "can the AI build this team", which neither existing gate performs.
#
# WHY THE EXISTING GATES MISS IT
#   CheckAIHasArmy.ps1 checks that teamProductionCondition appears *somewhere* in the file.
#   That is necessary but NOT sufficient. At runtime the name is qualified and looked up in a
#   specific place, and it must be enabled for the difficulty. All three can fail silently.
#
# THE RUNTIME CHAIN (engine source, verified)
#   1. SidesList::prepareForMP_or_Skirmish (SidesList.cpp:519-560): reads ScriptsPlayers names in
#      order; for each name i it finds the skirmish side whose playerName matches, and assigns
#      ScriptList[i] to that side. A name with no matching side is DISCARDED (scripts[i] freed).
#      A side with no matching name keeps whatever list it already had (usually empty).
#   2. Player::initFromDict (Player.cpp:869-902): for an AI player, finds the skirmish side whose
#      PlayerTemplate Side equals the player's Side, then
#         qualifier = the player's m_mpStartIndex as a decimal string
#         liveList  = thatSide->getScriptList()->duplicateAndQualify(qualifier, ...)
#      Script::duplicateAndQualify (Scripts.cpp:1043) does name = name + qualifier (APPENDS).
#   3. Same function appends the qualifier to the team dict's teamProductionCondition.
#   4. TeamPrototype::evaluateProductionCondition (Team.cpp:1121-1177):
#         - no script found            -> permanently false
#         - script found but not enabled for the player's difficulty -> permanently false
#   5. ScriptEngine::findScript (ScriptEngine.cpp:6309) scans the LIVE sides' lists for the exact
#      name -- so step 1's assignment decides what is findable.
#
# This tool therefore REPLAYS steps 1-4 statically for every Ukraine team and reports, per team:
#   which side's list it lands in, whether the qualified name exists there, and for which of
#   Easy / Normal / Hard the condition script is enabled.
#
# Pure ASCII. Read-only.
param(
  [string]$Scb = '',
  [string]$OutFile = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$script:Root = Split-Path $PSScriptRoot -Parent
if (-not $Scb) { $Scb = Join-Path $script:Root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }

if ($SelfTest) {
  # A check that has never failed is not a check. Build three minimal .scb files and prove the
  # resolver distinguishes them:
  #   CASE 1 bound side, condition present, all difficulties -> must report buildable
  #   CASE 2 bound side, condition ABSENT from its list       -> must report dead
  #   CASE 3 side with teams but NO ScriptsPlayers entry      -> must report NO LIST
  $tmp = Join-Path $env:TEMP ('resolve-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $passes = 0
  $fails = New-Object System.Collections.Generic.List[string]

  function W32($ms,[uint32]$v) { $ms.WriteByte([byte]($v -band 0xFF)); $ms.WriteByte([byte](($v -shr 8) -band 0xFF)); $ms.WriteByte([byte](($v -shr 16) -band 0xFF)); $ms.WriteByte([byte](($v -shr 24) -band 0xFF)) }
  function W16($ms,[int]$v) { $ms.WriteByte([byte]($v -band 0xFF)); $ms.WriteByte([byte](($v -shr 8) -band 0xFF)) }
  function WA($ms,[string]$s) { $sb=[System.Text.Encoding]::ASCII.GetBytes($s); W16 $ms $sb.Length; if($sb.Length -gt 0){ $ms.Write($sb,0,$sb.Length) } }

  function Make-Scb([string]$path,[string[]]$playerNames,[string]$condScriptName,[string]$teamCond,[int]$teamCount) {    # TOC
    $keys = @(@('PlayerScriptsList',1),@('ScriptList',2),@('Script',4),@('OrCondition',5),@('Condition',6),@('ScriptsPlayers',98),@('ScriptTeams',101),@('teamName',102),@('teamOwner',103),@('teamUnitType1',106),@('teamProductionCondition',130))
    $out = New-Object System.IO.MemoryStream
    $sb = [System.Text.Encoding]::ASCII.GetBytes('CkMp'); $out.Write($sb,0,4)
    W32 $out ([uint32]$keys.Count)
    foreach ($k in $keys) { $kb=[System.Text.Encoding]::ASCII.GetBytes([string]$k[0]); $out.WriteByte([byte]$kb.Length); $out.Write($kb,0,$kb.Length); W32 $out ([uint32]$k[1]) }

    # PlayerScriptsList: one ScriptList per player name, each holding the condition script (or empty)
    $psl = New-Object System.IO.MemoryStream
    foreach ($nm in $playerNames) {
      $sl = New-Object System.IO.MemoryStream
      if ($condScriptName) {
        $sc = New-Object System.IO.MemoryStream
        W32 $sc 4; W16 $sc 2; W32 $sc 0
        WA $sc $condScriptName; WA $sc ''; WA $sc ''; WA $sc ''
        $sc.WriteByte(0); $sc.WriteByte(1); $sc.WriteByte(1); $sc.WriteByte(1); $sc.WriteByte(1); $sc.WriteByte(0)
        W32 $sc 0
        $oc = New-Object System.IO.MemoryStream
        W32 $oc 6; W16 $oc 4; W32 $oc 12
        W32 $oc 3; W32 $oc ([uint32]0x1603); W32 $oc 0
        $ocb = [byte[]]$oc.ToArray()
        $condWrap = New-Object System.IO.MemoryStream
        W32 $condWrap 5; W16 $condWrap 1; W32 $condWrap $ocb.Length; $condWrap.Write($ocb,0,$ocb.Length)
        $cw = [byte[]]$condWrap.ToArray()
        $sc.Write($cw,0,$cw.Length)
        $scb = [byte[]]$sc.ToArray()
        $sz = $scb.Length - 10
        $scb[6]=[byte]($sz -band 0xFF); $scb[7]=[byte](($sz -shr 8) -band 0xFF); $scb[8]=[byte](($sz -shr 16) -band 0xFF); $scb[9]=[byte](($sz -shr 24) -band 0xFF)
        W32 $sl 2; W16 $sl 1; W32 $sl $scb.Length; $sl.Write($scb,0,$scb.Length)
      }
      $slb = [byte[]]$sl.ToArray()
      $ssz = $slb.Length - 10
      $slb[6]=[byte]($ssz -band 0xFF); $slb[7]=[byte](($ssz -shr 8) -band 0xFF); $slb[8]=[byte](($ssz -shr 16) -band 0xFF); $slb[9]=[byte](($ssz -shr 24) -band 0xFF)
      $psl.Write($slb,0,$slb.Length)
    }
    $pslb = [byte[]]$psl.ToArray()
    W32 $out 1; W16 $out 5; W32 $out $pslb.Length; $out.Write($pslb,0,$pslb.Length)

    # ScriptsPlayers
    $sp = New-Object System.IO.MemoryStream
    W32 $sp 0; W32 $sp ([uint32]$playerNames.Count)
    foreach ($nm in $playerNames) { WA $sp $nm }
    $spb = [byte[]]$sp.ToArray()
    W32 $out 98; W16 $out 2; W32 $out $spb.Length; $out.Write($spb,0,$spb.Length)

    # ScriptTeams
    $st = New-Object System.IO.MemoryStream
    for ($i=1; $i -le $teamCount; $i++) {
      W16 $st 4
      W32 $st ([uint32]((102 -shl 8) -bor 3)); WA $st ("teamT$i")
      W32 $st ([uint32]((103 -shl 8) -bor 3)); WA $st 'SkirmishUkraine'
      W32 $st ([uint32]((106 -shl 8) -bor 3)); WA $st 'Ukr_GLAInfantryRebel'
      W32 $st ([uint32]((130 -shl 8) -bor 3)); WA $st $teamCond
    }
    $stb = [byte[]]$st.ToArray()
    W32 $out 101; W16 $out 1; W32 $out $stb.Length; $out.Write($stb,0,$stb.Length)

    [System.IO.File]::WriteAllBytes($path, $out.ToArray())
  }

  try {
    # CASE 1: bound, condition present, E/N/H all 1 -> buildable
    $good = Join-Path $tmp 'good.scb'
    Make-Scb $good @('SkirmishUkraine') 'Ukr Cond' 'Ukr Cond' 4
    $r1 = & $PSCommandPath -Scb $good 2>&1
    if (($r1 -join ' ') -match 'RESULT: PASS' -and ($r1 -join ' ') -match 'SkirmishUkraine: E=4/4') { $passes++ }
    else { $fails.Add('CASE 1 healthy input did not pass: ' + ($r1 -join ' | ')) }

    # CASE 2: bound, but the list holds a DIFFERENT script -> dead
    $bad = Join-Path $tmp 'bad.scb'
    Make-Scb $bad @('SkirmishUkraine') 'Some Other Script' 'Ukr Cond' 4
    $r2 = & $PSCommandPath -Scb $bad 2>&1
    if (($r2 -join ' ') -match 'NAME NOT IN LIST' -and ($r2 -join ' ') -match 'RESULT: FAIL') { $passes++ }
    else { $fails.Add('CASE 2 did not catch a missing condition script') }

    # CASE 3: teams exist but no ScriptsPlayers entry for the side -> NO LIST
    $nolist = Join-Path $tmp 'nolist.scb'
    Make-Scb $nolist @('SkirmishAmerica') 'Ukr Cond' 'Ukr Cond' 4
    $r3 = & $PSCommandPath -Scb $nolist 2>&1
    if (($r3 -join ' ') -match 'NO ScriptsPlayers entry') { $passes++ }
    else { $fails.Add('CASE 3 did not catch an unbound side') }
  }
  finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }

  '   self-test cases passed: ' + $passes + ' / 3'
  foreach ($f in $fails) { '   SELFTEST FAIL: ' + $f }
  if ($fails.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  if ($passes -lt 3) { 'RESULT: FAIL - self-test incomplete'; exit 1 }
  'RESULT: PASS - self-test: all 3 cases behave correctly'
  exit 0
}


$script:Lines = New-Object System.Collections.Generic.List[string]
function Emit([string]$s) { $script:Lines.Add($s) }

function Read-All([string]$path) { return ,([byte[]][System.IO.File]::ReadAllBytes($path)) }
$b = Read-All $Scb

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

function Get-Kids([int]$start,[int]$end) {
  $o = New-Object System.Collections.Generic.List[object]
  $q = $start
  while ($q -lt $end) {
    if ($q + 10 -gt $end) { throw "hdr overrun $q" }
    $id = [BitConverter]::ToUInt32($b,$q); $v = [BitConverter]::ToUInt16($b,$q+4); $s = [BitConverter]::ToInt32($b,$q+6)
    if ($s -lt 0 -or ($q+10+$s) -gt $end) { throw "bad size $s at $q" }
    $o.Add([pscustomobject]@{ Id=[int]$id; Ver=[int]$v; Payload=$q+10; Size=$s; End=$q+10+$s })
    $q += 10 + $s
  }
  return $o
}
function RAscii([int]$q) {
  $l = [BitConverter]::ToUInt16($b,$q)
  $s = if ($l -gt 0) { [System.Text.Encoding]::ASCII.GetString($b,$q+2,$l) } else { '' }
  return @{ Str=$s; End=$q+2+$l }
}

# top-level chunks
$top = @(Get-Kids $tocEnd $b.Length)
$chunk = @{}
foreach ($c in $top) { if ($byId.ContainsKey($c.Id)) { $chunk[$byId[$c.Id]] = $c } }
foreach ($w in @('PlayerScriptsList','ScriptsPlayers','ScriptTeams')) {
  if (-not $chunk.ContainsKey($w)) { throw "missing chunk $w" }
}

# ---- ScriptList[i] -> script name -> {E,N,H,Active} ----
$lists = @(Get-Kids $chunk['PlayerScriptsList'].Payload $chunk['PlayerScriptsList'].End)
$listScripts = @{}
for ($i=0; $i -lt $lists.Count; $i++) {
  $map = @{}
  $L = $lists[$i]
  if ($L.Size -gt 0) {
    foreach ($k in @(Get-Kids $L.Payload $L.End)) {
      $scripts = @()
      if ($k.Id -eq 4) { $scripts = @($k) }
      elseif ($k.Id -eq 3) {
        $q2 = $k.Payload
        $r = RAscii $q2; $q2 = $r.End
        $q2++
        if ($k.Ver -ge 2) { $q2++ }
        if ($q2 -lt $k.End) {
          foreach ($s2 in @(Get-Kids $q2 $k.End)) { if ($s2.Id -eq 4) { $scripts += $s2 } }
        }
      }
      foreach ($s in $scripts) {
        $q3 = $s.Payload
        $r = RAscii $q3; $nm = $r.Str; $q3 = $r.End
        foreach ($nul in 1..3) { $r = RAscii $q3; $q3 = $r.End }
        $act = [int]$b[$q3]; $e = [int]$b[$q3+2]; $nn = [int]$b[$q3+3]; $h = [int]$b[$q3+4]
        if (-not $map.ContainsKey($nm)) {
          $map[$nm] = [pscustomobject]@{ E=$e; N=$nn; H=$h; Active=$act }
        }
      }
    }
  }
  $listScripts[$i] = $map
}

# ---- ScriptsPlayers names in order ----
$sp = $chunk['ScriptsPlayers']
$q = $sp.Payload
$dictCount = [BitConverter]::ToInt32($b,$q); $q += 4
$nameCount = [BitConverter]::ToInt32($b,$q); $q += 4
$names = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $nameCount; $i++) { $r = RAscii $q; $names.Add($r.Str); $q = $r.End }

Emit ("ScriptLists       : " + $lists.Count)
Emit ("ScriptsPlayers    : " + $names.Count)
Emit ("MAX_PLAYER_COUNT  : 16")
Emit ''
Emit '--- ScriptsPlayers -> ScriptList binding (SidesList.cpp:519-560) ---'
for ($i=0; $i -lt $names.Count; $i++) {
  $cnt = $listScripts[$i].Count
  Emit ("  [{0,2}] {1,-34} -> list[{0}] holding {2} script(s)" -f $i, $names[$i], $cnt)
}

# Ukraine sides and their PlayerTemplate Side (from the INI, if available)
$sideOf = @{
  'SkirmishUkraine'          = 'Ukraine'
  'SkirmishUkraineZelenskyy' = 'UkraineZelenskyy'
  'SkirmishUkraineHrom'      = 'UkraineHrom'
  'SkirmishUkraineMelnyk'    = 'UkraineMelnyk'
}

# ---- team dicts ----
$st = $chunk['ScriptTeams']
$w = $st.Payload
$teams = New-Object System.Collections.Generic.List[object]
while ($w -lt $st.End) {
  $pairs = [BitConverter]::ToUInt16($b,$w); $w += 2
  $d = @{}
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$w); $w += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    $key = if ($byId.ContainsKey($kid)) { $byId[$kid] } else { "k$kid" }
    switch ($typ) {
      0 { $d[$key] = [int]$b[$w]; $w += 1 }
      1 { $d[$key] = [BitConverter]::ToInt32($b,$w); $w += 4 }
      2 { $d[$key] = [BitConverter]::ToSingle($b,$w); $w += 4 }
      3 { $r = RAscii $w; $d[$key] = $r.Str; $w = $r.End }
      4 { $l = [BitConverter]::ToUInt16($b,$w); $w += 2; $w += $l*2 }
      default { throw "dict type $typ" }
    }
  }
  $teams.Add($d)
}
Emit ''
Emit ("team dicts        : " + $teams.Count)

# ---- replay the runtime chain per Ukraine side ----
$armed = New-Object System.Collections.Generic.List[string]
foreach ($t in $teams) {
  $o = [string]$t['teamOwner']
  if ($o -like 'SkirmishUkraine*' -and $t.ContainsKey('teamUnitType1') -and $t['teamUnitType1']) {
    if (-not $armed.Contains($o)) { $armed.Add($o) }
  }
}

Emit ''
Emit '================ RUNTIME RESOLUTION REPLAY ================'
Emit 'For each armed Ukraine side: which ScriptList the engine assigns (via ScriptsPlayers),'
Emit 'then for each team whether COND+startIndex resolves there and on which difficulties.'
Emit ''

$summary = New-Object System.Collections.Generic.List[string]
foreach ($side in ($armed | Sort-Object)) {
  Emit ("=== " + $side + " ===")
  $nameIdx = $names.IndexOf($side)
  if ($nameIdx -lt 0) {
    Emit '  NO ScriptsPlayers entry for this side.'
    Emit '  => prepareForMP_or_Skirmish assigns it NO list; it keeps the map''s (empty) list.'
    Emit '  => duplicateAndQualify yields an empty list; findScript cannot find any condition.'
    Emit '  => EVERY team on this side is PERMANENTLY UNBUILDABLE (Team.cpp:1145).'
    $summary.Add(($side + ': NO LIST -> 0 buildable teams'))
    Emit ''
    continue
  }
  $map = $listScripts[$nameIdx]
  if ($null -eq $map) { $map = @{} }
  Emit ("  ScriptsPlayers index " + $nameIdx + " -> list[" + $nameIdx + "] with " + $map.Count + " script(s)")
  $myTeams = @($teams | Where-Object { [string]$_['teamOwner'] -eq $side -and $_.ContainsKey('teamUnitType1') -and $_['teamUnitType1'] })
  $okEasy = 0; $okNorm = 0; $okHard = 0; $dead = 0; $total = 0
  # start index can be 0..15; the qualifier is appended, so test the representative range
  $byCond = @{}
  foreach ($t in $myTeams) {
    $cond = [string]$t['teamProductionCondition']
    if (-not $cond) { $dead++; $total++; continue }
    if (-not $byCond.ContainsKey($cond)) { $byCond[$cond] = 0 }
    $byCond[$cond]++
  }
  foreach ($cond in ($byCond.Keys | Sort-Object)) {
    # QUALIFICATION SYMMETRY: duplicateAndQualify appends the SAME start-index suffix to the
    # script names in the side's list (Scripts.cpp:1043) AND to the team's
    # teamProductionCondition (Player.cpp:948-957). So the two match at runtime exactly when the
    # side's ORIGINAL list already contains the bare condition name. Testing "<cond><slot>"
    # against the original list would be wrong for every slot.
    $resolvedAny = $map.ContainsKey($cond)
    $sawE = $resolvedAny -and ($map[$cond].E -eq 1)
    $sawN = $resolvedAny -and ($map[$cond].N -eq 1)
    $sawH = $resolvedAny -and ($map[$cond].H -eq 1)
    $n = $byCond[$cond]
    $total += $n
    if (-not $resolvedAny) { $dead += $n }
    else {
      if ($sawE) { $okEasy += $n }
      if ($sawN) { $okNorm += $n }
      if ($sawH) { $okHard += $n }
    }
    $flag = if (-not $resolvedAny) { 'NAME NOT IN LIST -> permanently dead' } else { ('found; enabled E=' + [int]$sawE + ' N=' + [int]$sawN + ' H=' + [int]$sawH) }
    Emit ("    " + $n.ToString().PadLeft(2) + " team(s) cond '" + $cond + "'  -> " + $flag)
  }
  Emit ("  TOTAL " + $total + " unit-carrying teams")
  Emit ("    buildable on EASY   : " + $okEasy + " / " + $total)
  Emit ("    buildable on NORMAL : " + $okNorm + " / " + $total)
  Emit ("    buildable on HARD   : " + $okHard + " / " + $total)
  Emit ("    permanently dead    : " + $dead + " / " + $total)
  $summary.Add(($side + ': E=' + $okEasy + '/' + $total + ' N=' + $okNorm + '/' + $total + ' H=' + $okHard + '/' + $total + ' dead=' + $dead))
  Emit ''
}

Emit '================ SUMMARY ================'
foreach ($s in $summary) { Emit ('  ' + $s) }

$verdict = 'PASS'
foreach ($s in $summary) {
  if ($s -match 'NO LIST') { $verdict = 'FAIL' }
  elseif ($s -match 'E=0/') { $verdict = 'FAIL' }
  elseif ($s -match 'dead=([1-9])') { $verdict = 'FAIL' }
}
Emit ''
Emit ('RESULT: ' + $verdict)

if ($OutFile) { [System.IO.File]::WriteAllLines($OutFile, $script:Lines); 'wrote ' + $OutFile }
else { $script:Lines | ForEach-Object { $_ } }
if ($verdict -ne 'PASS') { exit 1 } else { exit 0 }
