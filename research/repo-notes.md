# TheSuperHackers/GeneralsGameCode — findings

Repo = reverse-engineered C++ source (4,765 files), NOT in-game data. No unit/general .ini data files exist in the repo (only `Dazzle.INI` under WW3D2). `.txt` files are all CMake/docs.

- `Generals/` = Zero Hour build; `GeneralsMD/` = other build (Generals base/MD).
- Top dirs: Core (WW engine), Generals, GeneralsMD, GeneralsReplays, Tests, Benchmarks, Dependencies, resources (build tooling only).

## ZH SpecialPower module types (Source/GameLogic/Object/SpecialPower/*.cpp)
Concrete special-ability classes (authoritative internal mechanics available for a new general):
- `BaikonurLaunchPower` — orbital/missile launch (no extra keys found).
- `CashBountyPower` — "Bounty" (UpgradeBounty).
- `CashHackSpecialPower` — money hack (UpgradeMoneyAmount).
- `CleanupAreaPower` — area cleanup (CleanupHazardUpdate).
- `DefectorSpecialPower` — convert/capture enemy units (FatCursorRadius).
- `DemoralizeSpecialPower` — debuff; keys BaseRange/BonusRangePerCaptured/MaxRange/BaseDuration/BonusDurationPerCaptured/MaxDuration/FXList.
- `OCLSpecialPower` — object creation at location; keys UpgradeOCL/CreateLocation + spawn modes CREATE_AT_EDGE_NEAR_SOURCE, CREATE_AT_EDGE_NEAR_TARGET, CREATE_AT_LOCATION, CREATE_ABOVE_LOCATION, "deliverer" (parachute drop / orbital strike).
- `SpyVisionSpecialPower` — vision; keys BaseDuration/BonusDurationPerCaptured/MaxDuration + SpyVisionUpdate.
- Base class `SpecialAbility` (SpecialAbility.h, Kris Morness 2002): `doSpecialPowerAtObject`, `doSpecialPowerAtLocation`, `doSpecialPower`.

## Upgrade module types (Include/GameLogic/Module/*Upgrade.h)
ActiveShroud, Armor, CommandSet, CostModifier, Delayed, DelayedWeaponSet, ExperienceScalar, GrantUpgradeCreate, LocomotorSet, MaxHealth, PowerPlant, Radar, Stealth, StatusBits, SubObjects, UnpauseSpecialPower, WeaponBonus, WeaponSet, UpgradeDie.

Use: cite these module types in the design doc to make the new general's ability feel engine-native.
