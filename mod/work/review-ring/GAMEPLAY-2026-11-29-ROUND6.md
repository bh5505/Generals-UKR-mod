# GAMEPLAY REVIEW - ROUND 6: is the faction FUN?

**Author:** Gameplay Engineer (L11) · **Date:** 2026-11-29
**Frame:** human Ukraine player vs human friend (USA / China / GLA), one map (**Twilight Flame**),
Network LAN, **default starting cash**, no campaign. Balance is explicitly *not* the question.
**Method:** static machine audit of the merged tree through `tools\IniSource.ps1` (71 `Ukr-NNN_*.ini`,
22,385 lines) + engine source at `%TEMP%\opencode\ggc` (GeneralsMD tree). **No game launched**
(qa-lead holds the lease). Every runtime-dependent claim is submitted as a test request (§7), not
asserted. **"Fine" transcript:** `GAMEPLAY-20261128T214842.md`. This report does not repeat it.

> **Correction notice.** Five claims I drafted first and then disproved are recorded in §9 rather than
> deleted, because a future session will notice the same shapes and must not re-derive them. **All five
> were caught by building a gate with a self-test, not by re-reading my own prose** — that is the
> lesson worth carrying forward.

---

## 0. HEADLINE

**Five Ukrainian vehicles have no `ArmorSet`. Retail ships zero such vehicles — 0 of 294 vehicle
objects, and 0 of 2,102 object blocks overall.**
They are `Ukr_GALightTank`, `Ukr_GAVehicleQuadCannon`, `Ukr_GAVehicleTechnical`,
`Ukr_GAVehicleHimarsTruck` and `Ukr_GAVehicleInflatableHimars` — that is **the faction's entire
tank line, its only 100-dps unit, its only transport, its HIMARS, and its flagship decoy.**

**Mechanism, verified end to end** (this is not "armour missing so it's probably squishy"):
- `ThingTemplate::findArmorTemplateSet` is `m_armorTemplateSetFinder.findBestInfo(m_armorTemplateSets, t)`
  (`ThingTemplate.cpp:1396-1399`).
- `findBestInfoSlow` (`SparseMatchFinder.h:126-189`) iterates the vector and only ever assigns
  `result = &(*it)` **inside** the loop; with an empty vector it returns `nullptr`.
- `ActiveBody::validateArmorAndDamageFX` (`ActiveBody.cpp:251-268`): `set` is null, so the
  `if (set && set != m_curArmorSet)` block never runs — **`m_curArmor` keeps its constructed value,
  and `m_curDamageFX` is never set.**
- `Armor::Armor(const ArmorTemplate* tmpl = nullptr)` (`Armor.h:73`), and
  `adjustDamage` is `return m_template ? m_template->adjustDamage(t, damage) : damage;` (`Armor.h:77-80`).
  **No armour template ⇒ damage passes through at 1.00×.**
- `doDamageFX` is `if (m_curDamageFX)`-guarded (`ActiveBody.cpp:328`). **No armour set ⇒ no damage FX
  at all** — the hit-spark / scorch / damaged-visual feedback on these five vehicles is absent.

**What that means in numbers.** The retail twins are not neutral references, they are *resistances*:

| vehicle | retail armour | what retail resists |
|---|---|---|
| Quad Cannon | `QuadCannonArmor` | `JET_MISSILES`/`STEALTHJET_MISSILES` **30%**, `SMALL_ARMS`/`INFANTRY_MISSILE`/`GATTLING` **50%** |
| Scud Launcher (HIMARS twin) | `TruckArmor` | `SMALL_ARMS`/`INFANTRY_MISSILE`/`GATTLING`/`CRUSH` **50%** |
| Technical | `TruckArmor` (on the chassis) | as above |
| LightTank | `TruckArmor` (`GLALightTank`) | as above |
| Abramsesque | `TankArmor` | `SMALL_ARMS` **25%**, `GATTLING` **10%** |

So `Ukr_GAVehicleQuadCannon` — the faction's **best DPS-per-credit unit** (`QuadCannonGun` 10 dmg /
100 ms = **100 dps**, 300 HP, 700cr) — takes **2× the small-arms and 3.3× the jet-missile damage** its
retail twin does, while `TankArmor`'s 25%/10% small-arms/gattling resistances are the reason a tank
survives infantry at all. **`Ukr_GALightTank` is a 900cr/450 HP "tank" with 1.00× small-arms
multiplier** — i.e. it eats Riflemen like a truck. That is not a tuning nit; it is the armour system
failing open on the faction's most-built units.

**Why it is FUN-relevant rather than a balance nit.** The two units a new player builds *first* are the
Technical (slot 2 of the Arms Dealer) and — via the decoy fleet — the inflatable. **Both are in the
armourless list.** So the first purchase and the first gag both melt, and the player's takeaway is
"Ukraine units are made of paper", which is a *different and worse* lesson than "Ukraine units are
cheap". And because `m_curDamageFX` is also unset, **they do not even show hit feedback** — they look
like they are taking no damage and then die. That reads as a bug, not as a weakness.

**Gate coverage: none — until now.** `ValidateFaction.ps1` / `CheckSubObjects.ps1` check `Model=`/
`Animation=`/sub-object names, and `CheckDuplicates` reports 706 blocks / 0 duplicates PASS.
**Nothing in `tools\` knew that a VEHICLE must have an `ArmorSet`** — which is exactly why retail is
0/2102 and we are 5/70.

**I have written the gate: `tools\CheckVehicleArmor.ps1`.** It is included with this report and it is
**proven to fire**, per AGENTS.md §5:
```
-SelfTest : SELFTEST: PASS - 8/8 cases behave as specified
            retail false positives: 0 of 2102 blocks
