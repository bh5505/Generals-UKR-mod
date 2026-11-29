# RECIPE: adding a playable faction "Ukraine" (+3 generals) with loose INIs

Source: extracted ZH INIs at `mod\work\INIZH\Data\INI\` (135 files); line numbers refer to them. Excerpts VERBATIM; `...` = elided. Core pattern: a **general is a second-level side** (e.g. `AmericaLaserGeneral`) whose objects are full clones / prefixed reskins of base-faction objects.

## 1. SIDES — NO declared list exists

Verified: no `Sides`/`AllSides`/`FactionList` section anywhere in the tree. A **Side is a free-form string**, matched by equality in three places: object `Side = X` (Object\*.ini), `PlayerTemplate ... Side = X`, `ControlBarScheme ... Side X`. PlayerTemplate.ini:9-12:

```
; There is a dependency between the player template member Side and the ControlBarScheme.ini
; files side.  If you add a new side here, make sure the ControlBarScheme.ini contains a new
; control bar with that new side as its side.  Otherwise it will use the Observer8x6 control bar.
```

Existing `Side` values: `America China GLA` + 9 general sides (`AmericaSuperWeaponGeneral AmericaLaserGeneral AmericaAirForceGeneral ChinaTankGeneral ChinaInfantryGeneral ChinaNukeGeneral GLAToxinGeneral GLADemolitionGeneral GLAStealthGeneral`) + `Boss Civilian Observer`. Quirk: `FactionAmerica` uses `BaseSide = USA`. **Ukraine (shipped):** `Ukraine` + `UkraineZelenskyy`, `UkraineHrom`, `UkraineMelnyk` — use these
consistently; `Eva.ini` now keys the Ukraine sides on exactly these strings. `Eva.ini` keys flavor lines on the side string (`Side = America/China/GLA`) — optional.

## 2. PLAYER TEMPLATES (PlayerTemplate.ini)

Full base block to copy (lines 46-78; image/music fields elided, copy from file):

```
PlayerTemplate FactionAmerica
  Side              = America
  BaseSide          = USA
  PlayableSide      = Yes
  StartMoney        = 0
  PreferredColor    = R:0 G:0 B:255
  IntrinsicSciences = SCIENCE_AMERICA
  PurchaseScienceCommandSetRank1  = SCIENCE_AMERICA_CommandSetRank1
  PurchaseScienceCommandSetRank3  = SCIENCE_AMERICA_CommandSetRank3
  PurchaseScienceCommandSetRank8  = SCIENCE_AMERICA_CommandSetRank8
  SpecialPowerShortcutCommandSet  = SpecialPowerShortcutUSA
  SpecialPowerShortcutWinName     = GenPowersShortcutBarUS.wnd
  SpecialPowerShortcutButtonCount = 10
  DisplayName       = INI:FactionAmerica
  StartingBuilding  = AmericaCommandCenter
  StartingUnit0     = AmericaVehicleDozer
  ... ; ScoreScreen/LoadScreen images+music, FlagWaterMark, EnabledImage, BeaconName ...
  SideIconImage     = GameinfoAMRCA
  GeneralImage      = USA_Logo
  OldFaction        = Yes
  ArmyTooltip       = TOOLTIP:BioStrategyLong_USA
  Features          = GUI:BioFeatures_USA
  MedallionRegular  = USAGeneral_slvr
  MedallionHilite   = USAGeneral_blue
  MedallionSelect   = USAGeneral_orng
End
```

General template = same shape (e.g. `FactionAmericaLaserGeneral`, 183-215) with: `Side = AmericaLaserGeneral`, prefixed `PurchaseScienceCommandSetRankN = Lazr_SCIENCE_AMERICA_CommandSetRankN`, `SpecialPowerShortcutCommandSet = Lazr_SpecialPowerShortcutUSA`, `StartingBuilding = Lazr_AmericaCommandCenter`, `StartingUnit0 = Lazr_AmericaVehicleDozer`, `GeneralImage = USA_Laser`, `OldFaction = No`, own `Medallion*`; all image/music fields reused from base faction.

**Files that reference faction strings** (`America|China|GLA` line counts): PlayerTemplate 222, CommandSet 1553, CommandButton 2059, Eva 1010, Speech 909, ObjectCreationList 269, Science 153, Upgrade 108, Voice 92, FXList 76, ControlBarScheme 62, WindowTransitions 58, Music 50, SoundEffects 37, Campaign 35, ParticleSystem 30, Weapon 29, Video 20, SpecialPower 15, ChallengeMode 14, InGameUI 12, Crate 12, Locomotor 6, GameData 4, Armor 2, Terrain 1, Credits 1, + all 45 Object\*.ini + MappedImages. Required for Ukraine: PlayerTemplate, CommandSet, CommandButton, ControlBarScheme, Science, ObjectCreationList (or reuse), a new Object file; the rest are optional flavor or only if you invent new names.

## 3. SCIENCE — GP tier wiring (Science.ini + CommandSet.ini)

Intrinsic (unpurchasable) faction science (Science.ini:21); rank sciences form one global chain, each prereq on the previous (35-81):

```
Science SCIENCE_GLA
  PrerequisiteSciences = None
  SciencePurchasePointCost = 0  ; note that this means "not purchasable", NOT "free"!
  IsGrantable = No
