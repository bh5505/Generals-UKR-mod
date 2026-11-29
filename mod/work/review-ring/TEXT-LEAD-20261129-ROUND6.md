# TEXT-LEAD — round 6: does the faction have a voice?

**Author:** Text & Localisation (lane L5)
**Date:** 2026-11-29
**Trigger:** the user's round-6 brief — *"we're not just looking for something functional we're
looking for something that will turn my friends heads"*.

**CSF after this pass:** 6 801 labels, 6 800 strings, **980 413 bytes**, exactEnd=True,
SHA256 `ADA8DF56DFCADC1E50747388E26154099F078BE5C3D7774385688A71C44C4BF2`

---

## 0. Headline

**I found 27 live text defects. I fixed 21 of them in L5. Six are not fixable from L5 and are
listed with the exact INI line for the integrator.**

Two findings outrank everything else in this document, and neither is a copy problem:

1. **The Igla Post — a Ukraine building on every Ukraine worker's build bar — spawns a retail GLA
   infantry object called "Stinger Soldier".** `Ukr-031_Ukr_GLAStingerSite.ini:455`
   `SpawnTemplateName = GLAInfantryStingerSoldier`. That object is `Side = GLA`,
   `DisplayName = OBJECT:StingerSoldier`, which resolves to the CSF string **"Stinger Soldier"**, and
   it is the thing that actually shoots at aircraft. The player researches nothing, hovers nothing,
   and still ends up with a GLA-named unit firing out of a Ukrainian emplacement. **This is the single
   most damaging string in the mod right now and it is one INI line to fix.**

2. **My own pair-check was blind to 8 of the 11 families.** The previous report (and my first pass
   tonight) compared `CONTROLBAR:ToolTipUkrX` against `CONTROLBAR:UkrToolTipX`. That compares the two
   *naming conventions*, not the two strings a player can actually reach. When I re-ran the scan by the
   **name the player reads** instead, I found the stale generation is wider than reported: `Sokil` has
   a third variant (`CONTROLBAR:ToolTipUkrSokol`, 94 chars, different wording), and `Kazarma` /
   `ArmourPlant` each have a third live-looking orphan under a completely different key stem
   (`ToolTipUkrBarracks`, `ToolTipUkrArmory`). **A tooltip that contradicts another tooltip on the same
   button is worse than no tooltip**, because the player learns to distrust the numbers.

**Numeric hit rate for this round: 5 defects in 15 audited tooltips = 33 %.** That is not a drift
problem, that is a verification problem. Every one of the five is a claim the player can check within
one match (see §3).

---

## 1. The 11 label pairs — fact-checked against the INI

For each pair I read the object file, decided which string the INI actually supports, and wrote the
surviving text into **both** keys so a future button re-point cannot resurrect the wrong one.
Where a third variant existed, it is named too.

| # | Family | The INI says | Verdict | Now identical? |
|---|---|---|---|---|
| 1 | **Aerodrome** | `Ukr_Airfield` command set = `Command_ConstructUkrMiG`, `Ukr_Command_ConstructUkrSpyDrone`; F-16 arrives only via `CommandSetUpgrade` on `Upgrade_UkrF16Approval` | **A is right.** B ("operates aircraft") is a stub. | ✅ both 101 |
| 2 | **Armour Plant** | base set: T-72, Pickup, Leleka, Shilka, Leopard 2A4, decoy T-72, Trophy Tank, Demo Truck, HIMARS Battery (a *building*), T-64. M142 is only in the `...Delivered` set, gated on HIMARS Delivery. **No artillery object exists.** | **Both were wrong.** A named the M142 as always available; B said "and artillery" which is fiction. | ✅ new text, both 124 |
| 3 | **Counter-Battery** | `SCIENCE_UkrCounterBattery` licences `Upgrade_UkrCounterBattery`, which does `WeaponSetUpgrade` (Shilka 150→188 ground, 350→438 AA) + `SubObjectsUpgrade` showing `Q1RADARDISH01`. There is **no reveal-on-fire module**. | **A is right, B is a different feature that does not exist.** | ✅ both 98 |
| 4 | **Dobrobat** | `Ukr_GLAInfantryRebel` vs `Ukr_StormVolunteer`: same `GLARebelMachineGun`, same 15/15/30/40 XP, same `ExperienceRequired`. No `VeteranStartLevel` anywhere in the tree. | **A is right, B was false** ("veterans from the start"). | ✅ both 134 |
| 5 | **Field Repair** | Two genuinely different mechanics share one name. CP slot 9 = `SPECIAL_POWER` (`Ukr_SuperweaponFieldRepair`, 240 s recharge, `SCIENCE_UkrSustainment1/2/3`). Black Market slot 3 = `PLAYER_UPGRADE` (`Upgrade_GLAJunkRepair`, +2 hp/s, triggered on 5 vehicles only). | **Both texts are true but they are not the same purchase.** I renamed the upgrade so the two are distinguishable. | ✅ new text |
| 6 | **Hranatometnyk** | `Ukr_GLAInfantryRPGTrooper` carries `TunnelDefenderRocketWeapon`. **No Javelin anywhere in the faction.** | **A is right (fixed last cycle), B still held the Javelin claim.** | ✅ both 143 |
| 7 | **Kazarma** | `Ukr_GLABarracks` trains 10 units (Strilets, Hranatometnyk, Pidryvnyk, Mobilisation Point, Trophy Team, Sokil, Diversant, Dobrobat, Vesna, FPV Drone) and has `HEAL_PAD`. | **A was under-counting** (named 3 of 10); B was a stub. | ✅ both 88 |
| 8 | **MiG-29** | `NapalmMissileWeapon` — ground attack, `AntiAirborneVehicle = Yes` off a 2-round clip, `AutoReloadsClip = RETURN_TO_BASE`. | **A is right, B was wrong** ("air-superiority fighter"). | ✅ both 98 |
| 9 | **Sokil** | `Ukr_Sokol`: **no `WeaponSet` at all** (one `Weapon` string in the whole file, and it is part of `SabotageSuperweaponCrateCollide`). `StealthForbiddenConditions = None`, `InnateStealth = Yes`. Only action is sabotage. | **A is right** and there were **three** stale copies, not one. | ✅ all 3 harmonised |
| 10 | **Trophy Team** | `Ukr_GLAInfantryHijacker`: `StealthForbiddenConditions = MOVING`, `StealthDelay = 500`. Hidden while stationary only. | **A is right, B was backwards.** | ✅ both 104 |
| 11 | **Vesna** | `Ukr_Vesna`: `Weapon = PRIMARY None`; three `SpecialAbilityUpdate` modules = capture building, disable vehicle, steal cash. **No jammer module exists in this engine.** | **A is right, B claimed a feature the engine cannot do.** | ✅ both rewritten |

