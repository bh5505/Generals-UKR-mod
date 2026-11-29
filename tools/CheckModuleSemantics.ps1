# CheckModuleSemantics.ps1
#
# STATIC ANALYSIS ONLY. Never launches the game, never touches mod\uk content.
#
# WHY THIS GATE EXISTS
#   `UkraineFaction.ini` is 49 objects / 21.5k lines. Its `Behavior =` / `Body =` / `Draw =` blocks are
#   handed to module-specific C++, and each module can reject the data. There are TWO rejection layers,
#   and they fail very differently:
#
#   (a) PARSE TIME. `INI::initFromINI` wraps every single field parse in
#       `try { ... } catch (...) { throw INIException(buff) }` (INI.cpp:1546-1556), and `INI::load`
#       wraps every whole block the same way (INI.cpp:403-416). An INIException carries the file and
#       line, so `GameEngine::init`'s `catch (INIException)` (GameEngine.cpp:722-730) RELEASE_CRASHes
#       with a USEFUL message. => a parse-time bug does NOT produce the generic message.
#
#   (b) CONSTRUCTION / POST-LOAD TIME. Module CONSTRUCTORS, `onObjectCreated`, and `loadPostProcess`
#       run OUTSIDE those wrappers - they are reached from
#       `SubsystemInterfaceList::postProcessLoadAll` (SubsystemInterface.cpp:169-175) and from object
#       creation. A `throw` there escapes to `GameEngine::init`'s `catch (...)` (GameEngine.cpp:735-738)
#       which emits the CONSTANT string "Uncaught Exception during initialization."
#       => no file, no line, no clue. This is the reported symptom.
#
#   Two further facts matter:
#     * `catch (ErrorCode ec)` (GameEngine.cpp:707-713) only acts on ERROR_INVALID_D3D; any other
#       ErrorCode is swallowed silently.
#     * `INI_INVALID_DATA` is a member of an UNNAMED enum (INI.h:68-85), so its static type is not
#       `ErrorCode` and `catch (ErrorCode)` does not match it. Bare INI errors fall to `catch (...)`.
#
#   Every rule below therefore declares which layer it belongs to:
#       [PARSE] rejects during INI load (still fatal, but the crash text names the file/line)
#       [CTOR]  rejects at/after object creation -> the useless generic message
#
# EVERY RULE CITES THE ENGINE LINE THAT JUSTIFIES IT, and every rule can fail: `-SelfTest` copies the
# target to a temp dir, injects a deliberately bad example per rule, and requires that rule to fire.
# A check that has never fired is not a check.
#
# RETAIL SAFETY: `-IniDir2` (the extracted retail tree) must come back CLEAN. A rule that fires on
# retail is a wrong rule, not a retail bug.
#
# usage:
#   powershell -ExecutionPolicy Bypass -File tools\CheckModuleSemantics.ps1
#   powershell -ExecutionPolicy Bypass -File tools\CheckModuleSemantics.ps1 -SelfTest
#   powershell -ExecutionPolicy Bypass -File tools\CheckModuleSemantics.ps1 -IniDir <dir> -Quiet