End
; SCIENCE_Rank1..8: chain; SCIENCE_Rank3 = PrerequisiteSciences SCIENCE_Rank2, cost 0, IsGrantable No
```

Rank-ups grant rank sciences (Rank.ini:19):

```
Rank 3
  RankName                      = INI:RankLevel3
  SkillPointsNeeded             = 1500
  SciencesGranted               = SCIENCE_Rank3
  SciencePurchasePointsGranted  = 1
End
```

Purchasable sciences (422-477); tier 2/3 entries chain off tier 1 (e.g. `SCIENCE_RebelAmbush2` = `PrerequisiteSciences = SCIENCE_RebelAmbush1 SCIENCE_Rank3`, cost 1):

```
Science SCIENCE_ScudLauncher
  PrerequisiteSciences = SCIENCE_GLA SCIENCE_Rank1
  SciencePurchasePointCost = 1
  IsGrantable = Yes
  DisplayName = SCIENCE:GLASCUDLauncher
  Description = CONTROLBAR:ToolTipGLAScienceSCUDLauncher
End
```

General variants are **prefixed clones**: `Chem_SCIENCE_RebelAmbush1..3` (479-501), `Slth_SCIENCE_GPSScrambler` (553) — same shape, prefixed name/Description.

**The 1\*/3\*/8\* sets are CommandSets** (CommandSet.ini) listing the purchase buttons visible at each rank:

```
CommandSet SCIENCE_GLA_CommandSetRank1
  1 = Command_PurchaseScienceScudLauncher
  2 = Command_PurchaseScienceMarauderTank
  3 = Command_PurchaseScienceTechnicalTraining
END
CommandSet SCIENCE_GLA_CommandSetRank3
  1 = Command_PurchaseScienceHijacker
  4 = Command_PurchaseScienceRebelAmbush1
  ... ; CashBounty1-3, EmergencyRepair1-3
END
CommandSet SCIENCE_GLA_CommandSetRank8
  1 = Command_PurchaseScienceAnthraxBomb
  2 = Command_PurchaseScienceSneakAttack
  3 = Command_PurchaseScienceGPSScrambler
END
```

General sets = prefixed copies (2768-2789) swapping in general buttons, e.g. `Chem_SCIENCE_GLA_CommandSetRank3 / 4 = Chem_Command_PurchaseScienceRebelAmbush1 ...`.

Chain: `PlayerTemplate.PurchaseScienceCommandSetRankN` → CommandSet slot→button → `CommandButton ... PURCHASE_SCIENCE` (§6) → `Science` (prereqs+cost) → gates objects via `Prerequisites/Science` (§9, §12) and powers via `RequiredScience` (§8).

## 4. COMMAND SETS (CommandSet.ini)

LHS numbers = physical GUI slots (1-14). One commandset per building/unit:

```
CommandSet AmericaDozerCommandSet
  1  = Command_ConstructAmericaPowerPlant
  2  = Command_ConstructAmericaStrategyCenter
  3  = Command_ConstructAmericaBarracks
  ... ; supply, uplink, patriot, CC, firebase
  11 = Command_ConstructAmericaWarFactory
  13 = Command_ConstructAmericaAirfield
  14 = Command_DisarmMinesAtPosition
End

CommandSet GLABarracksCommandSet
  1  = Command_ConstructGLAInfantryRebel
  ... ; RPG trooper, terrorist, angry mob, hijacker, Kell, saboteur
  8  = Command_UpgradeGLAInfantryRebelBoobyTrapAttack
  11  = Command_UpgradeGLARebelCaptureBuilding
  13 = Command_SetRallyPoint
  14 = Command_Sell 
End

CommandSet GLAScudStormCommandSet
  1  = Command_ScudStorm
  14 = Command_Sell
End
```

General airfield set (4270): `1 = Lazr_Command_ConstructAmericaJetRaptor ... 4 = Lazr_Command_ConstructAmericaJetStealthFighter` + upgrade slots 7-10 + `13 = Command_SetRallyPoint / 14 = Command_Sell`.

Shortcut sets (general-power hotbar; 1363 / 2791) — general copy prefixes only changed buttons:

```
CommandSet SpecialPowerShortcutGLA
  1 = Command_AmbushFromShortcut
  2 = Command_EmergencyRepairFromShortcut
  3 = Command_AnthraxBombFromShortcut
  4 = Command_ScudStormFromShortcut
  5 = Command_RadarVanScanFromShortcut
  6 = Command_SneakAttackFromShortcut
  7 = Command_GPSScramblerFromShortcut
END

