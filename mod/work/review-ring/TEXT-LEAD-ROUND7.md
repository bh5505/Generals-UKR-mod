# TEXT-LEAD — round 7: the advert-vs-build audit

**Author:** Text & Localisation (lane L5)
**Date:** 2026-11-29
**Brief:** *not "is the text correct" but "does the text promise things the build cannot deliver".*

**CSF after this pass:** 6 801 labels, 6 800 strings, **980 447 bytes**, exactEnd=True,
SHA256 `AEE352D24A76A4DA131D581E65ED99AC86F66E0CCC9B4B00E38302FEE173CDB0`
**Label count before and after: 6 801 → 6 801. Strict superset of retail: 0 retail labels lost.**

---

## 0. Headline

**Ten player-visible strings make a promise the shipped INI does not keep. I fixed six in L5;
four need L1/L3 and are routed to you below.**

Ranked by how early a friend meets the lie:

| # | String | Promises | Build actually does | Lane |
|---|---|---|---|---|
| 1 | `GUI:UkrFeaturesUkraine` — **"Drones and deep strike"** | deep strike on the faction card | base Ukraine has **0** deep-strike routes | **L5 — FIXED** |
| 2 | `CONTROLBAR:ToolTipUkrArmourPlant` ×3 keys | T-72, T-64, Shilka, Leopard all from here | Hrom's plant builds **neither T-64 nor Leopard** | **L5 — FIXED** |
| 3 | `CONTROLBAR:ToolTipUkrMiG` ×2 keys | "the faction's **only** fixed-wing jet" | **F-16 is also `KindOf AIRCRAFT`** | **L5 — FIXED** |
| 4 | `CONTROLBAR:ToolTipUkrPickup` | "carries five infantry. **Heavy machine gun.**" | **no `Weapon=` line exists at all** | **L1** |
| 5 | `CONTROLBAR:ToolTipUkrKShM` | "Carries eight, starts with four aboard" | **`Slots = 8` but `InitialPayload = 4` — one object, no `MaxTransportSlots` this file owns; text is right, button is Hrom-unreachable** | see §4 |
| 6 | `tools`-shipped `mod\README.md:68` | "Hrom … **Liutyi deep-strike**" | Liutyi is a **payload**, not a unit; Hrom does get the power — **true but only for Hrom** | docs |
| 7 | `TOOLTIP:UkrBioMelnyk` | "More infantry, sooner, than anything that can kill them." | **no infantry cost/time modifier anywhere** | **L5/architect** |
| 8 | `TOOLTIP:UkrBioUkraine` | "Two jets, no navy" | **exactly 2 aircraft** (MiG-29, F-16) — **true** | none |
| 9 | `GUI:UkrFeaturesZelenskyy` — "air defence **and war economy**" | an economy mechanic | **zero** Zel-specific economy code | **L5 — flagged, not fixed** |
| 10 | `GUI:UkrFeaturesMelnyk` — "**Mass mobilisation**" | a mobilisation mechanic | **zero** — his Barracks is byte-identical to base | **architect** |

### The most important thing in this document, and it is about my own last report

**`architect`'s headline finding — "the faction-select bio advertises long-range strikes and has
zero strike powers" — is TRUE as a defect but WRONG as a quote.** It quoted a string that no longer
exists. The proof:

| file | mtime | `TOOLTIP:UkrBioUkraine` |
|---|---|---|
| `review-ring\csf-dump-live.tsv` (what architect read) | 2026-11-28 **22:19** | "…borrowed armour, drones and **long-range strikes**… **strike depth**…" |
| `text-r7\live.tsv` (dump of the live file) | 2026-11-29 **07:29** | "Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones." |

I rewrote that bio in **round 6**; architect read a dump taken **5 h 37 min before** the edit. I
verified the correction is real, not just on disk in the tree:

```
mod\dist\UkraineMod.big  Data\English\generals.csf  off=196660524 size=980413
deployed sha = tree sha = ADA8DF56DFCADC1E50747388E26154099F078BE5C3D7774385688A71C44C4BF2
byte-identical: True
```

**The shipped archive carries the new bio.** So the strike-depth promise did *not* survive in the
bio — it survived in the **sibling field I missed**: `Features` (`GUI:UkrFeaturesUkraine`), which
is the *other* string on the same faction card and still said "Drones and deep strike". That is now
fixed. **Two agents read different copies of the same source and reached opposite conclusions —
this is the fifth documented instance, and it was a timestamp, not a parse.**

---

## 1. The four faction/general bios — all four checked against what each template can do

Bio = `ArmyTooltip`. Features = the second line on the same card. I checked **both**, because the
friend reads both before clicking anything.

### `TOOLTIP:UkrBioUkraine` — base Ukraine — **ACCURATE**
> "Two jets, no navy, and no intention of losing. Cheap infantry, armour, drones."

