# Round 6 — final state, measured at 04:12

This supersedes the interim ledger. **Every number here was measured by the orchestrator
immediately before writing it**, because three agents have been writing the same files and any
figure older than ~10 minutes was stale tonight.

---

## The duplicate-cameo gate: 17 groups / 54 cells → **9 groups / 19 cells**

```
in-scope cells checked: 199   distinct images: 188
DUPLICATE ART: 9 group(s), 19 cell(s)
   3x : UkrPortrait_Bober = UkrPortrait_ReconDrone = UkrPortrait_Liutyi
   2x : UkrPortrait_AidDepot = UkrCap_aid_P
   2x : UkrPortrait_Barracks = UkrCap_kazarma_P
   2x : UkrSNMig = UkrSSMigArmor
   2x : UkrPortrait_ControlledMine = UkrPortrait_RebuildSite
   2x : UkrPortrait_Himars = UkrPortrait_HimarsMobile
   2x : UkrSUHeadquarters = UkrSUPalace
   2x : UkrPortrait_Volunteer = UkrPortrait_Mobilisation
   2x : ukr_sci_repair = ukr_act_repair
```

**The 9-cell science block is GONE from this list.** It was the second-loudest tell in the game
(one screen, nine identical icons) and it now reads as nine distinct pictures. Verified directly:
the nine cells measure **107–147 distinct colours each**, all different, and a full-sheet cell
hash gives **29 distinct pictures across 30 cells**.

Still worth fixing, in value order: the 3x drone portrait group, then the 2x pairs. Most of the 2x
pairs are *legitimate* (a building's portrait and its button art are often the same picture by
design) — the gate cannot tell those apart and that is a gate limitation, not 8 defects.

---

## Three claims I had to correct, all from my own agents' measurements

### 1. `art-director`: "the sci cells are one flat surface, displaced +300 px"

**False, and I am glad it was checked before nine generations were spent.** Direct measurement:

| claim | measurement |
|---|---|
| all 30 cells hash identically (`7B3B0F93`) | **29 distinct pictures across 30 cells** |
| `ukr_upg_mig`/`ukr_unit_recon` render as flat background | 147 and 126 distinct colours, 66% and 74% lit |
| the 9 duplicate cells are one image | 107–147 colours each, **all different** |
| art is displaced +300 px in Y | fill ratio at declared rect = 0, at rect+300y = 0 — **neither has content**, so the offset theory does not explain it either |

The likely cause of the mismatch: `ukr_ui_sci60.tga` is **512x512, 32bpp, desc 0x20 (top-down)**.
A reader that assumes bottom-up returns vertically flipped rows and sees a different picture. That
is the same class of error as `CheckTgaRowOrder` exists to catch, and it is the third time tonight
a measurement disagreed with a visual read.

**Net effect: the art was already correct and no work was needed.** The gate improving from 14
groups to 9 while this was being investigated is consistent with that.

### 2. `gameplay`: "5 of 17 vehicles have no armour"

Right when measured, stale within a minute. `integrator` landed `ArmorSet` blocks at
03:41:14–03:41:42 and gameplay's scan was 03:42. **Re-measured now: 17 of 17.**

### 3. Me: "17 of 17 have no armour, and no `ArmorSet` exists anywhere"

**Also wrong** — my regex required a column-0 `ArmorSet =` **field**, but `ArmorSet` is a **block**
with `Armor = <Name>` inside it. Twelve of the 17 already had it. The final audit, done correctly:

```
17 of 17 VEHICLE objects carry an Armor block
every Armor name resolves against retail Armor.ini
```

| object | armour |
|---|---|
| `Ukr_GALightTank` | TruckArmor (matches retail `GLALightTank`, deliberately not TankArmor) |
| `Ukr_GATankMarauder`, `GATankScorpion`, `AmericaTankAbrams`, `Shtab` | TankArmor |
| `Ukr_GAVehicleQuadCannon` | QuadCannonArmor |
| `Ukr_GAVehicleBombTruck`, `Technical`, `HimarsTruck`, `InflatableHimars` | TruckArmor |
| `Ukr_ChinaJetMIG`, `AmericaJetF16`, `SpyDrone` | AirplaneArmor |
| `Ukr_FPVDrone`, `Bober`, `Liutyi`, `InflatableT72` | TankArmor |