CommandSet Chem_SpecialPowerShortcutGLA
  1 = Chem_Command_AmbushFromShortcut
  2 = Command_EmergencyRepairFromShortcut
  ... ; slots 3-6 same as base
  ;7 = Command_GPSScramblerFromShortcut
END
```

## 5. CONTROL BAR (ControlBarScheme.ini)

Header spec (19-25): `ControlBarScheme <Name>` / `ScreenCreationRes X:800 Y:600` / `Side <side, must also be in PlayerTemplates>` / `QueueButtonImage` / any `ImagePart`s / `End`. USA scheme core (line 45):

```
ControlBarScheme America8x6
  ScreenCreationRes X:800 Y:600
  Side America
  QueueButtonImage SCBigButton
  RightHUDImage SALogo
  CommandBarBorderColor R:0 G:21 B:126 A:255
  ButtonBorderBuildColor R:67 G:108 B:190 A:255
  ButtonBorderActionColor R:1 G:175 B:2 A:255
  ButtonBorderUpgradeColor R:208 G:108 B:0 A:255
  ButtonBorderSystemColor R:207 G:195 B:2 A:255
  GenBarButtonIn SABarButtonGen2IN
  GenBarButtonOn SABarButtonGen2ON
  ... ; ~30 button image states + X:Y UL/LR positions ...
  ExpBarForegroundImage SAExpBar
  GenArrow USLevelUP
  CommandMarkerImage SAEmptyFrame
  ImagePart
    Position X:0 Y:408
    Size X:800 Y:191
    ImageName InGameUIAmericaBase
    Layer 4
  End
  PowerPurchaseImage GeneralsPowerWindow_American
End
```

**Per-general schemes exist** — one per general side (10 total, e.g. `AmericaLaserGeneral8x6`(488), `GLAToxinGeneral8x6`(982), `ChinaBossGeneral8x6`(1256, `Side Boss`)). Verified: `AmericaLaserGeneral8x6` is identical to `America8x6` except scheme name + `Side` line. **Ukraine: 4 schemes** (base + 3 general copies, 2-line change each).

## 6. COMMAND BUTTONS (CommandButton.ini)

```
CommandButton Command_ConstructGLATankMarauder
  Command       = UNIT_BUILD
  Object        = GLATankMarauder
  TextLabel     = CONTROLBAR:ConstructGLATankMarauder
  ButtonImage   = SUMarauder
  ButtonBorderType        = BUILD
  DescriptLabel           = CONTROLBAR:ToolTipGLABuildMarauder
End

CommandButton Command_Ambush
  Command       = SPECIAL_POWER
  SpecialPower  = SuperweaponRebelAmbush
  Options       = NEED_SPECIAL_POWER_SCIENCE NEED_TARGET_POS CONTEXTMODE_COMMAND
  Science       = SCIENCE_RebelAmbush1 SCIENCE_RebelAmbush2 SCIENCE_RebelAmbush3 ;These will cause the buttons to change icons, nothing more 
  TextLabel     = CONTROLBAR:Ambush
  ButtonImage   = SSGLAAmbush
  ButtonBorderType  = ACTION
  DescriptLabel     = CONTROLBAR:TooltipFireRebelAmbush
  RadiusCursorType  = AMBUSH
  InvalidCursorName = GenericInvalid
End

CommandButton Command_PurchaseScienceScudLauncher
  Command           = PURCHASE_SCIENCE
  Science           = SCIENCE_ScudLauncher
  Object            = GLAVehicleScudLauncher
  ButtonImage       = SUScudLauncher
  ButtonBorderType  = UPGRADE
End
```

Building buttons are the same shape with `Command = DOZER_CONSTRUCT` (e.g. `Command_ConstructGLACommandCenter` line 2331). Shortcut variants are identical with `Command = SPECIAL_POWER_FROM_SHORTCUT`, `TextLabel = GUI:...` (`Command_AmbushFromShortcut` 843; `Command_ScudStormFromShortcut` 486 = `Command_ScudStorm` shape with `SpecialPower = SuperweaponScudStorm`, `RadiusCursorType = SCUDSTORM`). Upgrade buttons: `Command = PLAYER_UPGRADE / Upgrade = Upgrade_X` (5626).

## 7. CC / DOZER / STARTING INFANTRY

General CC = **full copy of base CC** with 3 diffs. `Lazr_AmericaCommandCenter` (Object\LaserGeneral.ini:7248, 1163 lines) vs `AmericaCommandCenter` (Object\FactionBuilding.ini:166):

```
  DisplayName           = OBJECT:CommandCenter
  Side                  = AmericaLaserGeneral      ; base: America
  EditorSorting         = STRUCTURE
  BuildCost             = 2000
  BuildTime             = 45.0
  CommandSet            = Lazr_AmericaCommandCenterCommandSet   ; base: AmericaCommandCenterCommandSet
  VisionRange           = 300.0
  ShroudClearingRange   = 300
  KindOf              = PRELOAD STRUCTURE SELECTABLE IMMOBILE COMMANDCENTER SCORE CAPTURABLE FS_FACTORY AUTO_RALLYPOINT MP_COUNT_FOR_VICTORY
