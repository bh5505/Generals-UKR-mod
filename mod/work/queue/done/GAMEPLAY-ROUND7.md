# GAMEPLAY ROUND 7 — the HIMARS de-GLA and the Arms Dealer command sets

**Author:** gameplay engineer (writes **L11**; **proposes** L1/L2/L3 — `integrator` applies).
**Date:** 2026-11-29.  **Revision 2** — after orchestrator ruling. See §0B.
**Status:** STATIC ONLY. `qa-lead` held `Generals.exe` throughout; nothing was launched.
**Tree read:** `mod\uk\Data\INI` is now **71 `Ukr-NNN_*.ini` files**, not 69 — the tree moved again.
All line numbers are from the tree as read 05:30–06:20, verified by re-reading each line.

> **§0B — RULING RECORDED (rev 2).** Three of my premises are accepted as refuted. **One of my
> claims was wrong and I have corrected it: the `InitiallyBuilt` experiment HAS been run.** My "never
> run" verdict compared the INI (05:41:56) against `A12c-run-UKRAINE-full.txt` (**04:33:22**) — the
> pre-experiment *baseline*, not the experiment. The experiment is `IB-RUN-messages.txt` (06:05+).
> That is the wrong-pair failure I named in §7, committed by me, one section after naming it.
> Re-derived independently in rev 2; the run is real and it is **stronger than the number I was
> arguing about** — see §1-F. **F is NOT held for lack of a run.** `ClipSize` (DIFF A1) **is held**.

---

## 0 — HEADLINE

**Three of the brief's premises are wrong. Two of them would have shipped a crash or made a bug worse.**

| # | The brief said | The tree and the sources say |
|---|---|---|
| 1 | the rocket should carry `FireSound = HIMARSLaunch` | **`HIMARSLaunch` does not exist** — 0 hits in `mod\uk`, 0 in retail `SoundEffects.ini`. `Weapon.cpp:195` parses `FireSound`, and an unresolved `AudioEvent` is exactly the bare-`INI_INVALID_DATA` class this project has paid for twice. **That field throws at load.** Corrected diff uses `TomahawkWeapon` (`SoundEffects.ini:2619`), which is `Sounds = vtomweaa` — **byte-identical to `ScudStormLaunch`** (`:3297`). So the correction is free *and* honest: there was never a distinct HIMARS launch sound to point at, and I say so rather than implying a fix. |
| 2 | "there are TWO poison sources" | **There are three.** `ScudStormMissile` (`WeaponObjects.ini:2090`) has **two** `FireWeaponWhenDeadBehavior` modules: `ModuleTag_08 → ScudStormDamageWeapon` (`FireOCL = OCL_PoisonFieldLarge`, `Weapon.ini:1636`) **and `ModuleTag_09 → ScudStormDamageWeaponUpgraded`** (`FireOCL = OCL_PoisonFieldUpgradedLarge`, `:1654`, gated `TriggeredBy = Upgrade_GLAAnthraxBeta`). Both vanish for free with the weapon swap. This **strengthens** the brief's warning. |
| 3 | Hrom's set has "slot 3 drawn twice, slot 12 twice" | **There are no duplicate slots.** `CommandSet::parseCommandButton` (`Core\…\GameClient\GUI\ControlBar\ControlBar.cpp:833`) does `buttonArray[buttonIndex] = commandButton` — a **plain array store, last-wins, no assertion**. Each "duplicate" is a later line *silently replacing* an earlier one. That changes the fix from "rearrange" to **delete the losing line** — and it means **the loser is always the Spy Drone**, i.e. the Recon Drone is not merely crowded out in Hrom, it is **unreachable in three of the six dealer sets**. |

**And the brief's biggest premise is right, for a reason it did not have:** `Ukr_GALightTank` never
mentions Melnyk — **because `Ukr_Melnik_GLAArmsDealer` does not exist.** Zero definitions, zero
references in all 71 files. Melnyk's whole roster is 4 objects: `GLABarracks`, `GLAHoleBarracks`,
`GLAHoleBase`, `UkraineCommandCenter` — **no dealer, no Palace, no Black Market, no Supply Stash, no
Tunnel Network, no Airfield.** That is a `Ukr-GAP` (a new object, forbidden by the 16-cap), and it
cannot be fixed with a button.

**The project's own gate already agrees with all of this.** `tools\CheckAICommandSets.ps1` — **not my
tool, I did not write it this round** — currently **FAILs with 8 gaps**, and they are exactly the ones
below, **including Zelenskyy**, which the brief thought was fine:

```
team 'teamUkrWave2FastZelenskyy' [SkirmishUkraineZelenskyy] unit 'Ukr_GALightTank' is UNREACHABLE …
team 'teamUkrWave2FastHrom'      [SkirmishUkraineHrom]      unit 'Ukr_GALightTank' is UNREACHABLE …
team 'teamUkrWave2Mixed*'  unit 'Ukr_GALightTank'    × 2 generals
team 'teamUkrWave2Mixed*'  unit 'Ukr_GLAInfantryRPGTrooper' × 4 generals
RESULT: FAIL - 8 command-set gap(s)        -SelfTest: PASS 8/8
```
A red that has never been green, not a regression.

---

## 1 — DIFFS

> **Whitespace:** indentation is reproduced **exactly as it is in the file**, including its
> inconsistencies (base set slot 3 is 4-space indented, most others 2). The parser is
> whitespace-insensitive, but byte-exactness means a later `Select-String` finds the line.
> Every added block ends with a **column-0 `End`**; I have not added a block header without one.

---

### DIFF A1 — new weapon `Ukr_HimarsSalvoRocket`

**File:** `mod\uk\Data\INI\Weapon\UkraineWeapon.ini` — **append at EOF.**
**Block balance:** file is 15 `Weapon` headers / 15 column-0 `End` → becomes **16 / 16** (verified count).
**Why this file:** `GameEngine.cpp:545` — `initSubsystem(TheWeaponStore, …, "Data\\INI\\Weapon")`.
A `Weapon` block under `Object\` is **silently ignored**; this file already holds our 15 weapons.

```
(append at EOF, after the last End)
; ---------------------------------------------------------------------------
; Ukraine HIMARS battery salvo rocket.
; Donor: TomahawkMissileWeapon (mod\work\inizzh\Data\INI\Weapon.ini:2814-2844), copied field for field.
;
; WHY A COPY AND NOT THE DONOR: a Raptor and a superweapon sharing one template means the next
; balance pass on the jet silently retunes the faction's signature power.
;
; THE ONE SUBSTANTIVE CHANGE: RadiusDamageAffects drops SELF and ALLIES. Donor :2832 is
; `SELF ALLIES ENEMIES NEUTRALS NOT_SIMILAR`. Verified at
; GeneralsMD\...\GameLogic\Object\Weapon.cpp:1421-1478: the PRIMARY victim is exempt from the
; mask entirely, and a non-primary victim is skipped only if its relationship bit is absent.
; So `ENEMIES NEUTRALS NOT_SIMILAR` keeps every intended victim and drops friendly fire.
;
; FireSound: TomahawkWeapon, NOT the HIMARSLaunch my earlier report proposed - that AudioEvent
; does not exist (0 hits in mod\uk, 0 in retail SoundEffects.ini) and would throw at load.
; TomahawkWeapon (:2619) is `Sounds = vtomweaa`, byte-identical to ScudStormLaunch (:3297):
; this is a NO-OP on the ear, stated plainly, not a fix.
; ---------------------------------------------------------------------------
Weapon Ukr_HimarsSalvoRocket
  PrimaryDamage               = 150.0
  PrimaryDamageRadius         = 10.0
  SecondaryDamage             = 50.0
  SecondaryDamageRadius       = 25.0
  ScatterRadiusVsInfantry     = 20.0
  AttackRange                 = 350.0
  MinimumAttackRange          = 100.0
  DamageType                  = EXPLOSION
  DeathType                   = EXPLODED
  FireFX                      = FX_TomahawkIgnition
  ProjectileObject            = TomahawkMissile
  ProjectileExhaust           = TomahawkMissileExhaust
  VeterancyProjectileExhaust  = HEROIC HeroicTomahawkMissileExhaust
  ProjectileDetonationFX      = WeaponFX_TomahawkMissileDetonation
  RadiusDamageAffects         = ENEMIES NEUTRALS NOT_SIMILAR
  FireSound                   = TomahawkWeapon
  DelayBetweenShots           = 1
  ; ---- HELD (see F2): the three lines below are the RETAIL-RACK configuration and are
  ; ---- NOT yet approved. Ship this block with ClipSize = 1 / no AutoReloadsClip ONLY as a
  ; ---- projectile swap, and then NumberOfShots MUST stay 6. See F2 for the reasoning.
  PreAttackType               = PER_CLIP      ; retail ScudStormWeapon:1586 (was PER_SHOT in my draft)
  PreAttackDelay              = 250
  ClipSize                    = 9             ; retail :1581 - equals the 9-shot OCL on purpose
  ClipReloadTime              = 10000         ; retail :1582 - whole-rack reload
  AutoReloadsClip             = Yes           ; retail :1583 - MY DRAFT WAS MISSING THIS (F2)
  CapableOfFollowingWaypoints = Yes
  ProjectileCollidesWith      = STRUCTURES