param(
  [string]$IniDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$IniDir2 = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  [string]$SrcRoot = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc',
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

# ================================================================================================
# 0. ENGINE VOCABULARY
#    Harvested from the engine source; each list names its origin. The module list is RE-DERIVED from
#    source at run time when the tree is present, so this gate does not silently rot.
# ================================================================================================

# Fallback copy of ModuleFactory::init() (GeneralsMD/.../Common/Thing/ModuleFactory.cpp:318+)
#   + W3DModuleFactory::init() (Core/.../W3DDevice/Common/Thing/W3DModuleFactory.cpp:55-91),
# harvested 2026-11-27.
$FallbackModules = @'
AutoHealBehavior GrantStealthBehavior NeutronBlastBehavior BridgeBehavior BridgeScaffoldBehavior
BridgeTowerBehavior CountermeasuresBehavior DumbProjectileBehavior PhysicsBehavior InstantDeathBehavior
SlowDeathBehavior HelicopterSlowDeathBehavior NeutronMissileSlowDeathBehavior CaveContain OpenContain
OverchargeBehavior HealContain GarrisonContain InternetHackContain TransportContain RiderChangeContain
RailedTransportContain MobNexusContain TunnelContain OverlordContain HelixContain ParachuteContain
POWTruckBehavior PrisonBehavior PropagandaCenterBehavior PropagandaTowerBehavior BunkerBusterBehavior
FireWeaponWhenDamagedBehavior FireWeaponWhenDeadBehavior GenerateMinefieldBehavior ParkingPlaceBehavior
FlightDeckBehavior PoisonedBehavior RebuildHoleBehavior SupplyWarehouseCripplingBehavior
TechBuildingBehavior MinefieldBehavior BattleBusSlowDeathBehavior JetSlowDeathBehavior RailroadBehavior
SpawnBehavior DestroyDie FXListDie CrushDie DamDie CreateCrateDie CreateObjectDie EjectPilotDie
SpecialPowerCompletionDie RebuildHoleExposeDie UpgradeDie KeepObjectDie AssistedTargetingUpdate
AutoFindHealingUpdate BaseRegenerateUpdate StealthDetectorUpdate StealthUpdate DeletionUpdate
SmartBombTargetHomingUpdate DynamicShroudClearingRangeUpdate DeployStyleAIUpdate
AssaultTransportAIUpdate HordeUpdate ToppleUpdate EnemyNearUpdate LifetimeUpdate RadiusDecalUpdate
EMPUpdate LeafletDropBehavior AutoDepositUpdate WeaponBonusUpdate MissileAIUpdate NeutronMissileUpdate
FireSpreadUpdate FireWeaponUpdate FlammableUpdate FloatUpdate TensileFormationUpdate HeightDieUpdate
ChinookAIUpdate JetAIUpdate AIUpdateInterface SupplyTruckAIUpdate DeliverPayloadAIUpdate
HackInternetAIUpdate DynamicGeometryInfoUpdate FirestormDynamicGeometryInfoUpdate LaserUpdate
PointDefenseLaserUpdate CleanupHazardUpdate CommandButtonHuntUpdate PilotFindVehicleUpdate DemoTrapUpdate
ParticleUplinkCannonUpdate SpectreGunshipUpdate SpectreGunshipDeploymentUpdate BaikonurLaunchPower
BattlePlanUpdate ProjectileStreamUpdate QueueProductionExitUpdate RepairDockUpdate PrisonDockUpdate
RailedTransportDockUpdate DefaultProductionExitUpdate SpawnPointProductionExitUpdate SpyVisionUpdate
SlavedUpdate MobMemberSlavedUpdate OCLUpdate SpecialAbilityUpdate MissileLauncherBuildingUpdate
SupplyCenterProductionExitUpdate SupplyCenterDockUpdate SupplyWarehouseDockUpdate DozerAIUpdate
POWTruckAIUpdate RailedTransportAIUpdate ProductionUpdate ProneUpdate StickyBombUpdate
FireOCLAfterWeaponCooldownUpdate HijackerUpdate StructureToppleUpdate StructureCollapseUpdate BoneFXUpdate
RadarUpdate AnimationSteeringUpdate TransportAIUpdate WanderAIUpdate WaveGuideUpdate WorkerAIUpdate
PowerPlantUpdate CheckpointUpdate CostModifierUpgrade ActiveShroudUpgrade ArmorUpgrade CommandSetUpgrade
GrantScienceUpgrade PassengersFireUpgrade StatusBitsUpgrade SubObjectsUpgrade StealthUpgrade RadarUpgrade
PowerPlantUpgrade LocomotorSetUpgrade ObjectCreationUpgrade ReplaceObjectUpgrade ModelConditionUpgrade
UnpauseSpecialPowerUpgrade WeaponBonusUpgrade WeaponSetUpgrade ExperienceScalarUpgrade MaxHealthUpgrade
LockWeaponCreate PreorderCreate SupplyCenterCreate SupplyWarehouseCreate SpecialPowerCreate
GrantUpgradeCreate VeterancyGainCreate BoneFXDamage TransitionDamageFX FireWeaponCollide SquishCollide
HealCrateCollide MoneyCrateCollide ShroudCrateCollide UnitCrateCollide VeterancyCrateCollide
ConvertToCarBombCrateCollide ConvertToHijackedVehicleCrateCollide SabotageCommandCenterCrateCollide
SabotageFakeBuildingCrateCollide SabotageInternetCenterCrateCollide SabotageMilitaryFactoryCrateCollide
SabotagePowerPlantCrateCollide SabotageSuperweaponCrateCollide SabotageSupplyCenterCrateCollide
SabotageSupplyDropzoneCrateCollide SalvageCrateCollide InactiveBody ActiveBody HighlanderBody ImmortalBody
StructureBody HiveStructureBody UndeadBody CashHackSpecialPower DefectorSpecialPower
DemoralizeSpecialPower OCLSpecialPower FireWeaponPower SpecialAbility SpyVisionSpecialPower CashBountyPower
CleanupAreaPower AnimatedParticleSysBoneClientUpdate SwayClientUpdate BeaconClientUpdate
W3DDefaultDraw W3DDebrisDraw W3DModelDraw W3DLaserDraw W3DOverlordTankDraw W3DOverlordTruckDraw
W3DOverlordAircraftDraw W3DProjectileStreamDraw W3DPoliceCarDraw W3DRopeDraw W3DScienceModelDraw
W3DSupplyDraw W3DDependencyModelDraw W3DTankDraw W3DTruckDraw W3DTracerDraw W3DTankTruckDraw
W3DTreeDraw W3DPropDraw
'@ -split '\s+' | Where-Object { $_ }

# Body modules carry MODULEINTERFACE_BODY. `Body = <name>` REQUIRES that interface
# (ThingTemplate.cpp:565-573) and every other module keyword FORBIDS it (ThingTemplate.cpp:575-584).
$BodyModules = @('ActiveBody','StructureBody','ImmortalBody','InactiveBody','HiveStructureBody',
                 'UndeadBody','HighlanderBody')

# TheDeathNames[] - Core/GameEngine/Include/GameLogic/Damage.h:199-224, kept in sync with the enum at
# :166-195. `INI::parseDeathTypeFlags` (INI.cpp:1932-1963) runs every +/-name through
# `scanIndexList(token, TheDeathNames)`; a miss throws (INI.cpp:1734-1737).
$DeathNames = @('NORMAL','NONE','CRUSHED','BURNED','EXPLODED','POISONED','TOPPLED','FLOODED','SUICIDED',
                'LASERED','DETONATED','SPLATTED','POISONED_BETA','EXTRA_2','EXTRA_3','EXTRA_4','EXTRA_5',
                'EXTRA_6','EXTRA_7','EXTRA_8','POISONED_GAMMA')

# TheSlowDeathPhaseNames[] - GeneralsMD/.../GameLogic/Module/SlowDeathBehavior.h:58-65. The phase word
# is the FIRST token of FX / OCL / Weapon and is scanned with scanIndexList
# (SlowDeathBehavior.cpp:81-121).
$SlowDeathPhases = @('INITIAL','MIDPOINT','FINAL')

# TheWeaponSlotTypeNames[] - GeneralsMD/.../GameLogic/WeaponSet.h:54-62. `parseTWS`
# (TurretAI.cpp:217-225) sets one bit per token.
$WeaponSlots = @('PRIMARY','SECONDARY','TERTIARY')

# TheLocomotorSetNames[] - AIUpdate.h:97-109.
$LocoSets = @('SET_NORMAL','SET_NORMAL_UPGRADED','SET_FREEFALL','SET_WANDER','SET_PANIC','SET_TAXIING',
              'SET_SUPERSONIC','SET_SLUGGISH')

# ---- module registry (re-derived from source when available) ----
$ModuleSet = New-Object System.Collections.Generic.HashSet[string]
foreach ($m in $FallbackModules) { [void]$ModuleSet.Add($m) }
$srcDerived = $false
if (Test-Path $SrcRoot) {
  $mf = Get-ChildItem $SrcRoot -Recurse -Filter 'ModuleFactory.cpp' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -like '*GeneralsMD*' } | Select-Object -First 1
  if ($mf) {
    $derived = New-Object System.Collections.Generic.HashSet[string]
    foreach ($mm in [regex]::Matches([IO.File]::ReadAllText($mf.FullName), 'addModule\(\s*(\w+)\s*\)')) {
      [void]$derived.Add($mm.Groups[1].Value)
    }
    $w3d = Get-ChildItem $SrcRoot -Recurse -Filter 'W3DModuleFactory.cpp' -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($w3d) {
      foreach ($mm in [regex]::Matches([IO.File]::ReadAllText($w3d.FullName), 'addModule\(\s*(\w+)\s*\)')) {
        [void]$derived.Add($mm.Groups[1].Value)
      }
    }
    if ($derived.Count -gt 100) { $ModuleSet = $derived; $srcDerived = $true }
  }
}

# ================================================================================================
# 1. INI STRUCTURE PARSER
#
#    Two facts about these files drive the design:
#      (1) A block can open on a line that ALSO carries '=': `ConditionState = NONE` opens a block
#          whose body holds `Model = ...`. So "has '=' => plain field" is WRONG.
#      (2) The files are consistently indented: an opener sits at indent I, its body at I+2, and the
#          matching `End` returns to I.
#
#    Scope is therefore decided by INDENTATION. A block's extent is found by scanning forward to the
#    first `End` whose indent equals the opener's indent. This handles ConditionState-style openers,
#    nested Turret blocks, and Object/ObjectReskin bodies uniformly.
# ================================================================================================
function Get-Indent {
  param([string]$Line)
  $n = 0
  while ($n -lt $Line.Length) {
    $ch = $Line[$n]
    if ($ch -eq ' ')      { $n++ }
    elseif ($ch -eq "`t") { $n += 2 }   # tabs are forbidden (INI.cpp:497); normalise so we still parse
    else { break }
  }
  return $n
}