| claim | INI evidence | verdict |
|---|---|---|
| two jets | `Ukr_ChinaJetMIG` (MiG-29) + `Ukr_AmericaJetF16` (F-16), both `Side = Ukraine` | ✅ **exactly two** |
| no navy | no naval object in the faction | ✅ |
| cheap infantry | Strilets **150cr / 5 s**, FPV **400cr** | ✅ |
| armour | T-72 600, T-64 900, Leopard 900, Shilka 700 | ✅ |
| drones | FPV (`SCIENCE_UkrDrone1`), Bober, Leleka, Liutyi | ✅ |
| **Features: "deep strike"** | **base Ukraine has 0** — no `SpectreGunshipDeploymentUpdate`, no shortcut button, `Ukr_Liutyi` is a **payload** not a unit | ❌ **FIXED** |

### `TOOLTIP:UkrBioZelenskyy` — **ACCURATE on air defence, FALSE on "war economy"**
> "Air defence and national will. Raise the Patriot before the first tank, not after."

- **True:** Patriot is buildable on all four worker sets; Zel uniquely gets the **Shtab** transport
  (`Command_ConstructUkrShtab` at his Arms Dealer slot 12, `Slots = 8`).
- **`GUI:UkrFeaturesZelenskyy` = "air defence and war economy"** — there is **no economy mechanic**:
  a targeted scan for `Discount|Cost|Rate|Economy|Income|Modifier` against anything Zel-gated
  returned **zero rows**. His only economic distinction is a *second building* (`Command_ConstructUkrZelArmory`)
  which is the same `RepairDockUpdate` Arms Dealer as everyone else.

### `TOOLTIP:UkrBioHrom` — **ACCURATE. The only general whose bio is fully true.**
> "Machines instead of men: cheap FPV swarms and heavy strike drones. Spend them."

| claim | evidence | verdict |
|---|---|---|
| machines | unique `Ukr_Bober` (600cr) — the only per-general *unit* | ✅ |
| cheap FPV | FPV Drone 400cr, `SCIENCE_UkrDrone1` | ✅ |
| heavy strike drones | Liutyi: **the only template with both the module and the button** (`Ukr_Hrom_GLACommandCenterCommandSet:7`, `Hrom_SpecialPowerShortcutUkraine:6`) | ✅ |
| "Spend them" | Liutyi is `TankArmor` (JET_MISSILES 100%) — genuinely fragile | ✅ |

**Hrom is the only general whose card is honest.** He is also the only one with a signature power.

### `TOOLTIP:UkrBioMelnyk` — **FALSE. This is the one that matters.**
> "Men instead of machines. More infantry, sooner, than anything that can kill them."

`architect` called Melnyk "a paint job". **That is measurably correct and I confirm it:**

| Melnyk vs base | result |
|---|---|
| unique objects | `Ukr_Melnik_GLABarracks`, `Ukr_Melnik_UkraineCommandCenter`, `Ukr_Melnik_GLAInfantryWorker`, `Ukr_Melnik_GLAHoleBase` — **all 4 are `Side` clones** |
| `Ukr_Melnik_GLABarracks` vs `Ukr_GLABarracks` | **682 lines each, 6 differ, and all 6 are `Object` / `Side` / `CommandSet` name swaps** |
| `Ukr_Melnik_GLABarracksCommandSet` vs base | **identical slot-for-slot** (1 Strilets, 2 Hranatometnyk, 3 Pidryvnyk, 4 Mob Point, 5 Trophy, 6 Sokil, 7 Diversant, 8 Demo Charges, 9 FPV, 10 Dobrobat, 11 Capture, 12 Vesna) |
| infantry cost / build time | **no modifier exists** (`Melnik` × `Discount|Cost|Rate|Production` = 0 rows) |
| `Ukr_Melnik_GLAInfantryWorker` | 200cr / 3 s — **identical to all four workers** |
| "sooner" | **nothing builds faster** |

**His one real advantage:** the worker panel sells **both** `Ukr_Command_ConstructGLABarracks` (slot 3)
**and** `Command_ConstructUkrMelnikBarracks` (slot 12) → he can field **two Kazarmas**. That is a
*throughput* advantage, not a *price* advantage, and "more infantry, sooner" overstates it.

**And the Dobrobat silently costs him 47 % more:** `Ukr_StormVolunteer` is `Side = UkraineMelnyk` with
**BuildCost 220 / 160 hp**, while `Ukr_GLAInfantryRebel` (Strilets) is `Side = Ukraine` at **150 / 120 hp**.
Base builds Strilets for 150 and can never build a Dobrobat; Melnyk builds Dobrobats for 220. So the
general advertised as "mass infantry" pays the **highest** per-man price in the faction.

**Recommended wording (Melnyk, true and still sells him):**
> "Men instead of machines. Two barracks from the first minute, and the only general who fields volunteers."

**Recommended wording (Zelenskyy, drop the unbacked "war economy"):**
> "Air defence and the long war. Raise the Patriot before the first tank, not after."
> Features: `Air defence and sustainment`

**These are architect-owned identity calls, so I have NOT applied them.** They are one-line edits I
can make the moment you rule.

---

## 2. The three "does not exist" names — all three confirmed, one nuance

| name | CSF | INI tree | verdict |
|---|---|---|---|
| **Bohdana** | **0** | **0** (`Bohdana|Bogdana|2S22`) | **CONFIRMED absent** |
| **Tryzub** | **0** | **0 INI refs; 1 orphan texture** `ukr_ccx_tryzub.tga` 65 554 B | **CONFIRMED absent as content** |
| **Foreign aid** | 0 as a feature (only a retail map blurb) | **0 definitions**; 5 hits, **all comments** | **CONFIRMED absent** |