```
(+ Draw models `ABBtnCmdHQL*` vs `ABBtnCmdHQ*`; debris `CreationList = Lazr_OCL_AmericanRangerDebris10`). Module set (identical in both): `Body = StructureBody` (5000 hp), `PreorderCreate`, `GrantUpgradeCreate (Upgrade_AmericaRadar)`, `ProductionUpdate`, `RadarUpdate`, `DefaultProductionExitUpdate`, `BaseRegenerateUpdate`, `DestroyDie`, `CreateObjectDie ×2`, `FXListDie`, `RadarUpgrade`, ~10 power modules below, `FlammableUpdate`, `TransitionDamageFX`, `GrantScienceUpgrade (SCIENCE_MOAB)`, `Geometry = BOX`.

Powers live on the CC as `OCLSpecialPower` modules (Lazr CC 8296-8342, identical to base 1214-1260; 8 powers total — DaisyCutter, SpyDrone, Paradrop, SpySatellite, CrateDrop, A10Strike, EmergencyRepair, LeafletDrop):

```
  Behavior           = OCLSpecialPower ModuleTag_20
    SpecialPowerTemplate = SuperweaponDaisyCutter
    UpgradeOCL           = SCIENCE_MOAB SUPERWEAPON_MOAB
    OCL                  = SUPERWEAPON_DaisyCutter
    CreateLocation       = CREATE_AT_EDGE_NEAR_SOURCE
  End
```
(Same shape for the other 7: `SpecialPowerTemplate` + optional `UpgradeOCL = SCIENCE_X SUPERWEAPON_X` tiers + `OCL` + `CreateLocation`.) Plus the deployed-unit power:

```
  Behavior = SpecialAbility ModuleTag_32
    SpecialPowerTemplate = SuperweaponSpectreGunship
    UpdateModuleStartsAttack = Yes
  End
  Behavior           = SpectreGunshipDeploymentUpdate ModuleTag_33
    SpecialPowerTemplate = SuperweaponSpectreGunship
    GunshipTemplateName  = AmericaJetSpectreGunship
    AttackAreaRadius     = 200
    CreateLocation       = CREATE_AT_EDGE_FARTHEST_FROM_TARGET
  End
```

**General CCs add NO extra power modules** — identity = different OCL targets (§8A) + `GrantUpgradeCreate` freebies (ChemicalGeneral.ini:867):

```
;Toxin General gets these for free.
  Behavior = GrantUpgradeCreate ModuleTag_23
    UpgradeToGrant     = Upgrade_GLAToxinShells
  End
  Behavior = GrantUpgradeCreate ModuleTag_24
    UpgradeToGrant = Upgrade_GLAAnthraxBeta
  End
```

Dozer (Object\AmericaVehicle.ini:1599): `Side = America`, `BuildCost = 1000`, `CommandSet = AmericaDozerCommandSet`, `KindOf = ... VEHICLE ... DOZER`, `Body = ActiveBody` (250 hp), `Behavior = DozerAIUpdate`, `Locomotor = SET_NORMAL AmericaVehicleDozerLocomotor`, `Behavior = StealthDetectorUpdate` (mines), `CreateCrateDie / CrateData = SalvageCrateData`. `Lazr_AmericaVehicleDozer` (5940) = same + general `Side` + prefixed dozer commandset.

GLA worker = the "dozer" (GLAInfantry.ini:3490); starter only via `PlayerTemplate ... StartingUnit0 = GLAInfantryWorker`:

```
  DisplayName = OBJECT:Worker
  Side = GLA
  BuildCost = 200
  BuildTime = 3.0
  CommandSet = GLAWorkerCommandSet
  KindOf = PRELOAD SELECTABLE CAN_CAST_REFLECTIONS INFANTRY SALVAGER DOZER HARVESTER SCORE
  Behavior = WorkerAIUpdate ModuleTag_03
    MaxBoxes = 1
    UpgradedSupplyBoost = 8
  Locomotor = SET_NORMAL FastHumanLocomotor
  Locomotor = SET_NORMAL_UPGRADED WorkerShoesLocomotor
  ... ; CommandSetUpgrade ×2 (fake/real building mode) ...
  BuildCompletion = APPEARS_AT_RALLY_POINT