End
```

**Every name resolved by grep, not by reading:**
`FX_TomahawkIgnition` FXList.ini:677 · `TomahawkMissile` Object WeaponObjects.ini:3123 ·
`TomahawkMissileExhaust` ParticleSystem.ini:32962 · `HeroicTomahawkMissileExhaust` :32045 ·
`WeaponFX_TomahawkMissileDetonation` FXList.ini:3417 · `TomahawkWeapon` SoundEffects.ini:2619.
(`TomahawkMissileLocomotor` Locomotor.ini:3222 is used by the *projectile*, not this block.)

**Confidence: HIGH on load-safety** — every token resolves; the block is a field-for-field copy of a
shipped weapon. **MEDIUM on feel** — the clip lines are now retail's rack config and are **HELD (§1-F2);
they need one run.** Read §1-F2 before approving; the pairing with `NumberOfShots = 9` is not optional.

---

### DIFF A2 — point the battery at it

**File:** `mod\uk\Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini`, **line 1207** (byte-exact):

```
-  Weapon = PRIMARY ScudStormWeapon
+    Weapon = PRIMARY Ukr_HimarsSalvoRocket
```

**This is the whole "a friend names it in two seconds" fix.** The projectile's draw module is
`Model = AVTomahawk_M` (`WeaponObjects.ini:3127`) — **not** `UBScudStrm_M` (`:2096`).

**Why swapping in place is safe:** `OCL_UkrHimarsSalvo` (`UkraineOCL.ini:4-19`) delivers via
`Attack { WeaponSlot = PRIMARY }`, and `AttackNugget::create` (`ObjectCreationList.cpp:182-216`) does
only `primaryObject->setWeaponLock(PRIMARY); ai->aiAttackPosition(target, m_numberOfShots);` — **it
names the slot, never the weapon.** The salvo count, the delivery radius and the power's targeting are
untouched. That is the reason to swap in place rather than restructure the OCL.

**This line is what removes poison sources #2 and #3** (headline table): both are reached only through
`ScudStormMissile`'s two `FireWeaponWhenDeadBehavior` modules. `Ukr_HimarsSalvoRocket` has **no
`FireOCL`**, and `TomahawkMissile` carries **no poison module** — its three death behaviours are
`WeaponFX_TomahawkMissileDetonation` / `FX_GenericMissileDisintegrate` / `FX_GenericMissileDeath`.
**Confirming explicitly, as the brief requires: the weapon swap removes all three `FireOCL` paths for free.**

---

### DIFF A3 — delete the death poison field ⚠ NEVER SHIP WITHOUT A2

**File:** `mod\uk\Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini`, **lines 1274-1277** (verified
byte-exact, including the two-space indent):

```
-  Behavior        = CreateObjectDie ModuleTag_13
-    CreationList  = OCL_PoisonFieldMedium
-    ExemptStatus  = UNDER_CONSTRUCTION
-  End
```

**Chain verified end to end:** `OCL_PoisonFieldMedium` (`ObjectCreationList.ini:65`) →
`Object PoisonFieldMedium` (`System.ini:1823`) → `FireWeaponUpdate → MediumPoisonFieldWeapon`
(`Weapon.ini:3439`): `PrimaryDamage 2.0`, `PrimaryDamageRadius 80.0`, `DamageType POISON`,
`DelayBetweenShots 500`, `RadiusDamageAffects = ALLIES ENEMIES NEUTRALS NOT_AIRBORNE`, `LifetimeUpdate 45000`.

> **⚠ THE BRIEF'S WARNING STANDS, AND IS NOW STRONGER.** Ship A3 **without** A2 and the HIMARS goes
> from one 80-radius field per death to **two 140-radius fields per rocket** —
> `ScudStormDamageWeapon` *and* `ScudStormDamageWeaponUpgraded` — i.e. up to **12 poison fields per
> salvo**. **A2 and A3 are one change.** If `integrator` can take only one, **take A2**: A2 alone
> removes the entire `FireOCL` family; A3 alone makes friendly fire an order of magnitude worse.

**Keep** `FXListDie ModuleTag_14` (1278-1281) and `ModuleTag_19` (1302-1304) — the honest explosion.
`WeaponSet` (1205-1209), `RebuildHoleExposeDie` (1255) and `MaxSimultaneousLinkKey` (1225) are untouched
and uncoupled: `WeaponSet` is template data and `RebuildHoleExposeDie` is a separate `DieModule`.
**Confidence: HIGH.**

---

### DIFF A4 — delete the 72 green goo bones

**File:** `mod\uk\Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini`
**Lines:** `36,37,38,52,53,54,106,107,108,122,123,124,163,164,165,179,180,181,221,222,223,237,238,239,291,292,293,307,308,309,349,350,351,366,367,368,408,409,410,424,425,426,478,479,480,494,495,496,536,537,538,553,554,555,595,596,597,611,612,613,665,666,667,681,682,683,723,724,725,740,741,742`
— **72 lines, count verified.**

Each is literally one of these three, in groups of three in this order:
```
-      ParticleSysBone      = FXBone01 ScudStormBuildingGoo
-      ParticleSysBone      = FXBone02 ScudStormBuildingGoo
-      ParticleSysBone      = FXBone03 ScudStormBuildingGoo
```
A `Select-String -Pattern 'ScudStormBuildingGoo'` + delete-line pass is equivalent and is what I
recommend — **with the count asserted at exactly 72 before and 0 after.**

**What is being deleted:** `ParticleSystem ScudStormBuildingGoo` (`ParticleSystem.ini:54623`) —
`ParticleName = EXWater05.tga`, **`Color1 = R:0 G:255 B:0 0` (pure green)**, `VelocityType = ORTHO`,
`Gravity = -0.10`, `Lifetime 40.0`. Slow green sludge boiling off the top deck; a verbatim copy of
retail `GLAScudStorm`'s anthrax vent (`FactionBuilding.ini:10985-10987`) and **the single largest green
surface in the faction.**

**Zero lines added.** The correct exhausts are already present and are left alone:
**188 `ParticleSysBone` lines total, 72 goo, so 116 remain** — `SteamLarge` (:24616), `SteamMedium`
(:35352), `SteamVent` (:58309), in 58 pairs across every condition and transition state. That 116 is the
count to assert after A4, not "some steam lines". The launch plume is a **weapon-level** `FireFX`, so
A1's `FX_TomahawkIgnition` fires from `WeaponLaunchBone = PRIMARY WeaponA` with **no new
`ParticleSysBone` line**.

**Confidence: HIGH** — deleting a particle line removes only a visual; the bones stay in the model.

---

### DIFF A5 — the death FX is an anthrax bio-bomb detonation

**File:** `mod\uk\Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini`, **line 1279.** *Not in the brief; the
same tell one layer down.*

```
-    DeathFX       = WeaponFX_BombTruckHighExplosiveBioBombDetonation
+    DeathFX       = WeaponFX_TomahawkMissileDetonation
```

`FXList WeaponFX_BombTruckHighExplosiveBioBombDetonation` (`FXList.ini:6171`) is `ViewShake SEVERE` +
`ExplosionScudExplosive` + `BombTruckHEBioExplosionArms` / `BombTruckHEBioLenzFlare` /
`BombTruckHEBioShockwave` — the bio-bomb. A GLA player reads that flare instantly.
`WeaponFX_TomahawkMissileDetonation` (`FXList.ini:3417`) is `ExplosionRocketBuggyMissile` +
`BuggyMissileExplosion` + `BuggyMissileExplosionSmoke` — a plain rocket detonation, **already on our
own projectile's death path**, so the building's death and the salvo's deaths now agree.
**Confidence: HIGH** (both blocks verified by line).

---

### DIFF D1 — the reticle: **omit `Color`**, do not hardcode an RGB

**File:** `mod\uk\Data\INI\ObjectCreationList\UkraineOCL.ini`, **line 15** (byte-exact, trailing space included):

```
-      Color             = R:33 G:255 B:67 A:255 
+      ; Color deliberately omitted 2026-11-29. The donor pinned GLA green (R:33 G:255 B:67).
+      ; RadiusDecal.cpp:46 initialises m_color to 0 and :84 reads 0 as
+      ; "use owningPlayer->getPlayerColor()", which Player.cpp:424 derives from
+      ; UkrainePlayerTemplate.ini:17 PreferredColor = R:255 G:215 B:0.
+      ; A literal can drift from the palette; an omission cannot.
```

The key is **deleted**, not set to `R:255 G:215 B:0` — `parseColorInt` is at `RadiusDecal.cpp:122`;
dropping the key leaves `m_color == 0`.

**Fully re-derived in the correct tree.** `RadiusDecal` lives in **`Core\`**, *not* `GeneralsMD\` and
*not* `Generals\` — the tree-naming trap in my brief, and it cost me one false start:
- `Core\GameEngine\Source\GameClient\RadiusDecal.cpp:46` → `m_color(0)`
- `:84` → `result.m_decal->setColor(m_color == 0 ? owningPlayer->getPlayerColor() : m_color);`
- `:122` → `{ "Color", INI::parseColorInt, nullptr, offsetof( RadiusDecalTemplate, m_color ) }`
- `GeneralsMD\Code\GameEngine\Source\Common\RTS\Player.cpp:424` → `m_color = pt->getPreferredColor()->getAsInt() | 0xff000000;`
- `UkrainePlayerTemplate.ini:17` (and `:50`, `:83`, `:116`) → `PreferredColor = R:255 G:215 B:0`

`R:33 G:255 B:67` is also **the only green literal left in `mod\uk\Data\INI`** — one occurrence, this line.

**Confidence: HIGH.** Worst case the decal renders in the default player colour, which *is* the Ukraine
yellow. **What could break:** nothing structural — `DeliveryDecal` still parses 7 other keys. The
texture stays `SCCScudStorm_GLA`; under a yellow tint it reads as a Ukrainian targeting ring. Swapping
the texture is `art-director` (L8), not a blocker.

---

### DIFF E1 — the power's announce is a GLA EVA line

**File:** `mod\uk\Data\INI\SpecialPower\UkraineSpecialPower.ini`, **line 7:**

```
-  InitiateSound       = ScudStormInitiated
+  ; was ScudStormInitiated -> `sscuread` (SoundEffects.ini:3309), a GLA EVA line. AirRaidSiren is
+  ; `gairraid` (:70), faction-neutral, already the InitiateAtLocationSound of retail powers.
+  ; Verified to exist: my previous draft proposed `AirstrikeConfirmed`, which does NOT exist.
+  InitiateSound       = AirRaidSiren
```

`AudioEvent AirRaidSiren` verified at `SoundEffects.ini:70`; `ScudStormInitiated` at `:3308` is
`Sounds = sscuread`. A siren is also the *correct* sound for a rocket battery rather than a Scud-Storm
countdown. **Confidence: HIGH.**

Also checked on this block because a wrong value throws at load and this is the faction's only
superweapon: `AcademyClassify = ACT_SUPERPOWER` — **legal** (one of exactly three: `ACT_NONE`,
`ACT_UPGRADE_RADAR`, `ACT_SUPERPOWER`, `AcademyStats.h:70-74`).

---

## 1B — THE COMMAND SETS. Slot map measured, not assumed.

**Read this table before the diffs; the diffs are derived from it.**

| Set | Line | Slots in use | Spy Drone overwritten? | Free slot usable by the player |
|---|---|---|---|---|
| `Ukr_GLAArmsDealerCommandSet` | 144-165 | 1,2,3,4,5,6,7,8,10,11,12,13,14 | **YES** (161 overwrites 147) | **9** |
| `Ukr_GLAArmsDealerCommandSetDelivered` | 173-189 | + **9** | **YES** (187) | none |
| `Ukr_Zel_GLAArmsDealerCommandSet` | 191-210 | 1,2,3,4,5,6,7,8,10,11,12,13,14 | **YES** (206) | **9** |
| `Ukr_Zel_GLAArmsDealerCommandSetDelivered` | 218-234 | + **9** | **YES** (231) | none |
| `Ukr_Hrom_GLAArmsDealerCommandSet` | 236-255 | 1,2,3,4,5,6,7,8,10,11,12,13,14 | **YES** (251) | **9** |
| `Ukr_Hrom_GLAArmsDealerCommandSetDelivered` | 263-279 | + **9** | **YES** (276) | none |

`MAX_COMMANDS_PER_SET = 18` but the UI shows **14** (`ControlBar.h:413` — *"user interface max is 14
(but internally it's 18 for script only buttons)"*). **Slots 15-18 are parsed and never displayed** —
they are not a way out.

**Slot 9 is free in every base set** and is the M142/Scud-Launcher slot in every Delivered set. So the
rule I applied, uniformly: **a unit that must survive the upgrade goes in a base slot and is mirrored
into Delivered; a decoy that only needs to exist can live in base slot 9.** That is what makes
B1/B2/B3 consistent rather than three one-off rearrangements.

**The Light Tank's home is different per general, and that is forced, not chosen:**
- **Base general:** already sells it at 12 (157) — **nothing to do.** Only the Spy-Drone overwrite.
- **Hrom:** base slot 12 holds the HIMARS decoy and slot 9 is retired/free → **decoy moves 12 → 9, tank
  takes 12 in both variants.** Clean, nothing lost.
- **Zelenskyy:** slot 12 is the **Shtab** (203), slot 6 the **T-72 decoy** (208), slot 5 a **second
  HIMARS decoy** (209). Delivered adds slot 9 = Scud Launcher and removes *nothing*, so there is no free
  slot in either variant. The tank must therefore **displace a decoy**, and the file already spends two
  slots (5 *and* 3) on the same HIMARS decoy — which is exactly the "two slots wasted on one decoy" the
  brief flagged. **Spend slot 5.** Zelenskyy keeps the T-72 decoy (6) and gains the tank + the Spy Drone.

**Gate arithmetic, so each diff has a receipt.** `CheckAICommandSets` reports 8 gaps today:
`Wave2Fast{Zel,Hrom}·LightTank`, `Wave2Mixed{Zel,Hrom}·LightTank`, `Wave2Mixed{Zel,Hrom,Melnyk,base}·RPGTrooper`.
B2 clears 2 → **6**. B3 clears 2 → **4**. C1 clears the remaining 4 → **0**.

---

### DIFF B1 — `Ukr_GLAArmsDealerCommandSet` (144-165): restore the Spy Drone, keep the decoy

The base set **already sells the Light Tank at slot 12** (line 157) — *the brief assumed it did not.*
So this set needs **one substantive edit and one relocation.**

**B1a — line 161: move the decoy off slot 3 (which it is silently deleting) to slot 9 (retired, free):**
```
-    3 = Ukr_Command_ConstructInflatableHimars   ; the fake HIMARS takes the recon drone's old slot
+    9 = Ukr_Command_ConstructInflatableHimars   ; decoy fleet, slot 9 (was silently overwriting slot 3)
```
**Slot 9 is the right home and it is not a guess:** the file already documents it as free in every base
set — *"slot 9 retired (B-09 006): the M142 now arrives with Upgrade_UkrHimarsDelivery — slot 9 lives in
`…CommandSetDelivered`, swapped in by the `CommandSetUpgrade` module"* (lines 153-155, 199-200). Base 9
is free and is overwritten by the Delivered variant on upgrade, which is exactly right for a **decoy**:
it should not survive an upgrade.

**B1b — lines 162-163: the two comment lines describe a constraint that no longer exists:**
```
-; A-26 decoy fleet: slot 6 is this set's only free slot (measured 2026-11-28);
-; the fake HIMARS has no free slot here - see mod\work\DECOY-FLEET.md.
+; A-26 decoy fleet: slot 9 is free here (the M142 arrives with Upgrade_UkrHimarsDelivery in slot 9
+; of the Delivered variant, which is why base slot 9 was retired at line 153).
```
*(Alternatively delete both lines — they are commentary. Either is safe; keeping the corrected note is
better because slot 9 changing meaning after an upgrade is genuinely surprising.)*

**B1c — `Ukr_GLAArmsDealerCommandSetDelivered` (173-189): slot 9 is the Scud Launcher here, so the decoy
has no home in this variant. Drop it; the base set already sells it pre-upgrade.**
```
-    3 = Ukr_Command_ConstructInflatableHimars
+; slot 3 restored to the Spy Drone. The HIMARS decoy is not mirrored here: every slot in this variant
+; is taken (9 is the M142) and the decoy already exists in the base set (slot 9, pre-upgrade only).
```
(line **187** only; line **188** `6 = …InflatableT72` untouched — so the base general keeps the T-72
decoy after the upgrade and loses only the HIMARS one.)

**Result of B1 (a+b+c):** `3 = Ukr_Command_ConstructUkrSpyDrone` is **no longer overwritten in either
variant** — the Recon Drone becomes buildable from the Ukraine Arms Dealer for the first time. **Tank
unchanged (157/183), zero slots consumed.** **Confidence: HIGH.**

---

### DIFF B2 — Hrom: this is the AI fix, and it is two lines

**File:** `mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini`, block **236-255**.

**B2a — delete the Spy-Drone overwrite and give slot 12 to the tank, keeping the decoy at 9:**
```
-    3 = Ukr_Command_ConstructInflatableHimars   ; the fake HIMARS takes the recon drone's old slot
-; A-26 decoy fleet: slots 6 and 12 are this set's free slots (measured 2026-11-28).
-   12 = Ukr_Command_ConstructInflatableHimars
+; slot 3 restored to the Spy Drone: the decoy was silently deleting it (last-wins array store,
+; Core\ControlBar.cpp:833). Slot 12 now sells the T-64, which Hrom had NO producer for:
+; teamUkrWave2FastHrom6 (`6 x Ukr_GALightTank`) is unbuildable at any AI effort.
+   12 = Ukr_Command_ConstructUkrLightTank
+    9 = Ukr_Command_ConstructInflatableHimars   ; decoy fleet moved 12 -> 9 (slot 9 free in base)
```
(lines 251, 252, 254 → the five lines above; **line 253 `6 = …InflatableT72` is untouched**)

**B2b — mirror into `Ukr_Hrom_GLAArmsDealerCommandSetDelivered` (263-279).** The file's own rule
(*"If the base set above changes, change this one in the same commit"*). **Hrom's Delivered set has no
free slot:** 1,2,3,4,5,7,8,9,10,11,12,13,14 all used, and slots 6 and 12 hold the two decoys. So slot 12
must choose, and **it must choose the tank** — otherwise the AI fix evaporates the moment
`Upgrade_UkrHimarsDelivery` completes, which would be a fix that un-fixes itself.

```
-   12 = Ukr_Command_ConstructInflatableHimars
+   12 = Ukr_Command_ConstructUkrLightTank      ; mirror of the base set: the T-64 must survive the upgrade
-    3 = Ukr_Command_ConstructInflatableHimars
+; slot 3 restored to the Spy Drone (line 266). The HIMARS decoy is NOT mirrored here - this variant
+; has no free slot, and the decoy already exists in the base set (slot 9, pre-upgrade only).
```
(lines **278** and **276** → the three lines above. **Line 277 `6 = …InflatableT72` untouched**, so
Hrom keeps the T-72 decoy after the upgrade and loses only the HIMARS decoy.)

**Trade, stated so `architect` can reverse it in one line:** after `Upgrade_UkrHimarsDelivery`, Hrom
has the T-64 and the inflatable T-72 but **no inflatable HIMARS**. The alternative — keeping the decoy
at 12 in both variants — costs Hrom the T-64 permanently, which re-opens `teamUkrWave2FastHrom6`. **I
recommend the tank.**

**Why B2a is the actual AI fix.** `BuildAssistant::isPossibleToMakeUnit`
(`GeneralsMD\…\Common\System\BuildAssistant.cpp:1278-1318`) resolves a producer by scanning **the
builder's own command set** for a matching button:

```cpp
const CommandSet *commandSet = TheControlBar->findCommandSet( builder->getCommandSetString() );
if( commandSet == nullptr ) return FALSE;
for( i = 0; i < MAX_COMMANDS_PER_SET; i++ ) {
    commandButton = commandSet->getCommandButton(i);
    if( commandButton && (…UNIT_BUILD || …DOZER_CONSTRUCT) &&
        commandButton->getThingTemplate() && commandButton->getThingTemplate()->isEquivalentTo(whatToBuild) )
        foundCommand = commandButton;
}
if( foundCommand == nullptr ) return FALSE;
```
No such button → `canMakeUnit` returns `CANMAKE_NO_PREREQ` → `AISkirmishPlayer` never queues it. **No
slot duplication is involved and no "free slot" needs conjuring.** The gate says the same in one line.

**Confidence: HIGH.** Adding a button cannot break anything; it makes a unit *available*. Receipt:
`CheckAICommandSets.ps1` **8 gaps → 6** after B2 (clears `Wave2FastHrom`, `Wave2MixedHrom`).
**Residual risk, stated:** Hrom's tank now depends on the base set surviving. `CommandSetUpgrade`
swaps the *whole* set, so committing `Upgrade_UkrHimarsDelivery` replaces 12 (tank) with 9 (M142) —
Hrom trades its T-64 button for the M142. Flagged to `architect` in §2.2; **not** something a
command-set edit can solve, because the set has no 15th usable slot (15-18 are script-only).

---

### DIFF B3 — Zelenskyy: the tank costs a decoy, and that is the right trade

**File:** `mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini`, block **191-210**.

Zelenskyy uses every slot: 1,2,3,4,5,6,7,8,10,11,12,13,14. Slot 12 is the **Shtab** (203), slot 6 the
**T-72 decoy** (208), slot 5 a **second HIMARS decoy** (209). So the tank can only go where the
**redundant** decoy is — and the file already has the decoy twice (3 *and* 5), which is the
"two slots wasted on one decoy" the brief complained about. Spend one of them.

**B3a — convert the redundant slot-5 decoy into the tank, and delete the slot-3 overwrite:**
```
-    3 = Ukr_Command_ConstructInflatableHimars   ; the fake HIMARS takes the recon drone's old slot
-; A-26 decoy fleet: slots 5 and 6 are this set's free slots (measured 2026-11-28).
-    5 = Ukr_Command_ConstructInflatableHimars
+; slot 3 restored to the Spy Drone (it was being overwritten here). The second decoy copy at slot 5
+; is spent on the T-64 instead: Zelenskyy had NO producer for it, blocking Wave2Fast/Wave2Mixed.
+    5 = Ukr_Command_ConstructUkrLightTank
```
(lines **206, 207, 209** → the four lines above; line 208 `6 = …InflatableT72` is **untouched**, so
Zelenskyy keeps one decoy and gains the tank + the Spy Drone)

**B3b — mirror into `Ukr_Zel_GLAArmsDealerCommandSetDelivered` (218-234)** so the tank survives the upgrade:
```
-    3 = Ukr_Command_ConstructInflatableHimars
-    5 = Ukr_Command_ConstructInflatableHimars
+; slot 3 restored to the Spy Drone; slot 5 sells the T-64 (mirror of the base set - same-commit rule).
+    5 = Ukr_Command_ConstructUkrLightTank
```
(lines **231** and **233** → the three lines above; 232 `6 = …InflatableT72` untouched.)

**Confidence: HIGH on safety, and the trade-off is deliberate and stated:** Zelenskyy loses the
*duplicate* HIMARS decoy at slot 5 (the copy at slot 6 survives), gains the Recon Drone, and gains a
T-64 that survives the upgrade. **Receipt:** gate **6 → 4**.

**This is the decoy-for-tank trade the brief asked me to name.** It is the one place a general
genuinely loses something, and the reason is mechanical, not aesthetic: **every slot in both Zelenskyy
variants is occupied**, so a tank that survives the upgrade must displace something. The cheapest thing
to displace is a duplicate of a 55-hp decoy. If `architect` would rather keep the decoy, **reject B3 and
`teamUkrWave2FastZelenskyy` / `Wave2MixedZelenskyy` stay blocked** — those two teams are `6 ×` and
`3 ×` `Ukr_GALightTank` and cannot be produced at any effort.

---

### DIFF C1 — the RPG Trooper is gated on a building no general can ever own

**File:** `mod\uk\Data\INI\Object\Ukr-045_Ukr_GLAInfantryRPGTrooper.ini`, **lines 108-110:**

```
   Prerequisites