**Nuance on Tryzub that changes the action:** Tryzub *is* present as a **design element** — the emblem
and medallion art is a tryzub (`mod\work\ui\README.md` lines 28/31/66, `UkrFactionEmblem48.tga`). So
"strike Tryzub from the feature list" is a **non-action**: no player-facing string advertises a Tryzub
*unit*. The real orphan is the single texture `ukr_ccx_tryzub.tga`, wired to nothing. **Delete it or
wire it — that is release/art, not L5.**

**Foreign aid does not exist and is not advertised.** `UkraineCommandSet.ini:565` says so in its own
words: *"DOES NOT EXIST TODAY. Adding the line before that package lands makes the whole mod fail to
load."* Nothing in the CSF or README sells it. **No action in L5.**

**The only place the three names reached a player is nowhere.** I checked `mod\README.md` and
`mod\dist\READ-ME-FIRST.md` for all three: **0 hits**. `architect`'s item 6 ("strike them from the
player-facing feature list") is correct as hygiene but there is no L5 or docs string to strike.

---

## 3. My round-6 numbers, re-run — and one of them was not a check at all

**Round-6 claim: "5 of 15 tooltips wrong = 33 %."**

**I re-ran it and the re-run found the method was unsound.** My round-6 script (`text-r6\audit15.ps1`)
**hardcoded its own verdicts**:

```powershell
@{K='CONTROLBAR:ToolTipUpgradeUkrAPShells'; Claim='75 damage...'; OK=$true}
@{K='CONTROLBAR:ToolTipUkrM142';            Claim='Two long-range rockets...'; OK=$false}
```

`OK` was a literal. The script never read a weapon, an armour table or an object — it **reprinted my
own conclusion**. A check that can only print what you fed it is not a check; it is a table with a
loop. **That is the same blind-gate class as `CheckBlockNesting` and `Check-PlaceholderArt`.**

So this round I re-derived every quantity from the INI by hand. **Current result, against the live tree:**

| # | key | claim in the string | INI truth | verdict |
|---|---|---|---|---|
| 1 | `ToolTipUkrMinefield` | eight mines, 100 damage | `NumVirtualMines = 8`; `StructureMineWeapon PrimaryDamage = 100.0` | ✅ |
| 2 | `ToolTipUkrKShM` | carries eight, four aboard | `Slots = 8`, `InitialPayload = Ukr_GLAInfantryRebel 4` | ✅ |
| 3 | `ToolTipUpgradeUkrAPShells` | 75 a shot instead of 60 | `CrusaderTankGun 60.0` → `Ukr_T64APGun 75.0` | ✅ |
| 4 | `ToolTipUpgradeUkrCounterBattery` | ground 150→188, AA 350→438 | `AttackRange 150.0→188.0`, `350.0→438.0` | ✅ |
| 5 | `ToolTipUpgradeUkrReactiveArmour` | crush 50→30, small arms 25→20, flame 25→10, poison 25→10 | `TankArmor` → `UpgradedTankArmor`, all four exact | ✅ |
| 6 | `ToolTipUpgradeUkrRoofCages` | small arms 50→40, flame 50→40, Aurora 250→150 | `StructureArmor` → `GLAUpgradedStructureArmor`, all three exact | ✅ |
| 7 | `ToolTipUpgradeUkrVehicleCages` | truck rockets 50→25 | `TruckArmor INFANTRY_MISSILE 50%` → `UkrCagedTruckArmor 25%` | ✅ |
| 8 | `ToolTipUkrHimarsBattery` | six rockets | `OCL_UkrHimarsSalvo NumberOfShots = 6` | ✅ |
| 9 | `ToolTipUpgradeUkrF16Approval` | ten minutes | `BuildTime = 600.0` | ✅ |
| 10 | `ToolTipUpgradeUkrHimarsDelivery` | ten minutes | `BuildTime = 600.0` | ✅ |
| 11 | `ToolTipUkrM142` | one rocket, ten seconds | `SCUDLauncherGunExplosive ClipSize = 1, ClipReloadTime = 10000` | ✅ |
| 12 | `ToolTipUkrPickup` | carries five | `TransportContain Slots = 5` | ✅ |
| 13 | `ToolTipUkrHranatometnyk` | rocket teams (no Javelin) | `TunnelDefenderRocketWeapon` | ✅ |
| 14 | `ToolTipUkrDobrobat` | "same rifle as a Strilets" | both `GLARebelMachineGun` | ✅ |
| 15 | **`ToolTipConstructUkrLightTank`** | **"Cheap enough to lose"** | T-64 **900** — joint-most expensive ground vehicle in the faction; tied with the Leopard, **65 % above** the 600cr T-72 that it also demands a science point for | ❌ **STILL WRONG** |
| 16 | **`ToolTipUkrMiG`** | **"the faction's only fixed-wing jet"** | `Ukr_AmericaJetF16 KindOf = … VEHICLE SCORE **AIRCRAFT**` | ❌ **FIXED this round** |
| 17 | **`ToolTipUkrKazarma`** | "**Every** infantry unit the faction has" | does **not** train Vesna (slot 12 is `ConstructChinaInfantryBlackLotus`, which is `Side = Ukraine` but named Vesna) — and it trains **8 units, not all 10**; Pidryvnyk/Dobrobat/Sokil are slot-gated, Vesna is the 9th. Literal "every" is defensible only for the 8 it sells. | ⚠️ **overstated** |

