# ARCHITECT — ROUND 7: my own round-6 answer, judged against what shipped

**Author:** Chief Architect. **Date:** 2026-11-29. **Round:** 7. **For approval.**
**Frame:** same as round 6 — Network LAN, Twilight Flame, friends on USA / China / GLA.
The test is still *"when my friend sees me pick Ukraine, do they want a turn."*

**Method:** static audit of the ship tree `mod\uk\` read through `tools\IniSource.ps1`
(`Resolve-FactionIni` → **71** `Ukr-NNN_*.ini`, 22,449 lines, **54** `Object` + **16** `ObjectReskin`),
plus Zero Hour engine source at `%TEMP%\opencode\ggc\GeneralsMD`. **No game launched** — qa-lead owns
the lease. Every number below was re-measured this hour, not carried from round 6.

---

## 0. HEADLINE — I have to retract my own wow moment

**Round 6 said the wow moment was the Liutyi orbit: 62 shells, 260 dmg, ~16,100 damage. I now have
strong static evidence that it fires zero shells, and that this has been true the whole time.**

The Liutyi is a clone of retail's Spectre Gunship, and the Spectre Gunship does not fire its howitzer
itself. It spawns a **gunner object** that holds the trigger, and the howitzer only fires once that
gunner has been strafing the target long enough:

```
SpectreGunshipUpdate.cpp:592   if ( m_okToFireHowitzerCounter > data->m_howitzerFollowLag )
SpectreGunshipUpdate.cpp:602       TheWeaponStore->createAndFireTempWeapon( wt, gunship, ... )   <-- ONLY fire site
SpectreGunshipUpdate.cpp:621-625   if (gattling && gattling->testStatus( OBJECT_STATUS_IS_FIRING_WEAPON) ) { ... }
SpectreGunshipUpdate.cpp:639           ++m_okToFireHowitzerCounter;                              <-- ONLY increment
```

`m_okToFireHowitzerCounter` is written in exactly five places in the whole engine
(`SpectreGunshipUpdate.cpp:145, 592, 639, 643, 901`). It starts at **0** (`:145`), is **reset to 0**
when the gunner is not on target (`:643`), and is only **ever incremented at `:639`**, which is inside
`if (gattling && ...)` at `:621/623`. `m_howitzerFollowLag` comes from INI and the Liutyi sets it to
**200** (`Ukr-065_Ukr_Liutyi.ini:83`), so the fire condition needs the counter above 200.

**The trigger object is never created.** `SpectreGunshipUpdate.cpp:237` does
`TheThingFactory->findTemplate( data->m_gattlingTemplateName )`, and the Liutyi deliberately omits that
field — it says so in its own comment:

```
Ukr-065_Ukr_Liutyi.ini:76   ; GattlingTemplateName deliberately OMITTED: no gunner object required
Ukr-065_Ukr_Liutyi.ini:77   ; (SpectreGunshipUpdate.cpp:245 only spawns one if a name is given).
```

The comment is **half** right: `:245` only spawns one if a name is given. What it misses is that `:621`
then gates the *only* howitzer-firing increment on `gattling` being non-null. With no
`GattlingTemplateName`, `gattling` is null forever, so `m_okToFireHowitzerCounter` stays 0 forever,
so `592` is never true, so **`602` — the only place the Liutyi's 260-damage warhead is ever fired —
never executes.**

One supporting detail I checked because it would have been the alternative path: the engine's own
`ThingTemplate*` fields already guard for empty strings, and the null-branch at `:551`
(`PLAYER_HUMAN` AI fallback) only changes *which* target is picked — it writes
`m_positionToShootAt`, never the counter. There is no second fire path. I grepped every
`createAndFireTempWeapon` and every `m_okToFireHowitzerCounter` write in the tree; `:602` and `:639`
are each the only one.

**Consequence, and it is the whole round:** the one moment I told the user was the reason to pick
Ukraine is, on this evidence, **an invisible 25-second orbit that does nothing and then leaves.** The
faction's € — the thing that "makes a USA player look up" — is very likely a 600 HP aircraft flying a
circle for 25 s. If I am right, every round-6 claim I built on top of "the strike lands" is wrong, and
the "wow moment exists" verdict was built on INI numbers rather than on the engine that consumes them.

**What I ruled out, and on what evidence** — because this is exactly the shape of claim that has failed
eleven times tonight:

| alternative that would make me wrong | status |
|---|---|
| a second fire site elsewhere in the engine | **ruled out** — every `createAndFireTempWeapon` in `SpectreGunshipUpdate.cpp` is `:602`; no other file fires a gunship howitzer |
| the counter can rise without a gunner | **ruled out** — 5 writes only; `++` exists only at `:639`, inside `if (gattling && ...)` |
| the Liutyi inherits a `Contain` module or a gattling name from a parent | **ruled out** — `Object Ukr_Liutyi` is standalone (no `ObjectReskin`, no parent); `Grep 'Contain\|Slots'` returns only a comment at `:76` and `ControlledWeaponSlots` (a turret field) at `:125` |
| `m_howitzerFollowLag = 0` would make it fire | **this was the old default** (`:93` sets `0`) — but the Liutyi sets `200` at `:83`, and `> 200` needs the increment regardless |

**I cannot close this from static analysis alone and I will not claim more than I have.** The missing
link is one observation: **does a Liutyi orbit show impact FX on the ground or not?** That is a single
launch with the reticle aimed at a visible target, ~90 seconds of one agent's time with the lease
already held. Until someone watches it, this is "strong static evidence" and not "proven."

**And note the honest part:** `mod\work\HEAD-TURN-AUDIT.md:60` already recorded *"The deep strike has
never been seen landing"* and called capturing it "the poster for the whole mod." **Two agents and I
have all walked past that line.** The audit was right and nobody acted on it.

---

## 1. THE ONE-SENTENCE PITCH, RETESTED

**Round-6 pitch:** *"Ukraine does not out-fight you — it out-sees you, and then something lands on you
from further away than you can answer."*

### 1.1 Verdict: the second clause is false in the shipping build, for all four factions

Not "true for Hrom only," which is what I said in round 6. **True for nobody**, on the evidence in §0.
That is worse than my round-6 caveat and it is the correction I owe.

There is a second, independent defect in that clause even if the howitzer did fire. The only way a
player reaches it is the Liutyi button, and that button is **not wired for base Ukraine, Zelenskyy or
Melnyk** — all three properties I re-measured, all unchanged since round 6:

| template | `SpectreGunshipDeploymentUpdate` | CC panel button | powers-bar button |
|---|---|---|---|
| base Ukraine (`Ukr-005`) | **0** | 0 | 0 |
| Zelenskyy (`Ukr-007`) | 1 (`:697`) | 0 | 0 |
| Hrom (`Ukr-009`) | 1 (`:697`) | **1** (`UkraineCommandSet.ini:340`, slot 7) | **1** (`:423`, slot 6) |
| Melnyk (`Ukr-011`) | 1 (`:697`) | 0 | 0 |

```text
Ukr-005_Ukr_GLACommandCenter.ini   behaviours: Armor01 … ModuleTag_UkrStarlinkScan   (no SpectreGunship*)
UkraineCommandSet.ini:299-307      Ukr_GLACommandCenterCommandSet  slots 1,5,6,8,9,13,14  (no slot 7)
UkraineCommandSet.ini:400-408      SpecialPowerShortcutUkraine     slots 1,2,4,7,8        (no Liutyi)
Ukr-007_Zel_UkraineCommandCenter.ini:697 / Ukr-011_Melnik…:697   module present, no button anywhere
```

So Zelenskyy and Melnyk carry a compiled module with no reachable button, and base Ukraine has neither.
**Unchanged from round 6. Claim #1 of my re-examined list: still true, and now worse.**

### 1.2 The first clause — "it out-sees you" — survives, and it is now the whole pitch

This half is real, delivered, and I re-verified every number:

| pitch clause | delivered by | gate | verdict |
|---|---|---|---|
| **out-sees you** | `Ukr_SpyDrone` (Leleka): `BuildCost 450` (`Ukr-064:37`), `VisionRange 250` (`:42`), `DynamicShroudClearingRangeUpdate FinalVision 250` (`:72-73`), `StealthUpdate InnateStealth = Yes StealthDelay 0` (`:125-128`); no weapon, `CAN_ATTACK` deliberately absent (`:56,59`) | `SCIENCE_UkrRecon` 1 pt (`Ukr-064:39`) | **real, all four templates** |
| | `Ukr_SuperweaponIDCheck`: `RadiusCursorRadius 300`, `ReloadTime 60000` (`UkraineSpecialPower.ini:52-61`) | `SCIENCE_UkrRecon` | real — best value-per-point in the tree |

`1 pt` buys a 450cr stealth scout with 250 vision *and* a 60-second 300-radius reveal. That is a
genuinely good opening and it is not GLA, not USA. **This is the faction's real spine.**

**But it is a recon spine with no follow-through.** "Out-seeing" only feels like a superpower if seeing
converts into killing. Today the conversion is: Liutyi (broken, §0), the HIMARS truck (from one general's
upgrade, and its battery is the GLA SCUD storm, §2.1), counter-battery science (sells nothing — §3.4).
So the player buys the eyes and then fights a GLA army with them.

### 1.3 Two ways to fix the sentence — I recommend narrowing, and it is nearly free

**Option A (recommended, ~zero cost): narrow the pitch to what is true, and let the *scout* be the
signature.**

> **"Ukraine never walks into a fight blind. Every unit is cheap, and every unit knows where you are
> before you know where it is."**

- True for all four templates **today**, no INI change.
- It is not GLA (GLA's fantasy is bodies, not vision) and not USA (USA's fantasy is air, not ground truth).
- It makes the Leleka *the* faction unit instead of a support unit, which is what the numbers already say.
- It makes the friend's first ten minutes distinctive: he sees your scout before he sees your army.
- **Trade-off:** it gives up the "big stick" promise. A LAN friend may read it as "the sneaky faction" —
  less immediately thrilling than "something lands on you," but it is *true*, and a true modest pitch
  beats a thrilling broken one on the picker.

**Option B (if the user wants the strike to be the pitch): fix §0 first, then wire the button for all
four, then the round-6 sentence becomes true and stays true.** Cost: one INI block (§4) plus the
already-costed 3-lane button wiring. That is the version worth shipping *next* round, not tonight.

**Do not ship the round-6 sentence as written tonight.** It promises an outcome that, on §0's
evidence, does not occur — and it promises it to a friend reading the picker, which is the most
expensive place to be wrong.

---

## 2. RE-EXAMINATION OF MY THREE SPECIFIC QUESTIONS

### 2.1 "Does a Liutyi button exist anywhere now?" — **No for three templates, and the one that has it
is broken.** Answered in §0 and §1.1. Direct answer: `Ukr_Command_SpectreGunship` exists as a
**definition** (`UkraineCommandButton.ini:359`) and is **placed in exactly one live command set**
(`:340`, Hrom). `Ukr_Command_SpectreGunshipFromShortcut` likewise, one place (`:423`, Hrom).

### 2.2 "Is the bio still a promise printed on the picker and unkept in the match?" — **It changed, and
the change made it worse, not better.**

Round 6 quoted `TOOLTIP:UkrBioUkraine` as saying *"long-range strikes… strongest in strike depth."*
That text is **gone** — the bios were shortened (round-6 integrator verified 78/82/78/81 chars). The
live strings are:

```text
TOOLTIP:UkrBioUkraine    Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones.
GUI:UkrFeaturesUkraine   Drones and deep strike
```

**`GUI:UkrFeaturesUkraine` = "Drones and deep strike" still prints on the **load screen**, in the
`LocalGeneralFeatures` field, next to the local player's portrait.** Verified at
`LoadScreen.cpp:1304-1306` — `pt->getGeneralFeatures()` is fetched and set into
`MultiplayerLoadScreen.wnd:LocalGeneralFeatures`, and the same at `:1569-1571` for the spy screen. So
the friend does not merely read it while choosing; **he reads it again, on screen, for the whole load,
right before the match starts.** That is a worse placement than the picker.

And "Drones and deep strike" is false on both nouns for base Ukraine:
- **deep strike**: zero modules on `Ukr-005`, and the one path is broken (§0).
- **drones**: the Leleka needs `SCIENCE_UkrRecon`; the FPV drone needs `SCIENCE_UkrDrone1`
  (`Ukr-062:43`); and the Arms Plant's drone button is **silently overwritten** — §3.4.

So the honest state is: **the bio got shorter and the feature line that survived is the one that still
lies.** That is the single most damaging text defect in the faction tonight, and it is one CSF string
(L5, `text-lead`): `GUI:UkrFeaturesUkraine` → `"Reconnaissance and drones"`. That is true today.

### 2.3 "Is Melnyk still a paint job?" — **Yes. Measured again, byte-level.**

The barracks objects differ by **exactly 6 lines out of 682**:

```
base-a (682 lines) vs melnyk-a (682 lines): 6 differences
  Object Ukr_Melnik_GLABarracks        |  Object Ukr_GLABarracks
  Side             = UkraineMelnyk     |  Side             = Ukraine
  CommandSet       = Ukr_Melnik_GLABarracksCommandSet  |  CommandSet = Ukr_GLABarracksCommandSet