```

GLA CC is underground: `RebuildHoleExposeDie / HoleName = GLAHoleCommandCenter` (FactionBuilding.ini:1962). Reskin pattern (ChemicalGeneral.ini:888): `ObjectReskin Chem_GLAHoleCommandCenter Chem_GLAHole` + per-state `Draw` overrides (`Model = UBHole` / `UBCmdHQ_R`).

## 8. GENERAL SPECIAL POWERS END-TO-END

### A. Toxin "Rebel Ambush" (CC power, general-variant OCLs)

(a) SpecialPower.ini:359 / 372 (general clone differs only in `RequiredScience = Chem_SCIENCE_RebelAmbush1`):

```
SpecialPower SuperweaponRebelAmbush
  Enum                          = SPECIAL_AMBUSH
  ReloadTime                    = 240000   ; in milliseconds
  RequiredScience               = SCIENCE_RebelAmbush1
  PublicTimer                   = No
  InitiateAtLocationSound       = RebelAmbushActivated
  SharedSyncedTimer             = Yes
  RadiusCursorRadius            = 50
  ShortcutPower                 = Yes     ;Capable of being fired by the side-bar shortcut.
  AcademyClassify     = ACT_SUPERPOWER
End
```

(b) Carried by the CC via `OCLSpecialPower` (FactionBuilding.ini:1976 base; ChemicalGeneral.ini:799 Chem). Only OCL targets differ (general spawns Gamma-flavored ambush):

```
  Behavior           = OCLSpecialPower ModuleTag_11
    SpecialPowerTemplate = SuperweaponRebelAmbush
    UpgradeOCL           = SCIENCE_RebelAmbush3 SUPERWEAPON_RebelAmbush3
    UpgradeOCL           = SCIENCE_RebelAmbush2 SUPERWEAPON_RebelAmbush2
    OCL                  = SUPERWEAPON_RebelAmbush1        ; Chem CC: Chem_SUPERWEAPON_RebelAmbush1
    CreateLocation       = CREATE_AT_LOCATION
    OCLAdjustPositionToPassable = Yes
  End
```
(`Chem_SuperweaponRebelAmbush` is defined but referenced by no object — the Chem CC reuses the base template; the prefix lives in the OCLs/labels.)

(c) Buttons `Command_Ambush` / `Command_AmbushFromShortcut` (§6) + `Chem_Command_AmbushFromShortcut` (CommandButton.ini:5584, same shape, `ButtonImage = SUToxAmbsh1`, `DescriptLabel = CONTROLBAR:Chem_TooltipFireRebelAmbush`).
(d) Shortcut-set presence: slot 1 of `SpecialPowerShortcutGLA` and `Chem_SpecialPowerShortcutGLA` (§4), wired via `PlayerTemplate.SpecialPowerShortcutCommandSet`.

**Unit-carried powers** (the other pattern) — three paired modules, GLAInfantryRebel (GLAInfantry.ini:313): `SpecialAbility` (template + `StartsPaused`) + `SpecialAbilityUpdate` (template + `StartAbilityRange`/`UnpackTime`/`PreparationTime`/`DoCaptureFX`) + `UnpauseSpecialPowerUpgrade` (template + `TriggeredBy = Upgrade_...`), all referencing one `SpecialPowerTemplate` (e.g. `SpecialAbilityRebelCaptureBuilding`).

### B. SCUD Storm — buildable-silo superweapon

1. `SpecialPower SuperweaponScudStorm` (SpecialPower.ini:241; no `RequiredScience` — the silo itself gates it):

```
SpecialPower SuperweaponScudStorm
  Enum                = SPECIAL_SCUD_STORM
  ReloadTime          = 300000   ; in milliseconds. min is 2x door/open close time!
  InitiateSound       = ScudStormInitiated
  PublicTimer         = Yes
  ViewObjectDuration  = 40000
  ViewObjectRange     = 250
  RadiusCursorRadius  = 200  ; align with ObjectCreationList.ini's DeliveryDecalRadius
  ShortcutPower       = Yes
  AcademyClassify     = ACT_SUPERPOWER
End
```

2. Science-gated launcher **vehicle** `GLAVehicleScudLauncher` (GLAVehicle.ini:4094):

```
  DisplayName      = OBJECT:ScudLauncher
  Side = GLA
  BuildCost       = 1200
  BuildTime       = 15.0
  CommandSet      = GLAVehicleScudLauncherCommandSet
  Prerequisites
    Object = GLAArmsDealer
    Object = GLAPalace
    Science = SCIENCE_ScudLauncher
  End
  KindOf = PRELOAD SELECTABLE CAN_ATTACK DONT_AUTO_CRUSH_INFANTRY CAN_CAST_REFLECTIONS VEHICLE SALVAGER WEAPON_SALVAGER SCORE
```

3. **Silo structure** `GLAScudStorm` (FactionBuilding.ini:10950) — worker-built (`Command_ConstructGLAScudStorm` in worker set; no science on the building itself):

```
  DisplayName      = OBJECT:ScudStorm
  Side = GLA
  BuildCost        = 5000
  BuildTime        = 60.0
  CommandSet       = GLAScudStormCommandSet
  MaxSimultaneousOfType = DeterminedBySuperweaponRestriction
  MaxSimultaneousLinkKey = Superweapon
  KindOf          = PRELOAD STRUCTURE SELECTABLE IMMOBILE CAPTURABLE FS_TECHNOLOGY MP_COUNT_FOR_VICTORY SCORE_CREATE FS_SUPERWEAPON
  Behavior    = OCLSpecialPower ModuleTag_10
    SpecialPowerTemplate = SuperweaponScudStorm
    OCL                  = SUPERWEAPON_ScudStorm
  End
  Behavior = SpecialPowerCreate ModuleTag_11
  End