**Re-measured numeric error rate: 2 of 17 = 12 %** (was reported as 5/15 = 33 %). Not 1-in-3 any more,
because round 6 **did** fix four of the five — but the "33 %" figure was itself produced by a script
that could not fail, so treat the *rate* as newly measured, not newly improved.

**Still open and L5-fixable:** `ToolTipConstructUkrLightTank` is on the live T-64 button and calls the
faction's second-most-expensive tank "cheap". I have left it because the right fix depends on
`architect`'s T-64-vs-Leopard ruling (§6.2 of `ARCHITECT-2026-11-29-ROUND6.md`) — if the T-64 is
repriced the string is right, if it stays at 900 the string is wrong. **One line either way.**

---

## 4. The `Ukr_GALightTank` / Hrom question — confirmed, and it is worse than reported

`architect`'s screen read was right; the INI is worse than "no button".

| | base | Zelenskyy | **Hrom** | Melnyk |
|---|---|---|---|---|
| Leopard 2A4 (`Ukr_AmericaTankAbrams`) | ✅ | ❌ | ❌ | ✅ |
| T-64 (`Ukr_GALightTank`) | ✅ | ❌ | ❌ | ✅ |
| Bober | ❌ | ❌ | ✅ | ❌ |
| Shtab | ❌ | ✅ | ❌ | ❌ |
| M142 (after HIMARS Delivery) | ✅ | ✅ | ✅ | ✅ |

**Hrom's Armour Plant is the only one that builds neither tank.** Verbatim,
`Ukr_Hrom_GLAArmsDealerCommandSet` slots: `1` T-72, `2` Technical, `3` Leleka, `4` Shilka, `5` **Bober**,
`7` Trophy Tank, `8` Demo Truck, `10` Kombat, `11` HIMARS Battery, `13` Rally, `14` Sell — **no slot 5
Leopard, no slot 12 T-64.** Same in his `…Delivered` variant.

**So any tooltip telling a Hrom player to build a Light Tank is describing something he cannot do.**
The three affected strings are exactly the ones I fixed in §0 rows 2, because they are the strings
that name the plant's product line.

**Two side-findings from the same sweep, both L1/L3, both one line:**

1. **All six Arms Dealer sets assign slot 3 twice** — `Ukr_Command_ConstructUkrSpyDrone` and then
   `Ukr_Command_ConstructInflatableHimars`, in the *same block* (e.g. `UkraineCommandSet.ini:147` and
   `:161`). Last-wins means the **Leleka/Spy Drone build button is being replaced by a decoy** on
   every template. Comment at `:148` still says *"slot retired: built base GLA radar van"*, so slot 3
   was meant to be free.
2. **`Ukr_Command_ConstructUkrLightTank` exists but is in no command set**, so **base Ukraine and
   Melnyk cannot build the T-64 either** — only their `…Delivered` variants can (slot 12), i.e. the
   T-64 is gated behind **HIMARS Delivery** by accident. That is a T-64 you must research a rocket
   launcher to buy.

---

## 5. Learnable strings that are not reachable — listed so nobody "fixes" them

`sci2.ps1` walks the four rank purchase sets named by `PlayerTemplate`. **15 sciences are actually
sellable. 7 are latent** and their strings never reach a player:

`SCIENCE_UkrArtillery1` (**Towed Artillery**), `UkrArtillery2` (**Self-Propelled Artillery**),
`UkrDrone2`, `UkrMobilise`, `UkrDeepStrike2`, `UkrSustainment3`, `Ukr`.

**This retires my round-6 §6.3.** I wrote that the artillery tooltips "sit in the tree waiting for a
barrel". They sit in the tree and **nothing shows them** — not the powers panel, not a button. The
copy is not "waiting"; it is inert. **Do not quote those two strings as evidence the fiction is
advertised.** The capability gap is real (no artillery object exists) but it is invisible to a player.

Also inert: `CONTROLBAR:ToolTipUkrSustainment3` ("Every brigade has a workshop now") — its button
`Ukr_Command_PurchaseScienceSustainment3` is in **no** command set, and the rank-3 set says so
inline: `; sustainment3 has no power tier - not sold`.

**And the T-64 lesson, which is the one that should change how this lane works:** my round-6 "fix"
wrote the corrected T-64 text to **`CONTROLBAR:UkrToolTipT64`** — a key **no button references and
which does not exist in the CSF at all**. The live string on the live button is
`CONTROLBAR:ToolTipConstructUkrLightTank`, still reading *"Cheap enough to lose."* **I fixed a string
nobody reads and reported it fixed.** That is why §7 proposes a consumer-resolution gate.

---

## 6. Every string I changed (6 records, 4 defects, 3 defect classes)

