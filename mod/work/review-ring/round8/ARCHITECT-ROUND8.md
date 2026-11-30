# ARCHITECT — ROUND 8: design-coherence audit (read-only)

**Author:** Chief Architect. **Date:** 2026-11-30. **Branch:** `cursor/org-audit-round8-eb88`.
**Method:** static re-measure of `mod\uk\` (71 `Ukr-NNN_*.ini` object shards, `UkrainePlayerTemplate.ini`,
`UkraineScience.ini`, `UkraineCommandSet.ini`, `UkraineHandwrittenButtons.ini`, `generals.csf`). **No
`Generals.exe`.** Baselines: `review-ring\ARCHITECT-ROUND7.md`, `GAP-OFFICER-ROUND7.md`, `DECISIONS.md`,
`queue\ROUND7-B3-E1.md`.

---

## HEADLINE

**Round 7's centre of gravity — "the deep strike does not fire" — is addressed in INI (`Ukr-065` now sets
`GattlingTemplateName`); the faction is still not design-coherent because reachability, general identity, and
frame ownership lag the tree.** PlayerTemplates are structurally sound (4/4). The science *panel* is mostly
Ukrainian (15 live purchase buttons); the science *shelf* is still half-empty (rank-8 has **2/4** slots;
**5** sciences have no purchase path). Zelenskyy is the only general with a measured producer gap
(`CheckAICommandSets.ps1` **2 FAIL** on `Ukr_GALightTank`). Melnyk is byte-identical to base Ukraine in the
barracks (13/13 slots). Liutyi remains **Hrom-only** on the panel; base and Zel/Mel carry no strike button
(base CC has **0** `SpectreGunshipDeploymentUpdate`). The architect still owns four unstaffed frame rulings
(persona/load portrait, picker imagery, per-general colour, B3 — this file closes B3).

---

## 1. PlayerTemplate identity (all four Ukraine templates)

**Verdict: PASS on structure; AMBER on differentiation fields.**

Measured in `mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini` — **4** blocks, **142** lines.

| Field | `FactionUkraine` | `FactionUkraineZelenskyy` | `FactionUkraineHrom` | `FactionUkraineMelnyk` |
|---|---|---|---|---|
| `Side` | `Ukraine` | `UkraineZelenskyy` | `UkraineHrom` | `UkraineMelnyk` |
| `BaseSide` | `Ukraine` (all four) | | | |
| `IntrinsicSciences` | `SCIENCE_GLA SCIENCE_Ukr` (all four) | | | |
| `StartingBuilding` | `Ukr_GLACommandCenter` | `Ukr_Zel_UkraineCommandCenter` | `Ukr_Hrom_UkraineCommandCenter` | `Ukr_Melnik_UkraineCommandCenter` |
| `StartingUnit0` | `Ukr_GLAInfantryWorker` | `Ukr_Zel_GLAInfantryWorker` | `Ukr_Hrom_GLAInfantryWorker` | `Ukr_Melnik_GLAInfantryWorker` |
| Rank-1 sciences | `Ukraine_SCIENCE_Ukr_CommandSetRank1` (shared) | | | |
| Rank-3 sciences | `Ukraine_SCIENCE_Ukr_CommandSetRank3` | **`Ukraine_Zel_SCIENCE_Ukr_CommandSetRank3`** (sustainment branch) | shared base set | shared base set |
| Rank-8 sciences | `Ukraine_SCIENCE_Ukr_CommandSetRank8` (shared) | | | |
| `SpecialPowerShortcutCommandSet` | `SpecialPowerShortcutUkraine` | `Zel_SpecialPowerShortcutUkraine` | `Hrom_SpecialPowerShortcutUkraine` | `Melnik_SpecialPowerShortcutUkraine` |
| `GeneralImage` | `UkrFactionEmblem` | `UkrZelenskyPortrait` | `UkrHromPortrait` | `UkrMelnykPortrait` |
| `LoadScreenImage` / `ScoreScreenImage` | `UkrFactionLogoPage` (all four — star texture, see GAP R7 §1) | | | |
| `PreferredColor` | `R:255 G:215 B:0` (all four — LAN collision risk, still unruled) | | | |
| Music | `UkrTheme` / `UkrScore` (all four) | | | |

**Round 7 delta:** unchanged skeleton; Zel's distinct rank-3 set and distinct CC/worker/building paths remain
the only template-level differentiation that is not cosmetic.

**`ChallengeMode.ini`:** **12** retail `GeneralPersona` blocks, **0** reference `FactionUkraine*` — load-screen
portrait path still dead in ZH (GAP R7 §2). Architect must rule before integrator swaps personas.

---

## 2. Powers tree / rank sciences vs Round 7 claims

### 2.1 Inventory

| Layer | Round 7 claim | Round 8 measured | Delta |
|---|---|---|---|
| Science blocks in `UkraineScience.ini` | 21 proposed | **22** `Science` headers | stable |
| Live `CommandButton Ukr_Command_PurchaseScience*` (uncommented) | 6 dead of 20 | **15** defined, **14** wired in command sets; **1** (`Sustainment3`) defined, unwired | improved |
| Commented purchase buttons (unreachable) | Artillery1/2, Drone2, DeepStrike2, Mobilise | **5** still commented (`UkraineHandwrittenButtons.ini` 216, 238, 249, 354, 365) | unchanged |
| Rank-1 panel | 4 Ukrainian slots | 4/4 Ukrainian (`Recon`, `MotorPool`, `Salvage`, `TerritorialDefence`) | **matches R7 design** |
| Rank-3 panel | Duplicated FPV cameo; GLA residue | 13 slots: drone/equipment Ukrainian + **3×** retail `Command_PurchaseScienceEmergencyRepair{1,2,3}` on base/Hrom/Mel; Zel swaps 3/6 to `Sustainment1/2`, slot 9 still `EmergencyRepair3` | Zel sustainment **partially** landed |
| Rank-8 panel | 2 slots (Himars, Air); DeepStrike2/Mobilise absent | **2/2** wired (`Himars`, `Air` only); `DeepStrike2` + `Mobilise` sciences exist, buttons **commented** | **matches R7** — bottom shelf still half-built |
| `SCIENCE_UkrDeepStrike` | On rank-3 via `Command_PurchaseScienceUkrDeepStrike` | still slot 14 rank-3 (`UkraineCommandSet.ini` 552, 577) | GLA-named button label retained |

### 2.2 Consumers vs no-ops

- **MotorPool:** gates `Ukr_GALightTank` (`Ukr-052:47`) — live, but T-64 is a **paid downgrade** vs Leopard
  on the same panel (`SCIENCE_UkrMotorPool` + `TruckArmor` 450 HP vs no science + `TankArmor` 480 HP on
  `Ukr_Command_ConstructUkrAbrams` slot 5). Round 7 §3.4 still true; architect ruling still open.
- **Artillery1/2:** sciences defined (`UkraineScience.ini` 152–166), **0** objects, buttons commented —
  tooltips lie if ever enabled without objects.
- **Mobilise:** science defined (`:299–305`), `OCL_UkrMobilise` **undefined** (grep: comment only) — Melnyk
  fantasy still unimplemented.
- **Hrom drone swarm ladder:** CC `UpgradeOCL` still keys `SCIENCE_RebelAmbush2/3` on base/Zel/Mel; **Hrom**
  alone uses `OCL_UkrDrones2/3` (`Ukr-009` CC). Inconsistent naming, functionally OK for Hrom.

### 2.3 Round 7 powers verdict — partial close

| R7 finding | R8 status |
|---|---|
| Liutyi inert (no gunner) | **`GattlingTemplateName = SpectreGunshipGattlingCannon` shipped** (`Ukr-065:82`) — static chain closed; **qa-lead launch still required** to confirm FX |
| Liutyi button Hrom-only | **unchanged** — `Ukr_Command_SpectreGunship` only `UkraineCommandSet.ini:354`; shortcuts only Hrom `:439`; Zel/Mel have module, **no** button; base `Ukr-005` **no** module |
| HIMARS GLA poison / voice | weapon → `Ukr_HimarsSalvoRocket`; `CreateObjectDie` poison removed (`Ukr-035:1202` comment); decal `Color` omitted (`UkraineOCL.ini:15–18`); **`InitiateSound = ScudStormInitiated` still** (`UkraineSpecialPower.ini:7`) — **E1 deferred** |
| Duplicate arms-dealer slot 3 | **fixed** — spy drone slot 3 restored in all six dealer sets (comments L163–164) |
| `GUI:UkrFeaturesUkraine` false "deep strike" | **fixed in shipped CSF** — parsed value: `"Drones and donated armour"` (`generals.csf`, 2026-11-30 02:43:33); Zel: `"Air defence and war economy"` |

---

## 3. OPEN design decisions — adjudication

| ID | Decision | **Recommendation** | One-line trade-off |
|---|---|---|---|
| **B3** (`queue\ROUND7-B3-E1.md`) | Zel Arms Dealer slot 5: `InflatableHimars` vs `UkrLightTank` (both sets + Delivered mirrors) | **APPROVE** the swap as written | Zel loses **one** of two HIMARS decoys but gains a real T-64 and **0** AI command-set gaps; decoys remain at slot 6 (T-72) + other templates' panels |
| **E1** (same queue) | `InitiateSound` → `AirRaidSiren` on HIMARS superweapon | **APPROVE** with **audio-lead** 30 s listen before merge | Removes the last cheap GLA audio tell on the signature weapon; risk is wrong mood if siren reads "nuclear" not "rocket" |
| Load-screen `GeneralPersona` (GAP R7 §2) | Replace 4 of 12 retail personas | **APPROVE IN PRINCIPLE** — architect publishes slot map + `StartsEnabled = yes` constraint before integrate | Fixes null portrait **only after** star texture fix; wrong persona locks faction out of picker |
| Soviet star emblem (GAP R7 §1) | Replace device in `ukr_cb_logo.tga` + `ukr_ui_factionpage.tga` | **APPROVE** art-director fix using existing `ukr_faction_emblem.tga` tryzub — **before** D6 palette re-bake (per `DECISIONS.md` D6) | 12 `PlayerTemplate`/`ControlBarScheme` consumers; wrong order delays both identity fixes |
| T-64 vs Leopard (`SCIENCE_UkrMotorPool` on `Ukr-052`) | Drop science gate **or** buff T-64 above Leopard | **RECOMMEND: drop `Science = SCIENCE_UkrMotorPool`** on `Ukr_GALightTank` | Frees rank-1 point for something that matters; trade-off is one fewer science consumer on paper |
| Round 7 pitch (narrow vs wide) | Narrow to recon/scout truth vs restore strike | **RECOMMEND narrow pitch until Liutyi wired on all templates + one qa launch** | `"Drones and donated armour"` CSF is now honest; wide pitch still over-promises for 3/4 generals |
| Rank-8 shelf completion | Wire `DeepStrike2` + `Mobilise` or delete sciences | **DEFER Mobilise** until `OCL_UkrMobilise` authored; **DEFER DeepStrike2** until rank-8 slot policy set (Foreign Aid still owns slot 13) | Half-empty shelf is ugly but honest; wiring no-ops is worse |

**Nothing in this table authorises integrator writes except B3/E1 once product owner nods — this file is the
architect sign-off for **B3** only.**

---

## 4. Roster holes (advertised vs buildable)

### 4.1 Producer gaps (measured)

```
tools\CheckAICommandSets.ps1  →  RESULT: FAIL — 2 gap(s)
  teamUkrWave2FastZelenskyy      Ukr_GALightTank  unreachable via Ukr_Zel_GLAArmsDealer*
  teamUkrWave2MixedZelenskyy     same