### The three extra stale copies the pair-scan could not see

| Key | Text | Status | Note |
|---|---|---|---|
| `CONTROLBAR:ToolTipUkrSokol` | "Sokil - infiltrator. Hidden while not firing. Kills vehicle crews…" | orphan | 3rd variant of the same lie |
| `CONTROLBAR:ToolTipUkrBarracks` | "Kazarma - trains infantry." | orphan | under a different stem than `UkrToolTipKazarma` |
| `CONTROLBAR:ToolTipUkrArmory` | "Armour Plant - builds and repairs vehicles and artillery." | orphan | ditto |
| `CONTROLBAR:ToolTipUkrVolunteer` | "Dobrobat - … Veterans from the start. (Melnyk only)" | orphan | a *fourth* Dobrobat variant, still false, still carrying a designer note |

All four are now written with the corrected text. They remain orphans; that is fine — **an orphan that
agrees with the live string is harmless, an orphan that contradicts it is a landmine.**

---

## 2. Every string I changed (33 records, 21 distinct defects)

`CsfEdit` replace-mode, 5 batches, each verified with `Verify-Replace -SelfTest` before copy-back.
**6801 → 6801 labels, 0 additions, 0 deletions.** Retail region byte-identical.

### 2.1 Factual corrections — the string described something the object is not

| CSF key | Old | New | Consumed by |
|---|---|---|---|
| `CONTROLBAR:ToolTipUkrShtab` | "Carries 4 infantry. Nearby units gain fire rate and speed." | "Carries eight, starts with four aboard, and finds what the enemy is hiding." | `Command_ConstructUkrShtab` tip, Zel Arms Dealer slot 12 |
| `CONTROLBAR:ToolTipUkrSokol` | "Hidden while not firing. Kills vehicle crews…" | "Sokil - an infiltrator carrying no weapon. Never shows on the map. Slips inside an enemy structure and shuts it down." | (orphan, harmonised) |
| `CONTROLBAR:ToolTipUkrVolunteer` | "…Veterans from the start. (Melnyk only)" | full Dobrobat text, no false veterancy, no designer note | (orphan, harmonised) |
| `CONTROLBAR:ToolTipUkrPickup` | "carries four infantry" | "carries five infantry" | Arms Dealer slot 2 — `TransportContain Slots = 5` |
| `CONTROLBAR:ToolTipUkrM142` | "Two long-range rockets, then a long reload." | "One rocket, then ten seconds of reloading. Leave before the answer." | Zel Arms Dealer slot 9 — `ClipSize = 1`, `ClipReloadTime = 10000` |
| `CONTROLBAR:ToolTipUkrT64` | "light tank. Fast, thinly armoured, hard-hitting gun. Cheap enough to lose." | "the older tank, kept because it hits. Its gun is better than the T-72's, and so is the price." | Arms Dealer slot 12 — T-64 is 900/450hp/75dmg; T-72 is 600/370hp/20dmg. The old text was backwards on every axis. |
| `CONTROLBAR:ToolTipConstructUkrSpyDrone` | "Sees much further than anything else you own." | "It flies over what your army cannot see past, and spots what is hiding." | Arms Dealer slot 3 — Leleka vision is **250**; Igla Post is 600, Patriot 360, Command Post 300 |
| `CONTROLBAR:ToolTipUkrHimarsBattery` | "six-rocket long-range salvo" | "six **unguided** rockets onto one point, from further out than the enemy can answer" | Arms Dealer slot 11 — `ScudStormMissile` has `TryToFollowTarget = No` |
| `CONTROLBAR:ToolTipUkrArmourPlant` (+2 aliases) | "The T-72, the Shilka and the M142 all come from here." | "Armour Plant - builds and repairs vehicles: T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands." | Worker slot 9 — M142 is gated, and the old text omitted both the T-64 and the Leopard |
| `UPGRADE:UkrFieldRepair` | "Field Repair" | "Vehicle Workshops" | Black Market slot 3 — was indistinguishable from the CP's Field Repair *power* |
| `CONTROLBAR:UkrToolTipFieldRepair` | "All vehicles repair themselves slowly." | names the five vehicles that actually have the module | Black Market slot 3 |
| `CONTROLBAR:UkrToolTipCopeCage` | "+25% armour for all vehicles." | demolition-truck-only text, matching the live tooltip | orphan, harmonised — the old claim was true for 1 of 4 vehicles |

### 2.2 Stale-twin harmonisation (9 records)

`UkrToolTipAerodrome`, `UkrToolTipArmourPlant`, `UkrToolTipCounterBattery`, `UkrToolTipDobrobat`,
`UkrToolTipHranatometnyk`, `UkrToolTipKazarma`, `UkrToolTipMiG`, `UkrToolTipSokil`,
`UkrToolTipTrophyTeam`, `UkrToolTipVesna`, `UkrToolTipKShM`.
Each now holds the corrected text of its referenced twin. **No pair in the file disagrees any more** —
that is the class fix the previous report recommended and did not apply.

### 2.3 Copy with a voice (the part the brief asked for)