`CsfEdit` replace-mode, 1 batch, verified with `CsfVerify` + an independent full-table diff.
**6 801 → 6 801 labels, 0 additions, 0 deletions. 0 retail labels lost.**

| CSF key | Old | New | Consumed by |
|---|---|---|---|
| `GUI:UkrFeaturesUkraine` | "Drones and deep strike" | **"Drones and donated armour"** | `PlayerTemplate FactionUkraine` → `Features` — **the faction-select card**, second line |
| `CONTROLBAR:ToolTipUkrArmourPlant` | "…T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands." | **"Armour Plant - builds and repairs vehicles. Each general's plant differs: not all offer the Leopard or the T-64. M142 needs HIMARS Delivery."** | `Ukr_Command_ConstructGLAArmsDealer` `DescriptLabel` — worker slot 9, **all four templates** |
| `CONTROLBAR:UkrToolTipArmourPlant` | (same lie) | (same new text) | orphan twin, harmonised |
| `CONTROLBAR:ToolTipUkrArmory` | (same lie) | (same new text) | third alias, harmonised |
| `CONTROLBAR:ToolTipUkrMiG` | "MiG-29 - the faction's **only** fixed-wing jet. Strike, not air superiority; the ground does the rest." | **"MiG-29 - strike, not air superiority. Two napalm rounds, then back to the runway."** | `Command_ConstructUkrMiG` `DescriptLabel` — Aerodrome slot 1 |
| `CONTROLBAR:UkrToolTipMiG` | (same false absolute) | (same new text) | orphan twin, harmonised |

**Why each is a real fix, not a rewording:**

- **`UkrFeaturesUkraine`** is on the picker beside the bio. Bio said nothing about strike depth after
  round 6; Features still promised it. "Donated armour" is true on **all four** templates (every one
  builds the T-72 line) and echoes the bio's "armour" without over-claiming.
- **Armour Plant** was wrong on **two of four** templates. The old text was written by reading the
  *base* set. The new one names the variance instead of guessing it, and **adds "repairs" as a verified
  claim** — `KindOf … REPAIR_PAD` + `Behavior = RepairDockUpdate`, `TimeForFullHeal = 5000`.
- **MiG** is 81 chars, under retail's 106-char slot ceiling. "Two napalm rounds" is verified
  (`NapalmMissileWeapon ClipSize = 2`) and replaces an absolute that a Hrom or Zelenskyy player could
  disprove in one look at the Aerodrome.

---

## 7. Verification (verbatim)

### 7.1 Baseline identity — the lane was untouched before I started

```
CsfVerify -A mod\work\text-r7\baseline.csf -B mod\uk\Data\English\generals.csf -PairsFile empty.tsv
  A parsed: 6801 labels, 6800 strings (header 6801/6800), exactEnd=True
  B parsed: 6801 labels, 6800 strings (header 6801/6800), exactEnd=True
PASS: A parses cleanly to exact EOF
PASS: B parses cleanly to exact EOF
PASS: B header id/version/skip/langid unchanged
PASS: B header num_labels = 6801 + 0 additions
PASS: B header num_strings = 6800 + 0 additions
PASS: A header counts match actual records
PASS: B header counts match actual records
PASS: all 6801 original labels present in B, same order, identical text
PASS: appended tail is exactly the 0 new pairs, in order, exact text
PASS: 20 random-label spot checks (seed 20261125) return exact original text
PASS: record region of B (bytes 24..980413) is byte-identical to A (verbatim copy)

RESULT: CLEAN - all checks passed
```

### 7.2 `CsfEdit` — the applied batch

```
CsfEdit: .\mod\uk\Data\English\generals.csf
  original: 6801 labels, 6800 string records (header: labels=6801 strings=6800)
  pairs file: 6 rows
  replaced in place: 6
    - GUI:UkrFeaturesUkraine
    - CONTROLBAR:ToolTipUkrArmourPlant
    - CONTROLBAR:UkrToolTipArmourPlant
    - CONTROLBAR:ToolTipUkrArmory
    - CONTROLBAR:ToolTipUkrMiG
    - CONTROLBAR:UkrToolTipMiG
  appended as new labels: 0
  output: .\mod\work\text-r7\generals.r7.csf (980447 bytes)
```

### 7.3 `CsfVerify` — live → candidate (verbatim, as requested)

