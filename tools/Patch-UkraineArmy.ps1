# Patch-UkraineArmy.ps1
#
# Give the Ukraine skirmish AI a real army: append unit-carrying team dicts to the
# ScriptTeams chunk (id 101) of Data\Scripts\SkirmishScripts.scb, and give the Ukraine
# sides a production-condition script they can resolve.
#
# WHY A CONDITION SCRIPT IS MANDATORY (engine source, not guesswork)
#   TeamPrototype::evaluateProductionCondition (Team.cpp:1121-1177)
#     - empty  m_productionCondition            -> m_productionConditionAlwaysFalse = true, return false
#     - script name not found                   -> same, return false
#     - script found but not enabled for the
#       player's difficulty                    -> same, return false
#   A team that fails this is NEVER built: AIPlayer::selectTeamToBuild (AIPlayer.cpp:1688-1700)
#   finds no eligible team, hiPri stays invalidPri, and it returns false. No log, no units.
#
# WHY WE CANNOT JUST REFERENCE A STOCK SCRIPT BY NAME (this was verified, not assumed)
#   Player::initFromDict (Player.cpp:895-902) hands an AI player a *duplicated* script list:
#     qualifier.format("%d", m_mpStartIndex)
#     ScriptList::duplicateAndQualify(qualifier, ...)
#   Script::duplicateAndQualify (Scripts.cpp:1043-1044) does m_scriptName.concat(qualifier),
#   i.e. it APPENDS the start index, and Player.cpp:948-957 appends the SAME suffix to the
#   team's teamProductionCondition. ScriptEngine::findScript (ScriptEngine.cpp:6309-6330) then
#   scans the LIVE sides for an exact name match. So at runtime the team asks for
#   "<cond><slot>", which exists only if the side's ORIGINAL list held exactly "<cond>".
#   Every stock faction ships ">=93 unit-carrying teams" whose conditions are its own wave
#   scripts; Ukraine ships 1 placeholder dict and 0 army teams.
#   Zero-surgery check (mod\work\aitest\CheckQualifierJackpot.ps1): NO family of existing
#   scripts exists with names differing by a trailing digit 0..7, so there is no stock script
#   that a Ukraine team could name without shipping its own copy. Proven, not assumed.
#
# THE SCRIPT WE SHIP
#   One per armed side, named exactly $COND_NAME, whose only condition is CONDITION_TRUE
#   (enum 3, nameKey 0x1603 -- both read out of real Condition chunks in this very file).
#   CONDITION_TRUE is side-agnostic by definition (`ScriptEngine.cpp:7062 return true;`) and we
#   set easy=normal=hard=1 so it passes the difficulty gate on every setting. It has NO action,
#   so it cannot perturb the match: a production condition is evaluated, never executed.
#   isActive = 0 so it never fires in the player's script loop, but findScript still finds it.
#
# THE HARD LIMIT: MAX_PLAYER_COUNT = 16
#   ScriptList::ParseScriptListDataChunk (Scripts.cpp:619-634) returns false once 16 lists have
#   been read. SidesList::prepareForMP_or_Skirmish then logs "Unable to read in skirmish scripts"
#   and RETURNS BEFORE READING ANY TEAMS, so the AI would have zero teams -- a far worse
#   instant-win regression than no army. The file already carries 14 lists, so only 2 can be
#   added. 16 is exactly legal (the 16th list is index 15, and the guard fires before the 17th).
#
# ARMING STRATEGY (this is the honest scope limit -- see AI-ARMY-TEAMS.md)
#   Default: arm SkirmishUkraine and SkirmishUkraineZelenskyy -> exactly 16 lists, legal.
#   -RepurposeDeadLists: additionally arm SkirmishUkraineHrom and SkirmishUkraineMelnyk by
#   rewriting the ScriptsPlayers entries for SkirmishGLAToxinGeneral and
#   SkirmishGLAStealthGeneral. This is the ONLY way to reach all four generals without
#   exceeding 16. It is OFF by default because it costs the stock GLA Toxin/Stealth skirmish AI
#   its army on any map that is NOT one of our 22 patched maps. On our 22 maps those two sides
#   do not exist at all (Phase 2b replaced them with Hrom/Melnyk), so it is free there.
#
# Safe by construction:
#   - the four existing Ukraine placeholder dicts are left untouched (they mirror stock exactly)
#   - every chunk other than 1, 98 and 101 is copied verbatim
#   - before writing it re-parses its own output and proves every round-trip invariant
#
# Pure ASCII. Self-verifying. Writes a timestamped .bak next to the output.
param(
  [string]$InScb  = '',
  [string]$OutScb = '',
  [switch]$RepurposeDeadLists,
  [switch]$DryRun,
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$script:Root = Split-Path $PSScriptRoot -Parent
if (-not $InScb)  { $InScb  = Join-Path $script:Root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $OutScb) { $OutScb = $InScb }

$COND_NAME     = 'Ukr AI Build Condition'
$COND_KEY_TRUE = 0x1603      # nameKey of CONDITION_TRUE, read out of real Condition chunks here
$COND_TYPE_TRUE = 3          # Condition::CONDITION_TRUE

$SIDE_BASE  = 'SkirmishUkraine'
$SIDE_ZEL   = 'SkirmishUkraineZelenskyy'
$SIDE_HROM  = 'SkirmishUkraineHrom'
$SIDE_MEL   = 'SkirmishUkraineMelnyk'
# lists that are dead weight on all 22 of our patched maps (verified: present on 0/22)
$DEAD_TOXIN = 'SkirmishGLAToxinGeneral'
$DEAD_STEAL = 'SkirmishGLAStealthGeneral'

# ---------------------------------------------------------------------------------------------
# The teams we want, per side. Templates are the verified Ukraine combat roster; workers are
# deliberately excluded. Each side gets a DIFFERENT composition so the AI army is varied.
# ---------------------------------------------------------------------------------------------
$script:TeamPlan = @(
  # --- SkirmishUkraine (base faction) -------------------------------------------------------
  @{ Owner=$SIDE_BASE; Name='teamUkrRebelSquad';    Pri=70; MaxInst=3; Units=@(@('Ukr_GLAInfantryRebel',4,6),@('Ukr_GLAInfantryRPGTrooper',2,3));                           Attack=1; Aggro=1; Desc='Infantry screen' }
  @{ Owner=$SIDE_BASE; Name='teamUkrATGMTeam';      Pri=75; MaxInst=2; Units=@(@('Ukr_GLAInfantryRPGTrooper',3,5),@('Ukr_StormVolunteer',2,3));                           Attack=1; Aggro=1; Desc='Anti-tank missile team' }
  @{ Owner=$SIDE_BASE; Name='teamUkrStormGroup';    Pri=80; MaxInst=2; Units=@(@('Ukr_StormVolunteer',4,6),@('Ukr_Sokol',1,2));                                             Attack=1; Aggro=2; Desc='Assault infantry' }
  @{ Owner=$SIDE_BASE; Name='teamUkrLightArmor';    Pri=82; MaxInst=2; Units=@(@('Ukr_GALightTank',2,3),@('Ukr_GATankScorpion',1,2));                                       Attack=1; Aggro=2; Desc='Light armour group' }
  @{ Owner=$SIDE_BASE; Name='teamUkrMechGroup';     Pri=85; MaxInst=2; Units=@(@('Ukr_GATankMarauder',2,3),@('Ukr_GAVehicleQuadCannon',1,2),@('Ukr_GLAInfantryRebel',2,3)); Attack=1; Aggro=2; Desc='Mixed mechanised group' }
  @{ Owner=$SIDE_BASE; Name='teamUkrTechnicalRaid'; Pri=72; MaxInst=2; Units=@(@('Ukr_GAVehicleTechnical',2,3),@('Ukr_GLAInfantryRebel',2,3));                              Attack=1; Aggro=2; Desc='Fast technical raid' }
  @{ Owner=$SIDE_BASE; Name='teamUkrArtillery';     Pri=88; MaxInst=1; Units=@(@('Ukr_GAVehicleHimarsTruck',1,2),@('Ukr_Vesna',1,1));                                         Attack=1; Aggro=1; Desc='Rocket artillery battery' }
  @{ Owner=$SIDE_BASE; Name='teamUkrHeavyArmor';    Pri=90; MaxInst=1; Units=@(@('Ukr_AmericaTankAbrams',2,3),@('Ukr_Bober',1,2));                                           Attack=1; Aggro=2; Desc='Main battle tank group' }

  # --- SkirmishUkraineZelenskyy -------------------------------------------------------------
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelVolunteers'; Pri=70; MaxInst=3; Units=@(@('Ukr_GLAInfantryRebel',4,6),@('Ukr_GLAInfantryAngryMob',2,4));                     Attack=1; Aggro=1; Desc='Volunteer infantry' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelATGM';       Pri=75; MaxInst=2; Units=@(@('Ukr_GLAInfantryRPGTrooper',3,4),@('Ukr_Vesna',1,1));                               Attack=1; Aggro=1; Desc='Anti-tank team' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelStorm';      Pri=80; MaxInst=2; Units=@(@('Ukr_StormVolunteer',3,5),@('Ukr_Sokol',1,2));                                     Attack=1; Aggro=2; Desc='Storm detachment' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelArmor';      Pri=83; MaxInst=2; Units=@(@('Ukr_GATankScorpion',2,3),@('Ukr_GALightTank',1,2));                                 Attack=1; Aggro=2; Desc='Armour troop' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelMech';       Pri=86; MaxInst=2; Units=@(@('Ukr_GATankMarauder',2,3),@('Ukr_GLAInfantryRebel',2,4));                             Attack=1; Aggro=2; Desc='Mechanised group' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelDrone';      Pri=78; MaxInst=2; Units=@(@('Ukr_FPVDrone',2,4),@('Ukr_GLAInfantryRebel',2,3));                                  Attack=1; Aggro=2; Desc='Drone strike element' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelHimars';     Pri=89; MaxInst=1; Units=@(@('Ukr_GAVehicleHimarsTruck',1,2),@('Ukr_GLAInfantryRPGTrooper',2,2));                Attack=1; Aggro=1; Desc='HIMARS battery' }
  @{ Owner=$SIDE_ZEL; Name='teamUkrZelAbrams';     Pri=90; MaxInst=1; Units=@(@('Ukr_AmericaTankAbrams',2,2),@('Ukr_StormVolunteer',2,3));                             Attack=1; Aggro=2; Desc='Abrams spearhead' }

  # --- SkirmishUkraineHrom (only when -RepurposeDeadLists) ----------------------------------
  @{ Owner=$SIDE_HROM; Name='teamUkrHromMilitia';  Pri=70; MaxInst=3; Units=@(@('Ukr_GLAInfantryAngryMob',4,6),@('Ukr_GLAInfantryRebel',2,4));                      Attack=1; Aggro=1; Desc='Territorial militia' }
  @{ Owner=$SIDE_HROM; Name='teamUkrHromATGM';     Pri=76; MaxInst=2; Units=@(@('Ukr_GLAInfantryRPGTrooper',3,5),@('Ukr_GLAInfantrySaboteur',1,2));                 Attack=1; Aggro=1; Desc='Anti-tank ambush team' }
  @{ Owner=$SIDE_HROM; Name='teamUkrHromRaiders';  Pri=79; MaxInst=2; Units=@(@('Ukr_GAVehicleTechnical',2,3),@('Ukr_GLAInfantryAngryMob',3,4));                     Attack=1; Aggro=2; Desc='Technical raiders' }
  @{ Owner=$SIDE_HROM; Name='teamUkrHromArmor';    Pri=84; MaxInst=2; Units=@(@('Ukr_GATankScorpion',2,3),@('Ukr_GALightTank',1,2));                                 Attack=1; Aggro=2; Desc='Armour troop' }
  @{ Owner=$SIDE_HROM; Name='teamUkrHromMech';     Pri=86; MaxInst=2; Units=@(@('Ukr_GATankMarauder',2,3),@('Ukr_GAVehicleQuadCannon',1,2));                          Attack=1; Aggro=2; Desc='Mechanised group' }
  @{ Owner=$SIDE_HROM; Name='teamUkrHromMortars';  Pri=83; MaxInst=2; Units=@(@('Ukr_Vesna',2,3),@('Ukr_GLAInfantryRPGTrooper',1,2));                                Attack=1; Aggro=1; Desc='Mortar section' }

  # --- SkirmishUkraineMelnyk (only when -RepurposeDeadLists) --------------------------------
  @{ Owner=$SIDE_MEL; Name='teamUkrMelRifles';     Pri=70; MaxInst=3; Units=@(@('Ukr_GLAInfantryRebel',4,6),@('Ukr_GLAInfantryTerrorist',1,2));                      Attack=1; Aggro=1; Desc='Rifle squads' }
  @{ Owner=$SIDE_MEL; Name='teamUkrMelATGM';       Pri=75; MaxInst=2; Units=@(@('Ukr_GLAInfantryRPGTrooper',3,4),@('Ukr_GLAInfantrySaboteur',1,1));                 Attack=1; Aggro=1; Desc='Anti-tank team' }
  @{ Owner=$SIDE_MEL; Name='teamUkrMelArmor';      Pri=84; MaxInst=2; Units=@(@('Ukr_AmericaTankAbrams',2,2),@('Ukr_GALightTank',1,2));                               Attack=1; Aggro=2; Desc='Western armour troop' }
  @{ Owner=$SIDE_MEL; Name='teamUkrMelMech';       Pri=87; MaxInst=2; Units=@(@('Ukr_GATankMarauder',2,3),@('Ukr_StormVolunteer',2,3));                              Attack=1; Aggro=2; Desc='Mechanised group' }
  @{ Owner=$SIDE_MEL; Name='teamUkrMelRecon';      Pri=77; MaxInst=2; Units=@(@('Ukr_Liutyi',1,2),@('Ukr_Bober',1,2));                                              Attack=1; Aggro=2; Desc='Recon element' }
  @{ Owner=$SIDE_MEL; Name='teamUkrMelAviation';   Pri=89; MaxInst=1; Units=@(@('Ukr_ChinaJetMIG',1,2),@('Ukr_AmericaJetF16',1,1));                                  Attack=1; Aggro=2; Desc='Aviation strike package' }
)

# =============================================================================================
# low-level helpers
# =============================================================================================
function Read-Bytes([string]$path) {
  # COMMA-WRAP IS MANDATORY. `return [byte[]](...)` is UNROLLED by PowerShell into
  # System.Object[] with 2.27M boxed bytes, making every BitConverter call ~1000x slower
  # (this stalled the first version for minutes). `return ,([byte[]]$x)` keeps Byte[].
  return ,([byte[]][System.IO.File]::ReadAllBytes($path))
}

function Get-ChunkHeader([byte[]]$b, [int]$p) {
  $sz = [BitConverter]::ToInt32($b,$p+6)
  return [pscustomobject]@{
    Id=[int][BitConverter]::ToUInt32($b,$p)
    Ver=[int][BitConverter]::ToUInt16($b,$p+4)
    Size=$sz
    Header=$p
    Payload=$p+10
    End=$p+10+$sz
  }
}

function Get-Siblings([byte[]]$b, [int]$start, [int]$end) {
  $out = New-Object System.Collections.Generic.List[object]
  $p = $start
  while ($p -lt $end) {
    if ($p + 10 -gt $end) { throw "chunk header past end at $p (end $end)" }
    $c = Get-ChunkHeader $b $p
    if ($c.Size -lt 0 -or $c.End -gt $end) { throw "chunk id $($c.Id) size $($c.Size) overruns at $p (end $end)" }
    $out.Add($c)
    $p = $c.End
  }
  if ($p -ne $end) { throw "siblings end at $p, expected $end" }
  return $out
}

function Get-TocInfo([byte[]]$b) {
  if ([System.Text.Encoding]::ASCII.GetString($b,0,4) -ne 'CkMp') { throw 'not a CkMp file' }
  $n = [BitConverter]::ToInt32($b,4)
  $p = 8
  $byId = @{}
  for ($i=0; $i -lt $n; $i++) {
    $len = [int]$b[$p]; $p++
    $name = [System.Text.Encoding]::ASCII.GetString($b,$p,$len); $p += $len
    $id = [BitConverter]::ToUInt32($b,$p); $p += 4
    $byId[[int]$id] = $name
  }
  return @{ ById=$byId; Count=$n; End=$p }
}

# =============================================================================================
# serialisers
# =============================================================================================
function Add-U16($ms,[int]$v) { $ms.WriteByte([byte]($v -band 0xFF)); $ms.WriteByte([byte](($v -shr 8) -band 0xFF)) }
function Add-U32($ms,[uint32]$v) { $ms.WriteByte([byte]($v -band 0xFF)); $ms.WriteByte([byte](($v -shr 8) -band 0xFF)); $ms.WriteByte([byte](($v -shr 16) -band 0xFF)); $ms.WriteByte([byte](($v -shr 24) -band 0xFF)) }
function Add-I32($ms,[int]$v) { Add-U32 $ms ([uint32]$v) }
function Add-Ascii($ms,[string]$s) {
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($s)
  Add-U16 $ms $bytes.Length
  if ($bytes.Length -gt 0) { $ms.Write($bytes, 0, $bytes.Length) }
}
function Set-ChunkSize([byte[]]$chunk) {
  $size = $chunk.Length - 10
  $chunk[6] = [byte]($size -band 0xFF)
  $chunk[7] = [byte](($size -shr 8) -band 0xFF)
  $chunk[8] = [byte](($size -shr 16) -band 0xFF)
  $chunk[9] = [byte](($size -shr 24) -band 0xFF)
  return $chunk
}

# one team dict, modelled on a stock team dict's key/value shape
function New-TeamDict([hashtable]$plan) {
  $ms = New-Object System.IO.MemoryStream
  $keys = New-Object System.Collections.Generic.List[object]
  $keys.Add(@{ K=102; T=3; V=$plan.Name })
  $keys.Add(@{ K=103; T=3; V=$plan.Owner })
  $keys.Add(@{ K=104; T=0; V=0 })                     # teamIsSingleton
  $keys.Add(@{ K=105; T=0; V=1 })                     # exportWithScript
  $keys.Add(@{ K=106; T=3; V=$plan.Units[0][0] })      # teamUnitType1
  $keys.Add(@{ K=107; T=1; V=[int]$plan.Pri })        # teamProductionPriority
  $n = $plan.Units.Count
  for ($i=0; $i -lt $n; $i++) {
    $typeKey = @(106,136,137,146)[$i]
    $maxKey  = @(108,110,112,114)[$i]
    $minKey  = @(109,111,113,115)[$i]
    $keys.Add(@{ K=$typeKey; T=3; V=$plan.Units[$i][0] })
    $keys.Add(@{ K=$maxKey;  T=1; V=[int]$plan.Units[$i][2] })
    $keys.Add(@{ K=$minKey;  T=1; V=[int]$plan.Units[$i][1] })
  }
  # stock teams always write the full 7-slot count block; emulate so nothing reads an absent cap
  for ($slot = $n; $slot -lt 7; $slot++) {
    $maxKey = @(108,110,112,114,116,118,120)[$slot]
    $minKey = @(109,111,113,115,117,119,121)[$slot]
    $keys.Add(@{ K=$maxKey; T=1; V=0 })
    $keys.Add(@{ K=$minKey; T=1; V=0 })
  }
  $keys.Add(@{ K=122; T=3; V=$plan.Desc })            # teamDescription
  $keys.Add(@{ K=123; T=1; V=[int]$plan.MaxInst })    # teamMaxInstances
  $keys.Add(@{ K=124; T=1; V=0 })                     # teamProductionPrioritySuccessIncrease
  $keys.Add(@{ K=125; T=1; V=-[int][math]::Floor([int]$plan.Pri / 2) })  # ...FailureDecrease
  $keys.Add(@{ K=126; T=1; V=3000 })                  # teamInitialIdleFrames
  $keys.Add(@{ K=127; T=0; V=0 })                     # teamExecutesActionsOnCreate
  $keys.Add(@{ K=128; T=1; V=1 })                     # teamDestroyedThreshold
  $keys.Add(@{ K=129; T=1; V=[int]$plan.Aggro })      # teamAggressiveness
  $keys.Add(@{ K=130; T=3; V=$COND_NAME })            # teamProductionCondition
  $keys.Add(@{ K=131; T=0; V=1 })                     # teamAutoReinforce
  $keys.Add(@{ K=132; T=0; V=[int]$plan.Attack })     # teamAttackCommonTarget
  $keys.Add(@{ K=144; T=0; V=0 })                     # teamIsAIRecruitable

  Add-U16 $ms $keys.Count
  foreach ($kv in $keys) {
    Add-U32 $ms ([uint32](($kv.K -shl 8) -bor $kv.T))
    switch ($kv.T) {
      0 { $ms.WriteByte([byte]$kv.V) }
      1 { Add-I32 $ms $kv.V }
      3 { Add-Ascii $ms ([string]$kv.V) }
      default { throw "unhandled value type $($kv.T)" }
    }
  }
  return ,([byte[]]$ms.ToArray())
}

# Condition chunk (ver 4): i32 condType, u32 nameKey, i32 numParms
function New-ConditionChunkTrue {
  $payload = New-Object System.IO.MemoryStream
  Add-I32 $payload $COND_TYPE_TRUE
  Add-U32 $payload ([uint32]$COND_KEY_TRUE)
  Add-I32 $payload 0
  $pb = [byte[]]$payload.ToArray()
  $ms = New-Object System.IO.MemoryStream
  Add-U32 $ms 6; Add-U16 $ms 4; Add-I32 $ms $pb.Length
  $ms.Write($pb,0,$pb.Length)
  return ,([byte[]]$ms.ToArray())
}

# Script chunk (ver 2): 4 ascii strings, 6 flags, i32 delay, then the OrCondition child
function New-ScriptChunkCondition([string]$name) {
  $inner = New-Object System.IO.MemoryStream
  $or = New-ConditionChunkTrue
  Add-U32 $inner 5; Add-U16 $inner 1; Add-I32 $inner $or.Length
  $inner.Write($or,0,$or.Length)
  $ib = [byte[]]$inner.ToArray()

  $ms = New-Object System.IO.MemoryStream
  Add-U32 $ms 4; Add-U16 $ms 2; Add-I32 $ms 0      # size patched below
  Add-Ascii $ms $name
  Add-Ascii $ms 'Ukraine skirmish AI production condition (CONDITION_TRUE; side agnostic)'
  Add-Ascii $ms ''
  Add-Ascii $ms ''
  $ms.WriteByte(0)                                  # isActive = 0 (never executes)
  $ms.WriteByte(1)                                  # isOneShot
  $ms.WriteByte(1)                                  # easy
  $ms.WriteByte(1)                                  # normal
  $ms.WriteByte(1)                                  # hard
  $ms.WriteByte(0)                                  # isSubroutine
  Add-I32 $ms 0                                     # delayEvaluationSeconds
  $ms.Write($ib,0,$ib.Length)
  return ,(Set-ChunkSize ([byte[]]$ms.ToArray()))
}

# ScriptList chunk (ver 1) holding exactly one condition script
function New-ConditionScriptList {
  $s = New-ScriptChunkCondition $COND_NAME
  $ms = New-Object System.IO.MemoryStream
  Add-U32 $ms 2; Add-U16 $ms 1; Add-I32 $ms 0
  $ms.Write($s,0,$s.Length)
  return ,(Set-ChunkSize ([byte[]]$ms.ToArray()))
}

function New-ChunkBytes([int]$id,[int]$ver,[byte[]]$payload) {
  $ms = New-Object System.IO.MemoryStream
  Add-U32 $ms ([uint32]$id); Add-U16 $ms $ver; Add-I32 $ms $payload.Length
  $ms.Write($payload,0,$payload.Length)
  return ,([byte[]]$ms.ToArray())
}

# =============================================================================================
# load + census
# =============================================================================================
$b = Read-Bytes $InScb
$toc = Get-TocInfo $b
$top = Get-Siblings $b $toc.End $b.Length
$byName = @{}
foreach ($c in $top) { if ($toc.ById.ContainsKey($c.Id)) { $byName[$toc.ById[$c.Id]] = $c } }
foreach ($want in @('PlayerScriptsList','ScriptsPlayers','ScriptTeams')) {
  if (-not $byName.ContainsKey($want)) { throw "missing chunk $want" }
}
$psl = $byName['PlayerScriptsList']
$sp  = $byName['ScriptsPlayers']
$st  = $byName['ScriptTeams']

$curLists = Get-Siblings $b $psl.Payload $psl.End
"current ScriptLists          : " + $curLists.Count

$q = $sp.Payload
$dictCount = [BitConverter]::ToInt32($b,$q); $q += 4
$nameCount = [BitConverter]::ToInt32($b,$q); $q += 4
$existingNames = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $nameCount; $i++) {
  $len = [BitConverter]::ToUInt16($b,$q); $q += 2
  $existingNames.Add([System.Text.Encoding]::ASCII.GetString($b,$q,$len)); $q += $len
}
"ScriptsPlayers names         : " + $existingNames.Count
if ($dictCount -ne 0) { throw 'ScriptsPlayers carries per-name dicts; this tool does not support that' }
if ($existingNames.Count -ne $curLists.Count) {
  throw ("ScriptsPlayers (" + $existingNames.Count + ") and ScriptList (" + $curLists.Count + ") counts disagree")
}
if ($q -ne $sp.End) { throw ("ScriptsPlayers has " + ($sp.End - $q) + " trailing bytes") }