function Read-IniStructure {
  param([string]$Path)

  # ---- tokenise in ONE pass ----
  #   These INI files are strictly indented: an opener sits at indent I, its body at I+2, and the
  #   matching `End` is back at I. Two consequences the parser must respect:
  #     * a block opener can ALSO carry a value (`ConditionState = NONE`), so "has '=' => plain field"
  #       mis-parses every W3DModelDraw block;
  #     * a module block can be EMPTY (`Behavior = AIUpdateInterface ModuleTag_04` immediately followed
  #       by `End`), so "a block always has a deeper next line" is false and must not be used.
  #   Scope is therefore decided purely by the `End` stack matched on indent.
  $raw = [IO.File]::ReadAllLines($Path)
  $fileName = Split-Path $Path -Leaf

  # Row record is a plain 6-slot object[] - [pscustomobject] allocation dominates the runtime of this
  # gate (measured 52s vs 12s for 1.4M rows), and the fields are positional so nothing is lost.
  $rows = New-Object System.Collections.Generic.List[object]
  $rxField = New-Object System.Text.RegularExpressions.Regex('^([A-Za-z_0-9]+)\s*=\s*(.*)$')
  for ($i = 0; $i -lt $raw.Count; $i++) {
    $t  = $raw[$i]
    $sc = $t.IndexOf(';')                       # ';' terminates the line (INI.cpp:486-492)
    if ($sc -ge 0) { $t = $t.Substring(0, $sc) }
    $body = $t.Trim()
    if ($body -eq '') { continue }
    $ind = 0
    while ($ind -lt $t.Length -and ($t[$ind] -eq ' ' -or $t[$ind] -eq "`t")) { $ind++ }
    $isEnd = ($body -eq 'End' -or $body -ieq 'end')
    $k = ''; $v = ''
    if (-not $isEnd) {
      $mm = $rxField.Match($body)
      if ($mm.Success) { $k = $mm.Groups[1].Value; $v = $mm.Groups[2].Value.Trim() }
    }
    # 0=No 1=Indent 2=Body 3=Key 4=Value 5=IsEnd
    $rows.Add([object[]]@(($i + 1), $ind, $body, $k, $v, $isEnd))
  }

  $objects = New-Object System.Collections.Generic.List[object]
  $frames  = New-Object System.Collections.Generic.List[object]
  $blockNames = @('Turret','AltTurret','WeaponSet','WeaponSetConditions')

  for ($ri = 0; $ri -lt $rows.Count; $ri++) {
    $row  = $rows[$ri]
    $rNo  = $row[0]; $rInd = $row[1]; $rBody = $row[2]; $rKey = $row[3]; $rVal = $row[4]; $rEnd = $row[5]

    # ---- `End` closes the innermost frame that was opened at this indent or deeper ----
    if ($rEnd) {
      while ($frames.Count -gt 0 -and $frames[$frames.Count - 1].Indent -ge $rInd) {
        $frames.RemoveAt($frames.Count - 1)
      }
      continue
    }

    $top = if ($frames.Count -gt 0) { $frames[$frames.Count - 1] } else { $null }

    # ---- object declaration: only meaningful at the outermost level ----
    if (-not $top -and $rBody -match '^(?i)(Object|ObjectReskin)\s+([A-Za-z_0-9]+)(?:\s+([A-Za-z_0-9]+))?') {
      $obj = [pscustomobject]@{
        Name = $matches[2]; Kind = $matches[1]; ReskinFrom = $matches[3]
        File = $fileName; Start = $rNo
        Modules = New-Object System.Collections.Generic.List[object]
        Fields  = New-Object System.Collections.Generic.List[object]
      }
      $objects.Add($obj)
      $frames.Add([pscustomobject]@{ Kind = 'Object'; Indent = $rInd; Obj = $obj; Mod = $null; Block = $null })
      continue
    }
    if (-not $top) { continue }

    # ---- module header: directly inside an object body ----
    if ($top.Kind -eq 'Object' -and $rKey -match '^(?i)(Behavior|Body|Draw|ClientUpdate)$' -and $rVal) {
      $parts = $rVal.Split([char[]]" `t", [System.StringSplitOptions]::RemoveEmptyEntries)
      $mod = [pscustomobject]@{
        File = $fileName; Line = $rNo; Indent = $rInd
        Kind = $rKey; Name = $parts[0]
        Tag  = if ($parts.Count -gt 1) { $parts[1] } else { $null }
        Object = $top.Obj.Name
        Fields = New-Object System.Collections.Generic.List[object]
        Blocks = New-Object System.Collections.Generic.List[object]
      }
      $top.Obj.Modules.Add($mod)
      $frames.Add([pscustomobject]@{ Kind = 'Module'; Indent = $rInd; Obj = $top.Obj; Mod = $mod; Block = $null })
      continue
    }

    # ---- a recognised nested block inside a module ----
    #   The opener may be bare (`Turret`) or carry a value (`ConditionState = NONE`); the block name is
    #   the Key when there is one, else the first token of the line.
    $openName = if ($rKey -ne '') { $rKey } else { $rBody.Split([char[]]" `t", [System.StringSplitOptions]::RemoveEmptyEntries)[0] }
    if ($top.Kind -eq 'Module' -and $blockNames -contains $openName) {
      $blk = [pscustomobject]@{
        Name = $openName; Line = $rNo; Indent = $rInd
        Fields = New-Object System.Collections.Generic.List[object]
      }
      $top.Mod.Blocks.Add($blk)
      $frames.Add([pscustomobject]@{ Kind = 'Block'; Indent = $rInd; Obj = $top.Obj; Mod = $top.Mod; Block = $blk })
      continue
    }

    # ---- plain value line: record into the innermost container ----
    if ($rKey -ne '') {
      switch ($top.Kind) {
        'Block'  { $top.Block.Fields.Add([pscustomobject]@{ Key = $rKey; Value = $rVal; Line = $rNo }) }
        'Module' { $top.Mod.Fields.Add([pscustomobject]@{ Key = $rKey; Value = $rVal; Line = $rNo }) }
        'Object' { $top.Obj.Fields.Add([pscustomobject]@{ Key = $rKey; Value = $rVal; Line = $rNo }) }
      }
      continue
    }

    # ---- any other block opener (ConditionState, WeaponSet, ArmorSet, ...): push a frame so its `End`
    #   is consumed and nothing inside is mistaken for a field of the enclosing module. WeaponSet in
    #   particular is an OBJECT-level block (ThingTemplate.cpp:200) whose `Weapon = SLOT Name` lines
    #   would otherwise be misread as module fields - which is exactly the bug earlier drafts had.
    if ($top.Kind -eq 'Object') {
      $frames.Add([pscustomobject]@{ Kind = 'Other'; Indent = $rInd; Obj = $top.Obj; Mod = $null; Block = $null })
    } else {
      $frames.Add([pscustomobject]@{ Kind = 'Other'; Indent = $rInd; Obj = $top.Obj; Mod = $top.Mod; Block = $top.Block })
    }
  }

  return $objects
}
# ================================================================================================
# 2. RULES
# ================================================================================================
function New-Finding {
  param($Rule,$Cite,$Kind,$Sev,$File,$Line,$Obj,$Msg,$Fix)
  [pscustomobject]@{ Rule=$Rule; Cite=$Cite; Kind=$Kind; Sev=$Sev; File=$File; Line=$Line
                     Obj=$Obj; Msg=$Msg; Fix=$Fix }
}