```

Human buildability matches: `Ukr_Command_ConstructUkrLightTank` appears on **base + Hrom** dealer slot 12
(`UkraineCommandSet.ini` 159, 188, 262, 289); **not** on Zel sets (209 = Shtab, no slot 12 tank) — see
comments L687–688.

### 4.2 Generals lacking distinct producers

| General | Unique producer slots vs base | Measured |
|---|---|---|
| Zelenskyy | Shtab (`:209`), F-16 aerodrome (`:406`), sustainment sciences | **No T-64** — B3 |
| Hrom | Bober (`:250`), Liutyi CC + shortcut (`:354`, `:439`), T-64 slot 12 | **Most differentiated** |
| Melnyk | Spy satellite shortcut only (`:447`) | Barracks **13/13 slots identical** to `Ukr_GLABarracksCommandSet` |

### 4.3 GLA residue in command sets (counts)

| Pattern | Count in `UkraineCommandSet.ini` |
|---|---|
| `Ukr_Command_ConstructGLA*` | **91** |
| `Ukr_Command_ConstructUkr*` / `Command_ConstructUkr*` | **52** |
| Barracks infantry buttons | still `GLAInfantryRebel/RPG/Terrorist/AngryMob/Hijacker/Saboteur` on **all** templates |

Round 7 "plays as GLA" verdict: **still structurally true** — Ukrainian units are additions, not replacements.

### 4.4 Advertised-but-dead (player-visible)

| Surface | Claim | Reality |
|---|---|---|
| Rank-3 tooltips | Artillery branch | **0** build buttons, sciences orphaned |
| `SCIENCE:UkrMobilise` | Mass mobilisation | science only; button commented; no OCL |
| Melnyk `GUI:UkrFeaturesMelnyk` | (not re-parsed this hour) | mechanics = base + portrait |
| Deep strike (Hrom) | Liutyi | INI mechanism likely live; **only Hrom** can click it |
| Challenge medallions | 12 textures on `PlayerTemplate` | **0** Challenge personas — dead in retail ZH |

---

## 5. Architect ownership — unowned or stale

Per `ORG.md` §3.2 / L10, the architect **owns** template fields, roster tiering, general identity, and the
decision record. Current gaps:

| Owned artifact | State | Blocker |
|---|---|---|
| **B3 decision** | was deferred in `queue\ROUND7-B3-E1.md` | **closed in §3** (this file) — integrator may apply on approval |
| **ChallengeMode persona strategy** | GAP R7 §2 traps documented, **no** architect slot map | integrator correctly afraid of picker delete |
| **Army picker / load portrait composition** | GAP R7 §6 #2, #4 — ruled "architect + art-director" | no written UI ruling; UI/shell designer still **(new)** in ORG |
| **Per-general `PreferredColor`** | 4 identical yellow lines (`UkrainePlayerTemplate.ini` 17,50,83,116) | no decision in `DECISIONS.md` |
| **Tier/T0–T3 build-order doc** | self-check in §3.2 requires it | not updated since gameplay waves; stale vs 71-file INI |
| **Melnyk identity package** | R7 §2.3 open | gameplay proposal needed; architect must accept/reject Mobilise scope |
| **Narrow faction pitch** | R7 §1.3 recommended | **not** recorded in `DECISIONS.md` (optional D8) |

**Stale:** `UkrainePlayerTemplate.ini` header comment (L6–9) still says "Remaining: powers shortcut bar = …"
— shortcut bar is shipped; comment is misleading for integrators.

---

## 6. Who acts next (design-derived, not merge orders)

| Priority | Action | Owner | Lane |
|---|---|---|---|
| 1 | Apply **B3** slot-5 swap on both Zel dealer sets | integrator | L3 |
| 2 | **E1** + audio sign-off | integrator + audio-lead | L4/L9-adjacent |
| 3 | Wire Liutyi to Zel/Mel CC sets + base CC module **or** record narrow pitch as D8 | architect → integrator | L10/L3 |
| 4 | Persona slot map for load portrait | architect → integrator | L10 |
| 5 | Drop T-64 science gate or buff | architect → integrator | L1 |
| 6 | Melnyk Mobilise package or strike Melnyk mobilisation text | gameplay → architect | L4 |

---

## 7. B3 recommendation (explicit)

**Sign off:** replace `Ukr_Command_ConstructInflatableHimars` with `Ukr_Command_ConstructUkrLightTank` in
**slot 5** of **`Ukr_Zel_GLAArmsDealerCommandSet`** and **`Ukr_Zel_GLAArmsDealerCommandSetDelivered`**
(same commit, mirror rule).

**Trade-off:** Zelenskyy keeps one T-72 decoy (slot 6) and loses a duplicate HIMARS inflatable; he gains the
faction's domestic light tank and AI teams `teamUkrWave2FastZelenskyy` / `teamUkrWave2MixedZelenskyy` go green.

**Do not** move the tank to slot 12 without removing Shtab — slot 12 is Zel's unique building identity.

---

*Measured objects via 71-shard tree; do not hardcode `UkraineFaction.ini`. No product INI written this round.*