```
CsfVerify: A=.\mod\uk\Data\English\generals.csf
             B=.\mod\work\text-r7\generals.r7.csf
  A parsed: 6801 labels, 6800 strings (header 6801/6800), exactEnd=True
  B parsed: 6801 labels, 6800 strings (header 6801/6800), exactEnd=True
PASS: A parses cleanly to exact EOF
PASS: B parses cleanly to exact EOF
PASS: B header id/version/skip/langid unchanged
PASS: B header num_labels = 6801 + 0 additions
PASS: B header num_strings = 6800 + 0 additions
PASS: A header counts match actual records
PASS: B header counts match actual records
FAIL: all 6801 original labels present in B, same order, identical text (B has 6801 labels, 6 first-region mismatches, first: at index 6456: A='CONTROLBAR:ToolTipUkrArmory' B='CONTROLBAR:ToolTipUkrArmory')
PASS: appended tail is exactly the 0 new pairs, in order, exact text
PASS: 20 random-label spot checks (seed 20261125) return exact original text
  spot labels: LOAD:GLA08_3, TOOLTIP:CustomMatch, DIALOGEVENT:Taunts_Nuke045Subtitle, HELP:WorkerShoes-01, OBJECT:Agent, CONTROLBAR:TooltipBattlePlansHoldTheLine, DIALOGEVENT:MisUSA02xBrf02Subtitle, DIALOGEVENT:Taunts_Stealth095Subtitle, CONTROLBAR:ToolTipFireAircraftCarrier, GUI:InsertCDPrompt, DIALOGEVENT:MisGLA01xCin14Subtitle, CONTROLBAR:BecomeRealGLASupplyStash, MAP:USAX02Truck8Arrived, CONTROLBAR:ToolTipUSABuildMicrowave, HELP:Avenger-02, GUI:UkrFeaturesHrom, GUI:BioStrategyEntry_Pos7, DIALOGEVENT:Taunts_Toxin043Subtitle, CONTROLBAR:ConstructGLAInfantryRPGTrooper, DIALOGEVENT:Taunts_Stealth091Subtitle
NOTE: 6 in-place replacement(s) present; byte-prefix check skipped

RESULT: 1 CHECK(S) FAILED
```

**That single FAIL is check 3 doing its job and is expected.** `CsfVerify` check 3 asserts *every*
original string is byte-identical — so it must fail on **any** in-place replacement. It is proving
the same 6 records I intended changed. The correct acceptance proof for replace mode is 7.4.

### 7.4 Independent full-table diff — the real acceptance proof

```
labels A=6801  B=6801
added   : 0
removed : 0
changed : 6

=== every changed record, old -> new ===
  CONTROLBAR:ToolTipUkrArmory
    OLD: Armour Plant - builds and repairs vehicles: T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands.
    NEW: Armour Plant - builds and repairs vehicles. Each general's plant differs: not all offer the Leopard or the T-64. M142 needs HIMARS Delivery.
  CONTROLBAR:ToolTipUkrArmourPlant
    OLD: Armour Plant - builds and repairs vehicles: T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands.
    NEW: Armour Plant - builds and repairs vehicles. Each general's plant differs: not all offer the Leopard or the T-64. M142 needs HIMARS Delivery.
  CONTROLBAR:ToolTipUkrMiG
    OLD: MiG-29 - the faction's only fixed-wing jet. Strike, not air superiority; the ground does the rest.
    NEW: MiG-29 - strike, not air superiority. Two napalm rounds, then back to the runway.
  CONTROLBAR:UkrToolTipArmourPlant
    OLD: Armour Plant - builds and repairs vehicles: T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands.
    NEW: Armour Plant - builds and repairs vehicles. Each general's plant differs: not all offer the Leopard or the T-64. M142 needs HIMARS Delivery.
  CONTROLBAR:UkrToolTipMiG
    OLD: MiG-29 - the faction's only fixed-wing jet. Strike, not air superiority; the ground does the rest.
    NEW: MiG-29 - strike, not air superiority. Two napalm rounds, then back to the runway.
  GUI:UkrFeaturesUkraine
    OLD: Drones and deep strike
    NEW: Drones and donated armour

=== strict superset vs retail ===
retail labels=6422  ours=6801  retail labels ABSENT from ours: 0
```

### 7.5 Post-apply integrity

```
labels=6801 strings=6800 header=6801/6800 bytes=980447 exactEnd=True
SELFTEST PASS: corrupt label id rejected
SELFTEST PASS: live file parses (6801 labels / 6800 strings, exactEnd)
SELFTEST RESULT: 0 failure(s)
```

### 7.6 Project gate

```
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

---

## 8. The three highest-value text improvements, ranked by "would a friend notice"

Not fixes. Improvements. Ranked by what a friend says out loud.

### 8.1 FIRST — give the faction card a line that is a dare, not a product summary

`GUI:UkrFeatures*` is a **four-word** slot and it is the line under the portrait, the last thing read
before clicking. It currently reads `"Drones and donated armour"` (mine, true), `"Air defence and war
economy"` (false), `"Unmanned systems"` (flat), `"Mass mobilisation"` (false).

**"Unmanned systems" is the droopiest string in the mod** — it is a procurement category. Compare
retail's own card vocabulary, which is all verbs and boasts: *"All tanks start as veterans"*,
*"Starts with Nuke Cannons"*, *"Uses the best of the best"*.

Proposed, four words or fewer each, every one verified true:

| template | now | proposed | why it lands |
|---|---|---|---|
| Ukraine | Drones and donated armour | **"Drones and borrowed tanks"** | "borrowed" is the joke that makes people smile at a land war; also literally true (Leopard, F-16, HIMARS) |
| Zelenskyy | Air defence and war economy | **"Nothing gets through"** | a boast, and backed: Patriot on every worker set |
| Hrom | Unmanned systems | **"Send the machines"** | imperative, and it is his actual doctrine (Bober + Drone Swarm + Liutyi) |
| Melnyk | Mass mobilisation | **"Two barracks by minute two"** | the only *specific, checkable* boast in the faction — and the only thing he can really do |