```
Fire button = `Command_ScudStorm` (slot 1 of `GLAScudStormCommandSet`); shortcut slot 4 via `Command_ScudStormFromShortcut`.

## 9. UNIT OBJECTS — minimum field set + reusable models

`GLATankMarauder` (GLAVehicle.ini:5564) — full design section (art = `W3DTankDraw` with `Turret`/`ShowSubObject`/`HideSubObject` per ConditionState; copy from any tank):

```
Object GLATankMarauder
  SelectPortrait         = SUMarauder_L
  ButtonImage            = SUMarauder
  UpgradeCameo1 = Upgrade_GLAToxinShells
  UpgradeCameo2 = Upgrade_GLAJunkRepair
  Draw = W3DTankDraw ModuleTag_01
    ConditionState = NONE
      Model = UVMarauder
      Turret = Turret
      ... ; ShowSubObject/HideSubObject, WeaponFireFXBone/RecoilBone/MuzzleFlash/LaunchBone per turret;
          ; REALLYDAMAGED/RUBBLE + CRATEUPGRADE turret states; TrackMarks ...
  End
  DisplayName           = OBJECT:Marauder
  Side                  = GLA
  EditorSorting         = VEHICLE
  TransportSlotCount    = 3
  WeaponSet
    Conditions = None 
    Weapon = PRIMARY MarauderTankGun
  End
  ... ; 2nd/3rd WeaponSet for CRATEUPGRADE_ONE/TWO ...
  ArmorSet
    Conditions      = None
    Armor           = TankArmor
    DamageFX        = TankDamageFX
  End
  BuildCost       = 800
  BuildTime       = 10.0
  VisionRange     = 125
  Prerequisites
    Object = GLAArmsDealer
    Science = SCIENCE_MarauderTank
  End
  ... ; ExperienceValue, IsTrainable, Crusher/CrushableLevel ...
  CommandSet           = GLATankMarauderCommandSet
  ... ; Voice*/SoundMoveStart, UnitSpecificSounds ...
  KindOf = PRELOAD SELECTABLE CAN_ATTACK ATTACK_NEEDS_LINE_OF_SIGHT CAN_CAST_REFLECTIONS SALVAGER WEAPON_SALVAGER VEHICLE SCORE
  Body = ActiveBody ModuleTag_02
    MaxHealth = 500.0
    InitialHealth = 500.0
    SubdualDamageCap = 860
  End
  Behavior = AIUpdateInterface ModuleTag_03
    AutoAcquireEnemiesWhenIdle = Yes
  End
  Locomotor = SET_NORMAL MarauderLocomotor
  Behavior = PhysicsBehavior ModuleTag_04
    Mass = 50.0
  End
  Behavior = AutoHealBehavior ModuleTag_05
    TriggeredBy = Upgrade_GLAJunkRepair
  End
  ... ; FlammableUpdate, SlowDeathBehavior/FXListDie with OCLs ...
  Geometry = BOX
  Shadow = SHADOW_VOLUME