# ---- decide which sides get armed, and how ----
$armSides = New-Object System.Collections.Generic.List[string]
$armSides.Add($SIDE_BASE)
$armSides.Add($SIDE_ZEL)
$appendSides = New-Object System.Collections.Generic.List[string]
$replaceMap = @{}    # existing ScriptsPlayers index -> new side name
$replacedIndices = New-Object System.Collections.Generic.List[int]

foreach ($side in $armSides) {
  if ($existingNames -contains $side) { "  already present in ScriptsPlayers: $side" }
  else { $appendSides.Add($side) }
}

if ($RepurposeDeadLists) {
  foreach ($pair in @(@($DEAD_TOXIN,$SIDE_HROM), @($DEAD_STEAL,$SIDE_MEL))) {
    $dead = $pair[0]; $live = $pair[1]
    $idx = $existingNames.IndexOf($dead)
    if ($idx -lt 0) { throw ("cannot repurpose " + $dead + ": not present in ScriptsPlayers") }
    if ($existingNames -contains $live) { "  already present, not repurposing for $live"; continue }
    $replaceMap[$idx] = $live
    $replacedIndices.Add($idx)
    $armSides.Add($live)
    "  repurpose list[$idx]: " + $dead + " -> " + $live
  }
}

$newListCount = $curLists.Count + $appendSides.Count
"lists after patch            : " + $newListCount + " (MAX_PLAYER_COUNT = 16)"
if ($newListCount -gt 16) {
  throw ("REFUSING: " + $newListCount + " ScriptLists exceeds MAX_PLAYER_COUNT (16). " +
         "ParseScriptListDataChunk returns false at 16, prepareForMP_or_Skirmish then returns " +
         "BEFORE reading teams, and the AI gets NO teams at all (instant-win regression).")
}

