# GAMEPLAY ROUND 8 — static re-audit (read-only)

**Author:** gameplay engineer (auditor). **Branch:** `cursor/org-audit-round8-eb88`. **Date:** 2026-11-30.  
**Scope:** live `mod\uk\Data\INI` only. No `Generals.exe`. No L1/L2/L3 product writes.

---

## HEADLINE

**HIMARS combat chain is fixed at the mechanism layer (weapon, poison, goo, death FX); GLA tells remain on audio, targeting art, and some armor/enum names. Skirmish AI still cannot order units (empty script library per Round 7). Zelenskyy’s T-64 gap is the last `CheckAICommandSets` FAIL (2 teams). Cycle-002 combat blacks are mostly improved but Technical and Sokol still `CAN_ATTACK` with no `WeaponSet`.**

**HIMARS status (one line):** **PARTIALLY FIXED** — `P2-HIMARS-DEGLA` / v2.27 rack is live; residual GLA is cosmetic/audio/enum, not poison or ScudStormWeapon.

---

## 1 — HIMARS battery: weapon / death / poison / decal / goo (vs Round 6–7)

| Layer | Round 6–7 (GAP-OFFICER) | Round 8 (live `Ukr-035`) | Verdict |
|---|---|---|---|
| Primary weapon | `ScudStormWeapon` → Scud missile + poison paths | `Weapon = PRIMARY Ukr_HimarsSalvoRocket` @ `mod/uk/Data/INI/Object/Ukr-035_Ukr_HimarsBattery.ini:1135` | **FIXED** |
| Death poison | `CreateObjectDie` → `OCL_PoisonFieldMedium` | Block removed; comment documents why @ `:1202-1206` | **FIXED** |
| Rocket poison | `ScudStormMissile` FireOCL ×2 | Projectile is `TomahawkMissile` via `UkraineWeapon.ini:583`; grep `FireOCL` in weapon block = 0 live | **FIXED** |
| Green goo bones | 72 × `ScudStormBuildingGoo` | `Select-String ScudStormBuildingGoo` = **0**; `ParticleSysBone` count 116 (steam/smoke only) | **FIXED** |
| Death FX | Bio-bomb flare | `DeathFX = WeaponFX_TomahawkMissileDetonation` @ `Ukr-035:1207-1209` | **FIXED** |
| Salvo rack timing | Held `ClipSize=1` | `ClipSize = 9`, `PreAttackType = PER_CLIP`, nine `ScatterTarget` @ `UkraineWeapon.ini:574-618`; `NumberOfShots = 9` @ `UkraineOCL.ini:7` | **FIXED (static)** — no in-match timing proof |
| Reticle colour | GLA green RGB | `Color` key **deleted** @ `UkraineOCL.ini:15-18` (player colour) | **FIXED** |
| Reticle **texture** | `SCCScudStorm_GLA` | Still @ `UkraineOCL.ini:10` | **OPEN (L8 / integrator texture swap)** |
| Initiate sound | GLA siren class | `InitiateSound = ScudStormInitiated` @ `SpecialPower/UkraineSpecialPower.ini:7` | **OPEN (L9 audio; P2 doc E1)** |
| Power enum / comments | SCUD semantics | `Enum = SPECIAL_SCUD_STORM` @ `UkraineSpecialPower.ini:5`; cage armor `GLAUpgradedStructureArmorTough` @ `Ukr-035:1149` | **OPEN (low gameplay risk)** |
| Visual shell | UKRH1SCUD / `UBScudStrm_*` anims | Unchanged in draw module @ `Ukr-035:14+` | **ART (L6/L7)** — not re-audited here |

**Cross-check:** `mod/work/queue/done/P2-HIMARS-DEGLA.md` matches the tree. Grep over `mod/uk/Data/INI`: `ScudStormWeapon` = 0 in code; `ScudStormBuildingGoo` = 0; `OCL_PoisonField` only in comments.

---

## 2 — Sciences and upgrades (own vs GLA; dead purchases; `RequiredScience`)