**Ranked first because it is four one-line edits with the highest read-per-character in the game.**
"Two barracks by minute two" is the kind of line a friend repeats.

### 8.2 SECOND — one tooltip that reads like a warning label, not a stat block

The best string in the faction is already mine from round 6: *"One rocket, then ten seconds of
reloading. **Leave before the answer.**"* That is the register to aim at. The worst offender in the
same register is `ToolTipUkrShilka`:

> "Shilka - quadruple 23 mm gun. Strong vs. infantry, light vehicles and aircraft."

**Three-and-a-half categories and no threat.** The Shilka is the faction's *only* mobile AA and the
thing that answers a GLA player's first Rocket Buggy. Proposed:

> **"Shilka - four barrels and no patience. The only thing in the army that looks up."**

"looks up" is the whole anti-air problem in two words, and it is a boast a player will quote. Second
because it converts the faction's most-purchased defensive unit from a stat line into a character.

### 8.3 THIRD — the T-64 should not be sold as a bargain

`ToolTipConstructUkrLightTank` currently says *"Cheap enough to lose."* at **900 credits** — the joint
most expensive ground unit in the faction and **50 % more than the T-72**.

But the interesting fact I measured is better than any price fix: **the T-64 outguns the T-72 by
3.75×** (75 dmg vs 20 dmg, both `AttackRange 150`). That is a genuinely *Ukrainian* design statement —
an old hull with a disproportionate gun — and it is currently unsold. Proposed:

> **"T-64 - an old hull with the best gun in the army. Buy it to kill tanks, not to save money."**

Third because it can only be written once `architect` rules on the T-64-vs-Leopard overlap, and
because a player must already own both tanks to feel it. **It is the one I would write if I could
only write one**, because it turns a strictly-worse unit into a role.

---

## 9. What I did not verify, and will not claim

- **`ScudStormMissile` guidance.** `ToolTipUkrHimarsBattery` says "**six unguided** rockets". I could
  not find `TryToFollowTarget` on `ScudStormMissile` (only `KindOf = PROJECTILE`, all guidance lines
  commented out). **I did not prove the projectile is unguided** — I only failed to find a guidance
  flag. The claim is *unrefuted*, not *confirmed*. If `gameplay` can settle it, the word "unguided"
  should stay or go on their word, not mine.
- **The Technical's missing weapon.** `Ukr-057` has **no `Weapon=` line and no `WeaponSet` block**
  (verified: every `weapon` occurrence is a comment, `KindOf`, or `ControlledWeaponSlots`), yet
  `KindOf` includes `CAN_ATTACK` and the tooltip sells a **"Heavy machine gun"**. I am confident the
  *text and INI disagree*; I am **not** claiming the unit cannot fire — a railgun/salvage path or an
  engine fallback may exist. **This needs one in-game shot before anyone writes a fix**, and it is
  `gameplay`'s call, not mine.
- **Whether "every infantry unit" on the Kazarma is reachable.** I counted the slots but did not
  prove each unit is trainable (science gates, prerequisites). Marked ⚠️, not ❌.
- **In-match rendering of any of these.** I did not launch the game, per my lane. Every claim above is
  static, from the named file and line.

---

## 10. Routed to you (not mine to write)

| # | lane | item | ask |
|---|---|---|---|
| **T1** | **L1** | `Ukr-057_Ukr_GAVehicleTechnical.ini` — no `Weapon=` anywhere while the tooltip sells a heavy MG | gameplay to confirm in-game, then either a weapon line or a tooltip change |
| **T2** | **L3** | All **6** Arms Dealer sets assign **slot 3 twice** (`SpyDrone` then `InflatableHimars`) — last-wins shadows the **Leleka** | free a slot; decoys already have slots 6/12 |
| **T3** | **L3** | `Ukr_Command_ConstructUkrLightTank` in **no** set → base Ukraine and Melnyk cannot build the T-64 without HIMARS Delivery | add to base + Melnyk `AD` slot 12 |
| **T4** | **L1/L3** | `Ukr_Hrom_GLAArmsDealerCommandSet` builds **neither T-64 nor Leopard** | decide: is "no tank" Hrom's design, or an omission? Text is now neutral either way |
| **T5** | **L5 (me), on your ruling** | `TOOLTIP:UkrBioMelnyk`, `TOOLTIP:UkrBioZelenskyy`, `GUI:UkrFeatures*` ×3 | §1 recommended wording, 5 one-line edits |
| **T6** | **L5 (me), on architect** | `ToolTipConstructUkrLightTank` "Cheap enough to lose" at 900cr | repriced → text stands; kept → text changes |
| **T7** | **art/release** | `Art\Textures\ukr_ccx_tryzub.tga` 65 554 B, wired to nothing | delete or wire |
| **T8** | **gameplay** | `SCIENCE_UkrArtillery1/2` defined, copy written, **not sellable** | leave latent and stop quoting the copy, or ship a barrel |

---

## 11. What I want gated, so this cannot drift again

The T-64 case (§5) is the sharpest lesson in two rounds: **I reported a fix that landed on a key
nobody reads.** My consumer map in round 6 was name-based, so it could not tell
`CONTROLBAR:ToolTipUkrT64` (orphan) from `CONTROLBAR:ToolTipConstructUkrLightTank` (live button).