function Invoke-Rules {
  param($Objects)

  $out = New-Object System.Collections.Generic.List[object]

  foreach ($o in $Objects) {

    # R1 [CTOR] module name must be registered
    #   ModuleFactory.cpp:610-620: findModuleTemplate returns nullptr on a miss (after DEBUG_CRASH).
    #   ModuleFactory.cpp:579-593: newModuleDataFromINI returns that nullptr.
    #   ThingTemplate.cpp:625: `data->isAiModuleData()` dereferences nullptr -> access violation.
    foreach ($m in $o.Modules) {
      if (-not $ModuleSet.Contains($m.Name)) {
        $out.Add((New-Finding 'R1-module-registered' 'ModuleFactory.cpp:610-620 + ThingTemplate.cpp:625' 'CTOR' 'FATAL' `
          $m.File $m.Line $o.Name "module '$($m.Name)' is not registered by ModuleFactory::init / W3DModuleFactory::init; findModuleTemplate returns nullptr and ThingTemplate::parseModuleName then dereferences it (access violation, no message)" `
          "use a registered module name (see the module list in tools\CheckModuleFields.ps1)"))
      }
    }

    # R2 [PARSE] every module header needs a module tag
    #   ThingTemplate.cpp:542-554: the tag is required, and getNextToken() throws when absent; the
    #   throw is wrapped into an INIException at INI.cpp:1546-1556.
    foreach ($m in $o.Modules) {
      if (-not $m.Tag) {
        $out.Add((New-Finding 'R2-module-tag-required' 'ThingTemplate.cpp:542-554' 'PARSE' 'FATAL' `
          $m.File $m.Line $o.Name "module '$($m.Name)' has no module tag" `
          "add a unique tag: '$($m.Kind) = $($m.Name) ModuleTag_XX'"))
      }
    }

    # R3 [PARSE] module tags must be unique within one object
    #   ThingTemplate.cpp:331-354: "there must be a module tag present, and it must be unique across
    #   all module infos for this thing template"; on collision it throws INI_INVALID_DATA. During INI
    #   load that is wrapped into an INIException (INI.cpp:403-416).
    $byTag = @{}
    foreach ($m in $o.Modules) {
      if (-not $m.Tag) { continue }
      $t = $m.Tag.ToUpper()
      if ($byTag.ContainsKey($t)) {
        $first = $byTag[$t]
        $out.Add((New-Finding 'R3-duplicate-module-tag' 'ThingTemplate.cpp:331-354' 'PARSE' 'FATAL' `
          $m.File $m.Line $o.Name "module tag '$($m.Tag)' reused on '$($m.Name)'; first used at line $($first.Line) by '$($first.Name)' - tags must be unique within an object" `
          "rename to a unique tag, e.g. $($m.Tag)_$($m.Name)"))
      } else { $byTag[$t] = $m }
    }

    # R4 [PARSE] `Body =` must name a body module, and only `Body =` may
    #   ThingTemplate.cpp:565-573 (the special `Body` field, userData 999): requires
    #   MODULEINTERFACE_BODY, else "Only Body allowed here".
    #   ThingTemplate.cpp:575-584 (any other module keyword): forbids it, else "No Body allowed here".
    foreach ($m in $o.Modules) {
      $isBodyMod = $BodyModules -contains $m.Name
      if ($m.Kind -ieq 'Body' -and -not $isBodyMod) {
        $out.Add((New-Finding 'R4-body-field-type' 'ThingTemplate.cpp:565-573' 'PARSE' 'FATAL' `
          $m.File $m.Line $o.Name "'Body = $($m.Name)' but '$($m.Name)' is not a body module -> 'Only Body allowed here'" `
          "use Body = ActiveBody / StructureBody / ImmortalBody / HiveStructureBody"))
      }
      if ($m.Kind -ine 'Body' -and $isBodyMod) {
        $out.Add((New-Finding 'R4-body-field-type' 'ThingTemplate.cpp:575-584' 'PARSE' 'FATAL' `
          $m.File $m.Line $o.Name "'$($m.Kind) = $($m.Name)' but body modules must be declared as 'Body =' -> 'No Body allowed here'" `
          "change '$($m.Kind) = $($m.Name)' to 'Body = $($m.Name)'"))
      }
    }

    # R5 [CTOR] every Turret / AltTurret needs a non-empty ControlledWeaponSlots
    #   TurretAIData::m_turretWeaponSlots is initialised to 0 (TurretAI.cpp:204) and
    #   TurretAI::TurretAI throws INI_INVALID_DATA when it is still 0 (TurretAI.cpp:302-308). The turret
    #   is constructed from AIUpdateInterface's constructor (AIUpdate.cpp:292) at object creation, i.e.
    #   AFTER INI load, so there is no INIException wrapper -> the generic crash string.
    #   parseTWS also scanIndexLists each slot name (TurretAI.cpp:217-225).
    foreach ($m in $o.Modules) {
      if ($m.Name -notmatch 'AIUpdate') { continue }
      foreach ($blk in ($m.Blocks | Where-Object { $_.Name -in @('Turret','AltTurret') })) {
        $cws = @($blk.Fields | Where-Object { $_.Key -ieq 'ControlledWeaponSlots' })
        if ($cws.Count -eq 0) {
          $out.Add((New-Finding 'R5-turret-needs-slots' 'TurretAI.cpp:302-308 (+:204, AIUpdate.cpp:292)' 'CTOR' 'FATAL' `
            $m.File $blk.Line $o.Name "'$($blk.Name)' has no ControlledWeaponSlots; m_turretWeaponSlots stays 0 and TurretAI::TurretAI throws" `
            "add 'ControlledWeaponSlots = PRIMARY' inside the $($blk.Name) block"))
          continue
        }
        foreach ($f in $cws) {
          $toks = @($f.Value -split '\s+' | Where-Object { $_ })
          if ($toks.Count -eq 0) {
            $out.Add((New-Finding 'R5-turret-needs-slots' 'TurretAI.cpp:302-308' 'CTOR' 'FATAL' `
              $m.File $f.Line $o.Name "'ControlledWeaponSlots' is empty; the mask stays 0 and TurretAI::TurretAI throws" `
              "set it to PRIMARY, or to the slots the turret really drives"))
          }
          foreach ($t in $toks) {
            if ($WeaponSlots -notcontains $t.ToUpper()) {
              $out.Add((New-Finding 'R5-turret-bad-slot' 'TurretAI.cpp:217-225 (scanIndexList of TheWeaponSlotTypeNames)' 'PARSE' 'FATAL' `
                $m.File $f.Line $o.Name "'$t' is not a weapon slot; scanIndexList throws INI_INVALID_DATA" `
                "use one of PRIMARY / SECONDARY / TERTIARY"))
            }
          }
        }
      }
    }

    # R6 was REMOVED after testing against retail.
    #   Draft rule: "a Turret that aims a slot no WeaponSet fills is dead configuration".
    #   Retail routinely declares placeholder slots it never fills - e.g. AmericaFireBase
    #   (FactionBuilding.ini) has `ControlledWeaponSlots = PRIMARY SECONDARY TERTIARY` with only a
    #   PRIMARY weapon, and CINE_CarLuxury03 (CivilianUnit.ini:3018) does the same. Retail is the
    #   reference for "valid", so the rule was wrong, not retail. 32 retail hits, 0 live hits: nothing
    #   of value was lost by dropping it.

    # R7 [CTOR] SlowDeathBehavior ProbabilityModifier must be >= 1
    #   SlowDeathBehavior.cpp:159-163 throws INI_INVALID_DATA from the CONSTRUCTOR, which runs at object
    #   creation - outside every INI wrapper.
    foreach ($m in ($o.Modules | Where-Object { $_.Name -ieq 'SlowDeathBehavior' })) {
      foreach ($f in ($m.Fields | Where-Object { $_.Key -ieq 'ProbabilityModifier' })) {
        $v = 0
        if ([int]::TryParse($f.Value, [ref]$v) -and $v -lt 1) {
          $out.Add((New-Finding 'R7-probability-modifier' 'SlowDeathBehavior.cpp:159-163' 'CTOR' 'FATAL' `
            $m.File $f.Line $o.Name "ProbabilityModifier = $v is < 1; the ctor throws" `
            "use 1 or more (retail uses 5..411; the built-in default is 10)"))
        }
      }
    }

    # R8 [PARSE] death-effect phase must be INITIAL / MIDPOINT / FINAL
    #   `parseFX` / `parseOCL` / `parseWeapon` take the FIRST token as the phase and scanIndexList it
    #   against TheSlowDeathPhaseNames (SlowDeathBehavior.cpp:81-121, array at
    #   SlowDeathBehavior.h:58-65).
    #   SCOPE IS EXACTLY ONE MODULE, and that is not a guess: SlowDeathBehavior is the only module
    #   whose FX/OCL/Weapon parser takes a phase word. Verified by reading each candidate's
    #   buildFieldParse:
    #     * InstantDeathBehavior (InstantDeathBehavior.cpp:61-88) takes a bare FXList/OCL/Weapon name,
    #       no phase - retail has `FX = FX_GenericMissileDeath` (GC_Chem_GLAUnits.ini:45).
    #     * JetSlowDeathBehavior (JetSlowDeathBehavior.cpp:82-115) uses FXOnGroundDeath / FXInitialDeath /
    #       FXSecondary / FXHitGround / FXFinalBlowUp - different field names entirely.
    #     * FireWeaponWhenDeadBehavior (FireWeaponWhenDeadBehavior.h:54-67) has StartsActive /
    #       DeathWeapon only.
    #     * FXListDie, CreateObjectDie, DestroyDie and friends add no FX/OCL/Weapon field at all.
    #   `Weapon = PRIMARY <name>` is also a WeaponSet field with a completely different meaning, which
    #   is why this is a single-module rule rather than a name-based heuristic.
    foreach ($m in ($o.Modules | Where-Object { $_.Name -ieq 'SlowDeathBehavior' })) {
      foreach ($f in ($m.Fields | Where-Object { $_.Key -iin @('FX','OCL','Weapon') })) {
        $toks = @($f.Value -split '\s+' | Where-Object { $_ })
        if ($toks.Count -eq 0) { continue }
        if ($SlowDeathPhases -notcontains $toks[0].ToUpper()) {
          $out.Add((New-Finding 'R8-death-phase-token' 'SlowDeathBehavior.cpp:81-121 + SlowDeathBehavior.h:58-65' 'PARSE' 'FATAL' `
            $m.File $f.Line $o.Name "$($f.Key) starts with '$($toks[0])', which is not INITIAL/MIDPOINT/FINAL; scanIndexList throws" `
            "prefix the effect with a phase: '$($f.Key) = INITIAL $($toks[0])'"))
        }
      }
    }

    # R9 [PARSE] DeathTypes tokens must exist in TheDeathNames
    #   INI::parseDeathTypeFlags (INI.cpp:1932-1963) accepts ALL / NONE / +NAME / -NAME, and runs every
    #   name through scanIndexList(TheDeathNames) (Damage.h:199-224). Anything else -> INI_UNKNOWN_TOKEN.
    foreach ($m in $o.Modules) {
      foreach ($f in ($m.Fields | Where-Object { $_.Key -ieq 'DeathTypes' })) {
        foreach ($t in @($f.Value -split '\s+' | Where-Object { $_ })) {
          $bare = $t
          if ($t.Length -gt 0 -and ($t[0] -eq '+' -or $t[0] -eq '-')) { $bare = $t.Substring(1) }
          if ($bare -ieq 'ALL' -or $bare -ieq 'NONE') { continue }
          if ($DeathNames -notcontains $bare.ToUpper()) {
            $out.Add((New-Finding 'R9-deathtypes-token' 'INI.cpp:1932-1963 + Damage.h:199-224' 'PARSE' 'FATAL' `
              $m.File $f.Line $o.Name "DeathTypes token '$t' is not in TheDeathNames" `
              "valid names: $($DeathNames -join ' ')"))
          }
        }
      }
    }

    # R10 [PARSE] PhysicsBehavior Mass must be > 0
    #   PhysicsUpdate.cpp:168 registers Mass with INI::parsePositiveNonZeroReal, which throws
    #   INI_INVALID_DATA when the value is <= 0 (INI.cpp:602-612).
    foreach ($m in ($o.Modules | Where-Object { $_.Name -ieq 'PhysicsBehavior' })) {
      foreach ($f in ($m.Fields | Where-Object { $_.Key -ieq 'Mass' })) {
        $v = 0.0
        if (-not [double]::TryParse($f.Value, [ref]$v) -or $v -le 0) {
          $out.Add((New-Finding 'R10-physics-mass' 'PhysicsUpdate.cpp:168 + INI.cpp:602-612' 'PARSE' 'FATAL' `
            $m.File $f.Line $o.Name "Mass = '$($f.Value)' is not positive; parsePositiveNonZeroReal throws" `
            "use a positive mass (retail vehicles 40..500, infantry 5)"))
        }
      }
    }

    # R11 [CTOR] SpawnBehavior needs at least one SpawnTemplateName
    #   SpawnBehavior.cpp:64-65 does `m_templateNameIterator = ...begin(); m_spawnTemplate =
    #   findTemplate(*m_templateNameIterator);` from the CONSTRUCTOR, with no empty check: an empty
    #   vector dereferences end().
    foreach ($m in ($o.Modules | Where-Object { $_.Name -ieq 'SpawnBehavior' })) {
      $tmpls = @($m.Fields | Where-Object { $_.Key -ieq 'SpawnTemplateName' -and $_.Value })
      if ($tmpls.Count -eq 0) {
        $out.Add((New-Finding 'R11-spawn-needs-template' 'SpawnBehavior.cpp:64-65' 'CTOR' 'FATAL' `
          $m.File $m.Line $o.Name "SpawnBehavior has no SpawnTemplateName; the ctor dereferences begin() of an empty vector" `
          "add 'SpawnTemplateName = <ObjectName>'"))
      }
    }

    # R12 was REMOVED after testing against retail.
    #   Draft rule: "HiveStructureBody requires an explicit SpawnBehavior".
    #   It fired on retail AmericaFireBase (FactionBuilding.ini:34494), which declares
    #   `Body = HiveStructureBody` and inherits a SpawnBehavior from its base object. Retail is the
    #   reference for "valid", so the rule was wrong, not retail.

    # R13 [CTOR] BoneFXUpdate requires BoneFXDamage on the same object
    #   BoneFXUpdate::onObjectCreated (BoneFXUpdate.cpp:96-106) looks up "BoneFXDamage" and throws
    #   INI_INVALID_DATA when it is missing. onObjectCreated runs after construction, still outside the
    #   INI wrappers.
    $hasBoneDmg = @($o.Modules | Where-Object { $_.Name -ieq 'BoneFXDamage' }).Count -gt 0
    foreach ($m in ($o.Modules | Where-Object { $_.Name -ieq 'BoneFXUpdate' })) {
      if (-not $hasBoneDmg) {
        $out.Add((New-Finding 'R13-bonefx-needs-damage' 'BoneFXUpdate.cpp:96-106' 'CTOR' 'FATAL' `
          $m.File $m.Line $o.Name "BoneFXUpdate requires a BoneFXDamage module on the same object" `
          "add 'Behavior = BoneFXDamage ModuleTag_XX'"))
      }
    }

    # R14 [CTOR] DockUpdate NumberApproachPositions must be -1 or >= 1
    #   DockUpdate.cpp:84-98 sizes three vectors with resize(m_numberApproachPositions) unless the value
    #   is exactly DYNAMIC_APPROACH_VECTOR_FLAG == -1 (DockUpdate.h:45). Any other negative value becomes
    #   a huge size_t and resize throws std::length_error / std::bad_alloc - neither an ErrorCode nor an
    #   INIException -> `catch (...)` -> the generic message. The ctor runs at object creation.
    foreach ($m in ($o.Modules | Where-Object { $_.Name -match 'DockUpdate$' })) {
      foreach ($f in ($m.Fields | Where-Object { $_.Key -ieq 'NumberApproachPositions' })) {
        $v = 0
        if ([int]::TryParse($f.Value, [ref]$v) -and $v -ne -1 -and $v -lt 1) {
          $out.Add((New-Finding 'R14-dock-approach-count' 'DockUpdate.cpp:84-98 + DockUpdate.h:45' 'CTOR' 'FATAL' `
            $m.File $f.Line $o.Name "NumberApproachPositions = $v; only -1 (dynamic) or >= 1 is legal, otherwise resize() throws std::length_error" `
            "use -1 for a boneless/infinite dock, or a positive count"))
        }
      }
    }

    # R15 [CTOR] upgrade-module TriggeredBy must name a real Upgrade
    #   UpgradeMuxData::getUpgradeActivationMasks (Module.cpp:267-296) resolves each activation name with
    #   TheUpgradeCenter->findUpgrade and throws INI_INVALID_DATA when it is missing. It is reached from
    #   loadPostProcess / upgrade time - after the INI wrappers.
    #   EXCEPTION: the Veterancy upgrade family is synthesised in code, not declared in any INI -
    #   Upgrade.cpp:185 builds the names from "Upgrade_Veterancy_" + level. Retail relies on this
    #   (e.g. AmericaInfantry.ini for Upgrade_Veterancy_HEROIC), so those names must not be reported.
    if ($script:DefinedUpgrades.Count -gt 0) {
      foreach ($m in $o.Modules) {
        foreach ($f in ($m.Fields | Where-Object { $_.Key -ieq 'TriggeredBy' })) {
          foreach ($t in @($f.Value -split '\s+' | Where-Object { $_ })) {
            if ($t -match '^(?i)Upgrade_Veterancy_') { continue }
            if (-not $script:DefinedUpgrades.Contains($t.ToUpper())) {
              $out.Add((New-Finding 'R15-triggeredby-exists' 'Module.cpp:267-296' 'CTOR' 'FATAL' `
                $m.File $f.Line $o.Name "TriggeredBy '$t' is not a defined Upgrade; findUpgrade returns null and getUpgradeActivationMasks throws" `
                "correct the name, or add 'Upgrade $t'"))
            }
          }
        }
      }
    }

    # R16 [SEMANTIC] SET_NORMAL_UPGRADED with no LocomotorSetUpgrade is unreachable
    #   chooseLocomotorSet only selects the upgraded set when m_upgradedLocomotors is true
    #   (AIUpdate.cpp:809-825), and only LocomotorSetUpgrade sets that flag
    #   (LocomotorSetUpgrade.cpp:50-55 -> AIUpdate.cpp:801-806).
    $hasLSU = @($o.Modules | Where-Object { $_.Name -ieq 'LocomotorSetUpgrade' }).Count -gt 0
    if (-not $hasLSU) {
      foreach ($f in ($o.Fields | Where-Object { $_.Key -ieq 'Locomotor' -and $_.Value -match '^(?i)SET_NORMAL_UPGRADED\b' })) {
        $out.Add((New-Finding 'R16-upgraded-loco-unreachable' 'AIUpdate.cpp:809-825 + LocomotorSetUpgrade.cpp:50-55' 'SEMANTIC' 'WARN' `
          $o.File $f.Line $o.Name "SET_NORMAL_UPGRADED locomotor, but the object has no LocomotorSetUpgrade, so that set is never selected" `
          "add 'Behavior = LocomotorSetUpgrade ModuleTag_XX' with a TriggeredBy"))
      }
    }

    # R17 / R18 [PARSE] Locomotor declarations
    #   ThingTemplate.cpp:266 registers `Locomotor` with AIUpdateModuleData::parseLocomotorSet, which
    #   (a) throws when the object has no AI module at all (AIUpdate.cpp:148-155),
    #   (b) scanIndexList(TheLocomotorSetNames) the set keyword (AIUpdate.cpp:159-166, array AIUpdate.h:97-109),
    #   (c) throws when the named locomotor does not exist (AIUpdate.cpp:186-191).
    $hasAI = @($o.Modules | Where-Object { $_.Name -match 'AIUpdate' }).Count -gt 0
    foreach ($f in ($o.Fields | Where-Object { $_.Key -ieq 'Locomotor' })) {
      if (-not $hasAI) {
        $out.Add((New-Finding 'R18-locomotor-needs-ai' 'AIUpdate.cpp:148-155' 'PARSE' 'FATAL' `
          $o.File $f.Line $o.Name "Locomotor declared but the object has no AIUpdate module; parseLocomotorSet throws '... without an AIUpdate block'" `
          "add an AIUpdate/AIUpdateInterface block, or remove the Locomotor line"))
        continue
      }
      $toks = @($f.Value -split '\s+' | Where-Object { $_ })
      if ($toks.Count -lt 1) { continue }
      if ($LocoSets -notcontains $toks[0].ToUpper()) {
        $out.Add((New-Finding 'R17-locomotor-set' 'AIUpdate.cpp:159-166 + AIUpdate.h:97-109' 'PARSE' 'FATAL' `
          $o.File $f.Line $o.Name "'$($toks[0])' is not a locomotor set keyword; scanIndexList throws" `
          "use one of $($LocoSets -join ' ')"))
        continue
      }
      for ($ti = 1; $ti -lt $toks.Count; $ti++) {
        $ln = $toks[$ti]
        if ($ln -ieq 'None') { continue }
        if ($script:DefinedLocomotors.Count -gt 0 -and -not $script:DefinedLocomotors.Contains($ln.ToUpper())) {
          $out.Add((New-Finding 'R17-locomotor-exists' 'AIUpdate.cpp:186-191' 'PARSE' 'FATAL' `
            $o.File $f.Line $o.Name "locomotor '$ln' is not defined; findLocomotorTemplate returns null and parseLocomotorSet throws" `
            "define 'Locomotor $ln', or use an existing one"))
        }
      }
    }
  }

  return $out
}