# ---- existing team census ----
$uq = $st.Payload
$uqEnd = $st.End
$existingTeamNames = New-Object System.Collections.Generic.HashSet[string]
while ($uq -lt $uqEnd) {
  $pairs = [BitConverter]::ToUInt16($b,$uq); $uq += 2
  $tname = ''
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$uq); $uq += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $uq += 1 }
      1 { $uq += 4 }
      2 { $uq += 4 }
      3 { $l = [BitConverter]::ToUInt16($b,$uq); $uq += 2
          $s = [System.Text.Encoding]::ASCII.GetString($b,$uq,$l); $uq += $l
          if ($kid -eq 102) { $tname = $s } }
      4 { $l = [BitConverter]::ToUInt16($b,$uq); $uq += 2; $uq += $l*2 }
      default { throw "unknown dict type $typ" }
    }
  }
  if ($uq -gt $uqEnd) { throw 'team dict walk overran chunk' }
  if ($tname) { [void]$existingTeamNames.Add($tname) }
}
if ($uq -ne $uqEnd) { throw 'team dict walk did not end exactly at chunk end' }
"existing team dicts          : " + $existingTeamNames.Count

$addTeams = New-Object System.Collections.Generic.List[object]
foreach ($plan in $script:TeamPlan) {
  if ($armSides -notcontains $plan.Owner) { continue }
  if ($existingTeamNames.Contains($plan.Name)) { "  skip (already present): " + $plan.Name; continue }
  $addTeams.Add($plan)
}
"teams to add                 : " + $addTeams.Count
foreach ($side in $armSides) {
  $c = @($addTeams | Where-Object { $_.Owner -eq $side }).Count
  "   " + $side.PadRight(28) + $c + " teams"
}
$unarmed = @('SkirmishUkraine','SkirmishUkraineZelenskyy','SkirmishUkraineHrom','SkirmishUkraineMelnyk') | Where-Object { $armSides -notcontains $_ }
foreach ($u in $unarmed) { "   NOT ARMED (no free ScriptList slot): " + $u }

