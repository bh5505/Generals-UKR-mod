# Package 2 - HIMARS de-GLA (L1 + L2/L3-adjacent) - APPLIED

**Package id:** `P2-HIMARS-DEGLA`
**Files:** `Object\Ukr-035_Ukr_HimarsBattery.ini`, `Weapon\UkraineWeapon.ini`,
`ObjectCreationList\UkraineOCL.ini`
**Applied:** 2026-11-29
**Backup:** `mod\work\backup\integ-20261129-082122\` (all three, pre-edit, byte copies)
**Source of truth:** `mod\work\queue\GAMEPLAY-ROUND7.md` (gameplay engineer's latest, which refutes
three of the original brief's premises)

## Applied

| Diff | What | Where |
|---|---|---|
| **A1** | new `Weapon Ukr_HimarsSalvoRocket` appended at EOF | `Weapon\UkraineWeapon.ini` |
| **A2** | `Weapon = PRIMARY ScudStormWeapon` -> `Ukr_HimarsSalvoRocket` | `Ukr-035` WeaponSet |
| **A3** | `CreateObjectDie ModuleTag_13` (OCL_PoisonFieldMedium) deleted | `Ukr-035` |
| **A4** | 72 `ScudStormBuildingGoo` ParticleSysBone lines deleted | `Ukr-035` |
| **A5** | `DeathFX` bio-bomb flare -> `WeaponFX_TomahawkMissileDetonation` | `Ukr-035` |
| **D1** | `Color = R:33 G:255 B:67 A:255` key deleted (not re-set) | `UkraineOCL.ini` |
| **s5** | `NumberOfShots 6 -> 9` | `UkraineOCL.ini` |

## The three poison paths, verified gone

The brief said two. gameplay found a third. All three were reachable; the weapon swap removes the
first two for free and A3 removes the third.

| # | Path | Status |
|---|---|---|
| 1 | `ScudStormMissile` -> `ModuleTag_08` -> `ScudStormDamageWeapon` -> `FireOCL OCL_PoisonFieldLarge` | **gone** (projectile replaced) |
| 2 | `ScudStormMissile` -> `ModuleTag_09` -> `ScudStormDamageWeaponUpgraded` -> `FireOCL OCL_PoisonFieldUpgradedLarge` (gated `Upgrade_GLAAnthraxBeta`) | **gone** (projectile replaced) |
| 3 | `Ukr_HimarsBattery` -> `CreateObjectDie` -> `OCL_PoisonFieldMedium` | **gone** (block deleted) |

Verified by grep over the whole tree after the edit:
`OCL_PoisonField` = 3 hits, **all inside my own explanatory comments**; `ScudStormWeapon` = 0 in code;
`ScudStormBuildingGoo` = 0; `FireOCL` = 2 hits, **both my comments**. No live reference remains.

**A2+A3 were applied as one unit, as required.** A3 alone would have been a regression: with the
ScudStorm projectile still flying, deleting `:1275` alone leaves poison sources 1 and 2 live and turns
one 80-radius field per death into up to two 140-radius fields per rocket.

## Corrections to the brief, honoured

1. **`FireSound = HIMARSLaunch` was NOT written.** It exists nowhere (0 hits `mod\uk`, 0 in retail
   `SoundEffects.ini`) and `Weapon.cpp:195` parses `FireSound`, so it would throw at load. Used
   `TomahawkWeapon` (`SoundEffects.ini:2619`), which is `Sounds = vtomweaa` - byte-identical to
   `ScudStormLaunch` (`:3297`). This is a **no-op on the ear** and is documented as such in the block,
   not sold as a fix.
2. **No hardcoded reticle RGB.** The `Color` key is deleted, not set. `RadiusDecal.cpp:46` leaves
   `m_color == 0`; `:84` reads 0 as `owningPlayer->getPlayerColor()`; `Player.cpp:424` derives that
   from `UkrainePlayerTemplate.ini:17 PreferredColor = R:255 G:215 B:0`. After this edit **zero** green
   `R:33 G:255 B:67` literals remain anywhere in `mod\uk\Data\INI` (verified: 1 -> 0).
3. **There was no duplicate `WeaponSet`.** While applying I hit what looked like a second
   `Weapon = PRIMARY ScudStormWeapon` at L1135. It was the same block shifted up by exactly 72 lines
   from my own A4 deletion. `^Object ` count in the file is 1. Recorded because it is exactly the
   shape of "a stale diff edited the wrong place" and I checked it rather than assumed.

## HELD - not applied

**`ClipSize` / `ClipReloadTime`** on `Ukr_HimarsSalvoRocket` remain `1 / 7000` (donor-copied). It is
still unverified whether the N-shot salvo is one rack or one rocket every 7 s. If sequential, a 6-shot
(now 9-shot) HIMARS takes 42-63 s to empty and the signature weapon is **worse** than the Scud Storm it
replaced (retail `ScudStormWeapon` is `ClipSize = 9` precisely so its nine-shot salvo lands as one
rack). This is the one thing in the package that could make the superweapon worse, and it needs a run,
not a commit. **Do not ship this weapon change to players without measuring it.**

## Also not applied (out of scope tonight)

`E1` (`InitiateSound ScudStormInitiated -> AirRaidSiren`, `SpecialPower\UkraineSpecialPower.ini:7`)
was NOT in the approved list. It is a one-line L4-adjacent audio change with the AudioEvent verified
present at `SoundEffects.ini:70`. Handing back to the orchestrator - it is cheap and it is the last GLA
audio tell on the faction's only superweapon.

## Gates - verbatim

`ValidateFaction.ps1`
```
objects : 70   model refs checked : 1343   hierarchy clashes : 0
missing hlod/refs : 0   bad animations : 0
RESULT: PASS - every model resolves, no hierarchy collisions, all our animations exist
```

`CheckSubObjects.ps1`
```
models scanned : 462   bad sub-object names : 0   unresolved hide/show : 0
RESULT: PASS
```

`CheckBlockNesting.ps1 -SkipFreshPack`
```
RESULT: PASS - every column-0 block header has a matching End, and no End closes nothing
```

`IniSanity.ps1`
```
=== IniSanity: 0 problem(s) across 94 INI files ===
RESULT: PASS
```

Plus PASS: `CheckReferences`, `CheckIniFields`, `CheckObjectFields`, `CheckModuleFields`,
`CheckDuplicates`, `CheckBalance`, `CheckCombatWiring`, `CheckCombatModules`, `ValidateCommandSets`,
`CheckReachability`, `CheckAIHasArmy`, `CheckSkirmishTeams`.

## Invariants checked

- `UkraineWeapon.ini`: 16 `Weapon` headers / 16 column-0 `End` (was 15/15 - +1/+1, as predicted).
- `Ukr-035`: 1 `Object` / 1 col-0 `End`. `UkraineOCL.ini`: 8 / 8.
- `ParticleSysBone` in `Ukr-035`: **188 -> 116** (72 removed, 0 added; the 116 steam/smoke lines intact).
- Line endings: `Ukr-035` CRLF 1315 -> 1243, bare LF 0. `UkraineOCL.ini` CRLF 119, bare LF 0.
  `UkraineWeapon.ini` CRLF 374 / bare LF 165 - **the 165 bare-LF lines are pre-existing** (they were
  165 before the edit, at lines 326-490) and my appended block is CRLF, matching the file's dominant
  style at EOF. Not normalised, deliberately: a reformat of this file is a bug.
- All three files: **0 bytes > 0x7F** (pure ASCII, no Cyrillic, no BOM).
- `NumberOfShots` 6 -> 9 matches the model's 9 tubes (`H1WEAPONA01`..`09`, `Ukr-035:19`).