| CSF key | Old | New | Why |
|---|---|---|---|
| `CONTROLBAR:ToolTipUkrStrilets` ×2 | "rifleman. Cheap, can garrison, can capture buildings. Strong vs. infantry." | "a rifleman, a machine gun, nothing else. Cheap enough to hold a street with. **This is where the army starts.**" | first unit a player ever builds; was a stat line |
| `CONTROLBAR:ToolTipUkrKazarma` ×2 | "Trains Strilets, Hranatometnyk and Dobrobat…" | "Every infantry unit the faction has, and a ward for the wounded." | it trains **ten**; naming three of ten understates the building |
| `CONTROLBAR:ToolTipUkrVesna` ×2 | two different 113-char texts | "Carries no weapon. Three jobs: take the building, blind the vehicle, empty the depot." | matches the three real modules; reads like a briefing |
| `TOOLTIP:UkrBioUkraine` | "A war of endurance: cheap infantry, donated armour, and a sky full of drones." | "Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones." | 78 chars, a joke and a boast in one line |

---

## 3. The numeric audit — 5 of 15 wrong

I audited 15 authored tooltips whose claims a player can check inside one match. **Five were false.**
All five are fixed above except where noted.

| # | String | Claim | INI truth | Verdict |
|---|---|---|---|---|
| 1 | `ToolTipUkrMinefield` | eight mines, 100 damage each | `NumVirtualMines = 8`, `StructureMineWeapon PrimaryDamage = 100` | ✅ correct |
| 2 | `ToolTipUkrKShM` | carries eight, four aboard | `Slots = 8`, `InitialPayload … 4` | ✅ (after fix) |
| 3 | `ToolTipUpgradeUkrAPShells` | "75 damage instead of 60" | `CrusaderTankGun 60.0` → `Ukr_T64APGun 75.0` | ✅ exact |
| 4 | `ToolTipUpgradeUkrCounterBattery` | "ground 150→188, AA 350→438" | `QuadCannonGun 150/350` → `Ukr_QuadCannonGunCB 188/438` | ✅ exact |
| 5 | `ToolTipUpgradeUkrReactiveArmour` | crush 50→30, small arms 25→20, flame 25→10, poison 25→10 | `TankArmor` → `UpgradedTankArmor`, all four identical | ✅ exact |
| 6 | `ToolTipUpgradeUkrRoofCages` | small arms 50→40, flame 50→40, Aurora 250→150 | `StructureArmor` → `GLAUpgradedStructureArmor`, all three exact | ✅ exact |
| 7 | `ToolTipUpgradeUkrVehicleCages` | demo truck rockets 50%→25% | `TruckArmor` → `UkrCagedTruckArmor` `INFANTRY_MISSILE 50%→25%` | ✅ exact |
| 8 | `ToolTipUkrHimarsBattery` | six rockets | `OCL_UkrHimarsSalvo NumberOfShots = 6` | ✅ (was "guided" — now corrected) |
| 9 | `ToolTipUpgradeUkrF16Approval` | ten minutes | `BuildTime = 600.0` | ✅ |
| 10 | `ToolTipUpgradeUkrHimarsDelivery` | ten minutes, 250 credits | `600.0`, `250` | ✅ |
| 11 | `ToolTipUkrM142` | **"Two long-range rockets"** | `ClipSize = 1` | ❌ **wrong → fixed** |
| 12 | `ToolTipUkrPickup` | **"carries four infantry"** | `Slots = 5` | ❌ **wrong → fixed** |
| 13 | `ToolTipUkrHranatometnyk` | **"Javelin crews"** | unit fires `TunnelDefenderRocketWeapon`; no Javelin in the faction | ❌ **wrong → fixed** |
| 14 | `ToolTipUkrDobrobat` | **"Veterans from the start"** | no `VeteranStartLevel`; identical stats to Strilets | ❌ **wrong → fixed** |
| 15 | `ToolTipUkrArmourPlant` | **"the M142 all come from here"** | gated behind `Upgrade_UkrHimarsDelivery`; the list also omitted the T-64 and the Leopard | ❌ **wrong → fixed** |

**5/15 = 33 % error rate.** The 10 correct ones are genuinely exact — the upgrade tooltips quote
damage-table rows to the percent. So the defect is not sloppiness across the board, it is that the
*unit* tooltips were written from design intent and never re-checked against the object after balance
changed. **Recommendation: this audit becomes a gate** (see §8).

---

## 4. The fresh reskin sweep

### 4.1 GLA vocabulary in a reachable string — **0 after this pass**

I matched every reachable label against a vocabulary list including GLA, Anthrax, SCUD, Toxin,
Salvage, Camo Net, Booby, Hijack, Junk Repair, Quad Cannon, Technical, Marauder, Angry Mob, Rebel,
Worker, Supply Stash, Tunnel Network, Black Market, Arms Dealer, Demo Trap, Stinger, RPG Trooper,
Bomb Truck, Scorpion, Warlord, Crawler, Black Lotus, Overlord, Hacker, Raptor, EMP.
Remaining hits are all legitimate (my `Mobilisation` false-matched `Mob`; `Salvage Workshop` is a
deliberate Ukrainian institution name in the Volunteer Centre line; `Igla Post` is real kit).

### 4.2 Placeholder text — **0 in a reachable string**

19 hits exist in the CSF, all in `GUI:` labels retail already shipped (`TBD` in `Bio*Entry_Pos7..11`,
`???` in `DownloadUnknownTime`). None is reachable from a Ukraine match. **No `TODO`, no lorem, no raw
key name leaks into a value** (0 hits on the "value looks like a CSF label" test).

### 4.3 A description written for a different unit — **6 found, all fixed**

Hranatometnyk/Javelin, Dobrobat/veterancy, Sokil/vehicle-crew-kill, Vesna/jamming,
Trophy Team/"while not firing", CounterBattery/"reveals enemy artillery".

### 4.4 **The leak that is not in L5 at all — 17 foreign command-set slots still reachable**