if ($DryRun) {
  ''
  foreach ($s in $appendSides) { '  + append ScriptList + ScriptsPlayers entry for ' + $s }
  foreach ($idx in $replacedIndices) { '  ~ replace ScriptsPlayers[' + $idx + '] with ' + $replaceMap[$idx] }
  'RESULT: DRYRUN'
  exit 0
}
if (-not $Apply) { 'pass -DryRun to preview, -Apply to write'; exit 0 }

# =============================================================================================
# rebuild chunks 1, 98, 101
# =============================================================================================
$msPsl = New-Object System.IO.MemoryStream
for ($i=0; $i -lt $curLists.Count; $i++) {
  if ($replacedIndices -contains $i) {
    $nl = New-ConditionScriptList
    $msPsl.Write($nl,0,$nl.Length)
  } else {
    $c = $curLists[$i]
    $msPsl.Write($b, $c.Header, ($c.End - $c.Header))
  }
}
foreach ($side in $appendSides) {
  $nl = New-ConditionScriptList
  $msPsl.Write($nl,0,$nl.Length)
}
$pslChunk = New-ChunkBytes 1 $psl.Ver ([byte[]]$msPsl.ToArray())

$msSp = New-Object System.IO.MemoryStream
Add-I32 $msSp 0
Add-I32 $msSp ($existingNames.Count + $appendSides.Count)
for ($i=0; $i -lt $existingNames.Count; $i++) {
  $nm = if ($replaceMap.ContainsKey($i)) { $replaceMap[$i] } else { $existingNames[$i] }
  Add-Ascii $msSp $nm
}
foreach ($side in $appendSides) { Add-Ascii $msSp $side }
$spChunk = New-ChunkBytes 98 $sp.Ver ([byte[]]$msSp.ToArray())