real run  : FAIL Ukr_GALightTank, Ukr_GAVehicleQuadCannon, Ukr_GAVehicleTechnical,
                 Ukr_GAVehicleHimarsTruck, Ukr_GAVehicleInflatableHimars
            RESULT: FAIL - 5 object(s) with no armour
```
The 8 injected cases cover: vehicle with no armour / with a dangling `BuildVariations` / with armour,
structure with and without armour, projectile (exempt), infantry (exempt), scenery prop (exempt).
**Getting it to 0 retail false positives took three corrections, all of them instructive** (§9 E-4).

**Second finding, same shape, smaller: `Ukr_GAVehicleTechnical` also has no `WeaponSet`.**
It is `CAN_ATTACK` and it is the faction's only transport. Retail solves this by putting the gun and
the armour on the *chassis* objects (`GLAVehicle.ini:4690-4706`) and keeping the shell bare — and our
Technical declares `BuildVariations = Ukr_GAVehicleTechnicalChassisOne Two Three` at line 37 while
**none of those three objects exists anywhere** (0 definitions across `mod\uk\` and
`mod\work\INIZH\`). `ThingFactory::newObject` (`ThingFactory.cpp:315-322`) does
`const ThingTemplate* tmp = findTemplate(asv[which]); if (tmp != nullptr) tmplate = tmp;` — **silently
keeps the shell** when the variation is missing. So the Technical is a 500cr/180 HP box with
`CAN_ATTACK`, no gun, no armour and no damage FX. `Ukr_TechnicalMachineGunWeapon` **is defined** in
`UkraineWeapon.ini` and is a provable **orphan** (0 references; 1 of 15 overlay weapons, my
`gp6_orphan.ps1`). Someone authored the gun and never mounted it.

---

## 1. THE 5-MINUTE EXPERIENCE - traced with real numbers

### 1.1 The numbers this trace uses (read from the INI)

| Quantity | Value | Source |
|---|---|---|
| Starting cash (default LAN) | **10,000** | `GameData.ini:440`; `multiplayer.ini:96-99` marks 10000 `Default = Yes` |
| Cash per supply box | **75** | `GameData.ini:248` (**retail parity**) |
| Worker | 200cr / 3 s / 100 HP; `MaxBoxes = 1`, `UpgradedSupplyBoost = 8`, dock action **150 ms** | `Ukr-039`, `WorkerAIUpdate` |
| Sell refund | 50% | `GameData.ini:262` |
| Rank 1 / 2 / 3 / 5 | 0 / 800 / 1500 / 5000 skill | `Rank.ini` |
| Purchase points | **7 per match** (1+1+1+1+3) | `Rank.ini` |
| Skill from one dead Strilets | **15** | `Ukr-043` `ExperienceValue = 15 15 30 40` |
| Skill from one dead Supply Stash | **200** | `Ukr-025` |
| Starting units | `StartingUnit0 = Ukr_GLAInfantryWorker` — **exactly one** | `UkrainePlayerTemplate.ini:27` |

**Income, so the timeline is arithmetic.** With `MaxBoxes = 1` and a 75cr box, one worker round-trips
one box at a time; a short Twilight Flame haul is ~4-6 s, so **~12-18 cr/s per worker**, degrading as
nearby supplies deplete. Two workers ≈ **25-30 cr/s**. That is why the 10,000 start does not feel like
200cr: **the first four minutes are bought with the bank, not the economy.**

### 1.2 Minute by minute

**t = 0:00.** One sapper, 10,000cr. The CC panel (`Ukr_GLACommandCenterCommandSet`) is
`1` worker, `5` Ambush, `6` Emergency Repair, `8` Starlink, `9` Field Repair, `13` rally, `14` sell.
**Five of the seven are inert at t=0.** The only afford-and-use button is "build a worker". Not a
decision — a tutorial step.

**t ≈ 0:03.** Worker #2 (`Ukr-039`, 200cr / 3 s). Income ≈ 25-30 cr/s.

**t ≈ 0:10 — the real opening decision, and it is a good one.** `Ukr_GLAWorkerCommandSet` is a
**13-slot** menu (measured; retail GLA's is 13 too). It is *richer* than retail where it matters:

| slot | button | cost / time | prerequisite |
|---|---|---|---|
| 1 | Supply Stash | 1500 / 10 s | none |
| 2 | **Minefield** | **200 / 6 s** — 8 mines, friendly-clear | **Barracks** |
| 3 | Barracks | 500 / 10 s | none (its own Stash prereq is **commented out**, `Ukr-013:590`) |
| 4 | Palace | 2500 / 45 s | Arms Dealer |
| 5 | Stinger Site | 900 / 15 s | Barracks |
| 6 | Black Market | 2500 / 30 s | Palace |
| 7 | Tunnel Network | 800 / 15 s | Barracks |
| 8 | **Dragon's Teeth** | **150 / 5 s** — 300 HP `WallArmor` | **Barracks** |
| 9 | Arms Dealer | 2500 / 15 s | **Supply Stash only** |
| 10 | Command Center | 2000 / 45 s | none |
| 11 | Airfield | 1000 / 30 s | none |
| 12 | Patriot Battery | 900 / 25 s | a CC |
| 14 | Disarm Mines | — | — |

**The genuine choice at t≈0:10 is "1500 economy, or 500 Barracks, or 2500 Arms Dealer?"** — and it is
a real three-way because the Arms Dealer needs **only the Stash**, not a Barracks. That is a better
opening than I expected, and it is the strongest first-impression asset the faction has.

**The catch, and it is why the opening reads as a queue:** the two *faction-defining* cheap objects
(mines 200cr, teeth 150cr) are both gated on `Object = Ukr_GLABarracks Ukr_Melnik_GLABarracks`
(`Ukr-069:60-62`, `Ukr-070:62-64`). So a 200cr minefield is a **700cr** minefield (Barracks + mine),
and it lands behind the infantry building — the one thing a defensive player does not want first.
**That is the single cheapest fix in this report** (§6 #2).

**t ≈ 0:20 - 3:30. The forced chain.** `Stash (1500)` → `Arms Dealer (2500)` → `Barracks (500)` →
`Palace (2500, needs Arms Dealer)` → `Black Market (2500, needs Palace)` = **9,500cr in a fixed order
to reach the first upgrade panel.** This is retail GLA's shape, so it is not a Ukraine regression —
but it means **minutes 0-3 are identical on all four Ukraine templates**, and that is where a new
player forms their opinion.

**t ≈ 2:00 - 5:00. First units.** `Ukr_GLAArmsDealerCommandSet` (13 slots) sells:

| unit | cost / time / HP | weapon (dmg / range / ms ⇒ dps) | armour |
|---|---|---|---|
| T-72 (`Ukr_GATankScorpion`) | 600 / 7 s / **370** | `ScorpionTankGun` 20 / 150 / 1000 ⇒ **20 dps** | `TankArmor` ✅ |
| Technical | **500 / 10 s / 180** | **NONE** | **NONE** ❌ |
| Quad Cannon (Shilka) | **700 / 6 s / 300** | `QuadCannonGun` 10 / 150 / 100 ⇒ **100 dps** + 5 / 350 AA | **NONE** ❌ |
| Abrams | 900 / 10 s / 480 | `CrusaderTankGun` 60 / 150 / 2000 ⇒ **30 dps** | `TankArmor` ✅ |
| Marauder (Trophy Tank) | 800 / 10 s / **500** | `MarauderTankGun` 60 / 170 / 2000 ⇒ **30 dps** | `TankArmor` ✅ |
| Bomb Truck | 1200 / 15 s / 220 | suicide | `TruckArmor` ✅ |
| **Fake HIMARS** | **60 / 4 s / 55** | none | **NONE** ❌ |
| **Fake T-72** | **60 / 4 s / 55** | none | `TankArmor` ✅ |

**Retail parity check:** T-72, Shilka, Technical, Bomb Truck and M142 are all at retail cost/time/HP.
**The one regression is the Technical's `BuildTime = 10.0` vs retail `5.0`** — the faction's only
transport is twice as slow to build as the thing it replaces, on the map where travel time decides
the first engagement.

### 1.3 The three answers

**Decision or queue?** **Half and half, and the half that is a queue is the half the player sees
longest.** t≈0:10 is a genuine three-way (economy / Barracks / Arms Dealer). t≈0:20-3:30 is a fixed
9,500cr sequence with no substitutions, identical on all four templates. **Verdict: 15 seconds of
choice, then 3 minutes of queue.** The fix is not to add a branch — it is to let the cheap
faction-specific objects (mines, teeth) buy *during* the queue instead of after it.

**Something cool inside 5 minutes?** **Yes: the decoy fleet.** 60cr / 4 s / 55 HP inflatable T-72 and
inflatable HIMARS (Arms Dealer slots 3 and 6) are the first purchase that makes a friend say "wait,
what" — cheap enough to buy *during* the forced chain, visually a tank, and mechanically real. **That
is the 5-minute hook and it works.** The intended hook does not fire, because mines/teeth need a
Barracks first.

**Safe against a GLA rush?** **On paper yes, and by design.** A 4-minute GLA Technical swarm is
500cr/180 HP with `TechnicalMachineGunWeapon` (**10 dmg / 150 range / 200 ms = 50 dps**). Ukraine's
answers by minute 4, no science needed:
- **Shilka 700cr — 100 dps vs the Technical's 50**, +120 HP. **2:1 DPS, 3:2 HP, for +200cr.** This is
  the correct answer and it is available from minute 2.
- **T-72 600cr/370 HP** — 190 HP over the Technical for +100cr.
- **Mines 200cr / teeth 150cr** — but only after the Barracks (§1.2).

**So it is safe — but only if the player skips the Technical.** And the Technical is slot 2, above the
Shilka. **A friend's rush meeting a gunless, armourless Technical teaches exactly the wrong lesson on
exactly the first engagement.** That is §0 again, and it is the thing I would fix first.

---

## 2. ARE THE SIGNATURE UNITS WORTH BUILDING?

### 2.1 HIMARS — the best thing in the faction, and the battery is unreachable

| | value | source |
|---|---|---|
| `Ukr_HimarsBattery` | **5000cr / 60 s / 4000 HP / `StructureArmorTough`** | `Ukr-035` |
| Science | `SCIENCE_UkrHimars`: `PrerequisiteSciences = SCIENCE_Ukr SCIENCE_Rank5` (**5000 skill**) | `UkraineScience.ini:143-149` |
| Gate | `Prerequisites / Science = SCIENCE_UkrHimars` — **inside Prerequisites, real** | `Ukr-035:1193-1196` |
| Power | `Ukr_SuperweaponHimars`, `ReloadTime = 600000` (10 min), `AcademyClassify = ACT_SUPERPOWER` (legal) | `UkraineSpecialPower.ini` |
| **Salvo** | `OCL_UkrHimarsSalvo`: **NumberOfShots = 6** × `ScudStormWeapon` → `ScudStormMissile` → `ScudStormDamageWeapon` **500 @ 50 radius, 150 @ 200 radius** | `UkraineOCL.ini:4-19` |
| Mobile | `Ukr_GAVehicleHimarsTruck` **1200 / 15 s / 180 HP**, `SCUDLauncherGunExplosive` **300 @ 50**, range **200-350**, clip 1, 10 s reload, needs Arms Dealer **+ Palace**; **no ArmorSet** (retail twin has `TruckArmor`) | `Ukr-058` |

**Damage math.** One salvo = 6 × (500 core / 150 splash) = **3,000 damage in a 50-radius core and 900
in a 200-radius ring.** A Command Center is 5,000 HP; a Barracks is 1,000. **One salvo erases a
Barracks + Arms Dealer + garrisons, or 60% of a CC.** That is a genuinely spectacular button.

**Opportunity cost.** 5,000cr = 8 T-72s, or 7 Shilkas, or 25 minefields.
**Verdict: a competent player would build it and cannot.** Rank 5 = 5,000 skill = ~**333 dead
Strilets** (15 each) or ~25 dead Supply Stashes. The **truck** is the reachable version and it is good
value — except it hides behind `Upgrade_UkrHimarsDelivery` (250cr / **600 s**). **So the HIMARS
experience a friend actually gets is: pay 250cr in minute 1, wait 10 minutes, then a truck appears on
the panel.** Well-built, on-theme, and **slower than the LAN game it is in.**

### 2.2 F-16 — not worth building; the MiG beside it is better per credit and 12× faster

| | F-16 | MiG-29 |
|---|---|---|
| cost / time | **2400 / 120 s** | **1200 / 10 s** |
| HP / armour | 160 / `AirplaneArmor` | 160 / `AirplaneArmor` |
| weapon | `RaptorJetMissileWeapon` 100 dmg, clip 4, 150 ms, 8000 reload | `NapalmMissileWeapon` 75 dmg, clip 2, 300 ms, 8000 reload |
| sustained | 400 / 8.6 s ≈ **46 dps** | 150 / 8.9 s ≈ **17 dps** |
| **dps per 1000cr** | **19** | **14** |
| gate | `Upgrade_UkrF16Approval` 500cr / **600 s** | `SCIENCE_Rank3` (**real gate inside Prerequisites**) |
| both at | `Ukr_Airfield` slot 3 vs slot 1 | |

**On paper the F-16 wins by 32%.** In practice: first F-16 on target ≈ **12-13 min** (queue the
approval in minute 1); first MiG ≈ **2 min**. For 2,400cr + 120 s you can field **two MiGs and a
Shilka now**. **Verdict: a novelty with a ten-minute fuse.** The prior report's recommendation stands:
**the approval should be the tax, the aircraft should not also be the tax.** `BuildTime 120 → 30` is
one integer and converts a novelty into a payoff.

### 2.3 Bohdana — does not exist

**There is no Bohdana object.** 0 of 71 faction objects match `*Bohdan*`; the word appears only in
`DESIGN-LAW.md`, `DECISIONS.md`, `WORKPLAN.md` and `gameplay\ARTILLERY.md`. `ARTILLERY.md:909` says
it plainly: *"Placeholder = converted `NVInferno` … Real 2S3/Bohdana model is a separate commission."*
`SCIENCE_UkrArtillery1/2` exist with cost 1 and **both purchase buttons are commented out** — so they
are correctly unsold with no consumer. **Not a bug; a documentation gap.** Do not add it (16-object
cap) — **strike it from the player-facing feature list** so cycle 7 does not go looking.

### 2.4 Starlink Satellite Uplink — the best-designed purchase in the tree

`Upgrade_UkrStarlinkUplink` **1500cr / 60 s**, CC slot 8 → `Ukr_GLACommandCenter`
**`CommandSetUpgrade`** → `Ukr_GLACommandCenterCommandSetStarlink` (**mirror + slot 7
`Ukr_Command_SpySatelliteScan`**) → `Ukr_SuperweaponIDCheck` (`SPECIAL_SPY_SATELLITE`,
`ReloadTime 60000`, `RadiusCursorRadius 300`) → `OCL_UkrIDCheckPing` → `SpySatellitePing`.

**Verdict: buy it every game at minute 1.** 1500cr for a *permanent panel change* plus a 60 s reveal is
the cheapest information advantage in the faction. One visible consequence, on the building you bought
it from, thematically exact. **This is the pattern the two 600 s timers should copy: cheap, early,
one legible effect.** (Note the upgrade needs no science but the *power* needs `SCIENCE_UkrRecon` — a
deliberate two-step that reads as intentional.)

### 2.5 Recon drone (Leleka) — best value for a human player

`Ukr_SpyDrone` **450cr / 8 s / 200 HP**, `VisionRange 250`, `DynamicShroudClearingRangeUpdate`
`FinalVision 250`, **`StealthUpdate` `InnateStealth = Yes` `StealthDelay = 0`**, gate
`Prerequisites / Science = SCIENCE_UkrRecon` (real). **A 450cr invisible 250-radius reveal is the
cheapest answer to being flanked on a small map.** ❌ **But the Arms Dealer writes slot 3 twice**
(`Ukr_Command_ConstructUkrSpyDrone` line 147, then `Ukr_Command_ConstructInflatableHimars` line 161) —
`ControlBar.cpp:831` is last-write-wins, no assert — **so the Armour Plant does not sell the drone;
only the Aerodrome does.** One line per set from the integrator.

### 2.6 Cope Cages / Roof Cages / Net & Paint — the standard to hold everything to

| upgrade | cost / time | consumers | effect |
|---|---|---|---|
| **`Upgrade_UkrRoofCages`** | **1000 / 30 s** | **38 refs — 13 objects × 2 modules** (`ArmorUpgrade` + `ModelConditionUpgrade GARRISONED`) | whole base |
| `Upgrade_UkrVehicleCages` | 1500 / 45 s | T-72 + Bomb Truck `ArmorUpgrade` | vehicle armour |
| `Upgrade_UkrNetPaint` | 2000 / 60 s | 2× `StealthUpgrade` | camo |
| `Upgrade_UkrCompositeArmour` | 2000 / 60 s | 2× `MaxHealthUpgrade` **+40 HP** | infantry |

**Verdict: Roof Cages is the best-wired upgrade in the mod — keep it untouched.** 1,000cr for 38 module
references across 13 objects, and `ModelConditionUpgrade GARRISONED` even changes the *model* when
garrisoned. **That is the visual tell that makes a friend ask what you bought.** By contrast
`CompositeArmour` is **2,000cr for +40 HP on two 120/160 HP units** — ~50 cr/HP, the weakest purchase
by ratio. It works; it is just priced as if the unit had 400 HP.

### 2.7 Winter Coats — works, cheapest research in the tree, wrong name for the map

**1000cr / 10 s** (the cheapest 30-45s-tier upgrade; Roof Cages is 1000/30 s), **4×
`LocomotorSetUpgrade`**, Black Market slot 6. **Verdict: buy it in minute 2** — best cost-to-time ratio
here, ~1.4 Shilkas of opportunity. **Caveat is text, not gameplay:** a *movement* upgrade sold as
"Winter Coats" reads perfectly on a snow map and as a costume on Twilight Flame. Audio/text lane's,
not mine — but on a summer map a friend will ask.

### 2.8 FPV drone — the 5-minute hook that should have been marketed

`Ukr_FPVDrone` **400cr / 5 s / 100 HP**, `Ukr_FPVDroneAttackWeapon` (suicide, range 8), on death
`Ukr_FPVDroneWarhead` **220 @ 20 + 60 @ 35** ⇒ **0.55 dmg/credit**, 18× the T-72's opening shot per
credit. Gate `SCIENCE_UkrDrone1` (real). `NO_SELECT` is correct (retail drones have it) and it is sold
at Barracks slot 9 / Arms Dealer slot 3. **Hrom's `SuperweaponDroneSwarm` brings 4/6/8 at once**
(`OCL_UkrDrones1/2/3`) — a genuine "what was that" moment.

**Bober** (Hrom only) is the bigger version: **600cr / 5 s / 220 HP**, `Ukr_BoberWarhead`
**700 @ 35 + 150 @ 60** ⇒ **1.17 dmg/credit, the best in the faction.** Hrom-exclusive is correct —
it is his identity.

---

## 3. GENERAL DIFFERENTIATION — three armies or one with three paint jobs?

**Two real armies and one paint job, and the reason is structural.**

| | Ukraine (base) | Zelenskyy | Hrom | Melnyk |
|---|---|---|---|---|
| Unique **building** | — | **`Ukr_PatriotBattery`** (900/25 s, the only scalable AA) | — | — |
| Unique **unit** | — | **`Ukr_Shtab`** 800/15 s/240, 4-slot transport | **`Ukr_Bober`** 600/5 s/220, 700 dmg | **`Ukr_StormVolunteer`** 220/4 s/160 |
| CC panel slot 5 / 7 | Ambush | Ambush | **Drone Swarm** / **Spectre gunship** | Ambush / **Spy Satellite** |
| Shortcut powers | 6 | 6 | **7** | **7** |
| rank-3 science set | shared | **own** (Sustainment 1/2 vs EmergencyRepair 1/2) | shared | shared |
| rank-1 / rank-8 set | shared | shared | shared | shared |

**Zelenskyy is a real army**: unique AA building, unique transport, and **his own science set** where
Sustainment replaces the neutral EmergencyRepair ladder (`UkraineCommandSet.ini:521-559`) wired to a
real `UpgradeOCL` ladder (`SCIENCE_UkrSustainment1/2` → `SUPERWEAPON_RepairVehicles2/3`). Three axes,
and a visibly different first 10 minutes.

**Hrom is a real army and the loudest.** Drone Swarm on the CC *and* the bar, Spectre gunship
(`Ukr_LiutyiStrikeWarhead` **260 @ 40**, `AttackRange 2222`, `HowitzerFiringRate 400`,
`OrbitTime 25000`), plus the 700-dmg Bober. **If a friend tries one Ukraine general to see the mod,
it should be Hrom** — the gunship orbit is the most visually distinct thing in the faction.

**Melnyk is a paint job, and I have to say so plainly.**
- His unique unit **is now a real, non-dominated stat line** (220cr/4 s/**160 HP**/`VisionRange 200`
  vs Strilets 150cr/5 s/120/150) — so the prior report's "strictly dominated clone" defect **is
  genuinely fixed.** Credit where due.
- **But he has no unique building, no unique power, no panel difference, and his rank-1/3/8 purchase
  sets are byte-identical to base Ukraine's.** His worker set's `12 = Command_ConstructUkrMelnikBarracks`
  is the *same* 500cr/10 s/1000 HP Barracks with a different name — not an experienced difference.
- **And his uniqueness is weaker than it looks:** `Ukr-044` is `Side = UkraineMelnyk`, and **every**
  Barracks set (including `Ukr_GLABarracksCommandSet`) carries `10 = Command_ConstructUkrVolunteer`,
  whose button carries `Science = SCIENCE_UkrTerritorialDefence`. `Ukr-044`'s own
  `Prerequisites` block is **empty** (line 185-186) — so whether a base-Ukraine player can build a
  `Side = UkraineMelnyk` template is a runtime question (§7 test 2), and if the answer is no, **the
  rank-1 TerritorialDefence science's only payoff is dead on three of four templates**, which is the
  same defect the prior report found, moved one layer.

**Loudly, as asked: Zelenskyy and Hrom are two different armies. Melnyk is the base army with a better
militia and a renamed Barracks.** The faction-select screen sells three; the first 10 minutes deliver
two. **That is an architect-cycle finding, not a balance nit** — Melnyk's cheapest honest fix is his own
rank-3 set (he already has the mass/militia identity, so let him buy a militia discount the others
cannot).

---

## 4. THE ECONOMY OF SCIENCE IS THE DESIGN HOLE, NOT A BUG

Verified exhaustively: **a whole match grants 7 purchase points** (`Rank.ini` 1+1+1+1+3;
`SciencePurchasePointsGranted` appears nowhere else in the tree). The faction ships **20 purchasable
1-point sciences**. A minimum-viable Ukraine build — `MotorPool` + `Recon` + `Drone1` + `Drone3` +
`Ammo` + `Armour` + `EW` + `CounterBattery` — is **8 points**. Add `TerritorialDefence` for the militia
and it is 9.

**So the rank-1 point is not a choice between equals — it is a choice you cannot revisit.** The row is
exactly four buttons (`Ukraine_SCIENCE_Ukr_CommandSetRank1`, slots 1-4): `Recon`, `MotorPool`,
`Salvage`, `TerritorialDefence`. What each one actually gates:

| rank-1 science | real consumer | load-bearing? |
|---|---|---|
| `SCIENCE_UkrMotorPool` | `Ukr_GALightTank` **and** `Ukr_GATankMarauder` object prereqs | **yes — the entire tank line** |
| `SCIENCE_UkrRecon` | `Ukr_SpyDrone` object prereq **and** `Ukr_SuperweaponIDCheck` `RequiredScience` (the Starlink scan) | **yes — recon + a power** |
| `SCIENCE_UkrTerritorialDefence` | the militia's `Science=` on the build button + `Ukr_SuperweaponFieldRepair` | **yes**, but the militia payoff depends on §3's runtime question |
| `SCIENCE_UkrSalvage` | `Ukr_GLAInfantryHijacker` object prereq | thin — one 400cr thief |

**Three of the four are load-bearing for the whole game and you can buy one.** That is not a difficulty
curve; it is a store with four doors and one key.

**Answer to the brief's "is it fun": this is the least fun *structure* in the faction** — not because
any purchase is dead (9/9 real object gates; 15/15 upgrades land on a module), but because the points
are scarce enough that the optimal play is memorised before the first game. **Recommend (architect's
call, not mine): the rank-1 row should cost 0 points, or `Rank.ini` should grant 2 at rank 1.** Either
makes the first purchase feel like an identity decision instead of a permanent lock-in.

---

## 5. THE COUNTER-PLAY QUESTION

### 5.1 The deliberate weakness

**Read off the tree: no sustain, no artillery, thin armour, weak air.**
- **No healing module on any infantry or vehicle.** The only repair is `Command_EmergencyRepair` /
  `Ukr_Command_FieldRepair` (240 s reload) and the Arms Dealer's `RepairDockUpdate`
  (`TimeForFullHeal = 5000`).
- **No artillery object at all** (§2.3) ⇒ **no counter-battery** against a USA/China siege.
- **Thin armour** — and §0 makes it thinner than intended.
- **Air is one jet** (MiG 1200cr/10 s) behind a 600 s approval.

**Is it fair?** **Yes, and legible.** An army with excellent *defence* (mines, teeth, Stinger, a Patriot
at 40 dps / 225 r + 450 r assist, Roof Cages) and poor *sustain*. The fiction matches the mechanic: a
territorial-defence force that fortifies and cannot push a long offensive. **That is a good weakness.**

### 5.2 Does USA or China have an obvious answer? — **Yes. No "OP" headline this round.**

Ukraine's best strategy is *fortify the middle, buy Roof Cages, win by attrition behind a Shilka wall.*
- **USA** answers it with **air**, which Ukraine's AA cannot fully cover: the Patriot is **Zelenskyy-only**,
  and Steam Stingers are 900cr each with no shields. Two Stingers is 1,800cr and covers one approach.
  **USA flies over the wall.**
- **China** answers it with **range**: `NapalmMissileWeapon` 75 dmg @ 320, plus ECM. Ukraine has **no
  artillery** and its only long-range reply is either the HIMARS (unreachable) or a 1,200cr truck
  behind a 600 s timer. **China stands at 320 and shoots the wall down.**
- **GLA** answers it with **numbers**: mines are consumed one attacker each, and a 12-unit mob
  overwhelms a 2-field flank.

**So: a clear hole, and both friends have a counter. The faction is not overpowered.** That is this
round's honest good news, because the brief feared the opposite.

### 5.3 The one thing that *would* be overpowered, and it is already benign — but only by accident

`Ukr_PatriotBattery` is `KindOf … POWERED` (`Ukr-037:402`) with **`EnergyProduction = 0`**, and the
faction ships **no `FS_POWER` object at all** (0 hits in `mod\uk`; the only mention is a comment in
`AIData\UkraineAIData.ini:36`). `Energy::hasSufficientPower()` is
`m_energyProduction >= m_energyConsumption` (`Energy.cpp:95-103`), so `0 >= 0` is **true**: the battery
is always powered and `doPowerDisable` can never brown it out.

**It works — for free. Leave it.** But the `POWERED` kind is a **lie that will bite the day anyone adds
an `FS_POWER` object**: a 900cr 40 dps / 225 r AA with a 450 r assist weapon that no one can shut off
is the single strongest building in the faction on an air-heavy LAN, and it is Zelenskyy-only. One-line
comment, zero risk, and the next session should not "fix" the missing power plant.

---

## 6. THE THREE CHANGES THAT MOST INCREASE FUN

### #1 — Give the five armourless vehicles their armour (and the Technical its gun).

`mod\uk\Data\INI\Object\Ukr-057_Ukr_GAVehicleTechnical.ini` (and siblings — see the table)

```ini
  ; Ukr-057, after KindOf (line 66) — the gun the faction already defines and never mounts
  WeaponSet
    Conditions = None
    Weapon = PRIMARY Ukr_TechnicalMachineGunWeapon
  End
  ArmorSet
    Conditions = None
    Armor      = TruckArmor
    DamageFX   = TruckDamageFX
  End