# ================================================================================================
# 3. NAME TABLES (cross-file references)
# ================================================================================================
function Get-NameTables {
  param([string[]]$Dirs)
  $t = @{
    Upgrades   = New-Object System.Collections.Generic.HashSet[string]
    Locomotors = New-Object System.Collections.Generic.HashSet[string]
    Objects    = New-Object System.Collections.Generic.HashSet[string]
  }
  foreach ($d in $Dirs) {
    if (-not (Test-Path $d)) { continue }
    foreach ($f in (Get-ChildItem $d -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue)) {
      foreach ($lnRaw in [IO.File]::ReadAllLines($f.FullName)) {
        # strip the trailing comment first: retail writes `Locomotor X ;25% slower`, and without this
        # the name set contains "X ;25% slower" and every reference looks bogus.
        $ln = $lnRaw
        $semi = $ln.IndexOf(';')
        if ($semi -ge 0) { $ln = $ln.Substring(0, $semi) }
        if ($ln.Trim() -eq '') { continue }
        if ($ln -match '^\s*Upgrade\s+([A-Za-z_0-9]+)')               { [void]$t.Upgrades.Add($matches[1].ToUpper()) }
        if ($ln -match '^\s*Locomotor\s+([A-Za-z_0-9]+)\s*$')         { [void]$t.Locomotors.Add($matches[1].ToUpper()) }
        if ($ln -match '^\s*(Object|ObjectReskin)\s+([A-Za-z_0-9]+)') { [void]$t.Objects.Add($matches[2].ToUpper()) }
      }
    }
  }
  return $t
}