$msSt = New-Object System.IO.MemoryStream
$msSt.Write($b, $st.Payload, ($st.End - $st.Payload))
foreach ($p in $addTeams) {
  $d = New-TeamDict $p
  $msSt.Write($d,0,$d.Length)
}
$stChunk = New-ChunkBytes 101 $st.Ver ([byte[]]$msSt.ToArray())

$msOut = New-Object System.IO.MemoryStream
$msOut.Write($b, 0, $psl.Header)
foreach ($c in $top) {
  if ($c.Id -eq 1)   { $msOut.Write($pslChunk,0,$pslChunk.Length); continue }
  if ($c.Id -eq 98)  { $msOut.Write($spChunk,0,$spChunk.Length); continue }
  if ($c.Id -eq 101) { $msOut.Write($stChunk,0,$stChunk.Length); continue }
  $msOut.Write($b, $c.Header, ($c.End - $c.Header))
}
$out = ,([byte[]]$msOut.ToArray())
"new file size                : " + $out.Length + " (was " + $b.Length + ", delta " + ($out.Length - $b.Length) + ")"

# =============================================================================================
# ROUND-TRIP PROOF - re-parse our own output before touching the real file
# =============================================================================================
function Assert-True([bool]$cond,[string]$msg) { if (-not $cond) { throw ("ROUND-TRIP FAIL: " + $msg) } }