```

Minimum for a **clone**: `Side`, `DisplayName`, `CommandSet`, `Prerequisites` (→ YOUR producer building), `BuildCost/BuildTime`, `WeaponSet`/`ArmorSet` (names must exist in Weapon.ini/Armor.ini — reuse is free), `Locomotor` (must exist in Locomotor.ini), `Body`, `KindOf`, `Draw` (reuse models below). Drop or satisfy `UpgradeCameoN`.

**Primary models** (first NONE-state model per buildable unit; `_D/_E/_N/_S/_DN/_DS/_EN` variants exist):

- GLA vehicles: `UVLiteTank` `UVMarauder` `UVTechTrck`/`UVTechVan`/`UVTechJeep` `UVQuadCann` `UVComBike` `UVRockBug` `UVBMBTRUK` `UVToxinTrk` `UVScudLchr`(+`HD`) `UVRadarVan` `UVBATTBUS` `AVCONSTDOZ` `UVCargoPln`
- GLA infantry: `UIRGrd_SKN` `UITunF_SKN` `UISmsd_SKN` `UITRST_SKN` `UIHJCK_SKN` `UIWRKR_SKN` `UISabotr_SKN` `UIHERO_SKN` `UIMOB02_SKN`
- China vehicles: `NVBtMstr` `NVOvrlrd`(+`_G/_S/_B`) `NVDragon` `NVMIG` `NVGattTank` `NVTCrawler` `NVInferno` `NVNukeCn` `NVBANSHEE` `NVHELIX`(+`_G/_S/_B`) `NVLOUTPOST` `NVSSUPPLYTK` `NVCONSTDOZ_A` `NVCargoPln`
- China infantry: `NICNSC_SKN` `NIHERO_SKN` `NIMSST_SKN` `NIHCKR_SKN` `NIOFCR_SKN` `NIAMBSDR_SKN`
- USA vehicles: `AVLeopard` `AVPaladin` `AVAVNGER`(+`_G`) `AVTHUNDRBLT` `AVTomahawk` `AVHUMMER` `AVAmbulance` `AVBATTLEDR` `AVScoutDr` `AVHellDrone` `AVSpyDrone` `AVSENTRY` `AVGuardDr` `AVRepairDr` `AVComanche` `AVChinook` `AVCONSTDOZ_A` `AVSGunship`(+`_GUN/_GHOW`) `AVRaptor` `AVAurora` `AVStealth` `AVWarthog` `AVBomber` `AVCargoPln` `AVBattShip`
- USA infantry: `AIRngr_SKN` `AIHERO_SKN` `NITHNT_SKN` `AIRPlt_SKN` `AIPFDR_SKN` `AIOFCR_SKN` `AISSRV_SKN` `AICIAOff_SKN` `AITECH_SKN`
- Buildings: USA `ABBtnHQ*`/`ABBtnCmdHQ*` (`...HQL` = general CC variant) `ABBARRACKS` `ABFIREBASE` `ABPWRPLANT` `ABPatriot` `ABArFrcCmd*`; GLA `UBCmdHQ_R` `UBHole` `UB*`; China `NB*` set

## 10. REGISTRATION — how INIs load

- **No include list.** The engine loads **all `*.ini` under `Data\INI` recursively** (root + `Object\` + any subfolder). New file = new registration; new section in an existing file merges/overrides. This is how all 9 general factions ship.
- `Data\INI\Default\` = **defaults layer**, not a faction list: `Default\Object.ini` holds `Object DefaultThingTemplate` — "the default values for all the possible fields... used whenever a new object entry is created in other INI files" (verbatim). Missing fields on your objects fall back here (`Buildable = Yes`, `Side = Civilian`, `BuildCost = 0`, ...).
- `ObjectCreationList.ini` (8298 lines) = OCL definitions, not a load index: `ObjectCreationList OCL_FireFieldSmall / CreateObject / ObjectNames = FireFieldSmall / Disposition = ON_GROUND_ALIGNED / End / End`.
- `Data\Scripts\Scripts.ini` (game dir; verified present) = `ScriptAction`/`ScriptCondition` registry for the in-game scripting editor (`InternalName=SET_FLAG`, ...) — **unrelated to object/INI loading**.

## 11. INFANTRY vs AIRCRAFT deltas

Infantry `GLAInfantryRebel` (GLAInfantry.ini:3):

```
  DisplayName = OBJECT:Rebel
  Side = GLA
  EditorSorting = INFANTRY
  BuildCost = 150
  BuildTime = 5.0
  ExperienceValue = 15 15 30 40
  IsTrainable = Yes
  CrushableLevel = 0
  CommandSet = GLAInfantryRebelCommandSet
  KindOf = PRELOAD SELECTABLE CAN_ATTACK ATTACK_NEEDS_LINE_OF_SIGHT CAN_CAST_REFLECTIONS INFANTRY SALVAGER SCORE
  Body = ActiveBody ModuleTag_02
    MaxHealth = 120.0
  Behavior = AIUpdateInterface ModuleTag_03
  Locomotor = SET_NORMAL BasicHumanLocomotor
  ... ; PhysicsBehavior (Mass 5), StealthUpdate, SquishCollide, 7× SlowDeathBehavior + OCLs, PoisonedBehavior ...
  Geometry = CYLINDER
  Shadow = SHADOW_DECAL
  BuildCompletion = APPEARS_AT_RALLY_POINT
```

Aircraft `AmericaJetRaptor` (AmericaAir.ini:477):

```
  DisplayName = OBJECT:Raptor
  Side = America
  EditorSorting = VEHICLE
  BuildCost = 1400
  BuildTime = 20
  IsTrainable = Yes
  CommandSet = AmericaJetRaptorCommandSet
  KindOf = PRELOAD CAN_CAST_REFLECTIONS CAN_ATTACK SELECTABLE VEHICLE SCORE AIRCRAFT
  Body = ActiveBody ModuleTag_02
    MaxHealth = 160.0
  Behavior = CountermeasuresBehavior ModuleTag_10     ; flares
  Behavior = JetSlowDeathBehavior ModuleTag_05
    OCLInitialDeath = OCL_RaptorDeathInitial
  Behavior = EjectPilotDie ModuleTag_06
    AirCreationList = OCL_EjectPilotViaParachute
  Behavior = JetAIUpdate ModuleTag_09
    OutOfAmmoDamagePerSecond = 10%
    MinHeight = 5
    ReturnToBaseIdleTime = 10000
  Locomotor = SET_NORMAL RaptorJetLocomotor
  Locomotor = SET_TAXIING BasicJetTaxiLocomotor
  Geometry = Box