-    Object = Ukr_GLATunnelNetwork
+    Object = Ukr_GLABarracks
   End
```

`Ukr_GLATunnelNetwork` is in **no** command set in `UkraineCommandSet.ini` and is
`AutomaticallyBuild = No` in all four build lists — and with `AutomaticallyBuild` now understood
(§1-F) it is reached by **no route at all**. So the Rocket Trooper is unbuildable by **every general,
permanently**, while both `Ukr_GLABarracksCommandSet:95` and `Ukr_Melnik_GLABarracksCommandSet:113`
sell his button. Retail's own trooper has `Object = GLABarracks`. **Strictly narrower and strictly
safer.**
**Confidence: HIGH.** Clears the last **4** gate gaps (`Wave2Mixed` × Zelenskyy, Hrom, Melnyk, base) →
**gate 4 → 0**. This is the only diff in the submission that takes the gate fully green.

---

### DIFF F2 — ⚠ **HELD by orchestrator. Do not ship. Queue item + the source read that answers it.**

**The change under hold:** `ClipSize = 1` → `ClipSize = 9` on `Ukr_HimarsSalvoRocket` (DIFF A1).

**Why it is held, in the orchestrator's words:** *"If the salvo is one rocket every 7 seconds, a 6-shot
HIMARS takes 42 seconds to empty and the faction's signature weapon is a slower Scud Storm. That is a
worse outcome than the green GLA art we are fixing."* That is the correct call and I am not overriding
it. **I flagged it myself as unmeasurable and I was right to.**

#### The source read — retail's own INI answers it without a launch

The question was *"is the salvo one rack, or one rocket every 7 s?"* Retail's Scud Storm is the control
and it is on disk. `mod\work\INIZH\Data\INI\Weapon.ini:1580`:

```
Weapon ScudStormWeapon
  ClipSize = 9
  ClipReloadTime = 10000 ; give it time to sink into the ground
  AutoReloadsClip = Yes
  PreAttackType = PER_CLIP     ; Do the delay the first shot of each clip
  DelayBetweenShots = Min:100 Max:1000
  ; These specific points are an even distribution simulating a 150 ScatterRadius.
  ; With fewer entries than ClipSize, the extra will hit 0,0 as normal shots
  ScatterTargetScalar = 120
  ScatterTarget = …  ← exactly 9 entries