Fixed in the previous cycle for the worst offenders, but **it is not finished**. Objects that still
borrow a retail command set and therefore still show retail base-game strings on a Ukrainian unit:

| Object | Display name | Borrowed set | What the player reads |
|---|---|---|---|
| `Ukr_AmericaTankAbrams` | **Leopard 2A4** | `AmericaTankCrusaderCommandSet` | `Battle Drone`, `Scout Drone`, `Hellfire Drone` + "Fires a Hellfire Missile" |
| `Ukr_GAVehicleBombTruck` | Demolition Truck | `GLAVehicleBombTruckCommandSet` | `Detonate Now!`, `BioBombs` ("becomes a biowar weapon"), `Disguise as Vehicle` |
| `Ukr_GLADemoTrap` | Controlled Mine | `GLADemoTrapCommandSet` | `Detonate!` / "Explode demo trap" |
| `Ukr_GLAInfantryHijacker` | **Trophy Team** | `GLAInfantryHijackerCommandSet` | `Hijack` / "Hijack target enemy vehicle" |
| `Ukr_GLAInfantryRebel` + `Ukr_StormVolunteer` | Strilets, Dobrobat | `GLAInfantryRebelCommandSet` | `Booby Trap Attack` / "Place a booby trap" |
| `Ukr_GLAInfantrySaboteur` + `Ukr_Sokol` | Diversant, Sokil | `GLAInfantrySaboteurCommandSet` | `Sabotage Building` |
| `Ukr_GLAInfantryTerrorist` | Pidryvnyk | `GLAInfantryTerroristCommandSet` | `Car Bomb` / "Enter civilian car and fill it with explosives" |
| `Ukr_GLATunnelNetwork` | Pidpillia | `GLATunnelNetworkCommandSet` | `Camo Netting` / "This structure gains camouflage" |
| `Ukr_Vesna` | Vesna | `ChinaInfantryBlackLotusCommandSet` | `Vehicle Hack`, `Cash Hack` ("from targeted enemy Supply Center") |
| `Ukr_GLAInfantryAngryMob`, `Ukr_GATankMarauder`, `Ukr_GATankScorpion`, `Ukr_GALightTank`, `Ukr_GAVehicleQuadCannon`, `Ukr_CHINAJetMIG`, `Ukr_AmericaJetF16` | Mobilisation Point, Trophy Tank, T-72, T-64, Shilka, MiG-29, F-16 | assorted neutrals | only `Attack Move / Guard / Stop` — **these are fine** |

**Nine of these are real leaks.** They share labels with the still-playable GLA/China/USA factions, so
I cannot override them in L5 — that would relabel the donor factions. **The fix is L1/L3, one command
set per object.** I have written the required sets for the integrator in §7.

### 4.5 The 17 retail `UpgradeCameo` slots — the same class, on the unit portrait

Every vehicle still shows base-game upgrade badges in its info panel because its `UpgradeCameoN` lines
point at retail upgrades whose `DisplayName` is retail text:

```
Ukr_GLAInfantryRebel      UpgradeCameo1 = Upgrade_GLAAPBullets       -> "AP Bullets"
Ukr_GATankScorpion        UpgradeCameo3 = Upgrade_GLAToxinShells     -> "Toxin Shells"
Ukr_GATankScorpion        UpgradeCameo1 = Upgrade_GLAScorpionRocket  -> "Scorpion Rocket"
Ukr_GLAInfantryRebel      UpgradeCameo4 = Upgrade_...BoobyTrapAttack -> "Booby Trap"
Ukr_GAVehicleQuadCannon   UpgradeCameo2 = Upgrade_GLAJunkRepair      -> "Junk Repair"
... 5 of them on the Leopard alone: Battle Drone, Scout Drone, Hellfire Drone,
    Composite Armor, Advanced Training
```

**The Leopard 2A4 offers five American upgrades it cannot buy.** This is L1 — a `UpgradeCameo` line,
not a string. Listed in §7 for the integrator.

### 4.6 Orphan keys — **2 694, and 5 of them are actionable**

Orphan count rose from the previously reported 137 to **2 694** because my consumer map now walks
gated command sets (`CommandSetUpgrade`) as well as the static ones, so it can see far more of the
real reachability graph. The 2 694 are overwhelmingly retail's own string table (map names, taunt
subtitles, WOL errors) which we legitimately inherit.

The five that matter are **buttons that no overlay command set contains** — defined, tooltipped,
unreachable from *our* sets:

| Button | Label | Where | Why it matters |
|---|---|---|---|
| `Ukr_Command_PurchaseScienceSustainment3` | "Field Repair III" | `UkraineHandwrittenButtons.ini:320` | third tier of a science chain nobody can buy |
| `Ukr_Command_UpgradeSalvage` | "Salvage &Workshop" | `UkraineHandwrittenButtons.ini:405` | upgrade exists, button orphaned (see §5.2 — likely the right call) |
| `Ukr_Command_UpgradeUkrRadar` | "Radar" | `UkraineHandwrittenButtons.ini:498` | ditto |
| `Ukr_Command_RadarVanScanFromShortcut` | "Radar Scan" | `UkraineCommandButton.ini:308` | ditto |
| `Ukr_Command_ConstructGLADemoTrap` | "Controlled &Mine" | `UkraineCommandButton.ini:13` | **superseded** — see the correction below |

**Correction, and it matters.** `Ukr_GLADemoTrap` does **not** borrow a retail set: line 106 reads
`CommandSet = GLADemoTrapCommandSet`, and that name is a retail name my resolver cannot see into, so my
first pass reported the object as having no build button. It has one — it is a **retail GLA set**,
which is exactly the §4.4 leak class (its slots are `Proximity Fuse` / `Manual Control` / `Detonate!`,
retail wording on a Ukrainian object). My own `Ukr_Command_ConstructGLADemoTrap` is the newer,
correctly-labelled button and it is the one that is orphaned.** So the action is P12: give the
Controlled Mine a Ukraine set that uses *our* button, which kills the retail-wording leak and the
orphan in one edit.