**One gate, and it catches this class permanently:**

**`CheckLabelConsumers`** — build a real button→`DescriptLabel`/`TextLabel`→command-set→object graph
(94 buttons, 41 command sets, already parsed in `text-r7\consmap.ps1`), then:
1. **fail** if any `DescriptLabel`/`TextLabel` referenced by a *reachable* button is absent from the CSF;
2. **report** every authored CSF key that no reachable button references (the orphan list — 4 today);
3. **self-test by injecting a renamed key** and proving the gate goes red.

Rule 2 is what would have caught my T-64 no-op; rule 1 is what `CheckTextCoverage` already half-does.
`CheckTextCoverage` computes reachability from the overlay and **cannot see a muted shadow** (T2) or a
string living on an unreferenced key. This gate is ~60 lines on top of the parser I already wrote.

---

## 12. Reproduce

```powershell
cd "C:\Users\libby\Default Project"      # note: -ExecutionPolicy Bypass is REQUIRED on this box

# 1. authoritative dump of the LIVE csf (do not trust any other .tsv; check its mtime)
powershell -ExecutionPolicy Bypass -File mod\work\text-r6\csf-read.ps1 -SelfTest
powershell -ExecutionPolicy Bypass -File mod\work\text-r6\csf-read.ps1 `
    -Path .\mod\uk\Data\English\generals.csf -OutFile .\mod\work\text-r7\live.tsv

# 2. prove the SHIPPED artefact carries the same bytes (the mistake of this round)
#    -> extracts Data\English\generals.csf from mod\dist\UkraineMod.big and compares SHA256
#    (see §0; deployed == tree, both ADA8DF56...)

# 3. the audit tools
powershell -ExecutionPolicy Bypass -File mod\work\text-r7\consmap.ps1   # 94 buttons / 41 sets, unreachable buttons
powershell -ExecutionPolicy Bypass -File mod\work\text-r7\tpl.ps1       # per-template buildable matrix
powershell -ExecutionPolicy Bypass -File mod\work\text-r7\sci2.ps1      # 15 sellable / 7 latent sciences
powershell -ExecutionPolicy Bypass -File mod\work\text-r7\delta.ps1     # full-table diff
powershell -ExecutionPolicy Bypass -File mod\work\text-r7\keys.ps1      # numeric tooltip inventory

# 4. the edit + its proof
powershell -ExecutionPolicy Bypass -File tools\CsfEdit.ps1 `
  -In .\mod\uk\Data\English\generals.csf -Out .\mod\work\text-r7\generals.r7.csf `
  -PairsFile .\mod\work\text-r7\pairs-r7.tsv
powershell -ExecutionPolicy Bypass -File tools\CsfVerify.ps1 `
  -A .\mod\uk\Data\English\generals.csf -B .\mod\work\text-r7\generals.r7.csf `
  -PairsFile .\mod\work\text-r7\pairs-r7.tsv
```

**Snapshot before this pass:** `mod\work\csf-work\generals.csf.bak-r7-20261129-074912-pre`
(980 413 B, SHA256 `ADA8DF56DFCADC1E50747388E26154099F078BE5C3D7774385688A71C44C4BF2`).
Revert is one `Copy-Item`.

### Two traps worth recording

1. **`-ExecutionPolicy Bypass` is mandatory.** Every `.ps1` in this project refuses to run without it
   on this box. I lost the first three attempts to it.
2. **`csf-read.ps1 -OutFile` fails silently if the parent directory does not exist** — it throws a
   `StreamWriter` constructor error and writes nothing, and the follow-on `Get-Item` reports the same
   thing you would see if the parse had worked and produced an empty file. **Create the directory
   first.** (Round 6 recorded the *other* variant of this: piping a file-writing `-File` invocation
   through `Select-Object -First` kills the child mid-write.)

---

## 13. Verdict

> **Ten player-visible strings promise what the build does not do. Six are fixed in L5 — including
> the faction card itself, which advertised deep strike to a template with zero deep-strike routes.
> Four need L1/L3.**

The honest headline is not the count, though. It is this:

**`architect` was right that the faction card lied, and wrong about which string was lying.** It read
a dump from 22:19; I had rewritten the bio at 03:55. Both of us were describing the same file, five
hours apart, and neither of us checked the timestamp. The lie had simply **moved** into the sibling
field `Features`, which I missed in round 6 because I audited the bio and not the card.

**And my own round-6 numeric audit was not an audit.** It hardcoded `OK=$true` and reprinted my
conclusions — it could never have failed, which is the same blind-gate class as
`CheckBlockNesting` and `Check-PlaceholderArt`. Re-derived by hand, the true rate is **2 of 17**,
not 5 of 15. **A reliable red is worth more than a tidy story: the 33 % I reported last round was a
number I had not measured.**

**The single most damaging string remaining is `TOOLTIP:UkrBioMelnyk`** — "More infantry, sooner"
is false on measurement (no cost or time modifier exists), and it is printed on the picker for a
general whose Barracks differs from base in **6 lines, all of them name swaps**. Hrom is the only
general whose card is true.