| Topic | Evidence | Status |
|---|---|---|
| Dual intrinsic roots | `IntrinsicSciences = SCIENCE_GLA SCIENCE_Ukr` on all four templates @ `PlayerTemplate/UkrainePlayerTemplate.ini:18,51,84,117` | **BY DESIGN** (`UkraineScience.ini:43-47` salvage crate rule) |
| Own science tree | 21+ `SCIENCE_Ukr*` blocks in `Science/UkraineScience.ini`; rank panels `Ukraine_SCIENCE_Ukr_CommandSetRank1/3/8` @ `CommandSet/UkraineCommandSet.ini:501+` | **SHIPPED** (replaces stale “all GLA rank” reports) |
| Top-level `RequiredScience` no-op | Grep `^\s*RequiredScience` under `Object/Ukr-*.ini` = **0** | **PASS** |
| Nested `RequiredScience` | Example: `RequiredScience = SCIENCE_UkrDrone1` inside `SpecialPower Ukr_SuperweaponRally` @ `UkraineSpecialPower.ini:19` | **CORRECT nesting** |
| Purchasable upgrade reactors | `CheckBalance.ps1` → `PASS [DEAD-001] Every purchasable upgrade has at least one reacting module` (2026-11-30 run) | **Improved vs cycle-002 “6 dead money”** |
| Unused upgrade definition | `WARN [DEAD-002] Upgrade_UkrSalvage` defined, never sold/consumed | **OPEN** — gameplay proposes Black Market slot + science gate; integrator writes L2/L4 |
| Black Market GLA slots | Live set is Ukrainian buttons @ `UkraineCommandSet.ini:295-304` (not the commented GLA list @ `:710-716`) | **FIXED** vs Round 7 comments |

---

## 3 — Skirmish AI (build lists, `Script not defined`, factory blocks, Zelenskyy T-64)

| Claim | Round 7 / RED-TEAM | Round 8 static |
|---|---|---|
| Build lists exist | `SkirmishBuildList Ukraine` @ `AIData/UkraineAIData.ini:145+`; four general variants @ `:220/:321/:422` | **CONFIRMED** |
| `InitiallyBuilt` experiment | Fixed CC autobuild (see `GAMEPLAY-ROUND7.md` §1-F) | Still `InitiallyBuilt = No` on structures @ `UkraineAIData.ini:150` (CC uses `AutomaticallyBuild = Yes`) — **unchanged, experiment outcome stands** |
| `Script not defined` | Ukraine SCB holds **1 script** vs GLA **320**; every `OnCreate` misses (`RED-TEAM-ROUND7.md` §THE SINGLE MOST DAMNING FINDING) | **NOT RE-TESTED** (no new transcript). **No INI change** visible that would populate Ukraine script libraries → **still OPEN (L11 gameplay)** |
| Factory-blocked teams | Round 7: 8 → 6 teams after IB experiment; 3 teams still blocked | `CheckAICommandSets.ps1` (2026-11-30): **FAIL 2 gaps** (down from 8 in Round 7) — both **Zelenskyy** + `Ukr_GALightTank` |
| Zelenskyy T-64 (ROUND7-B3-E1) | No free Arms Dealer slot | `Ukr_Zel_GLAArmsDealerCommandSet` slots 1–14 full @ `UkraineCommandSet.ini:197-218`; comment @ `:687-688` documents **B3 NOT applied** |

**Zelenskyy gap (file:line):**

```
UkraineCommandSet.ini:197-218   — no Ukr_Command_ConstructUkrLightTank
UkraineCommandSet.ini:159,188,262,289 — base/Hrom sets **do** sell T-64 at slot 12
CheckAICommandSets.ps1 output   — teamUkrWave2FastZelenskyy, teamUkrWave2MixedZelenskyy
```

---

## 4 — Combat-correctness blacks (ORG cycle-002)

Cycle-002 table (`mod/work/ORG.md:326-327`): *“3 units cannot fight; Technical has no body; Liutyi is a repair drone; 6 upgrades are dead money”*.

| cycle-002 item | Round 8 |
|---|---|
| Liutyi “repair drone” / zero damage | `GattlingTemplateName = SpectreGunshipGattlingCannon` @ `Ukr-065_Ukr_Liutyi.ini:82` (fix note `@ :76-80`) | **LIKELY FIXED (static)** — needs one power fire in-game |
| Technical “no body” | `Body = ActiveBody` @ `Ukr-057_Ukr_GAVehicleTechnical.ini:90` | **FIXED** |
| Technical cannot fight | `KindOf` includes `CAN_ATTACK` @ `:88`; **no `WeaponSet`**; turret references `PRIMARY` @ `:106` | **STILL BLACK** |
| 3 units cannot fight | `CAN_ATTACK` ∧ no `WeaponSet`: `Ukr-050_Ukr_Sokol.ini`, `Ukr-057_Ukr_GAVehicleTechnical.ini` (+ `Ukr-049` saboteur = sabotage-only by design) | **2 regressions remain** (Sokol, Technical) |
| 6 dead upgrades | `CheckBalance` DEAD-001 **PASS**; DEAD-002 salvage orphan only | **Mostly FIXED** |