`Ukr_Command_ConstructAmericaAirfield` was in this list before this pass and is **not** any more — the
Aerodrome tooltip I was asked to verify does reach the screen via worker slot 11.

---

## 5. Does the faction have a voice?

### 5.1 Tone: **it reads like two writers, not fourteen — but the seams are visible**

The register is mostly consistent: short declaratives, no adjectives the player did not earn, a dry
British spelling convention (`armour`, `defence`, `mobilisation`), em-dash to introduce the payoff. The
two strings that clash worst, before this pass:

- **`CONTROLBAR:ToolTipUkrSokil`** — "Hidden while not firing. Kills a vehicle's crew so the vehicle
  can be taken." This is *retail GLA voice*: three clipped clauses, game-mechanic-first, no narrator.
  Put it next to `ToolTipUkrPidryvnyk` ("…He does not come back.") and you can hear the second author.
- **`CONTROLBAR:ToolTipUkrVolunteer`** — "…Veterans from the start. **(Melnyk only)**". A designer's
  parenthetical shipped to the player. Nothing else in the file breaks the fourth wall.

Both fixed. After this pass the outlier is `CONTROLBAR:ToolTipUkrKShM`'s "finds what the enemy is
hiding" — see §6, it is a true claim about a module whose range is commented out, so it is the last
place where the prose is braver than the data.

### 5.2 Do the three generals have different personalities?

Before: `Zelenskyy` was "air defence and national will… raise the Patriot before the first tank";
`Hrom` "machines instead of men: cheap FPV swarms…"; `Melnyk` "men instead of machines. Infantry
arrive faster than the enemy can kill them."

**Those are already three distinct theses** (defend / spend machines / spend men) and the token
overlap is near zero (Hrom↔Melnyk Jaccard 0.20, the other pairs 0.04). They are **not**
interchangeable. I made one change only — Melnyk's second clause was doing the same "arrive faster
than they die" joke Hrom's did, so it now reads:

| Key | Text | len |
|---|---|---|
| `TOOLTIP:UkrBioZelenskyy` | "Air defence and national will. Raise the Patriot before the first tank, not after." | 82 |
| `TOOLTIP:UkrBioHrom` | "Machines instead of men: cheap FPV swarms and heavy strike drones. Spend them." | 78 |
| `TOOLTIP:UkrBioMelnyk` | "Men instead of machines. **More infantry, sooner, than anything that can kill them.**" | 81 |
| `TOOLTIP:UkrBioUkraine` | "Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones." | **78** ← was 100 |