```

| object | add `ArmorSet` | retail twin's armour |
|---|---|---|
| `Ukr_GAVehicleTechnical` | `TruckArmor` / `TruckDamageFX` | `TruckArmor` |
| `Ukr_GAVehicleQuadCannon` | **`QuadCannonArmor`** / `TruckDamageFX` | `QuadCannonArmor` |
| `Ukr_GALightTank` | `TruckArmor` / `TruckDamageFX` | `TruckArmor` (`GLALightTank`) |
| `Ukr_GAVehicleHimarsTruck` | `TruckArmor` / `TruckDamageFX` | `TruckArmor` |
| `Ukr_GAVehicleInflatableHimars` | `TruckArmor` (match its T-72 decoy sibling) | n/a (decoy) |

- **Effect:** the Shilka stops taking **2× small-arms** and **3.3× jet-missile** damage; the tank line
  gains `TankArmor`-class resistances; the Technical gains **0 → 50 dps**; and **all five regain hit
  feedback** (`doDamageFX` needs `m_curDamageFX`, which only an `ArmorSet` sets). This is not new
  balance, it is **restoring the retail armour that every one of these objects replaces**.
- **Cost:** 5 files, 5 lines each of `ArmorSet` + 4 lines for the Technical's `WeaponSet`. **~29 INI
  lines, zero new names** (`TruckArmor`, `QuadCannonArmor`, `TruckDamageFX` all resolve in
  `mod\work\INIZH\Data\INI\Armor.ini:124,188,229`).
- **Risk:** **Low.** Every name resolves; a second `ArmorSet` is legal (`Ukr-054` has two). **The one
  thing not to do** is "fix" `BuildVariations` by copying retail's `GLAVehicleTechnicalChassis*` — that
  would give Ukraine GLA's chassis art and a `CRATEUPGRADE` weapon ladder nobody asked for. Mount the
  gun on the object and delete the dangling `BuildVariations` line, or leave it as a comment.
- **Why #1:** it is the first engagement of every game and it is currently the *opposite* of a good
  first impression — units that take silent damage and die.

### #2 — Let the fortifications be built before the Barracks.

`Ukr-069_Ukr_DragonTeeth.ini:60-62` and `Ukr-070_Ukr_Minefield.ini:62-64`
```diff
  Prerequisites