$vtoc = Get-TocInfo $out
Assert-True ($vtoc.Count -eq $toc.Count) ("TOC count " + $vtoc.Count + " != " + $toc.Count)
$vtop = Get-Siblings $out $vtoc.End $out.Length
Assert-True ($vtop.Count -eq $top.Count) ("top chunk count " + $vtop.Count)
$vByName = @{}
foreach ($c in $vtop) { if ($vtoc.ById.ContainsKey($c.Id)) { $vByName[$vtoc.ById[$c.Id]] = $c } }
Assert-True ($vByName.Count -eq $byName.Count) 'chunk name set changed'

# (a) every chunk except 1/98/101 byte-identical
foreach ($c in $top) {
  if ($c.Id -eq 1 -or $c.Id -eq 98 -or $c.Id -eq 101) { continue }
  $v = $vByName[$toc.ById[$c.Id]]
  $len = $c.End - $c.Header
  Assert-True (($v.End - $v.Header) -eq $len) ("chunk " + $c.Id + " size changed")
  for ($i=0; $i -lt $len; $i++) {
    Assert-True ($out[$v.Header+$i] -eq $b[$c.Header+$i]) ("chunk " + $c.Id + " byte " + $i + " changed")
  }
}
'  (a) untouched chunks byte-identical            : ok'