Decoys: retail makes decoys cheap by **HP, never by armour** — all five retail `FakeGLA*` carry
`StructureArmor`. So arming them is correct retail idiom, and they still die to one rocket.

**Gate gap flagged by gameplay, worth fixing:** `CheckVehicleArmor` greps for the `ArmorSet`
keyword and **never resolves armour names** — an object passes with `Armor = NoSuchArmor`. And
`Ukr_GATankScorpion` has 2 `ArmorSet` blocks, `Ukr_GAVehicleBombTruck` has 3, so first-match-wins
means a second unconditional set would be dead data. Neither is fixed.

---

## The HIMARS: the fix is worse than the defect if done naively

`gameplay` found **two** poison sources, not one:

| source | what it is |
|---|---|
| `Ukr-035:1275` `CreateObjectDie → OCL_PoisonFieldMedium` | 80-radius field per building death |
| `Weapon.ini:1636` `ScudStormDamageWeapon.FireOCL → OCL_PoisonFieldLarge` | **140-radius field, fired by every missile** |

So deleting line 1275 alone takes the HIMARS from one small field per death to **6 x 140-radius
fields per salvo** — worse friendly fire than before. The two must be fixed as one change.

Recommended fix: a new `Ukr_HimarsSalvoRocket` weapon on donor `TomahawkMissileWeapon`, changing
`RadiusDamageAffects` from `SELF ALLIES ENEMIES NEUTRALS` to `ENEMIES NEUTRALS`. That removes the
`FireOCL` path for free, and it also fixes the launch sound (the current one is the US Tomahawk
sound, so the weapon swap costs nothing there).

**Reticle:** do not hardcode an RGB. Omitting `Color` makes `RadiusDecal.cpp:84` fall back to
`owningPlayer->getPlayerColor()`, which is already Ukraine yellow `R:255 G:215 B:0` — and it
survives a palette change.

**Delivery mechanic verified safe:** `AttackNugget::create` names the weapon *slot*, never the
weapon, so keeping the rocket in `PRIMARY` preserves the 6-shot salvo, decal radius and
`MaxSimultaneousLinkKey`.

---

## Things that do not exist, and were on the feature list

Verified by direct search, twice, by two agents:

| feature | INI refs | CSF refs |
|---|---|---|
| **Bohdana** | 0 | 0 |
| **Tryzub** | 0 (one orphan texture `ukr_ccx_tryzub.tga`) | 0 |
| **Foreign aid** | 2 (a command-set slot and a science entry, no definitions) | 0 |

The **artillery the CSF already describes** exists as completed science entries and tooltips
(`SCIENCE_UkrArtillery1/2`) with **no artillery object and no consumer**. That is the largest
gap between "good" and "whoa" and it is a `gameplay` decision, after the LAN.

---

## Still open, unrounded

| item | state |
|---|---|
| **Music in-match** | NOT fixed. `PlayerTemplate` has no in-match field; script-only via `MUSIC_SET_TRACK`, and the script writer does not exist. Load/score screens DO work. |
| **The AI** | Oracle reopened (`DebugAI = Yes` overlay written) — run in progress. Four instruments failed before this. |
| **Archive staleness** | 150 entries where source is newer than pack, **13 files absent entirely**. Tonight's art and audio are produced, not shipped. |
| **DoD item 4** | A screenshot someone actually looked at — **third consecutive cycle NOT MET.** |
| **Nobody has listened to the theme.** | No gate can prove the tune is good. |

## The night's honesty note

Four separate agents, and me four times, published a confident claim that a direct measurement
overturned — duplicate groups, duplicate cells, background consistency, OOB texture reads, cell
displacement, armour counts. **Every single one was caught by a cheap numeric check run by someone
who did not want it to be wrong.** That is the process working, and the rule it implies is worth
keeping: *no verdict on art, sizes or consistency ships without the number beside it.*