# ================================================================================================
# 4. DRIVER
# ================================================================================================
function Test-Tree {
  param([string]$Dir)
  $findings = New-Object System.Collections.Generic.List[object]
  if (-not (Test-Path $Dir)) { return $findings }

  # objects declared so far, in load order, for the ObjectReskin ordering rule (R19).
  # The engine loads a directory's files in sorted filename order (INI.cpp:245-262), and within a file
  # top to bottom, so "already declared" means "earlier in this loop".
  $declared = New-Object System.Collections.Generic.HashSet[string]

  foreach ($f in (Get-ChildItem $Dir -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue | Sort-Object FullName)) {
    try { $objs = Read-IniStructure -Path $f.FullName } catch { continue }
    if (-not $objs -or $objs.Count -eq 0) { continue }
    foreach ($x in (Invoke-Rules -Objects $objs)) { $findings.Add($x) }

    # R19 [PARSE] ObjectReskin must name an Object that is already defined
    #   ThingFactory.cpp:408-422: `reskinFrom` is looked up with findTemplate and, when that returns
    #   null, the engine DEBUG_CRASHes "ObjectReskin must come after the original Object" and throws
    #   INI_INVALID_DATA. Inside INI load that throw is rewrapped at INI.cpp:403-416, so the message is
    #   useful - but the mod still fails to load.
    #   Processed IN ORDER, because "already defined" is exactly what the engine tests.
    foreach ($o in $objs) {
      if ($o.Kind -ieq 'ObjectReskin' -and $o.ReskinFrom -and -not $declared.Contains($o.ReskinFrom)) {
        $findings.Add((New-Finding 'R19-reskin-after-base' 'ThingFactory.cpp:408-422' 'PARSE' 'FATAL' `
          $o.File $o.Start $o.Name "ObjectReskin names '$($o.ReskinFrom)', which is not defined earlier in load order; findTemplate returns null and the parse throws" `
          "define Object $($o.ReskinFrom) before this reskin (files load in sorted filename order)"))
      }
      [void]$declared.Add($o.Name)
    }
  }
  return $findings
}