```

And the two command sets are **identical in all 14 slots** — I compared them slot by slot:
`Ukr_GLABarracksCommandSet` (`UkraineCommandSet.ini:93-109`) vs `Ukr_Melnik_GLABarracksCommandSet`
(`:111-127`): 1 Rebel, 2 RPG, 3 Terrorist, 4 AngryMob/MobilisationPoint, 5 Hijacker, 6 Sokol,
7 Saboteur, 8 DemolitionCharges, 9 FPV, 10 Volunteer, 11 CaptureBuilding, 12 BlackLotus, 13 Rally,
14 Sell. **Same 14.**

**What Melnyk's fantasy is *supposed* to be: "Mass mobilisation"** (`GUI:UkrFeaturesMelnyk`). What
implements it:
- `SCIENCE_UkrMobilise` exists (`UkraineScience.ini:299`) and is **sold nowhere** — its purchase button
  is fully **commented out** (`UkraineHandwrittenButtons.ini:364-369`), and no live command set names it.
  So: **a defined science, a defined button, a defined tooltip, zero consumers.**
- Its own comment claims a consumer that does not exist: `UpgradeOCL = SCIENCE_UkrMobilise
  OCL_UkrMobilise` (`:298`) — **`OCL_UkrMobilise` is defined nowhere in the tree** (grep: one hit, that
  comment).
- Zero `ProductionCostChangePercent` / `ProductionTimeChangePercent` anywhere in the faction — so there
  is no discount mechanic at all for "mass mobilisation."
- His "unique building" `Ukr_Melnik_GLABarracks` and the generic one are the same 500cr/10 s object.

**Verdict: unchanged from round 6, and now provably so.** The only Melnyk differences a player can feel
are one portrait, one Spy Satellite button (`UkraineCommandSet.ini:350`), and the Storm Volunteer
(`220cr/4 s/160 HP`, `Ukr-044`) which **every other template gets too** at barracks slot 10. **On the
picker he is a fourth face; in the match he is base Ukraine.** That is the loudest tell on the first
screen a friend sees, and it is still there.

### 2.4 "What else is advertised but does not exist?" — the full list, re-measured

| advertised where | what | measured reality |
|---|---|---|
| `GUI:UkrFeaturesUkraine` (load screen) | **"deep strike"** | 0 modules on base CC; Liutyi unreachable and likely inert (§0, §1.1) |
| `SCIENCE:UkrArtillery1` "Towed Artillery" + tooltip *"Towed guns… must be unhooked"* | towed guns | **0 objects, 0 consumers.** Button commented out (`HandwrittenButtons:237-242`); science sold nowhere |
| `SCIENCE:UkrArtillery2` "Self-Propelled Artillery" + tooltip | SPGs | **0 objects, 0 consumers.** Button commented out (`:248-253`) |
| `CONTROLBAR:ToolTipUkrMobilisationPoint` *"keeps pushing mobilised infantry forward"* | mobilisation mechanic | object `Ukr_GLADInfantryAngryMob` is retail's harmless **nexus** (`Weapon = GLAAngryMobNexusHarmlessWeapon`, `MaxHealth 99999`, `KindOf MOB_NEXUS`) renamed. Not a spawner |
| `SCIENCE:UkrMobilise` "General Mobilisation" + tooltip | volunteer ambush | sold nowhere; `OCL_UkrMobilise` undefined (§2.3) |
| **Bohdana** | not in any player string — good | **0 INI refs, 0 CSF refs. Correctly absent from text.** |
| **Tryzub** | not in any player string — good | 0 INI refs, 1 orphan texture. **Correctly absent from text.** |
| **Foreign aid** | not in any player string — good | 4 comment lines only. **Correctly absent from text.** |

**The good news, and I want to be fair to the team:** Bohdana, Tryzub and foreign aid — the three I
flagged in round 6 as *"claimed shipped, do not exist"* — **have been struck from the player-facing
list.** I could find no player-visible string that promises any of them. That correction landed.
**The bad news: the same class of defect was not swept.** Artillery, mobilisation and deep strike are
still printed in tooltips and features for things with zero consumers.

---

## 3. THE FIVE THINGS THAT MOST STOP THIS FEELING LIKE A REAL FACTION

Ranked by what a friend notices **in the first ten minutes**, not by design merit.

### #1 — The signature superweapon still kills your own infantry, in GLA green, with a GLA voice

**Unchanged from round 6.** The fix was scoped and never landed. Re-measured this hour:

```
Ukr-035_Ukr_HimarsBattery.ini:1207   Weapon = PRIMARY ScudStormWeapon
Ukr-035_Ukr_HimarsBattery.ini:1275   CreateObjectDie → CreationList = OCL_PoisonFieldMedium
UkraineOCL.ini:10                    Texture = SCCScudStorm_GLA
UkraineOCL.ini:15                    Color   = R:33 G:255 B:67 A:255      <- GLA green
UkraineSpecialPower.ini:7            InitiateSound = ScudStormInitiated     <- GLA voice, world global everyone
```

File mtimes confirm nothing moved: `Ukr-035` **2026-11-28 10:52:08**, `UkraineOCL.ini`
**2026-11-25 20:56:02**, `UkraineWeapon.ini` **2026-11-28 10:08:31** — all older than the round-6
review. **Round-6 asked for this and it has not been done.**

Why it is #1: it is the most expensive thing Ukraine builds (`BuildCost 5000`, `Ukr-035:1197`), it is
the centrepiece of the Arms Plant panel, and it is the one object a 20-year GLA player identifies in
under a second — then hears a GLA voice confirm it to the whole table. And `HumanArmor` has no `POISON`
entry, so the field lands at 1.00× on `ALLIES`. **Your own 150cr Strilets standing in it take
~1,350 damage.** The faction bio sells cheap infantry and the superweapon deletes cheap infantry.

**Cheapest fix is already written and I endorse it** (`ROUND6-FINAL-STATE.md:92-111`): clone
`TomahawkMissileWeapon` → `Ukr_HimarsSalvoRocket` with `RadiusDamageAffects = ENEMIES NEUTRALS`, and
**fix both poison sources as one change** (`:1275` *and* the weapon's `FireOCL`), because deleting only
`1275` converts one small field into **six 140-radius fields**. Also drop the hardcoded `Color` line
entirely — `RadiusDecal.cpp:84` falls back to the owning player's colour, which is already Ukraine
yellow `R:255 G:215 B:0`.

**Owner: integrator (L1) + audio-lead (L9, `InitiateSound`). This is the #1 blocker.**

### #2 — Melnyk is a fourth face and not a fourth army

§2.3. Measured: 6 differing lines, 14 identical slots, a science sold nowhere, a phantom OCL. A friend
who picks the second general finds base Ukraine. **The picker is the first screen; this is the first
thing that reads as unfinished rather than as wrong.**

**Owner: gameplay (propose) → integrator (L4).** Cheapest real differentiator, no new object: make
`SCIENCE_UkrMobilise` purchasable and give it the consumer it claims to have — `UpgradeOCL =
SCIENCE_UkrMobilise OCL_UkrMobilise` on the ambush module, with `OCL_UkrMobilise` actually authored to
spawn `Ukr_StormVolunteer` instead of `Ukr_GLAInfantryRebel`. That makes his ambush bring *his* unit.
Cost: one OCL block + one uncommented button + one uncommented `:298`.

### #3 — The faction's best scout is silently deleted from the panel, and the dup-slot gate cannot see it

The first minute of every LAN game is clicking build buttons. Two defects live there:

- `Ukr_GLAArmsDealerCommandSet` slot 3 is written **twice**: `Ukr_Command_ConstructUkrSpyDrone`
  (`:147`) then `Ukr_Command_ConstructInflatableHimars` (`:161`). `ControlBar.cpp:833` is
  `buttonArray[buttonIndex] = commandButton;` with **no duplicate assert** → last write wins, silently.
  **Six sets affected** (base, Zel, Hrom, and each `Delivered` mirror). So the faction's best scout is
  **not purchasable at the Arms Plant at all**, and the comment at `:147` asserts the opposite of what
  the engine does. *It is still buyable at the Aerodrome (`UkraineCommandSet.ini:377`, slot 2) and that
  set is a two-button panel — so the scout survives, but only if the player builds the 1000cr Aerodrome.
  On a map without room, the faction's pitch unit is unreachable.*
- The Mobilisation Point — Melnyk's signature — is a retail `MOB_NEXUS` with a harmless weapon and
  99,999 HP. It does not spawn infantry.
- **The fix round-6 asked for is still not in:** `ValidateCommandSets.ps1` reports **`FAILURES : 0`,
  `RESULT: PASS`** on a tree with **6 live duplicate slots**. I read the gate: it walks slots and checks
  each button *exists* (`:53-66`); it never tracks "have I already seen this slot number in this set."
  **A check that has never failed is not a check** — this one cannot fail on this defect.

**Owner: integrator (L3) + qa-lead (add the dup-slot rule with `-SelfTest`).**

### #4 — Three stealth defects a new player will never diagnose

- **`Ukr_GALightTank` (T-64) has two `Prerequisites` blocks** — `:46-48` (`Science =
  SCIENCE_UkrMotorPool`) and `:57-59` (`Object = Ukr_GLAArmsDealer …`). `ThingTemplate::parsePrerequisites`
  (`ThingTemplate.cpp:683-700`) calls `initFromINI` **twice into the same `m_prereqInfo`**, which
  *appends*. So the T-64 genuinely needs **both** — the science gate is live, not overwritten.
  The result: **the Ukrainian national tank costs 900cr/10 s/450 HP/TruckArmor and a rank-1 science
  point, while the Leopard 2A4 sits one slot away at 900cr/10 s/480 HP/TankArmor with no science.**
  Same price, +30 HP, real armour table, free. The T-64 is a **strictly worse** option that you *pay* a
  point to unlock. *(Round 6 said the T-64 had "no ArmorSet" — that was corrected; it carries
  `TruckArmor` at `:32-36`, and `ROUND6-FINAL-STATE.md:74` records the whole correction. The dominance
  itself stands.)*
- **The K-64/Leopard comparison is the "reskin" verdict.** This is the exact pair a friend will line up.
- **`Ukr_Command_PurchaseScienceDrone2` and the 7 other dead science buttons**: of 20 defined
  `PURCHASE_SCIENCE` buttons, **6 are in no live command set** (Artillery1/2, DeepStrike2, Drone2,
  Mobilise, Sustainment3). They have art, tooltips and names. They are unreachable.

**Owner: integrator (L1, drop the science gate / or make the T-64 the better tank); gameplay (L4) for
the dead sciences.**

### #5 — The powers screen shows the same picture twice, and the gate says PASS

The duplicate-cameo gate now reports **`PASS — 199 cells, 198 distinct`**, and that number is true *of
the atlas*. It is **not** true of the screen. Counting `ButtonImage` per live science set:

| set | buttons | distinct images | duplicate groups |
|---|---|---|---|
| Rank 1 | 4 | 4 | 0 |
| **Rank 3** | 7 | **6** | **`UkrPortrait_FPV` ×2** (Drone1 slot 1, Drone3 slot 7) |
| **Zel Rank 3** | 9 | **7** | **`UkrPortrait_FPV` ×2** *and* **`UkrPortrait_AidDepot` ×2** (Sustainment1/2) |
| Rank 8 | 2 | 2 | 0 |

**Why the gate cannot see it:** `Check-DuplicateCameos.ps1` (`:2`, `:95`) hashes **MappedImage rects in
the atlas**. It never asks "which images does one on-screen panel show." Three science buttons pointing
at one portrait is invisible to it. **Two tiers of the same drone upgrade show the identical picture,
on the panel the player opens most.** That is a four-pixel-of-attention tell, and it survived the fix
that closed 54 cells.

**Owner: art-director (3 cells) + qa-lead (extend the gate to per-panel uniqueness).**

---

## 4. THE SINGLE HIGHEST-VALUE CHANGE TO AN EXISTING OBJECT

**Decision: give `Ukr_Liutyi` a gunner object so that the Spectre Gunship mechanism actually fires.
One INI field plus one existing retail object. No new object slot.**

### What to change

In `mod\uk\Data\INI\Object\Ukr-065_Ukr_Liutyi.ini`, inside `Behavior = SpectreGunshipUpdate ModuleTag_10`
(after line 75, `HowitzerWeaponTemplate`), add **one line**:

```ini
    GattlingTemplateName       = SpectreGunshipGattlingCannon