# (b) ScriptLists: untouched ones byte-identical, count as planned
$vPsl = $vByName['PlayerScriptsList']
$vLists = Get-Siblings $out $vPsl.Payload $vPsl.End
Assert-True ($vLists.Count -eq ($curLists.Count + $appendSides.Count)) ("ScriptList count " + $vLists.Count)
for ($i=0; $i -lt $curLists.Count; $i++) {
  if ($replacedIndices -contains $i) { continue }
  $o = $curLists[$i]; $n = $vLists[$i]
  $len = $o.End - $o.Header
  Assert-True (($n.End-$n.Header) -eq $len) ("ScriptList[" + $i + "] size changed")
  for ($k=0; $k -lt $len; $k++) {
    Assert-True ($out[$n.Header+$k] -eq $b[$o.Header+$k]) ("ScriptList[" + $i + "] byte " + $k + " changed")
  }
}
Assert-True ($vLists.Count -le 16) 'more than 16 ScriptLists in output'
'  (b) untouched ScriptLists byte-identical       : ok'

# (c) ScriptsPlayers names as planned, no trailing bytes
$vSp = $vByName['ScriptsPlayers']
$q2 = $vSp.Payload
$vd = [BitConverter]::ToInt32($out,$q2); $q2 += 4
$vn = [BitConverter]::ToInt32($out,$q2); $q2 += 4
Assert-True ($vd -eq 0) 'ScriptsPlayers dictCount changed'
Assert-True ($vn -eq ($existingNames.Count + $appendSides.Count)) ("ScriptsPlayers nameCount " + $vn)
$vnames = New-Object System.Collections.Generic.List[string]
for ($i=0; $i -lt $vn; $i++) {
  $l = [BitConverter]::ToUInt16($out,$q2); $q2 += 2
  $vnames.Add([System.Text.Encoding]::ASCII.GetString($out,$q2,$l)); $q2 += $l
}
Assert-True ($q2 -eq $vSp.End) ('ScriptsPlayers trailing bytes ' + ($vSp.End - $q2))
for ($i=0; $i -lt $existingNames.Count; $i++) {
  $want = if ($replaceMap.ContainsKey($i)) { $replaceMap[$i] } else { $existingNames[$i] }
  Assert-True ($vnames[$i] -eq $want) ("ScriptsPlayers[" + $i + "] = '" + $vnames[$i] + "' want '" + $want + "'")
}
for ($i=0; $i -lt $appendSides.Count; $i++) {
  Assert-True ($vnames[$existingNames.Count+$i] -eq $appendSides[$i]) 'appended side name mismatch'
}
'  (c) player-name table exactly as planned       : ok'

# (d) ScriptTeams: original dicts byte-identical, walk ends exactly at chunk end
$vSt = $vByName['ScriptTeams']
$origLen = $st.End - $st.Payload
for ($i=0; $i -lt $origLen; $i++) {
  Assert-True ($out[$vSt.Payload+$i] -eq $b[$st.Payload+$i]) ("original team payload byte " + $i + " changed")
}
$w = $vSt.Payload
$wEnd = $vSt.End
$seenNames = New-Object System.Collections.Generic.HashSet[string]
$dictCountOut = 0
$origDicts = 0
$z = $st.Payload
$zLimit = $st.Payload + $origLen
while ($z -lt $zLimit) {
  $pairs = [BitConverter]::ToUInt16($b,$z); $z += 2
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$z); $z += 4
    $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $z += 1 } 1 { $z += 4 } 2 { $z += 4 }
      3 { $l = [BitConverter]::ToUInt16($b,$z); $z += 2; $z += $l }
      4 { $l = [BitConverter]::ToUInt16($b,$z); $z += 2; $z += $l*2 }
    }
  }
  $origDicts++
}
Assert-True ($z -eq $zLimit) 'original dict walk desynced'
while ($w -lt $wEnd) {
  $pairs = [BitConverter]::ToUInt16($out,$w); $w += 2
  $tn = ''
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($out,$w); $w += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $w += 1 }
      1 { $w += 4 }
      2 { $w += 4 }
      3 { $l = [BitConverter]::ToUInt16($out,$w); $w += 2
          $s = [System.Text.Encoding]::ASCII.GetString($out,$w,$l); $w += $l
          if ($kid -eq 102) { $tn = $s } }
      4 { $l = [BitConverter]::ToUInt16($out,$w); $w += 2; $w += $l*2 }
      default { throw "unknown dict type $typ in output" }
    }
  }
  Assert-True ($w -le $wEnd) 'team dict overran chunk in output'
  if ($tn) {
    Assert-True (-not $seenNames.Contains($tn)) ("duplicate team name in output: " + $tn)
    [void]$seenNames.Add($tn)
  }
  $dictCountOut++
}
Assert-True ($w -eq $wEnd) ('ScriptTeams walk ended at ' + $w + ', chunk end ' + $wEnd)
Assert-True ($dictCountOut -eq ($origDicts + $addTeams.Count)) ('dict count ' + $dictCountOut)
'  (d) ScriptTeams exact fit, originals byte-identical : ok'