function Show-Report {
  param($Findings, [string]$Label)
  if ($Quiet) { return }
  Write-Output ""
  Write-Output "================================================================================"
  Write-Output " $Label"
  Write-Output "================================================================================"
  if ($Findings.Count -eq 0) { Write-Output "  no findings"; return }
  $order = @{ 'FATAL' = 0; 'WARN' = 1 }
  foreach ($x in ($Findings | Sort-Object @{E={$order[$_.Sev]}}, Rule, File, Line)) {
    Write-Output ("[{0}] {1,-28} {2}:{3}" -f $x.Sev, $x.Rule, $x.File, $x.Line)
    Write-Output ("        object : {0}" -f $x.Obj)
    Write-Output ("        issue  : {0}" -f $x.Msg)
    Write-Output ("        cite   : {0}" -f $x.Cite)
    Write-Output ("        fix    : {0}" -f $x.Fix)
    Write-Output ""
  }
}

$tables = Get-NameTables -Dirs @($IniDir, $IniDir2)
$script:DefinedUpgrades   = $tables.Upgrades
$script:DefinedLocomotors = $tables.Locomotors

$live   = Test-Tree -Dir $IniDir
$retail = Test-Tree -Dir $IniDir2

Show-Report -Findings $live   -Label "LIVE   $IniDir"
Show-Report -Findings $retail -Label "RETAIL $IniDir2   (must be empty - a hit here means the RULE is wrong)"

$liveFatal   = @($live   | Where-Object { $_.Sev -eq 'FATAL' })
$liveWarn    = @($live   | Where-Object { $_.Sev -eq 'WARN'  })
$retailFatal = @($retail | Where-Object { $_.Sev -eq 'FATAL' })
$retailWarn  = @($retail | Where-Object { $_.Sev -eq 'WARN'  })

Write-Output ""
Write-Output "--------------------------------------------------------------------------------"
Write-Output ("modules known to ModuleFactory : {0}{1}" -f $ModuleSet.Count, $(if ($srcDerived) { ' (derived from source)' } else { ' (embedded list - source tree not found)' }))
Write-Output ("upgrades / locomotors harvested : {0} / {1}" -f $script:DefinedUpgrades.Count, $script:DefinedLocomotors.Count)
Write-Output ("LIVE   : {0} FATAL, {1} WARN" -f $liveFatal.Count, $liveWarn.Count)
Write-Output ("RETAIL : {0} FATAL, {1} WARN" -f $retailFatal.Count, $retailWarn.Count)

$ok = ($liveFatal.Count -eq 0) -and ($retailFatal.Count -eq 0) -and ($retailWarn.Count -eq 0)
if ($ok) { Write-Output "RESULT: PASS" } else { Write-Output "RESULT: FAIL" }