`CheckCombatWiring.ps1`: **PASS** (2026-11-30). `CheckCombatModules.ps1`: **not run** (tool hardcoded Windows path to retail `SoundEffects.ini`).

---

## 5 — Radar / buildability (cycle-002 gaps)

| Domain | cycle-002 | Round 8 |
|---|---|---|
| Radar | “0 `RadarUpdate`” | `RadarUpdate` + `RadarUpgrade` on all four command centres @ e.g. `Ukr-005_Ukr_GLACommandCenter.ini:722-726` (+ Zel/Hrom/Melnik CC files) | **FIXED (static)** |
| Radar van button | GLA scan upgrade | Slot 5 retired in comments @ `UkraineCommandSet.ini:420-421`; `Upgrade_GLARadarVanScan` only in stale comment block @ `:715` | **FIXED in sets** |
| Buildability (README Abrams/Patriot) | Advertised unbuildable | `Ukr_Command_ConstructUkrAbrams` @ `UkraineCommandSet.ini:152,183`; Patriot on CC sets @ `:25,41,61,81` | **STALE catalogue** — both reachable from command sets (prereq/science issues may remain; not re-run `CheckReachability` — tool failed on missing `C:` drive in this VM) |

---

## 6 — Ranked open items (propose vs integrator)

| P | Item | Owner propose | Integrator write |
|---|---|---|---|
| **P0** | Ukraine skirmish script library (clone/rename GLA attack scripts or author `Ukr_*` behaviours) | **gameplay** L11 `AIData` + script map spec | **gameplay** ships `.scb` / map bundles per lane rules |
| **P1** | Zelenskyy T-64: free slot or displace decoy (`B3` per `UkraineCommandSet.ini:687-688`) | **gameplay** documents slot trade-off | **integrator** L2 `Ukr_Zel_GLAArmsDealerCommandSet*` |
| **P1** | `Ukr_GAVehicleTechnical` weaponsets (retail three-chassis pattern per `Ukr-057:47-59`) | **gameplay** diff in proposal | **integrator** L1 |
| **P1** | `Ukr_Sokol` `WeaponSet` (1500 cr, `CAN_ATTACK`, no gun — `Ukr-050` has no `WeaponSet`) | **gameplay** | **integrator** L1 |
| **P2** | HIMARS `InitiateSound` → `AirRaidSiren` (or Ukrainian equivalent) | **audio-lead** + **gameplay** cites `P2-HIMARS-DEGLA.md` E1 | **integrator** L4/L9 |
| **P2** | HIMARS delivery decal texture off `SCCScudStorm_GLA` | **art-director** | **integrator** L8 mapped image / OCL texture |
| **P2** | Sell/consume `Upgrade_UkrSalvage` or drop definition | **gameplay** | **integrator** L4 + L2 Black Market |
| **P3** | Rename `Ukr_Command_ConstructGLAScudStorm` button id (builds `Ukr_HimarsBattery` @ `UkraineCommandButton.ini:67-69`) | **gameplay** (cosmetic grep hygiene) | **integrator** L2/L3 if renamed |
| **P3** | CSF still says “six-rocket” salvo while OCL = 9 (`csf` grep `ToolTipUkrHimars*`) | **text-lead** | **text-lead** L5 |

---

## 7 — Evidence log (commands run this audit)

| Command | Result |
|---|---|
| `tools/CheckAICommandSets.ps1` | FAIL — 2 gaps (Zelenskyy + `Ukr_GALightTank`) |
| `tools/CheckBalance.ps1` | DEAD-001 PASS; DEAD-002 WARN `Upgrade_UkrSalvage`; INTEGR-001 many `Command_Sell` undefined (harness `C:` path — treat as env noise) |
| `tools/CheckCombatWiring.ps1` | PASS |
| `rg ScudStormBuildingGoo mod/uk` | 0 code hits |
| `rg 'Weapon = PRIMARY' Ukr-035` | `Ukr_HimarsSalvoRocket` @ :1135 |

---

## 8 — Catalogue alignment

- `ISSUES-CATALOGUE.md` has no dedicated HIMARS row; HIMARS is **closed at mechanism** via `P2-HIMARS-DEGLA` but **not closed at player-perception** (sound + decal + CSF shot count).
- `GAP-OFFICER-ROUND7.md:418` “Signature superweapon RED unchanged” → **downgrade to AMBER** on combat/poison; **remain RED** on audio/decal until P2 items land.

---

*End Round 8 gameplay audit.*