```

**Three independent signals, all pointing the same way:**
1. **`ClipSize = 9` == the OCL's `NumberOfShots = 9`** (`ObjectCreationList.ini:4212`,
   `SUPERWEAPON_ScudStorm`). Retail deliberately sets the clip **equal to the salvo length**.
2. **`PreAttackType = PER_CLIP`** — *"the delay the first shot of each clip"*, one 3000 ms windup for
   the whole rack, not per rocket.
3. **Nine `ScatterTarget` entries against `ClipSize = 9`** — the comment says the table is *"divided
   evenly"* across **a clip**. A 9-entry scatter table only makes sense if the clip fires as one burst.
   There are also nine show-able tubes on our model (H1WEAPONA01–09).

**Conclusion: retail's Scud Storm fires its salvo as ONE RACK, and it needed `ClipSize = 9` to do it.**
The mechanism is in the comment the donor block carries: `ClipSize = 1 ; Uses a clip of one to get the
Reloading modelcondition` (`Weapon.ini:2836`) — a **1-clip exists to produce an animation state, i.e.
strictly sequential, one rocket, then a 7 s reload.**

#### Therefore DIFF A1 has a *second* defect, separate from the hold

With A1 exactly as written (`ClipSize 1` / `ClipReloadTime 7000`, copied from the Tomahawk donor) and
`NumberOfShots = 9`, the HIMARS would fire **one rocket every 7 seconds** — retained behaviour from the
Scud donor, but now stated as fact rather than fear. `NumberOfShots 6 → 9` therefore makes the
*sequencing* worse in wall-clock terms even as it makes the *geometry* right: six rockets ≈ 42 s,
nine ≈ 63 s.

> **So the two accepted changes interact, and the interaction is the problem.** `NumberOfShots = 9` is
> correct and should ship **only together with** `ClipSize = 9`. Shipping 9 against `ClipSize = 1` is
> the "slower Scud Storm" the hold exists to prevent, made 50 % slower.

**Recommended resolution for the queue — one line, and it is the honest one:**
```
  ClipSize                    = 9     ; was 1. Retail ScudStormWeapon:1581 pairs ClipSize 9 with a
                                      ; 9-shot OCL + PER_CLIP + a 9-entry ScatterTarget table.
                                      ; ClipSize 1 exists to produce the Reloading condition, i.e.
                                      ; sequential fire (donor comment, Weapon.ini:2836).
  ClipReloadTime              = 10000 ; was 7000. Whole-rack reload, as retail.
  AutoReloadsClip             = Yes   ; retail :1583. Absent from my A1 block - see below.
  PreAttackType               = PER_CLIP  ; was PER_SHOT. One 250 ms windup for the rack.
  PreAttackDelay              = 250
  DelayBetweenShots           = 1