```

and **delete** the two comment lines at `:76-77` that assert the opposite.

`SpectreGunshipGattlingCannon` is **retail, already present, already referenced by every retail
Spectre Gunship** (`AmericaAir.ini:238`, `AirforceGeneral.ini:563`, `LaserGeneral.ini:239`,
`SuperWeaponGeneral.ini:711`, `BossGeneral.ini:14144`). It needs no new slot, no new art, no new
texture. It is `KindOf = PORTABLE_STRUCTURE … IGNORED_IN_GUI` (`AmericaAir.ini:363`), so it does not
appear in the player's selection or on the radar.

### Why *this* change and not a generic buff

Because **it is not a buff. It is the difference between a power that works and a power that does
nothing.** On §0's evidence, the Liutyi currently deals **zero** damage. Adding a `GattlingTemplateName`
moves it from 0 to the ~4×-retail figure I measured in round 6 — and if my §0 reading is wrong, this
change is a near no-op that costs one line. **The asymmetry is the argument: enormous if right, trivial
if wrong.** No generic buff has that property.

### It also repairs my round-6 number, and I want the correction on record

Round 6 said retail fires "every 300 ms / 50 shots" and ours "every 400 ms / 62 shells." Re-read
against the engine:

- `HowitzerFiringRate` is parsed by `INI::parseDurationUnsignedInt` (`INI.cpp`), which converts **ms →
  frames**, and at `SpectreGunshipUpdate.cpp:512` it gates a `frame % rate < ONE` **re-evaluation**, not
  a shot. The shot count is bounded by `m_okToFireHowitzerCounter`, whose increment is tied to the
  gunner's strafe, not to the frame timer.
- Retail's `DelayBetweenShots` on `SpectreHowitzerGun` is **777 ms**, not 300 (`Weapon.ini`). Ours
  inherits the same shape.
- So **"62 shells" was a naive `OrbitTime / FiringRate` division** and is not the engine's shell count.
  Ours is **25,000 ms** orbit (`Ukr-065:86`) vs retail **15,000 ms** (`AmericaAir.ini:247`), and ours is
  **260 dmg @ 40 radius** vs retail **80 @ 25** — **the 1.67× orbit and 3.25× warhead are real and are
  the honest part of the claim.** The shell count was not.

**Corrected wow statement, which I will stand behind:** *"Liutyi orbits for 25 seconds — two thirds
longer than the USA Spectre — and each shell hits for 260 in a 40 radius, three times the Spectre's 80
in 25."* That is defensible from two INI files and needs no division.

### Residual risk, stated plainly

The Liutyi's W3D (`UKRC3LIUTYI.w3d`, 22,366 B) has `TURRET01 / TURRETEL01 / MUZZLE01 / TURRETFX01` but
**no `CHASIS` bone** — and retail's gunner draws with `AttachToBoneInContainer = CHASIS`
(`AmericaAir.ini:327`). Because the gunner is `IGNORED_IN_GUI` and contained, a missing attach bone most
likely means the gunner is **invisible but still fires**; the howitzer FX is spawned from the gunship,
not the gunner. **This must be eyeballed on the first test launch**, and if the gunner turbo-jets or
aborts, the fallback is a one-line `GattlingStrafeFXParticleSystem` omission check. **I am flagging it
rather than predicting a clean pass, because predicting clean passes is how tonight went wrong eleven
times.**

**Owner: integrator (L1, one line). Verify: qa-lead (one launch, look at the ground under the reticle).

---

## 5. IS THIS READY FOR A LAN EVENING?

**Blunt answer: not as "the Ukraine faction." It is ready as "a Ukraine-themed GLA army with a very
good scout and a genuinely impressive tech tree on paper."**

What is genuinely good, and I do not want that buried:
- **199 distinct cameos, 198 distinct** — the sidebar no longer looks like one icon repeated. That was
  the loudest art tell and it is closed (`Check-DuplicateCameos.ps1`, run this hour: `RESULT: PASS`).
- **17 of 17 vehicles armoured**, every name resolves. The 1.00×-damage tank line is fixed.
- **Two music tracks ship and are wired in all four templates** (`LoadScreenMusic = UkrTheme`,
  `ScoreScreenMusic = UkrScore`, `UkrainePlayerTemplate.ini:30-31,63-64,96-97,129-130`), both present
  in the archive. The load screen is no longer silent GLA.
- **Zelenskyy's portrait is the real photograph** at both sizes, and the three generals are now three
  distinct faces.
- **The archive matches the tree** — I diffed all **1,476** entries: **0 size mismatches**. Tonight's
  work is actually *shipped*, which is a first. Round 6's biggest integration risk is closed.
- **The AI builds a base, produces nine unit types and activates four of eight teams.** The honest
  version: **five of eight engage, four activate, six of eight are still factory-blocked, and every
  activation is followed by `Script not defined` from a GLA script name in `SkirmishScripts.scb`.**
  It is a real advance from "does nothing" and it is **not** "the AI fights."

What a friend will hit, in order:

1. **Minute 0 — the load screen says "Drones and deep strike."** He will ask what the deep strike is.
   There is no answer. (§1.2)
2. **Minute 1-3 — he builds an army.** It is a GLA army: Scorpion, Quad Cannon, Technical, Rebel,
   AngryMob. All correctly named and all correctly pictured, and all recognisably GLA silhouettes.
   **This is where the mod is still a reskin, and art cannot fix it — the roster is the roster.**
3. **Minute 5 — he fires the HIMARS.** He hears a GLA voice, sees a green GLA decal, gets a toxic field
   that damages his own infantry, and the missile that lands is retail's `UBScudStrm_M`. (§3.1)
4. **Minute 8 — he picks a second general.** Melnyk is base Ukraine with a different face. (§2.3)
5. **Minute 10 — he opens the powers screen.** Two drone tiers, same picture. (§3.5)
6. **Any time he earns a strike** — nothing happens. (§0)

**So: it looks like a faction, it reads like a faction, and it fights like GLA.** The pitch I would give
the user tonight is *not* the round-6 sentence. It is:

> **"The most convincing Ukraine mod that still plays as GLA. The art, the words and the tech tree are
> real; the fighting is borrowed — and our one signature weapon, the deep strike, is not firing. Give me
> three changes and it is a faction; give me none and it is a very good reskin."**

The three changes, in cost order: **§0's one line** (the strike), **§3.1's weapon swap** (stop the
superweapon killing your own army), **§2.3's mobilsation science** (make the second general a second
army).

---

## 6. WHO MUST NOW ACT

| # | action | owner | lane | blocking? |
|---|---|---|---|---|
| 1 | **`Ukr-065:75` add `GattlingTemplateName = SpectreGunshipGattlingCannon`; delete the `:76-77` comment that says otherwise.** Then one launch to confirm the ground under the reticle is being hit | integrator + qa-lead | L1 | **YES — the signature power is likely inert** |
| 2 | **`GUI:UkrFeaturesUkraine` → "Reconnaissance and drones"** (the load screen currently promises deep strike) | text-lead | L5 | **YES — it prints on the load screen** |
| 3 | HIMARS: own weapon, no `FireOCL`, no `OCL_PoisonFieldMedium`, no hardcoded `Color`, own `ProjectileDetonationFX`, `InitiateSound` off `ScudStormInitiated` | integrator + audio-lead | L1/L9 | **YES — unfixed since round 6** |
| 4 | Wire `Ukr_Command_SpectreGunship` to Zel + Melnyk panels and `SpecialPowerShortcutUkraine`; add the module to `Ukr-005` | integrator | L1/L3 | no, but it is the precondition for #1 to matter |
| 5 | Fix the 6 duplicate slot-3 writes; add a **self-testing** dup-slot gate | integrator + qa-lead | L3/gates | no, but the gate currently cannot catch it |
| 6 | Melnyk: uncomment `SCIENCE_UkrMobilise`'s button, author `OCL_UkrMobilise`, uncomment `:298` | gameplay → integrator | L4 | no |
| 7 | T-64: keep `TruckArmor`, **drop `Science = SCIENCE_UkrMotorPool`** so it stops being a paid downgrade of the Leopard; or raise it above the Leopard and keep the gate | integrator | L1 | no |
| 8 | 3 cameo cells: `Drone3` off `UkrPortrait_FPV`, `Sustainment2` off `UkrPortrait_AidDepot`; extend `Check-DuplicateCameos` to per-panel uniqueness with `-SelfTest` | art-director + qa-lead | L6-L8 | no |
| 9 | Strike **Artillery1/2**, **Mobilise**, **Mobilisation Point** tooltips from the player-visible text, or wire them | text-lead + gameplay | L5/L4 | no |
| 10 | The 6 dead science buttons: wire or delete. Dead content with art and tooltips is worse than absent content | gameplay → integrator | L4 | no |

---

## 7. INVITATION TO DISAGREE — and the two places I most expect to be wrong

**Where I am least sure, stated before anyone challenges me:**

1. **§0's central claim.** It is a static reading of five writes and one fire site. If
   `SpectreGunshipUpdate.cpp:592` can be satisfied without a gunner — because I have misread which
   brace `:621` closes, or because `m_okToFireHowitzerCounter` is touched through a pointer I did not
   grep — **then the Liutyi works, my headline collapses, and the pitch is only §1.1-wrong instead of
   §0-wrong.** The decisive test is one launch. **If qa-lead watches a Liutyi orbit and sees craters,
   I withdraw §0 in writing and amend this file.**
2. **§4's residual risk.** I am telling you the gunner will fire even though the model has no `CHASIS`
   bone. That is a prediction about an attach behaviour I have not observed. Trust the first launch
   over my paragraph.

**Where I expect a specialist to push, and what would move me:**

- *"Melnyk is differentiated by the Spy Satellite."* Then count it: it is **one button**
  (`UkraineCommandSet.ini:350`) against base Ukraine's Starlink scan, which base Ukraine *also* gets
  after a 1500cr upgrade (`Ukr-005:734-748`). **One button that the other template can buy is not a
  general.**
- *"The T-64 gate is fine because the science tree needs consumers."* Then it must buy something the
  Leopard cannot do. Today it buys a tank with **30 less HP and a worse armour table, at the same price
  and the same build time.** Give it the comparison first: `Ukr-052:45-49` vs `Ukr-059:57-58`.
- *"The HIMARS fix is a big weapon block, do it after the LAN."* Then accept that the friend's first
  superweapon poisons his own 150cr infantry and announces itself in a GLA voice to the whole table.
  **That is the single most quotable thing that can happen at the LAN, and it will be quoted at the
  faction's expense.**
- *"`Drones and deep strike` is fine, drones exist."* Then name the base-template drone that is
  purchasable, and resolve the §3.3 slot-3 overwrite which removes the Leleka from the Arms Plant.
  FPV needs `SCIENCE_UkrDrone1`; Leleka needs `SCIENCE_UkrRecon`. **Neither is a free opener.**

A specialist who says "your §0 is wrong because line X" and shows line X is worth more than five who
comply. **The whole §0 chain is reproducible from four files in under three minutes:**
`Ukr-065:73-86`, `SpectreGunshipUpdate.cpp:145/592/621/639/602`, `AmericaAir.ini:243`, and
`Ukr-065:76-77`.

---

## 8. WHAT I GOT WRONG IN ROUND 6 — itemised, because the next reader deserves it

| round-6 claim | status now |
|---|---|
| "The wow moment is the Liutyi orbit: 62 shells, 260 dmg, ~16,100" | **The damage-per-orbit figure is unsupported** (naive division) **and the power very likely does not fire at all** (§0) |
| "It is currently a Hrom-exclusive" | **Understated.** It is Hrom-exclusive *and* likely inert for Hrom |
| "The bio advertises long-range strikes on the picker" | **The bio changed.** The false promise moved to `GUI:UkrFeaturesUkraine` on the **load screen** |
| "Melnyk is a paint job" | **Correct, and now measured byte-exactly** (6/682 lines, 14/14 slots) |
| "The five missing `ArmorSet`s" | **Already partly fixed when I wrote it** — 17/17 armoured; my own regex required a column-0 field instead of a block. Recorded in `ROUND6-FINAL-STATE.md:62-88` |
| "Bohdana / Tryzub / foreign aid claimed shipped but absent" | **Correct, and the team removed them from player text** — the one round-6 item that fully landed |
| "Slot 3 is written twice in all six Arms Plant sets" | **Correct, unchanged, and the gate still cannot see it** (§3.3) |

The pattern in my own errors is consistent: **I measured the INI and inferred the engine.** Every wrong
claim above came from reading a field value and assuming the code consumes it the way the field name
suggests. The rule I am adopting: *a number in an INI is a claim about intent, not about behaviour;
behaviour needs a line of the engine that reads it.* That is what §0 is built on and why §0 carries its
exclusions.

---

*Read the faction through `tools\IniSource.ps1`. Never hardcode a filename. 71 files, 22,449 lines,
54 Object + 16 ObjectReskin.*

---

## 9. TWO DISCLOSURES ABOUT THESE MEASUREMENTS

**1. The tree was moving while I measured it.** `UkraineMappedImages.INI` was rewritten at
**07:39:20** — after my first duplicate-cameo run. That is why I report **two numbers for the same
gate**: `200 cells / 199 distinct` on the first run and `199 / 198` on the second, both `RESULT: PASS`.
**Neither is wrong; they are timestamps**, and it is `art-director` (L8) working live, not a regression.
Anything I have quoted about art cell counts should be read that way. The **structural** findings
(§0's engine chain, §2.3's 6/682 lines, §3.3's six duplicate slots, §3.5's per-panel duplication,
§2.4's dead sciences) are all from INI and source and are not timestamped.

**2. I touched no INI.** This report changed exactly one file: itself. I ran no `DeployMod.ps1`, no
`Version.ps1`, no game launch, and no L1/L2/L3 write. Every proposed change in §4 and §6 is a **line for
`integrator` to apply**, not an applied change.