# (e) our new teams decode to the intended values
$w = $vSt.Payload + $origLen
$checked = 0
while ($w -lt $wEnd) {
  $pairs = [BitConverter]::ToUInt16($out,$w); $w += 2
  $d = @{}
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($out,$w); $w += 4
    $kid = [int]($word -shr 8); $typ = [int]($word -band 0xFF)
    switch ($typ) {
      0 { $d[$kid] = [int]$out[$w]; $w += 1 }
      1 { $d[$kid] = [BitConverter]::ToInt32($out,$w); $w += 4 }
      2 { $d[$kid] = [BitConverter]::ToSingle($out,$w); $w += 4 }
      3 { $l = [BitConverter]::ToUInt16($out,$w); $w += 2
          $d[$kid] = [System.Text.Encoding]::ASCII.GetString($out,$w,$l); $w += $l }
      4 { $l = [BitConverter]::ToUInt16($out,$w); $w += 2; $w += $l*2 }
    }
  }
  $want = $null
  foreach ($p in $addTeams) { if ($p.Name -eq $d[102]) { $want = $p; break } }
  Assert-True ($null -ne $want) ('unexpected new team ' + $d[102])
  Assert-True ($d[103] -eq $want.Owner) ('owner mismatch ' + $d[102])
  Assert-True ($d[104] -eq 0) ('teamIsSingleton must be 0 ' + $d[102])
  Assert-True ($d[105] -eq 1) ('exportWithScript must be 1 ' + $d[102])
  Assert-True ($d[106] -eq $want.Units[0][0]) ('unit1 mismatch ' + $d[102])
  Assert-True ($d[107] -eq $want.Pri) ('priority mismatch ' + $d[102])
  Assert-True ($d[123] -eq $want.MaxInst) ('maxInstances mismatch ' + $d[102])
  Assert-True ($d[130] -eq $COND_NAME) ('condition mismatch ' + $d[102])
  Assert-True ($d[132] -eq $want.Attack) ('attackCommonTarget mismatch ' + $d[102])
  Assert-True ($d[108] -eq $want.Units[0][2]) ('max1 mismatch ' + $d[102])
  Assert-True ($d[109] -eq $want.Units[0][1]) ('min1 mismatch ' + $d[102])
  Assert-True ($d[125] -eq -[int][math]::Floor([int]$want.Pri / 2)) ('failureDecrease mismatch ' + $d[102])
  Assert-True (-not $d.ContainsKey(133)) ('no teamOnCreateScript allowed ' + $d[102])
  Assert-True (-not $d.ContainsKey(134)) ('no teamOnDestroyedScript allowed ' + $d[102])
  Assert-True (-not $d.ContainsKey(135)) ('no teamGenericScriptHook0 allowed ' + $d[102])
  Assert-True (-not $d.ContainsKey(141)) ('no teamGenericScriptHook1 allowed ' + $d[102])
  $checked++
}
Assert-True ($checked -eq $addTeams.Count) ('new teams verified ' + $checked)
'  (e) new team dicts decode to intended values  : ok'

# (f) every armed side's list holds a CONDITION_TRUE script, all difficulties, no action
$armedListIndices = New-Object System.Collections.Generic.List[int]
for ($i=0; $i -lt $curLists.Count; $i++) { if ($replacedIndices -contains $i) { $armedListIndices.Add($i) } }
for ($i=0; $i -lt $appendSides.Count; $i++) { $armedListIndices.Add($curLists.Count + $i) }
Assert-True ($armedListIndices.Count -eq $armSides.Count) ('armed lists ' + $armedListIndices.Count + ' vs sides ' + $armSides.Count)
foreach ($li in $armedListIndices) {
  $L = $vLists[$li]
  $kids = Get-Siblings $out $L.Payload $L.End
  Assert-True ($kids.Count -eq 1) ('list ' + $li + ' should hold exactly 1 script')
  $k = $kids[0]
  Assert-True ($k.Id -eq 4) 'expected a Script child'
  $pp = $k.Payload
  $l = [BitConverter]::ToUInt16($out,$pp); $pp += 2
  $sname = [System.Text.Encoding]::ASCII.GetString($out,$pp,$l); $pp += $l
  Assert-True ($sname -eq $COND_NAME) ('script name ' + $sname)
  foreach ($nul in 1..3) { $l2 = [BitConverter]::ToUInt16($out,$pp); $pp += 2; $pp += $l2 }
  $act = [int]$out[$pp]; $e = [int]$out[$pp+2]; $n2 = [int]$out[$pp+3]; $h = [int]$out[$pp+4]; $sub = [int]$out[$pp+5]
  $pp += 6
  $delay = [BitConverter]::ToInt32($out,$pp); $pp += 4
  Assert-True ($act -eq 0) 'condition script must not be active'
  Assert-True ($e -eq 1 -and $n2 -eq 1 -and $h -eq 1) 'condition script must be enabled on all difficulties'
  Assert-True ($sub -eq 0) 'condition script must not be a subroutine'
  Assert-True ($delay -eq 0) 'condition script delay must be 0'
  $orKids = Get-Siblings $out $pp $k.End
  Assert-True ($orKids.Count -eq 1) 'expected exactly one OrCondition'
  $oc = $orKids[0]
  Assert-True ($oc.Id -eq 5) 'expected OrCondition'
  $conds = Get-Siblings $out $oc.Payload $oc.End
  Assert-True ($conds.Count -eq 1) 'expected exactly one Condition'
  $cn = $conds[0]
  Assert-True ($cn.Id -eq 6 -and $cn.Ver -eq 4) 'expected Condition ver 4'
  $ct = [BitConverter]::ToInt32($out,$cn.Payload)
  $ck = [BitConverter]::ToUInt32($out,$cn.Payload+4)
  $np = [BitConverter]::ToInt32($out,$cn.Payload+8)
  Assert-True ($ct -eq $COND_TYPE_TRUE) ('condition type ' + $ct)
  Assert-True ($ck -eq $COND_KEY_TRUE) ('condition nameKey 0x' + $ck.ToString('X'))
  Assert-True ($np -eq 0) 'CONDITION_TRUE takes no parameters'
  Assert-True (($cn.End - $cn.Payload) -eq 12) 'CONDITION_TRUE condition must be 12 bytes'
}
'  (f) condition script = CONDITION_TRUE, all difficulties : ok'

'ROUND-TRIP: PASS - all invariants hold'

# =============================================================================================
# write
# =============================================================================================
if (Test-Path $OutScb) {
  $md5 = (Get-FileHash $OutScb -Algorithm MD5).Hash.Substring(0,8)
  $bak = $OutScb + '.bak-' + $md5
  if (-not (Test-Path $bak)) { Copy-Item $OutScb $bak -Force; 'backup written: ' + $bak }
  else { 'backup already exists: ' + $bak }
}
[System.IO.File]::WriteAllBytes($OutScb, $out)
'wrote ' + $OutScb + '  (' + $out.Length + ' bytes)'
'DONE'