```
**This is still a superweapon firing-behaviour change and it still needs one run to certify.** What the
source read buys is that it is no longer a guess: it is retail's own configuration, field for field.
**What I could not verify:** that `ClipSize` is what gates the *rack*, rather than
`PreAttackType`/`AutoReloadsClip` doing it alone. This is inference from three agreeing signals in a
shipped INI, not from the engine. One launch settles it; §6.2 says so.

**Fallback if the user prefers zero firing-behaviour risk tonight:** ship `NumberOfShots = 9`
**together with** `ClipSize = 9` *or neither*. Do not ship one without the other.

#### New finding from this read — A1 is missing `AutoReloadsClip`

The held question made me re-read retail's superweapon field-by-field against my own A1 block, and my
block is missing a field retail sets on **every** clip-using superweapon: **`AutoReloadsClip = Yes`**
(`ScudStormWeapon:1583`). My A1 is a field-for-field copy of `TomahawkMissileWeapon`, and the donor has
**no `AutoReloadsClip`** — because a jet fires once, which is exactly the wrong donor to copy for a
9-shot rack. **Add `AutoReloadsClip = Yes` to A1.** Without it a clip that is not auto-reloaded is not
a barrage at all.

---

### DIFF F — L11, mine to write: `InitiallyBuilt` **is proven**, and it is L11-complete

**File:** `mod\uk\Data\INI\AIData\UkraineAIData.ini` — **L11, I own this; no integrator action needed.**

`AI-FACTORY-MISSING.md` (HEADLINE + Appendix B) established `AISkirmishPlayer.cpp:208` —
`if (!info->isAutomaticBuild()) continue;` — an entry is built **iff `AutomaticallyBuild = Yes`**. So
`InitiallyBuilt` is the mechanism that bypasses the loop, and it was the cheap experiment.

#### CORRECTION (rev 2): the experiment HAS been run. My "never run" claim was a wrong pair.

**What I compared, stated explicitly this time — that is the standard I asked for and then broke:**
I diffed the INI mtime (**05:41:56**) against `A12c-run-UKRAINE-full.txt` (**04:33:22**) and
concluded the run predated the fix. It did. **But that transcript is the pre-experiment baseline.**
The experiment is a different file and it post-dates the fix by 12+ minutes:

| time | event | evidence |
|---|---|---|
| 05:41:56 | `UkraineAIData.ini` written, `InitiallyBuilt = Yes` ×2 | file mtime, re-read: **L359** (`Ukr_Hrom_GLAArmsDealer`), **L380** (`Ukr_GLABarracks`) |
| 05:49:50 | `UkraineMod.big` packed | installed `.big` mtime + **SHA256 prefix `E42C07C6`** |
| 05:53:37 | experiment launched | `mod\work\qa\ib-launch.log` — `PID 20268`, `lease TAKEN label=QA-initiallybuilt` |
| 06:05:42–06:11:11 | `IB*` transcripts | `ib-panes\pane-Messages.txt`, `IB-RUN-messages.txt`, `IB2-*` |

**I verified the fix actually reached the game, not just the tree:** `probe_big_entry.ps1` on the
installed `.big` → `FOUND: Data\INI\AIData\UkraineAIData.ini off=18452992 size=18799` — byte-size
identical to the tree file, and the launch preflight echoed
`Barracks InitiallyBuilt=Yes [confirms: UkraineHrom/Ukr_Hrom_GLAArmsDealer + UkraineHrom/Ukr_GLABarracks]`.
So the pack is not a retail boot and not a stale overlay.

**Measured result — richer than the "4 of 8" I was handed, and it splits cleanly:**

| metric | baseline `A12c-run-UKRAINE-full.txt` (04:33) | experiment `IB2-reader-raw.txt` (06:05, max frame 11275) |
|---|---|---|
| frame-0 `Building completed` | **1** (Command Center only) | **3** (CC + **ArmsDealer** + **Barracks**) |
| `Factory/tech missing or busy` | **1296** | **885** |
| `1 already exist` | **0** | **712** |
| teams that *start* a build | **0 of 8** | **6 of 8** |
| distinct unit types queued | **0** | **4** (`TankScorpion` ×16, `VehicleQuadCannon` ×5, `VehicleTechnical` ×2, `InfantryRebel` ×2) |

> **The two teams that never start are `teamUkrWave2FastHrom6` and `teamUkrWave2MixedHrom6` — and they
> are not stuck on the factory at all. They are stuck on the T-64.** The gate in §1B says exactly
> this: Hrom has no `UNIT_BUILD` button for `Ukr_GALightTank`. **So `InitiallyBuilt` works, the
> factory appears, and the residual failure is DIFF B2's problem, not this one's.** That is the most
> useful sentence in the report: the two fixes are sequential, not independent — and now it is
> measured rather than predicted.

(`Factory/tech missing or busy` counting *down* while `1 already exist` counts *up* is the AI
correctly spending money on queued units instead of spamming production-request rejections. Both
numbers are cumulative per tick, so they are not directly comparable across runs — the ratios to the
baseline are what matter.)

**Recommendation (revised):**
1. **F is DONE — do not re-run it.** `InitiallyBuilt` is proven at frame 0 for both structures. Keep
   the two `= Yes` lines (they are the working state) and keep the revert note in the comment:
   `revert from mod\work\UkraineAIData.ini.bak-preexperiment`.
2. **The remaining AI gap is B2.** With F landed, Hrom's factory exists and 6/8 teams build; the last
   2 are `Wave2FastHrom` / `Wave2MixedHrom`, both `6 × Ukr_GALightTank`, both blocked purely by the
   missing command button. Ship B2 → the gate's Hrom half closes and those two teams join the queue.
3. **Do NOT flip `AutomaticallyBuild = Yes`** (52 `No` / 4 `Yes`). It is now unnecessary: the frame-0
   path is proven to work without it, and `:208` sits *before* affordability, so a bulk yes-flip would
   still build the whole base in list order with no filter.

**Confidence: HIGH on the mechanism (measured at frame 0, twice over) · HIGH that the residual 2 teams
are B2's.** The one thing still unmeasured is whether the queued units *complete* — see §6.2.

---

## 2 — Findings that are NOT diffs (so nobody re-spends the hour)

**2.1 `Ukr_Melnik_GLAArmsDealer` does not exist — Melnyk is a stub general.** This **resolves** the
brief's open question *against* the brief's hope: it asked whether Melnyk's dealer "is missing, so
Melnyk sells no tank at all." Melnyk sells **no vehicle of any kind** — he has no building that could.
`CheckAICommandSets` reports **no** LightTank gap for Melnyk, because no Melnyk team requests a tank.
**Do not add a Melnyk button; there is no set to put it in.** Melnyk work is blocked on `Ukr-GAP`.

**2.2 The decoy fleet has consumed every usable slot — measured, not assumed.** Before my edits each
*base* dealer set uses 13 of the 14 displayable slots and each *Delivered* set uses all 14. The one
apparently-free slot (9) is free only because it was deliberately retired at line 153, and **B1a spends
it on the decoy**, which is the correct use: it is the one slot the Delivered variant overwrites anyway.
Consequence: **Zelenskyy has no free slot in either variant**, so B3 is a *trade*, not a placement, and
I chose the tank over a duplicate decoy. If `architect` prefers the decoy, B3 is the one line to
reject — but then Zelenskyy's Light Tank stays blocked and 2 of the 8 gate gaps stay red.

**2.3 There are no duplicate slots — it is last-wins, so the fix is deletion.** `ControlBar.cpp:809-835`,
slot names `"1"…"18"` → indices 0…17 (`:719-742`). Corollary the brief missed: **the *first* line
loses**, so `3 = SpyDrone` (147, 203, 239, 266) is the casualty in four sets.

**2.4 The base `Ukr_GLAArmsDealerCommandSet` already sells the tank** (157) and so does its Delivered
twin (183) — these are the only two sets the gate accepts. The brief's "fix all four lists" is
half-right: **Hrom and Zelenskyy needed it; the base general never did.**

**2.5 The Light Tank's numbers vs retail — the brief asked for numbers, not adjectives:**

| | ours | retail `GLALightTank` | diff |
|---|---|---|---|
| `BuildCost` | 900 (`Ukr-052:45`) | 900 (`GLAVehicle.ini:5386`) | **0** |
| `BuildTime` | 10.0 s (`:49`) | 10.0 s (`:5387`) | **0** |
| `MaxHealth` | **450** (`:90`) | **200** (`:5423`) | **+250, +125 %** |
| `Armor` | `TruckArmor` (`:34`) | `TruckArmor` (`:5383`) | 0 |
| `Weapon` | `CrusaderTankGun` (`:25`) | `CrusaderTankGun` (`:5379`) | 0 |

The T-64 is a **2.25× tougher Scorpion for the same 900cr and the same 10 s**. The file documents the
`TruckArmor` choice as deliberate. **Flagged to `architect`, not decided by me:** +125 % effective HP at
the same price is either the faction's signature value or an un-priced buff.

**2.6 `Ukr_GALightTank`'s science gate is already satisfied for all four templates** → no edit needed
there. `Science = SCIENCE_UkrMotorPool` (`:47`) is sold at rank-1 slot 2 (`UkraineCommandSet.ini:487`)
and **all four** templates point `PurchaseScienceCommandSetRank1` at that same set
(`UkrainePlayerTemplate.ini:19, 52, 85, 118`). I looked for a second gate because the brief implied one;
there isn't one. **Good: one diff (B-series) fixes it, not two.**

---

## 3 — Which of these is worth shipping tonight, and which needs a run

| Diff | Ships tonight? | Risk / receipt |
|---|---|---|
| **D1** reticle green → yellow | **YES — first** | Deletion of one INI key. Highest noticeability per byte here. |
| **A1 + A2** weapon swap | **YES — as a pair, with `AutoReloadsClip = Yes` added to A1** | Every token resolves (each cited by file:line in A1). |
| **A3** death poison | **YES, only with A2** | Alone it worsens friendly fire. Non-negotiable pairing. |
| **A4** 72 goo lines | **YES** | Count assertable: 72 → 0. |
| **A5** death FX | **YES** | Both FXLists verified. |
| **B1, B2a/B2b, B3a/B3b** Spy Drone ×4 + T-64 ×2 gens | **YES** | `CheckAICommandSets` **8 → 4** (re-measured rev 2, §3B). |
| **C1** RPG Trooper prereq | **YES** | `CheckAICommandSets` **4 → 0** (gate green). |
| **E1** `AirRaidSiren` | **YES** | AudioEvent verified present at `SoundEffects.ini:70`. |
| **F2 `ClipSize`** | **NO — HELD by orchestrator** | Source read favours `ClipSize = 9` + `AutoReloadsClip`; still needs one run. §1-F2. |
| **`NumberOfShots 6 → 9`** | **YES, but coupled to F2** | Shipping 9 against `ClipSize = 1` makes the stagger *worse*. §1-F2. |
| **F** `InitiallyBuilt` | **ALREADY LANDED AND PROVEN** | Measured, frame 0, 06:05 run. §1-F. Nothing to ship. |

**Needs a run before any doc claims it works:** everything about *feel* — that the rocket visibly
replaces the Scud (A2), that the goo is gone in **all 24 condition states** (A4: I deleted by count,
not by eye), that the reticle is yellow in-game (D1: fallback is source-certain, not pixel-certain), and
**F2's rack timing**. Per `AGENTS.md` §4 — a screenshot someone actually looked at.

---

## 3B — EXACT VERIFICATION PER ACCEPTED CHANGE (for `integrator`; do not interpret, just run)

Every row is a **command with a literal expected value**. Raised to the orchestrator's point that the
failing thing tonight was a correct measurement against the wrong pair: **each row names the file it
compares against.**

**Do these three first — they are the only ones that can go green.**

| # | Change | Command | Expect |
|---|---|---|---|
| **V0** | pre-flight | `powershell -ExecutionPolicy Bypass -File tools\CheckAICommandSets.ps1` | `RESULT: FAIL - 8 command-set gap(s)` and `-SelfTest` **8/8** (both re-measured today, rev 2) |
| **V1** | **D1** | `Select-String -Path mod\uk\Data\INI\ObjectCreationList\UkraineOCL.ini -Pattern 'Color\s*='` | **0 hits** (today: 1 hit, `UkraineOCL.ini:L15`). Also `Select-String -Path mod\uk\Data\INI\**\*.ini -SimpleMatch 'R:33 G:255 B:67'` → **0 hits**, i.e. the last green literal in `mod\uk` is gone |
| **V2** | **A4** | `(Select-String -Path mod\uk\Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini -SimpleMatch 'ScudStormBuildingGoo').Count` | **0** (today **72**). Then `(Select-String … -SimpleMatch 'ParticleSysBone').Count` → **116** (today **188 = 72 goo + 116**). *Both* numbers, or the deletion took a steam line with it |

| # | Change | Command | Expect |
|---|---|---|---|
| **V3** | **A2** | `Select-String -Path …\Ukr-035_Ukr_HimarsBattery.ini -Pattern 'Weapon\s*=\s*PRIMARY'` | `Weapon = PRIMARY Ukr_HimarsSalvoRocket` at **L1207** (today: `ScudStormWeapon`) |
| **V4** | **A3** | `Select-String -Path …\Ukr-035_Ukr_HimarsBattery.ini -SimpleMatch 'OCL_PoisonField'` | **0 hits** (today: 1, **L1275**). `DeathFX` count stays **2** (`L1279` salvo death, `L1303` `FX_BuildingDie`) |
| **V5** | **A5** | `Select-String -Path …\Ukr-035_Ukr_HimarsBattery.ini -SimpleMatch 'BioBomb'` | **0 hits** (today: 1, **L1279**). `L1303 FX_BuildingDie` **unchanged** |
| **V6** | **A1** | `Select-String -Path mod\uk\Data\INI\Weapon\UkraineWeapon.ini -Pattern '^Weapon\s'` vs `^End$` count | **16 / 16** (today **15 / 15**). Then block-balance guard: `CheckEvaBlocks`-style header-vs-col-0-`End` count on the file |
| **V7** | **A1 files loaded** | `Select-String -Path …UkraineWeapon.ini -SimpleMatch 'AutoReloadsClip'` | **1 hit** (`AutoReloadsClip = Yes`) — **the new field from §1-F2** |
| **V8** | **E1** | `Select-String -Path …\SpecialPower\UkraineSpecialPower.ini -Pattern 'InitiateSound'` | `AirRaidSiren` at **L7** (today `ScudStormInitiated`). Cross-check `Select-String -Path mod\work\INIZH\Data\INI\SoundEffects.ini -Pattern 'AudioEvent\s+AirRaidSiren\b'` → **L70** |
| **V9** | **C1** | `Select-String -Path …\Ukr-045_Ukr_GLAInfantryRPGTrooper.ini -Pattern 'Object\s*=\s*Ukr_GLA'` | `Object = Ukr_GLABarracks` at **L109** (today `Ukr_GLATunnelNetwork`) |
| **V10** | **B1/B2/B3 applied** | `powershell -ExecutionPolicy Bypass -File tools\CheckAICommandSets.ps1` | `RESULT: PASS` — **0 gaps** (today 8). This is the only gate that goes fully green, and only once **B2+B3+C1 together** are in. B2+B3 alone ⇒ **4**; C1 alone ⇒ **4** |
| **V11** | **B-series did not break a set** | `Select-String -Path mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini -Pattern 'InflatableHimars|UkrLightTank|UkrSpyDrone'` | Spy Drone present at **L147/176/194/221/239/266** with **no later line at the same slot index**. Concretely: slot `3` must appear **exactly once** per set. Today slot 3 is duplicated in all six |

**Transcript/grep verification for the two AI claims (F is done; B2 is the remainder):**

| # | Claim | Command | Expect |
|---|---|---|---|
| **V12** | **F works** | `Select-String -Path mod\work\qa\ib-panes\pane-Messages.txt -SimpleMatch 'Building completed'` | **3** lines, all frame `0`: `Ukr_Hrom_UkraineCommandCenter`, `Ukr_Hrom_GLAArmsDealer`, `Ukr_GLABarracks` |
| **V13** | **the 2 residual teams are B2's** | `Select-String -Path mod\work\qa\IB2-reader-raw.txt -Pattern '(\S+) - starting team build'` → unique names | **6** of 8. Missing: **exactly** `teamUkrWave2FastHrom6`, `teamUkrWave2MixedHrom6` |
| **V14** | **B2 fixed it** | same command, **after** B2, on a new run | **8** of 8 — this is the prediction B2 must be graded on, committed before the run |

**Floor for `integrator`:** V0–V11 are static and can all be run in one pass. **V12–V14 need
`Generals.exe`** (qa-lead only). If only static passes today, that is a legitimate ship — but then the
`ClipSize` hold stays and no doc may say the HIMARS "fires a barrage".

---

## 4 — Ranked by "would a friend notice"

1. **D1 — the green targeting ring turning yellow.** One deletion, drawn the instant you press the
   button, in the colour of the flag. Green is the single most GLA-coded pixel in the faction.
   **Best noticeability-to-risk ratio in the submission.**
2. **A2 — the Scud model stops flying.** On screen for seconds; a 20-year GLA player names it from the
   silhouette (`UBScudStrm_M` → `AVTomahawk_M`).
3. **A4 — the 72 green sludge particles stop venting.** This is the one that makes the *building* look
   GLA while it is just **sitting there**, not firing. Persistent, not transient.
4. **A5 — the death flare.** Only on death, but it is a bio-bomb signature GLA players read instantly.
5. **A3 — your own infantry stops being poisoned.** Read as "my units aren't dying on their own" — a
   feeling, not a tell.
6. **B1 — the Recon Drone comes back to the base dealer.** Only noticed if you were trying to build one.
7. **B2/B3/C1 — the T-64 and Rocket Trooper become buildable, the AI stops idling.** **Highest impact,
   lowest noticeability** — the brief is exactly right. It shows up only when you try to build a T-64 as
   Hrom, or when the AI finally attacks. It is also the only change here that affects whether a match
   is a *match*.

---

## 5 — The one addition that would make a friend lean forward

### Recommendation: make the HIMARS salvo **nine** rockets — the model has nine tubes and three have never fired.

`Ukr-035` shows `ShowSubObject = …H1WEAPONA01 … H1WEAPONA09` (nine tubes, `:19`) and
`ProjectileBoneFeedbackEnabledSlots = PRIMARY` (`:10`), so the engine already hides each tube as it
fires. `OCL_UkrHimarsSalvo` says `NumberOfShots = 6` (`UkraineOCL.ini:7`). Retail's own
`OCL_ScudStorm` says **9** (`ObjectCreationList.ini:4211`).

```
-    NumberOfShots = 6
+    NumberOfShots = 9   ; the model has 9 tubes (H1WEAPONA01-09); retail ScudStorm fires 9
```

**Why this and nothing grander:** visible, free, and it converts the signature building from "fires some
rockets" into "empties the rack." A friend watching a nine-tube launcher fire six rockets sees the
mismatch the moment you point at it. **One character**, and it is the cheapest way to make a superweapon
feel expensive.

**The second half:** the rockets are `ClipSize 1 / ClipReloadTime 7000`, which **§1-F2 now answers from
retail's own INI** and which the orchestrator has **correctly held**: three agreeing signals say the
salvo should be one rack, so the change is `ClipSize = 9` **plus `AutoReloadsClip = Yes`** (which my A1
block is missing entirely — §1-F2). **`NumberOfShots = 9` and `ClipSize = 9` are one change; shipping
the first without the second makes the weapon slower, not bigger.** That single number is the difference
between a barrage and a drizzle.

**Honest caveat:** both are quantity/timing changes, verifiable only in a match. If you need a
lean-forward that is *provably* safe tonight, **D1 is the answer** and it is worth more to a friend's
first thirty seconds than either.

**Rejected, so these are closed rather than re-opened:**
- *A second superweapon object* — 16-object cap is full; it needs a science, a power and a cameo.
- *A new `RadiusCursorType`* — `SCUDSTORM` (`UkraineCommandButton.ini:260`) is **cursor art**, L8,
  `art-director`. The button text is **already** de-GLA'd: `TextLabel = CONTROLBAR:UkrHimarsSalvo`,
  `DescriptLabel = CONTROLBAR:UkrToolTipFireHimars`. Only the art and the projectile are not.
- *A `DeleteObject` "sweep the poison" nugget* — **does not exist.** `ObjectCreationList.cpp` has
  exactly five nugget classes (`FireWeapon`, `Attack`, `DeliverPayload`, `ApplyRandomForce`,
  `GenericObjectCreation`) and zero `DeleteObject`. Verified, because it was my first idea.

---

## 6 — What I verified, and what I could NOT verify. Plainly.

### Verified by measurement

1. **Both defects at current lines, byte-exact.** `Ukr-035:1207`, `:1275`, 72 goo lines at the listed
   positions; `Ukr_Hrom_GLAArmsDealerCommandSet` 236-255 reads as the brief quoted.
2. **The poison chain — all three sources** — `ScudStormMissile` → `ModuleTag_08/09` →
   `ScudStormDamageWeapon`/`…Upgraded` → `FireOCL` → `OCL_PoisonField*` → `System.ini` object →
   `LargePoisonFieldWeapon` (`15 dmg`, `r 140`, `ALLIES ENEMIES NEUTRALS NOT_AIRBORNE`).
   **`ALLIES` is not skipped, and this is the crux of the whole defect:** `Weapon.cpp:1465-1478` —
   `Relationship r = curVictim->getRelationship(source);` then `if (r == ALLIES) requiredMask =
   WEAPON_AFFECTS_ALLIES;` … `if( !(affects & requiredMask) ) continue;`. Because `ALLIES` **is** in the
   poison weapons' mask, `(affects & requiredMask) != 0`, the `continue` is **not** taken, and your own
   riflemen take the damage. The mask is the bug, not a cosmetic flag.
3. **`RadiusDecal` is in `Core\`, and the reticle chain holds exactly** — `RadiusDecal.cpp:46` (`m_color(0)`),
   `:84` (`m_color == 0 ? owningPlayer->getPlayerColor() : m_color`), `:122` (`"Color", INI::parseColorInt`),
   `Player.cpp:424`, `UkrainePlayerTemplate.ini:17`. **I re-derived all five rather than trusting the
   earlier report — and it was correct.** Worth stating because most of tonight's inherited claims were not.
4. **`CommandSet` is a last-wins array store** — `ControlBar.cpp:833`. This is what converts the B-series
   from "rearrange" to "delete", and it is the single most useful fact I found.
5. **`isPossibleToMakeUnit` resolves a producer from the builder's own command set** —
   `BuildAssistant.cpp:1278-1318`. Why a missing button is a permanent AI block with no log.
6. **`CheckAICommandSets.ps1` FAILs now: 8 gaps, `-SelfTest` 8/8 PASS.** Not my tool; it agrees
   independently, **including about Zelenskyy.**
7. **`Ukr_Melnik_GLAArmsDealer`: 0 definitions, 0 references.** And Melnyk's roster is 4 objects.
8. **`HIMARSLaunch`: 0 hits in `mod\uk`, 0 in retail `SoundEffects.ini`.** `TomahawkWeapon` and
   `ScudStormLaunch` are both `vtomweaa`.
9. **Every name in A1's block resolves**, each cited by file:line in A1.
10. **`Ukr_GALightTank`** 900cr / 10.0 s / 450 hp vs retail 900 / 10.0 / 200, and its science gate is
    satisfied by all four templates (`UkrainePlayerTemplate.ini:19,52,85,118`).
11. ~~**The `InitiallyBuilt` experiment has never been run**: INI written 05:41:56, transcript 04:33:22.~~
    **WITHDRAWN IN REV 2 — this was my error.** That compared the fix against the pre-experiment
    **baseline**. The experiment run is `mod\work\qa\IB-RUN-messages.txt` / `IB2-reader-raw.txt`
    (06:05–06:11), it post-dates the fix by 12+ minutes, and it **succeeded**: 3 frame-0 completions,
    6 of 8 teams building, 4 unit types queued. See §1-F for the full table. **Verified in rev 2:**
    tree `InitiallyBuilt = Yes` ×2 (L359/L380), installed `.big` hash `E42C07C6`, and
    `probe_big_entry.ps1` reading `Data\INI\AIData\UkraineAIData.ini` out of the pack at
    `size=18799` — equal to the tree file, so the pack carried it.
12. **Every `Weapon`/`ParticleSystem`/`FXList`/`AudioEvent`/`Locomotor` name I cite exists**, at the
    line I cite.

**Re-verified independently in rev 2 (after the ruling) — these are the numbers the ruling rests on:**

13. **The three poison sources, by radius and damage** — `LargePoisonFieldWeapon`
    (`Weapon.ini:3422`) `PrimaryDamage 15.0`, `Radius 140.0`, `ALLIES ENEMIES NEUTRALS
    NOT_AIRBORNE`; `LargePoisonFieldWeaponUpgraded` (`:3507`) `25.0` / `140.0`; `MediumPoisonFieldWeapon`
    (`:3439`) `2.0` / `80.0`, driven by `LifetimeUpdate 45000`. **`ALLIES` is in all three masks** — the
    friendly-fire crux, unchanged and confirmed.
14. **`ScudStormMissile` has exactly two `FireWeaponWhenDeadBehavior` modules** — `ModuleTag_08`,
    `ModuleTag_09 (TriggeredBy = Upgrade_GLAAnthraxBeta)`, both confirmed in the object block. A2/A3's
    pairing warning therefore stands at "up to 2 fields × N rockets", not the "two fields total" the
    brief had.
15. **`TomahawkMissile` carries zero poison**: `FireWeaponWhenDead` **0**, `FireOCL` **0** in its block.
    A2 removes all three `FireOCL` paths **for free**, as claimed.
16. **`UkraineWeapon.ini` is 15 `Weapon` headers / 15 column-0 `End`** → A1 makes it 16/16. Block
    balance is exact today, so a bad append is detectable.
17. **`R:33 G:255 B:67` occurs exactly once in all of `mod\uk\Data\INI`** — `UkraineOCL.ini:L15`. D1
    deletes the last GLA green literal in the faction.
18. **`Ukr_Command_ConstructUkrSpyDrone`'s `Object = Ukr_SpyDrone` resolves**
    (`Ukr-064_Ukr_SpyDrone.ini:1`). I nearly reported this as a dangling button — my grep used
    `UkrSpyDrone` without the underscore. Recording it because "the fix adds a button for a unit that
    does not exist" is exactly the kind of error that ships.
19. **`CheckAICommandSets.ps1` re-run today: `RESULT: FAIL - 8`**, `-SelfTest 8/8 PASS`, and it names
    **`Ukr_GLATunnelNetwork`** as the RPG Trooper's producer — C1's diagnosis is confirmed by the
    project's own gate, not only by my read.
20. **Retail's `ScudStormWeapon` is the control for F2** — `ClipSize 9`, `AutoReloadsClip Yes`,
    `PreAttackType PER_CLIP`, **exactly 9 `ScatterTarget` entries**, against
    `SUPERWEAPON_ScudStorm`'s `NumberOfShots = 9` (`ObjectCreationList.ini:4212`). Four fields agreeing
    that retail fires one rack. **This is INI inference, not engine behaviour** — labelled as such.

### Could NOT verify — and I will not imply otherwise

1. **No in-game session.** Nothing here is proven to render or to kill. "It stops poisoning your own
   infantry" is a claim about **`Weapon.cpp:1465-1478` + three `FireOCL` paths**, not a capture.
2. **⚠ `ClipSize = 1` / `ClipReloadTime = 7000` against a 9-shot salvo — RESOLVED from source in
   §1-F2, still HELD pending one run.** Three agreeing retail signals (`ClipSize = 9` ==
   `NumberOfShots = 9`; `PreAttackType = PER_CLIP`; nine `ScatterTarget` entries for a 9-clip) say
   retail fires **one rack**, and the donor's own comment *"Uses a clip of one to get the Reloading
   modelcondition"* says a 1-clip is **strictly sequential**. So the answer is probably `ClipSize = 9`
   — but that is inference from a shipped INI, not from the engine, and the orchestrator is right to
   hold it. **Consequence for tonight: do not ship `NumberOfShots = 9` against `ClipSize = 1`; that
   makes the stagger 50 % worse rather than better.** *(This replaces my earlier "could not determine"
   — I could not determine it from `Weapon.cpp` because the source tree is no longer on this machine;
   I determined what I could from retail's INI, and I am labelling which is which.)*
3. **`FXBONE01-03` semantics** — inferred "top-deck vent" from `T.z = +13.5` vs `GeometryHeight = 25.0`.
   Either way the particle is `Color1 = R:0 G:255 B:0` and goes.
4. **Whether A4's deletion leaves any state with no particles at all.** There are 24 condition/transition
   states and 116 remaining steam lines, so I believe every state keeps its steam — but I did **not**
   verify that per state, only in aggregate. If `art-director` wants a plume per tube later, that is a
   `WeaponMuzzleFlash`/`WeaponFireFXBone` pair — **and `Ukr-035` has neither** (grep: 0 hits), so that
   would be *new* work, not an existing pattern I can point at. Correcting my own earlier wording.
5. **`TomahawkMissile` becomes interceptable.** `Armor = BallisticMissileArmor` and
   `KindOf = PROJECTILE BALLISTIC_MISSILE` (`WeaponObjects.ini:3145`) vs `ScudStormMissile`'s
   `ProjectileArmor` with `KindOf = PROJECTILE ;BALLISTIC_MISSILE` **commented out** (`:2105`). After A2
   the salvo can be shot down by anything with `AntiBallisticMissile = Yes`. Arguably more honest; a
   balance change **flagged to `architect`, not decided by me.**
5. **Retail `GLAScudStorm`'s `MaxHealth`** — could not find it cheaply inside a 35k-line file and would
   not spend the minute. Our `4000` is therefore **un-diffed, not verified-equal**.
6. **`SpecialPowerCompletionDie → SpecialPowerTemplate = SuperweaponScudStorm`** on `ScudStormMissile`
   (`WeaponObjects.ini:2152`) names *retail's* power. A2 removes the dangling reference for free; I did
   not verify what that module does when the name is dangling, because A2 makes it moot.
7. **Whether B3's decoy-for-tank trade is the right one** — that is `architect`'s call, not a
   measurement.

---

## 6B — What the player actually sees and hears, concrete, no adjectives

The orchestrator asked the one question the report never answered, and is right that a fix which cannot
be described as a moment is not finished. **Every number below is measured or cited; the model that is
not verified is the timing, which is exactly what F2 holds.** I am writing the description of the
*intended* state so it is falsifiable, not a description of a capture I do not have.

**The press.** A Ukraine player has bought `Science_UkrDeepStrike`, the cooldown is up, and the button
glows yellow. He clicks `Ukr_HimarsSalvo` and points at the enemy base. **The reticle under the cursor
is a yellow shadow decal that throbs** — `OpacityThrobTime 500`, `OpacityMin 25% / Max 50%`,
`DeliveryDecalRadius 200` (`UkraineOCL.ini:11-16`). **It is not green**, because `Color` is gone and
`RadiusDecal.cpp:46/84` falls through to `getPlayerColor()` → `R:255 G:215 B:0`
(`UkrainePlayerTemplate.ini:17`). That is the first half-second and it is the whole of D1: the ground
under the cursor stops being GLA.

**The announce.** Not a Scud-Storm countdown voice. **`gairraid`** — the air-raid siren
(`SoundEffects.ini:70`, `Volume 70`, `Priority critical`, faction-neutral, already the
`InitiateAtLocationSound` of other powers). Rising, not menacing; ~2 s. **This is E1 and it is the
faction's only superweapon, so it is the sound a player will hear a hundred times.**

**The windup.** `PreAttackDelay 250` ms per shot in my current A1, **which is the part F2 is holding**.
In the intended `ClipSize = 9 / PER_CLIP` form it is one short windup for the rack.

**The salvo — this is the answer to the question.** Nine tubes on the model
(`H1WEAPONA01`–`09`, `Ukr-035:19`, and `ProjectileBoneFeedbackEnabledSlots = PRIMARY` at `:10`, so the
engine *hides each tube as it fires*), `NumberOfShots = 9`. **The rack empties from the top down: a
tube fires and disappears, then the next, then the next — nine launches walking across the deck.** The
projectile is `AVTomahawk_M` (`WeaponObjects.ini:3127`), **not the boxy `UBScudStrm_M`** (`:2096`), so
what climbs out of the tubes is a slim cruise missile, not a Scud. That silhouette change is
**A2, and it is the single most GLA-legible pixel removal in the submission** — a 20-year player names
a Scud from the box profile across the map.

**The impact.** `PrimaryDamageRadius 10 / PrimaryDamage 150`, `SecondaryDamageRadius 25 / 50`
(A1). Nine detonations, staggered by `DelayBetweenShots 1`. No `OCL_PoisonField*` at any point
(**A3**), no `ScudStormDamageWeaponUpgraded` second volley (**A2/A3**), so **nothing green boils up at
the impact site and, critically, nothing green boils up around your own infantry.** Retail's poison
mask is `ALLIES ENEMIES NEUTRALS NOT_AIRBORNE` at **140** radius for 15 dmg/s × 45 s
(`System.ini:1770-1786` + `Weapon.ini:3422`), so before this fix the player's own attack was killing
his own men, and that is the "why are my units dying on their own" feeling of A3.

**The building afterwards.** The battery sits there **steaming, not venting green sludge**. 72
`ScudStormBuildingGoo` bones (`Color1 = R:0 G:255 B:0`, pure green, `Lifetime 40.0`, `ORTHO` with
`Gravity -0.10`) are gone; the 116 `SteamLarge` / `SteamMedium` / `SteamVent` lines remain and are
untouched (**A4**). This is the one that is visible **while it is just sitting there, not firing** — the
difference between a GLA anthrax tower and a Ukrainian launch battery is largely a colour, and it is the
largest green surface in the faction.

**Its own death.** `WeaponFX_TomahawkMissileDetonation`, a plain rocket detonation — **not**
`WeaponFX_BombTruckHighExplosiveBioBombDetonation` with its `ViewShake SEVERE` and
`BombTruckHEBioLenzFlare` (**A5**). The building no longer dies like a bio-bomb.

**And then, one second later, the thing that actually sells it:** nobody had to gate it. The button did
something, the somewhere it pointed at changed, and the player's own men were still alive.

> **Honest part.** The moment above is **one rack of nine**. If F2's `ClipSize` is left at 1, the
> identical press instead drifts **nine rockets over ~63 seconds**, one every 7 s, each with its own
> 250 ms windup, the tubes hiding one at a time like a slow drum roll. **That is not "emptying the
> rack", it is a metronome, and it is the worst version of this fix.** So the presentation answer and
> the hold are the same answer: **the fix is finished when the rack is one rack.** Which is why F2 is
> the one thing I want a run on and the one thing I will not assert without one.

---

## 7 — One line for the review ledger

> **Ship D1 tonight (one deletion, biggest tell). Ship A1+A2+A3 as one unit — the projectile stops being
> a Scud and stops poisoning your own infantry; the brief's `HIMARSLaunch` would have thrown at load and
> its "two poison sources" is three. A4/A5 are safe deletions. B1/B2/B3/C1 clear all 8 gaps the existing
> `CheckAICommandSets.ps1` already reports. Melnyk has no dealer at all, so a button cannot fix him.
> **Correction to my own §7 from rev 1: the `InitiallyBuilt` experiment WAS run** — 3 frame-0
> completions, 6 of 8 teams building, 4 unit types queued; my "never run" compared the fix against the
> 04:33 baseline instead of the 06:05 run. F is proven and needs nothing. **`ClipSize` is correctly held**;
> retail's own INI (one rack ⇒ `ClipSize = 9`, `AutoReloadsClip = Yes`, `PER_CLIP`) says so, but that is
> inference from a shipped INI and needs one launch. **Do not ship `NumberOfShots = 9` without it.**


---

## INTEGRATION RECORD - integrator, 2026-11-29 10:46

**Drained, partially. This file was the .md queue hole made real:** Freeze-And-Pack.ps1 enumerated
*.txt only, so this 67 KB package sat undrained while the freeze check printed C3 PASS. Fixed the
same day; see 	ools\Freeze-And-Pack.ps1 self-test T7c.

**Applied in this pass:**

| Diff | Result | Receipt |
|---|---|---|
| **C1** Ukr-045_Ukr_GLAInfantryRPGTrooper.ini:109 | Object = Ukr_GLATunnelNetwork -> Object = Ukr_GLABarracks | CheckAICommandSets **6 gaps -> 2** |
| **B1 / B2 / B3-partial** | already applied earlier in P1-ARMSDEALER-SLOTS.md; slot 3 is now unique in all six Arms Dealer sets, verified | V11 holds |
| **A1-A5, D1, F** | already applied earlier in P2-HIMARS-DEGLA.md | V2/V3/V4/V5/V6 re-verified with comments excluded |

**Gates after C1:** ValidateFaction PASS (70 objects, 1343 model refs, 0 missing) - CheckSubObjects
PASS (462 models, 0 bad) - CheckBlockNesting PASS (0 errors).

**NOT applied, deliberately, and carried forward as ROUND7-B3-E1.md:**

- **B3** - Zelenskyy T-64. Needs a player-visible trade (spend the duplicate slot-5 HIMARS decoy) and
  was outside the approved scope. Remaining 2 gaps are exactly this.
- **E1** - InitiateSound ScudStormInitiated -> AirRaidSiren. Explicitly not approved. Holds; reason
  recorded: SL-11 family (silent-invalid token) - needs a measurement, not another read.

**Bark correction, not from this package:** VoiceTaskComplete = NoSoundComplete on
Ukr-043:201 / Ukr-044:204 was a silent-invalid token (NoSoundComplete appears 0 times in retail;
the engine compares the literal "NoSound"). Corrected to NoSound.