```

Deltas: aircraft = `AIRCRAFT` in KindOf + `JetAIUpdate` (not `AIUpdateInterface`) + `JetSlowDeathBehavior` + `EjectPilotDie` + dual locomotor (flight/`SET_TAXIING`); no `BuildCompletion` (inherited). Infantry = `INFANTRY`, human locomotor, `SquishCollide`, `CYLINDER`, `SHADOW_DECAL`, `BuildCompletion = APPEARS_AT_RALLY_POINT`.
**`DeployToBuilding` does not exist in ZH.** Parachutes: `AmericaParachute` object (`KindOf = PRELOAD PARACHUTE UNATTACKABLE`, AmericaMiscUnit.ini:64) via `PutInContainer = AmericaParachute` on the B52 (AmericaAir.ini:1115) and `AirCreationList = OCL_EjectPilotViaParachute`.

## 12. GENERAL-EXCLUSIVE UNIT GATING

Two gates together: (1) `Side` = general side string; (2) `Prerequisites` on the general's own producer building (buildable only through the general's chain).

`Lazr_AmericaJetSpectreGunship` (LaserGeneral.ini:2) — **no BuildCost**: `IsTrainable = No`, not player-built; deployed by the CC's `SpectreGunshipDeploymentUpdate` (§7). Its gate:

```
  DisplayName         = OBJECT:SpectreGunship
  EditorSorting       = VEHICLE
  Side                = AmericaLaserGeneral
  TransportSlotCount  = 0
  Prerequisites
    Object = Lazr_AmericaAirfield
  End
  ... ; ArmorSet SpectreGunshipArmor; WeaponSet PRIMARY SpectreHowitzerGun ...
  IsTrainable = No             ;Not Player built, so no veterancy
  KindOf = PRELOAD CAN_ATTACK VEHICLE AIRCRAFT SCORE SELECTABLE EMP_HARDENED
  Behavior = AIUpdateInterface ModuleTag_07
    ForbidPlayerCommands = Yes ; this AIUpdate will only do command if from script or AI, not player
  End
  Locomotor = SET_PANIC SpectreGunshipTransitLocomotor
  Locomotor = SET_NORMAL SpectreGunshipOrbitLocomotor
```

Buildable general-exclusive unit `Lazr_AmericaTankMicrowave` (6986):

```
  DisplayName      = OBJECT:Microwave
  Side                   = AmericaLaserGeneral
  BuildCost              = 800
  BuildTime              = 10.0
  Prerequisites
    Object = Lazr_AmericaWarFactory
    Object = Lazr_AmericaStrategyCenter
  End
  CommandSet             = Lazr_AmericaTankMicrowaveCommandSet
```

Ukraine general's exclusive unit = clone with `Side = UkraineZelenskyy` (or `UkraineHrom` /
`UkraineMelnyk`), `Prerequisites / Object = Ukr_<your warfactory/airfield>`, build button in that
general building's CommandSet.

---

## EXECUTION CHECKLIST (prefixes: `Ukraine`, `Ukr_`; generals `UkraineZelenskyy/UkraineHrom/UkraineMelnyk` — shipped)

1. **PlayerTemplate.ini** — 1 faction + 3 general templates (§2).
2. **ControlBarScheme.ini** — 4 schemes (§5).
3. **Science.ini** — `SCIENCE_UKRAINE` intrinsic + purchasable sciences + prefixed general variants (§3).
4. **CommandSet.ini** — worker/CC/barracks/warfactory/airfield sets, `SCIENCE_UKRAINE_CommandSetRank1/3/8`, `SpecialPowerShortcutUkraine`, + per-general prefixed sets (§4).
5. **CommandButton.ini** — build/upgrade/`*_FromShortcut`/`Command_PurchaseScience*` buttons (§6).
6. **SpecialPower.ini** — new power templates + prefixed general clones (§8).
7. **ObjectCreationList.ini** — death/debris OCLs (or reuse base names).
8. **New `Data\INI\Object\UkraineFaction.ini`** — CC (clone §7), worker/dozer, barracks, warfactory, airfield, power/supply, units (clone §9, reuse §9 models), general clones `Ukr_*` with general `Side` + Prerequisites on `Ukr_*` producers (§12), `OCLSpecialPower`/`SpecialAbility` power modules (§8), `GrantUpgradeCreate` freebies.
9. **Upgrade/Weapon/Armor/Locomotor/FXList** — add only genuinely new names; else reuse.
10. **Eva/Speech/Voice/Music/InGameUI/WindowTransitions** — optional flavor.
11. **MappedImages + .tga** — `SideIconImage`/`GeneralImage`/`Medallion*`/`FlagWaterMark`/score-load screens, or reuse.
12. **Test** — shell → lobby shows 4 new factions; per faction: control bar, CC powers, rank 1/3/8 science purchases, general-exclusive unit appears only after its producer exists.