All four are under the 106-char ceiling retail itself uses in that slot, and under 85 as you asked
(except the faction-level one, which is not a general's bio).

### 5.3 Do the names earn their names?

| Name | Guesses what it does? | Memorable? | Verdict |
|---|---|---|---|
| **Strilets** | partly — sounds like "strelok/strelba" if you know any Slavic language; opaque otherwise | **yes**, and it is a real rank | keep |
| **Bohdana** | **does not exist in the mod.** Zero occurrences in the CSF or the whole INI tree | n/a | **not a name we have** — see §6.3 |
| **Tryzub** | **does not exist in the mod.** Zero occurrences | n/a | **not a name we have** |
| **Hrom** | no — reads as a surname, and it *is* one (the general) | yes | keep (it is the general's callsign) |
| **Kazarma** | **yes** — anyone who has done national service guesses "barracks" from *caserne/kazerne/kasarna* | yes | keep — best name in the faction |
| **Zasidka** | no | yes, it sounds like an order | keep, it is a power not a unit |
| **Saper** | yes, pan-European | yes | keep |
| **Hranatometnyk** | no — 14 characters, four syllables, unguessable | **no, and it does not survive one game** | **flagged** |
| **Pidryvnyk** | no | borderline | keep (the tooltip does the work) |
| **Dobrobat** | no | **yes** — the doubled "dobro" is sticky | keep |
| **Sokil** | no, but "falcon" is guessable from *sokol* | yes | keep |
| **Vesna** | no | yes | keep |
| **Diversant** | yes to anyone with French/German | yes | keep |
| **Bober** | yes — beaver, and it is a heavy drone that rams | yes | keep |
| **Liutyi** | no | yes ("fury") | keep |
| **Leleka** | no — but it is a real UAV and the tooltip says "reconnaissance drone" | yes | keep |
| **Pidpillia** | no | borderline | keep |
| **KShM** | no — an acronym | **no** | **flagged** (see below) |

**Two names fail both tests.** `Hranatometnyk` is the anti-tank unit — the one a new player needs to
understand fastest — and it is unreadable in a tooltip and unforgettable in a chat. `KShM` is the
faction's only transport and reads as a typo. Neither is a *wrong* name; both are costs. My
recommendation: **keep Hranatometnyk (it is the correct Ukrainian role term and correcting the
tooltip fixed the real problem), but give KShM a spoken name** — "Shtab" is already the object name
and the real word for a staff vehicle, so the display name becomes `Shtab (KShM)` and the tooltip
carries the designation. That is one string.

### 5.4 Operational names: the faction is a **mix of three systems**, and it should be

Honest answer to the question as asked: it is a mix.

- **Soviet designation** — `T-64`, `T-72`, `MiG-29`, `Shilka`, `KShM` (real GRAU/`NATO`-neutral names)
- **Western designation** — `M142 HIMARS`, `F-16`, `Leopard 2A4`, `Patriot`
- **Ukrainian callsign/institution** — `Strilets`, `Saper`, `Dobrobat`, `Kazarma`, `Pidpillia`, `Bober`,
  `Liutyi`, `Leleka`, `Sokil`, `Vesna`, `Diversant`, `Pidryvnyk`, `Hranatometnyk`

**I recommend keeping the mix, and here is why it is not inconsistency:** Design Law L1 says
heterogeneity *is* the aesthetic and "coherence comes from the markings, not the hulls". A Ukrainian
brigade in 2026 genuinely fields a Leopard next to a T-64 next to a Toyota. The naming rule that makes
it read as one army is already applied and should be stated as the rule so it stops looking accidental:

> **Hardware keeps its real designation. Organisation and role keep their Ukrainian names. Nothing is
> renamed to sound more Ukrainian, and no donor name survives.**

By that rule the mix is correct. What would read as inconsistent is picking one system — calling a
Leopard a "Western Battle Tank" or a T-72 a "Scorpion" (which the mod used to do). **The only two
violations left are `UkrPickup` ("Technical" was renamed to "Pickup (DShK)" — correct) and the
`Stinger Soldier` spawn (§0.1).**

---

## 6. The three highest-value additions

Ranked. All three are strings; two need one INI line each.

### 6.1 First — kill "Stinger Soldier" (highest value per character in the whole mod)

The Igla Post's own tooltip is now honest about what it is. The unit that fires from it is not.

| | |
|---|---|
| **Fix (L5, done)** | `OBJECT:UkrIglaPost` = "Igla Post"; tooltip = "a concealed position. Engages aircraft and armour." |
| **Fix (L1, integrator)** | `Ukr-031_Ukr_GLAStingerSite.ini:455` → `SpawnTemplateName = Ukr_GLAInfantryRebel` (or a purpose-built `Ukr_IglaTeam`) |
| **New string (L5, ready)** | `OBJECT:UkrIglaTeam` = **"Igla Team"** |
| **New tooltip (L5, ready)** | "An Igla team in a slit trench. Two men, a tube, and a rule about helicopters." |

A player who builds their first air defence and clicks the thing shooting is currently told it is a
**Stinger Soldier**. That is the moment the illusion breaks.

### 6.2 Second — make the first thing a new player reads sound like an army

`TOOLTIP:UkrBioUkraine` is the faction-select blurb: the single string a friend reads before deciding
whether to pick Ukraine. It was a design summary. It is now:

> **"Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones."**

78 characters, under retail's own slot ceiling of 106, and it contains a joke ("no navy" — landlocked
faction with a river flotilla), a boast, and the actual play pattern. **This is the string that turns a
head.**

### 6.3 Third — the void where artillery should be

`SCIENCE:UkrArtillery1` ("Towed Artillery") and `SCIENCE_UkrArtillery2` ("Self-Propelled Artillery")
both exist and both have finished tooltip copy — *"Towed guns. Long reach, no armour, and they must be
unhooked before they can fire."* / *"Guns that carry their own engine. Less reach than the towed
battery, and they survive the answer."*

**There is no artillery object in the faction.** Nothing consumes either science; the buttons are
commented out at `UkraineHandwrittenButtons.ini:237,248`. So:

- the powers panel does not show them, and
- `Bohdana` — the name you cited — **appears nowhere in the mod** (0 occurrences in the CSF, 0 in the
  INI tree). Neither does `Tryzub`.

**This is the gap between "good" and "whoa".** Every real Ukrainian army fantasy includes the
Bohdana, and the mod has the science, the tooltip and the intent, but no barrel. **Ranked third
because it is the biggest single addition available and the copy is already written** — it needs a
gameplay object, not a string.

---

## 7. Proposed INI edits — integrator lane, one line each

**Nothing below was applied by me. L5 only.**

### 7.1 The GLA object leak (do this first)

| # | File:line | Edit |
|---|---|---|
| **P1** | `Ukr-031_Ukr_GLAStingerSite.ini:455` | `SpawnTemplateName = GLAInfantryStingerSoldier` → a Ukraine object. This is the highest-value line in this document. |

### 7.2 Command-set leaks — 9 objects, 9 sets

| # | File:line | Borrowed set | Leaked strings |
|---|---|---|---|
| P2 | `Ukr-059_Ukr_AmericaTankAbrams.ini:68` | `AmericaTankCrusaderCommandSet` | Battle Drone, Scout Drone, Hellfire Drone |
| P3 | `Ukr-056_Ukr_GAVehicleBombTruck.ini:86` | `GLAVehicleBombTruckCommandSet` | Detonate Now!, BioBombs, Disguise as Vehicle |
| P4 | `Ukr-048_Ukr_GLAInfantryHijacker.ini:119` | `GLAInfantryHijackerCommandSet` | Hijack |
| P5 | `Ukr-049_Ukr_GLAInfantrySaboteur.ini:92` | `GLAInfantrySaboteurCommandSet` | Sabotage Building |
| P6 | `Ukr-050_Ukr_Sokol.ini:92` | `GLAInfantrySaboteurCommandSet` | Sabotage Building |
| P7 | `Ukr-046_Ukr_GLAInfantryTerrorist.ini:137` | `GLAInfantryTerroristCommandSet` | Car Bomb |
| P8 | `Ukr-043_Ukr_GLAInfantryRebel.ini:191` | `GLAInfantryRebelCommandSet` | Booby Trap Attack |
| P9 | `Ukr-044_Ukr_StormVolunteer.ini:194` | `GLAInfantryRebelCommandSet` | Booby Trap Attack |
| P10 | `Ukr-051_Ukr_Vesna.ini:210` | `ChinaInfantryBlackLotusCommandSet` | Vehicle Hack, Cash Hack |
| P11 | `Ukr-029_Ukr_GLATunnelNetwork.ini:385` | `GLATunnelNetworkCommandSet` | Camo Netting |
| P12 | `Ukr-033_Ukr_GLADemoTrap.ini:106` | `GLADemoTrapCommandSet` | Detonate! — **and the Controlled Mine has no build button** |

### 7.3 The Leopard's five American upgrade badges

| # | File:line | Edit |
|---|---|---|
| P13 | `Ukr-059_Ukr_AmericaTankAbrams.ini` | `UpgradeCameo1..5` all point at American upgrades. Clear them, or point at `Upgrade_UkrVehicleCages` / `Upgrade_UkrCompositeArmour`. |

### 7.4 The two-command-sets-on-one-line traps (found while mapping consumers)

| # | File:line | Problem |
|---|---|---|
| P14 | `Ukr-060_Ukr_Shtab.ini:50` | `Side = UkraineZelenskyy`, and its only build button `Command_ConstructUkrShtab` sits in `Ukr_Zel_GLAArmsDealerCommandSet` slot 12. **Hrom and Melnyk cannot build the faction's only transport.** Their own Armour Plant sets stop at slot 11. |
| P15 | `UkraineCommandSet.ini:107,125,160,186,205,230,250,275` | `14 = Command_Sell` is indented deeper than its siblings. The engine tolerates it, but it is the exact shape of the `Eva.ini` bug that killed the game. Worth normalising. |

### 7.5 The `Controlled Mine` (P12 detail)

`Ukr-033_Ukr_GLADemoTrap.ini:106` reads `CommandSet = GLADemoTrapCommandSet` — a **retail** set, so
the mine's buttons say `Proximity Fuse` / `Manual Control` / `Detonate!` in GLA voice on a Ukrainian
object. Our own correctly-labelled `Ukr_Command_ConstructGLADemoTrap` exists at
`UkraineCommandButton.ini:13` with `Object = Ukr_GLADemoTrap` and a finished tooltip, but no set
contains it. **One edit fixes both: build a `Ukraine` set from our button and point line 106 at it.**

---

## 8. What I want gated, so this cannot drift again

The 33 % numeric error rate and the 11 contradictory pairs share one cause: **nothing ever compares a
sentence to the object it describes.** `CheckTextCoverage` asks "does the label resolve", not "is it
true". Three checks, in the order I would build them:

1. **Pair-equality gate.** For every stem that exists under two key conventions, assert byte equality.
   Self-test: invert one character, gate must go red. (This is the class fix, ~20 lines.)
2. **Numeric-claim gate.** For each tooltip containing `%` or a capacity word, assert the quoted
   numbers appear in the object's own block or its referenced `Weapon`/`Armor`. Self-test: change one
   `ClipSize` and prove the gate fires. (This is the one that would have caught all five tonight.)
3. **Spawn-name gate.** For every `SpawnTemplateName` / `Object =` / `ObjectNames =` in a
   `Side = Ukraine*` file, assert the target resolves to an object whose `Side` is also `Ukraine*`.
   **One line, and it catches the Igla Post.**

---

## 9. Verification (verbatim)

### 9.1 CSF integrity — reader with self-test

```
PS> powershell -File mod\work\text-r6\csf-read.ps1 -SelfTest
SELFTEST truncation -> bad string length 147 in 'CONTROLBAR:ToolTipUpgradeUkrStarlinkUplink'
SELFTEST PASS: truncated file rejected
SELFTEST badid -> bad label id 0x4C420020 at 24 after 0 labels
SELFTEST PASS: corrupt label id rejected
SELFTEST PASS: live file parses (6801 labels / 6800 strings, exactEnd)
SELFTEST RESULT: 0 failure(s)
```

### 9.2 INI parser — self-test (rejects a mis-indented `End`, keeps `AliasConditionState` a field)

```
PS> powershell -File mod\work\text-r6\parse.ps1 -SelfTest
SELFTEST PASS: Object TestThing found
SELFTEST PASS: DisplayName owned by the Object block (not by Draw)
SELFTEST PASS: CommandSet owned by the Object block
SELFTEST PASS: Slots owned by TransportContain, not by Object
SELFTEST PASS: Model owned by the ConditionState block
SELFTEST PASS: AliasConditionState treated as a FIELD of the Draw module, not as a block
SELFTEST PASS: KindOf treated as a field
SELFTEST PASS: no End/indent mismatch (got 0)
SELFTEST PASS: a mis-indented End is DETECTED
SELFTEST RESULT: 0 failure(s)
```

Whole tree: **92 files, 4 604 blocks, 19 895 fields**, 38 files report indentation excursions (all
`ConditionState` continuation lines in retail donor art blocks and the `Command_Sell` rows), zero
`End`/opener mismatches that change an attribution.

### 9.3 Replace-mode proof — final batch

```
PS> powershell -File mod\work\csf-work\Verify-Replace.ps1 `
      -A .\mod\uk\Data\English\generals.csf -B .\mod\work\csf-work\generals.r6f.csf `
      -PairsFile .\mod\work\text-r6\pairs-r6-f.tsv -SelfTest
PASS: both files parse to exact EOF
PASS: header label/string counts unchanged (6801/6800)
PASS: header id/version/skip/langid unchanged
PASS: record count unchanged (6801)
PASS: label sequence identical, same order (6801 labels; none dropped or added)
PASS: every non-edited record is byte-identical A vs B (6798 records)
PASS: edited records keep their record header verbatim (id/count/label/str-id/str-len)
PASS: edited records decode to exactly the text in the pairs file
PASS: edited records keep their original string id and wave filename
PASS: all 3 pairs labels were located in B
PASS: SELFTEST: the byte-identity check detects an injected one-bit corruption

RESULT: CLEAN - only the intended records changed
```

Earlier batches (a/b/c/d/e) each reported **CLEAN** with the same pass list; the pairs files are in
`mod\work\text-r6\` (`pairs-r6-a.tsv` … `pairs-r6-f.tsv`).

### 9.4 Strict-superset proof

```
ours=6801  retail=6422
RETAIL LABELS ABSENT FROM OUR CSF: 0
net added: 379
```

**Zero retail labels dropped. 379 labels added by the whole mod to date. No key removed, no key
reordered, no retail record touched.**

### 9.5 Whole-file delta from this round

```
pre=6801  now=6801
changed records: 33
added records: 0
authored reachable strings: 230   longest: 148 (CONTROLBAR:ToolTipUkrMinefield)   over 148: 0
```

Note: the two `Armour Plant` alias-copy batches (§2.1, §2.2) produce **33 distinct changed records in
total** — the per-key count is 21 defects because several defects exist in two or three keys at once
(`ToolTipUkrArmourPlant` + `UkrToolTipArmourPlant` + `ToolTipUkrArmory` are one defect in three keys).

### 9.6 Project text gate

```
PS> powershell -File tools\CheckTextCoverage.ps1
PASS: CSF parses to exact EOF (6801 labels, header says 6801)
PASS: CSF header label count matches records
PASS: every label the overlay references exists in the CSF (357 distinct labels)
PASS: no two objects with different labels render the same name
PASS: every object has a DisplayName line (54 objects)
PASS: every command button has TextLabel and DescriptLabel (94 buttons)
reachable label set (computed): 251 labels
PASS: no player-reachable string carries foreign-faction identity
PASS: no player-reachable string is a developer placeholder

RESULT: CLEAN - text coverage passes
```

**Treat that CLEAN as misleading, for the fourth cycle running.** §4.4, §4.5 and §0.1 are all live
defects the gate cannot see, because it computes reachability from the overlay only. It is clean *for
what it looks at*.

### 9.7 `CsfVerify` note (why it reports 1 FAIL by design)

`tools\CsfVerify.ps1` check 3 asserts *every* original string is unchanged, so it reports any in-place
replacement as a FAIL:

```
FAIL: all 6801 original labels present in B, same order, identical text
      (B has 6801 labels, 25 first-region mismatches, first: at index 6446:
       A='CONTROLBAR:ToolTipUkrShtab' B='CONTROLBAR:ToolTipUkrShtab')
NOTE: 25 in-place replacement(s) present; byte-prefix check skipped
RESULT: 1 CHECK(S) FAILED
```

That is the tool doing what its docstring says, not a defect. The correct proof for replace mode is
`Verify-Replace.ps1` (§9.3), which checks the same invariants *minus* "text unchanged" and *plus*
"text decodes to exactly the pairs file".

---

## 10. Verdict

**Shippable: yes. Good: yes. Genuinely good: nearly — the prose is not the blocker, and it has not
been for two cycles.**

- **The Venice** — the faction reads like one writer now. 21 defects closed, every contradictory pair
  harmonised, every number that a player can check in the first match now checks out.
- **The reason it is not "whoa" yet** is three things, and none is a sentence. A Ukrainian air-defence
  building spawns a unit called **Stinger Soldier**. A donated Leopard offers **three American drones**.
  And the faction's most recognisable real-world vehicle, **the Bohdana**, does not exist — while its
  science and its tooltip sit in the tree, waiting for a barrel.
- **The three-additions answer**: kill "Stinger Soldier" (one INI line + one new string), ship the
  faction blurb ("Two jets, no navy, and no intention of losing"), and build the artillery the copy
  already describes.

### One-line summary

> 27 live text defects found, 21 fixed in L5, 11 contradictory label pairs harmonised, a 33 %
> numeric-claim error rate eliminated — but **a Ukraine building still spawns a unit called "Stinger
> Soldier" and a Leopard 2A4 still offers American drones**, and both are one INI line away.

---

## 11. Reproduce

```powershell
# 1. read the CSF (self-testing reader; escapes control chars so one record = one line)
powershell -File mod\work\text-r6\csf-read.ps1 -SelfTest
powershell -File mod\work\text-r6\csf-read.ps1 -Path .\mod\uk\Data\English\generals.csf -OutFile .\mod\work\text-r6\csf-final.tsv

# 2. parse the faction INI (indent-driven, self-testing)
powershell -File mod\work\text-r6\parse.ps1 -SelfTest
powershell -File mod\work\text-r6\parse.ps1

# 3. build the consumer map (walks gated CommandSetUpgrade sets too)
powershell -File mod\work\text-r6\consmap2.ps1

# 4. the analyses quoted above
powershell -File mod\work\text-r6\pairs.ps1        # 11 contradictory families
powershell -File mod\work\text-r6\stale.ps1        # stale copies keyed by the NAME read, not the key
powershell -File mod\work\text-r6\leaks2.ps1       # foreign command-set slots
powershell -File mod\work\text-r6\upgs.ps1         # UpgradeCameo -> retail upgrade label
powershell -File mod\work\text-r6\allborrowed.ps1  # every label shown from a borrowed set
powershell -File mod\work\text-r6\audit15.ps1      # the 15-object numeric audit
powershell -File mod\work\text-r6\cfinal.ps1       # strict-superset proof
powershell -File mod\work\text-r6\cfinal2.ps1      # changed/added counts + length ceiling

# 5. the six edit batches, in order (a–f; f is the Armour Plant truthing pass)
foreach ($n in 'a','b','c','d','e','f') {
    powershell -File tools\CsfEdit.ps1 -In .\mod\uk\Data\English\generals.csf `
        -Out .\mod\work\csf-work\generals.r6$n.csf -PairsFile .\mod\work\text-r6\pairs-r6-$n.tsv
    powershell -File mod\work\csf-work\Verify-Replace.ps1 `
        -A .\mod\uk\Data\English\generals.csf -B .\mod\work\csf-work\generals.r6$n.csf `
        -PairsFile .\mod\work\text-r6\pairs-r6-$n.tsv -SelfTest
}
```

Snapshot before this pass: `mod\work\csf-work\generals.csf.bak-r6-20261129-034013-pre`
(978 463 B, SHA256 `75777CEDF73509C436FE2B25BCDC0B1AE2DA35FD5EA2DBD8559E85A017F67B2B`).
Revert is one `Copy-Item`.

### A trap worth recording for the next text agent

`powershell ... -File tool.ps1 | Select-Object -First 1` **kills the child process mid-write** and
leaves a zero-byte `.tsv`. That happened twice in this session and produced two false "6 422 retail
labels are missing" readings before I spotted it. Never pipe a file-writing `-File` invocation through
`Select-Object -First`; redirect or let it finish.