# ================================================================================================
# 5. SELF TEST - every rule must FIRE on a deliberately broken copy
# ================================================================================================
if ($SelfTest) {
  Write-Output ""
  Write-Output "================================================================================"
  Write-Output " SELF TEST - each rule must FIRE on a deliberately bad copy of the live file"
  Write-Output "================================================================================"

  . (Join-Path $PSScriptRoot 'IniSource.ps1')
  $orig = (Read-FactionIni (Join-Path $IniDir 'Object')) -join "`n"
  if (-not $orig) { Write-Output "cannot self-test: no faction INI under $IniDir"; exit 2 }

  $cases = @(
    @{ Rule = 'R1-module-registered'; Desc = 'unregistered module name'
       Edit = { param($t) $t -replace '(?m)^(\s*Behavior\s*=\s*)DestroyDie\b', '${1}DestroyDieZZZ' } }
    @{ Rule = 'R2-module-tag-required'; Desc = 'module header with no tag'
       Edit = { param($t) $t -replace '(?m)^(\s*Behavior\s*=\s*DestroyDie)\s+ModuleTag_08\s*$', '${1}' } }
    @{ Rule = 'R3-duplicate-module-tag'; Desc = 'same tag reused inside one object'
       Edit = { param($t) $t -replace '(?m)^(\s*Behavior\s*=\s*DestroyDie)\s+ModuleTag_08\s*$', '${1} ModuleTag_07' } }
    @{ Rule = 'R5-turret-needs-slots'; Desc = 'Turret with ControlledWeaponSlots removed'
       Edit = { param($t) $t -replace '(?m)^(\s*)ControlledWeaponSlots\s*=\s*PRIMARY\s*$', '$1; removed' } }
    @{ Rule = 'R7-probability-modifier'; Desc = 'ProbabilityModifier = 0'
       Edit = { param($t) $t -replace '(?m)^(\s*ProbabilityModifier\s*=\s*)50\s*$', '${1}0' } }
    @{ Rule = 'R8-death-phase-token'; Desc = 'OCL with no phase word'
       Edit = { param($t) $t -replace '(?m)^(\s*OCL\s*=\s*)INITIAL ', '${1}' } }
    @{ Rule = 'R9-deathtypes-token'; Desc = 'bogus DeathTypes token'
       Edit = { param($t) $t -replace '(?m)^(\s*DeathTypes\s*=\s*ALL -CRUSHED -SPLATTED)\s*$', '${1} -BOGUS' } }
    @{ Rule = 'R10-physics-mass'; Desc = 'Mass = 0'
       Edit = { param($t) $t -replace '(?m)^(\s*Mass\s*=\s*)5\.0\s*$', '${1}0' } }
    @{ Rule = 'R11-spawn-needs-template'; Desc = 'SpawnBehavior with the template name blanked'
       Edit = { param($t) $t -replace '(?m)^(\s*SpawnTemplateName\s*=\s*)\S+.*$', '${1}' } }
    @{ Rule = 'R14-dock-approach-count'; Desc = 'NumberApproachPositions = -5'
       Edit = { param($t) $t -replace '(?m)^(\s*NumberApproachPositions\s*=\s*)-1\b', '${1}-5' } }
    @{ Rule = 'R17-locomotor-set'; Desc = 'bad locomotor SET keyword'
       Edit = { param($t) $t -replace '(?m)^(\s*Locomotor\s*=\s*)SET_NORMAL\b', '${1}SET_BOGUS' } }
    @{ Rule = 'R4-body-field-type'; Desc = 'Behavior = ActiveBody instead of Body ='
       Edit = { param($t) $t -replace '(?m)^(\s*)Body\s*=\s*ActiveBody\b', '${1}Behavior = ActiveBody' } }
    @{ Rule = 'R13-bonefx-needs-damage'; Desc = 'BoneFXUpdate added with no BoneFXDamage partner'
       Edit = { param($t) $t + (@('', '', 'Object CheckModuleSemanticsProbe',
                                 '  Behavior = BoneFXUpdate ModuleTag_01',
                                 '    BoneName = Smoke01',
                                 '  End',
                                 'End', '') -join "`n") } }
    @{ Rule = 'R15-triggeredby-exists'; Desc = 'TriggeredBy naming an upgrade that does not exist'
       Edit = { param($t) $t -replace '(?m)^(\s*TriggeredBy\s*=\s*)Upgrade_UkrRadar\s*$', '${1}Upgrade_NoSuchUpgradeXYZ' } }
    @{ Rule = 'R16-upgraded-loco-unreachable'; Desc = 'SET_NORMAL_UPGRADED with LocomotorSetUpgrade removed'
       Edit = { param($t) $t -replace '(?m)^(\s*)Behavior\s*=\s*LocomotorSetUpgrade\b.*$', '$1; removed LocomotorSetUpgrade' } }
    @{ Rule = 'R17-locomotor-exists'; Desc = 'Locomotor naming a locomotor that does not exist'
       Edit = { param($t) $t -replace '(?m)^(\s*Locomotor\s*=\s*SET_NORMAL\s+)FastHumanLocomotor\s*$', '${1}NoSuchLocomotorXYZ' } }
    @{ Rule = 'R18-locomotor-needs-ai'; Desc = 'Locomotor on an object whose AI module was commented out'
       Edit = { param($t) $t -replace '(?m)^(\s*)Behavior\s*=\s*WorkerAIUpdate\b.*$', '$1; removed WorkerAIUpdate' } }
    @{ Rule = 'R19-reskin-after-base'; Desc = 'ObjectReskin placed before its base Object'
       Edit = { param($t) $t + (@('', '', 'ObjectReskin CheckModuleSemanticsReskinProbe NoSuchBaseObjectXYZ',
                                 '  PlacementViewAngle = 0',
                                 'End', '') -join "`n") } }
  )

  $pass = 0; $fail = 0
  $tmpRoot = Join-Path ([IO.Path]::GetTempPath()) ("msem-" + [guid]::NewGuid().ToString('N'))
  try {
    foreach ($c in $cases) {
      $bad = & $c.Edit $orig
      if ($bad -eq $orig) {
        Write-Output ("  FAIL  {0,-28} {1} (edit changed nothing - the test is stale)" -f $c.Rule, $c.Desc)
        $fail++; continue
      }
      $dir = Join-Path $tmpRoot ([guid]::NewGuid().ToString('N'))
      $objDir = Join-Path $dir 'Object'
      New-Item -ItemType Directory -Force -Path $objDir | Out-Null
      [IO.File]::WriteAllText((Join-Path $objDir 'UkraineFaction.ini'), $bad)
      $found = Test-Tree -Dir $dir
      $hit = @($found | Where-Object { $_.Rule -eq $c.Rule })
      if ($hit.Count -gt 0) {
        Write-Output ("  PASS  {0,-28} {1} -> fired at L{2}" -f $c.Rule, $c.Desc, $hit[0].Line)
        $pass++
      } else {
        Write-Output ("  FAIL  {0,-28} {1} -> DID NOT FIRE" -f $c.Rule, $c.Desc)
        $fail++
      }
      Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    }
  } finally {
    Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
  }
  Write-Output ""
  Write-Output ("SELF TEST: {0} fired, {1} did not" -f $pass, $fail)
  if ($fail -gt 0) { exit 3 }
}

if (-not $ok) { exit 1 }
exit 0