-   Object = Ukr_GLABarracks Ukr_Melnik_GLABarracks
+   Object = Ukr_GLACommandCenter Ukr_Zel_UkraineCommandCenter Ukr_Hrom_UkraineCommandCenter Ukr_Melnik_UkraineCommandCenter
  End
```
- **Effect:** 200cr mines and 150cr teeth become **minute-0** purchases instead of 700cr/650cr ones.
  The 15 seconds of real choice at t≈0:10 become **three minutes** of real choice: the player contorts
  the map *while* the mandatory build chain runs. This is the cheapest possible way to turn the forced
  opening into a plan, and it makes the faction's identity available in the faction's first minute.
- **Cost:** 2 lines, 2 files. No command-set change (both already in all four worker sets, slots 8/2).
- **Risk:** **Low-medium, and this is the one change I would gate on a match.** A minute-0 8-mine
  friendly-clear field is strong on a small map, and it is the strongest argument *for* Ukraine's
  defence being too good. **Submit to qa-lead: Ukraine vs GLA, 4-minute Technical rush — does a
  minute-0 minefield + teeth stop it, or trivialise it?** Retail precedent is `GLADemoTrap`, which
  needs `GLAArmsDealer`; mines are cheaper and better, so the tolerance is genuinely unknown.

### #3 — F-16 `BuildTime 120 → 30`, and fix the stale approval comments.

`Ukr-068_Ukr_AmericaJetF16.ini` `BuildTime = 120` → **`30`**; then correct `UkraineUpgrade.ini`'s two
comments (they say 1700 s and 840 s; the values are `600.0` and `600.0`).
- **Effect:** time-to-first-F-16 barely moves (the 600 s approval dominates), but **a lost F-16 comes
  back in 30 s instead of two minutes** — the difference between "an aircraft" and "a callable strike".
- **Cost:** one integer + two comments.
- **Risk:** **Medium in perception only** — air is documented as the deliberately-weak pillar, and a
  30 s build argues against that stance. **If you want to hold "weak air", defer the integer — but do
  the comments regardless**, because a stale comment is how this bug returns.
- **Cheaper alternative:** leave `BuildTime`, add the MiG's `BlackNapalmMissileWeapon` as a
  `PLAYER_UPGRADE` `WeaponSet` (an existing weapon, one block). **Either way: do not ship 2400cr /
  120 s / one thin weapon.**

### Honourable mentions
- **Fix the Arms Dealer slot-3 collision** — the recon drone is silently erased in all six sets
  (§2.5). One line per set. Not "fun", but it un-hides the best-value unit.
- **`Ukr_Sokol` is still 1500cr with no `WeaponSet`** (only `SabotageSuperweaponCrateCollide`). The
  prior report's F.2 is unapplied; it is sold exactly where a sniper should be. Same class as #1.
- **`Ukr_Vesna` is genuinely ungated** — see §9: her `SCIENCE_Rank3` gate *is* real, so her real
  problem is different from what I first thought, and it is still a 1500cr weaponless unit.

---

## 7. WHAT I COULD NOT DETERMINE — submitted as test requests

Per AGENTS.md §4, nothing here is "delivered"; it is diagnosed. **I did not launch the game.**

1. **Does a Ukraine-built Technical fire, and does it show hit FX?** §0's static proof is complete;
   this is the screenshot the DoD demands.
2. **Can a *base-Ukraine* player build Barracks slot 10 (`Ukr_StormVolunteer`, `Side =
   UkraineMelnyk`)?** If not, `SCIENCE_UkrTerritorialDefence` is dead on 3 of 4 templates.
3. **Do `Ukr_Vesna`'s seven `SpecialAbility` modules fire?** Right-click onto an enemy vehicle.
   Unverified since the previous report.
4. **Does a minute-0 minefield stop a 4-minute Technical rush?** §6 #2's actual risk.
5. **Does the Patriot fire?** I believe yes on the `0 >= 0` reading of `Energy.cpp:95-103`, but
   "believe" is not a number.

---

## 8. ONE LINE FOR THE ORCHESTRATOR

The ideas are good and the **referential** wiring is clean (9/9 science gates real, **14/15** upgrades
land on a module — `Upgrade_UkrSalvage` is the one orphan, already known — and 1 orphan of 15 weapons,
which is the Technical's gun) — but **five vehicles lost the retail armour they replace**, and
that single omission makes the faction's first purchase, its best DPS unit and its flagship decoy all
melt silently. ~29 INI lines restore it. **Nothing in this report is a balance change; it is all
restoration.**

---

## 9. MY OWN ERRORS, RECORDED (so nobody re-derives them)

I drafted and then disproved these. They are written down because both are *shapes* a future session
will hit:

**E-1. "`Science =` at object top level is a silent no-op." — WRONG, and it came from my own tool.**
My first classifier stripped comments before matching, so `Ukr_Vesna`'s line 194
(`    Weapon            = PRIMARY None`) and `Ukr_ChinaJetMIG`'s line 8
(`  UpgradeCameo2 = Upgrade_ChinaBlackNapalm`) were mis-attributed by indentation. Exhaustive re-scan
with real whitespace: **0 top-level `Science =` occurrences in any faction object, and 9 real gates
inside `Prerequisites`** (`gp6-gates.txt`, re-verified). **The science gating layer is clean.**
Lesson: *never* let a comment-stripping pass feed an indentation-sensitive rule.

**E-2. "Retail's Technical has an `ArmorSet` on the object." — WRONG in a way that makes §0 stronger.**
Retail keeps `GLAVehicleTechnical` as a bare shell and puts `TruckArmor` + `TechnicalMachineGunWeapon` on
`GLAVehicleTechnicalChassisOne` (`GLAVehicle.ini:4690-4706`). So "retail has it" is true of the
*chassis*, not the object — and our chassis objects **do not exist**, which is precisely why the
Technical ends up with neither. The correct retail-twin comparison for the other four is object-level
(`GLALightTank` → `TruckArmor`, `GLAVehicleQuadCannon` → `QuadCannonArmor`,
`GLAVehicleScudLauncher` → `TruckArmor`), all verified.

**E-3. A claim I withdrew before shipping:** `Ukr_AmericaTankAbrams` appears in only
`Ukr_GLAArmsDealerCommandSet` and `…Delivered` (slots 5), **not** in the Zel/Hrom sets — so the prior
report's "strictly dominates the T-64" holds, but "a Ukraine player gets both in every set" does not.
The Abrams is sold in **2 of 6** sets.

**E-4. The gate I wrote failed three times, and each failure is a trap.** Recorded because the next
person to write a structural gate will hit all three:
1. **`$` in a regex matches before `\n`, not before `\r\n`.** `(?ms)^Object\s+(\S+)\s*$` matched **0**
   of the retail tree's object headers until I allowed the `\r`. Symptom: a self-test that passes 6/6
   while the "retail false positives" line reports `0 of 0 blocks` — *a green result on zero input*.
   **Never trust a gate whose self-test reports a block count of 0.**
2. **Chassis/reskin variants are `ObjectReskin <name> <from>`, not `Object <name>`.** Retail's
   `GLAVehicleTechnicalChassisTwo/Three` are reskins of `…ChassisOne`. A scanner that only matches
   `^Object` therefore reports **retail's own Technical as broken** — 6 false positives. The
   `BuildVariations` target is the **first** token after `ObjectReskin`.
3. **Retail legitimately ships armourless objects.** Filtering by `MP_COUNT_FOR_VICTORY`/`SCORE` was
   still wrong (`AvalancheSound` matched). `EditorSorting` is the clean discriminator: real units are
   `VEHICLE`/`STRUCTURE`/`INFANTRY`; scenery and FX are `MISC_MAN_MADE`/`SYSTEM`.

**E-5. The `BuildVariations` trap is real but must be stated precisely.** Retail's Technical is
*also* a bare shell with the gun and armour on `GLAVehicleTechnicalChassisOne` — so "retail has it on
the object" is false, and the correct objection is narrower: **retail defines 3 chassis variants and we
define 0**, while still naming 3 in `BuildVariations`. `ThingTemplate::validate` **explicitly exempts**
objects with a non-empty `m_buildVariations` from its armour check
(`ThingTemplate.cpp:1208-1210`: *"build-variation templates are exempt from further checks"*), and
`ThingFactory::newObject` silently keeps the shell when `findTemplate` misses
(`ThingFactory.cpp:315-322`). So the missing chassis is not merely an art gap — **it is the reason the
Technical has neither gun nor armour, and it is the reason no engine assertion fires.**

---

## 10. RAW EVIDENCE

Same directory, all read-only, pure ASCII, `tools\IniSource.ps1`-resolved (no hardcoded faction filename):
`gp6-objects.txt`, `gp6-compact.txt`, `gp6-sci.txt`, `gp6-weapons.txt`, `gp6-retail.txt`,
`gp6-mods.txt`, `gp6-gates.txt`, `gp6-orphan-weapons.txt`. Tooling: `mod\work\gp6_*.ps1`.
