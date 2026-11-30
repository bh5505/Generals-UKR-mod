# TEXT-LEAD — round 8 (read-only CSF / localisation audit)

**Author:** Text & Localisation (lane L5)  
**Date:** 2026-11-30  
**Branch:** `cursor/org-audit-round8-eb88`  
**Baselines:** `TEXT-LEAD-ROUND7.md`, `TEXT-LEAD-20261129-ROUND6.md`  
**Evidence dump:** `mod/work/review-ring/round8/csf-r8-live.tsv` (fresh parse of live CSF)  
**No edits:** `generals.csf` untouched; no game launch.

---

## Headline

**Automated text gates are GREEN (0 player-reachable GLA-identity hits; 0 missing overlay keys), but Round 7’s advert-vs-build defects are mostly still open — only the base faction `Features` line was corrected in L5 since Round 6.**

| Layer | Round 7 claim | Round 8 measurement |
|---|---|---|
| Gate `CheckTextCoverage` | CLEAN | **CLEAN** (re-run 2026-11-30, absolute paths) |
| Reachable foreign-faction strings | 0 | **0** (251 computed reachable labels) |
| Object `DisplayName` resolution | PASS (54 objects) | **PASS** — 54 objects, **42** distinct rendered names, **0** unresolved/foreign (manual parse of split `Ukr-NNN_*.ini` + live dump) |
| “Every string promises what the build does” | 10 lies; 6 fixed | **~8 substantive mismatches remain** (bios, features, mobilisation tooltip, pickup HMG, Igla spawner name, latent science copy) |

**Residual player-reachable GLA-string count (gate definition): `0`.**

---

## 1. CSF file health

| Metric | Value |
|---|---|
| Labels | 6 801 (header matches record count) |
| Size | 980 447 bytes |
| SHA256 | `AEE352D24A76A4DA131D581E65ED99AC86F66E0CCC9B4B00E38302FEE173CDB0` |
| Parse | `exactEnd=True` (`CheckTextCoverage` PASS) |

**Stale artefact warning:** `review-ring/csf-dump-live.tsv` still shows `GUI:UkrFeaturesUkraine → Drones and deep strike`. That dump predates the Round 7 L5 edit. **Trust `csf-r8-live.tsv` or a fresh `CheckTextCoverage -DumpOut`, not an old TSV mtime.**

### 1.1 Missing keys

`CheckTextCoverage`: **357** distinct label tokens referenced under `mod/uk/Data/INI/**` → **0** absent from CSF.

### 1.1 Player-reachable GLA / foreign identity

`CheckTextCoverage` foreign-pattern scan over **251** reachable labels → **0 hits**.

Supplementary: **0** hits on all `OBJECT:/CONTROLBAR:/SCIENCE:/GUI:/TOOLTIP:` keys with `Ukr` prefix in the full table (6 801 labels).

Retail-only strings (e.g. `GUI:BioNameEntry_Pos6 → Dr. Thrax`) remain in the file; they are not reachable in a Ukraine skirmish per the gate’s graph.

### 1.3 Placeholder / `MISSING:` labels

| Key | Text | Reachable? |
|---|---|---|
| `INI:MissingDisplayName` | `MISSING DisplayName for Object '%S'` | Engine fallback; not Ukraine overlay |
| `OBJECT:AngryMobNexus` | `<<ANGRY M0B>>` | Retail angry-mob class; **not** used by Ukraine build button (see §3) |

No `TODO` / `Lorem` in overlay-referenced labels.

### 1.4 ANGRY MOB class (text angle)

- **Live Ukraine button** `Ukr_Command_ConstructGLAInfantryAngryMob` → `CONTROLBAR:ConstructUkrMobilisationPoint` / `ToolTipUkrMobilisationPoint` (Ukrainian copy present).
- **INI object** remains `Ukr_GLAInfantryAngryMob` (MOB_NEXUS retail twin) — gameplay/architect issue; L5 strings are rebranded but tooltip **claims a mobilisation spawner** the object does not implement (unchanged from Round 7 `ARCHITECT-ROUND7.md`).
- Retail keys `OBJECT:AngryMob`, `CONTROLBAR:ConstructGLAInfantryAngryMob` still in CSF; **not** on Ukraine command sets → gate-clean.

---

## 2. DisplayName / tooltip coverage vs Round 7 GREEN

Round 7 reported gate-green coverage: all objects named, no reachable GLA residue. **Round 8 confirms that narrow claim:**

```
CheckTextCoverage: 54 objects with DisplayName; 94 buttons with TextLabel+DescriptLabel
Manual object scan: 54/54 resolve; 0 foreign faction words; 42 distinct player-visible names
```

**What GREEN does *not* mean (still true in Round 8):**

| Defect | Evidence | Owner |
|---|---|---|
| Igla Post spawns **“Stinger Soldier”** | `Ukr-031_Ukr_GLAStingerSite.ini:455` `SpawnTemplateName = GLAInfantryStingerSoldier`; CSF `OBJECT:StingerSoldier` unchanged | **L1** (spawn template / display) |
| Pickup sells **“Heavy machine gun”** | `ToolTipUkrPickup` in CSF; `Ukr-057` — no `Weapon=` (Round 7 §9) | **L1 or L5** after gameplay shot |
| Mobilisation tooltip promises forward-pushed infantry | CSF ok; object is MOB_NEXUS renamed | **L1 / architect** |
| `ToolTipConstructUkrLightTank` “Cheap enough to lose” at **900** cr T-64 | `csf-r8-live.tsv` | **L5** if price stands |

Round 6’s **Stinger Soldier** finding was an INI spawn, not a missing CSF key — it remains the highest-impact **player-visible GLA word** that can still appear in-match, and it is **outside** `CheckTextCoverage` reachability (spawned retail object, not overlay-authored).

---

## 3. Faction select, academy, onboarding

### 3.1 General picker (always reachable)

| Key | Current text (live CSF) | Round 7 accuracy verdict | Round 8 |
|---|---|---|---|
| `TOOLTIP:UkrBioUkraine` | Two jets, no navy… | Accurate | Unchanged ✅ |
| `GUI:UkrFeaturesUkraine` | **Drones and donated armour** | Was “deep strike” — **fixed R7** | ✅ vs `csf-dump-live` stale |
| `TOOLTIP:UkrBioZelenskyy` | Air defence and national will… | Accurate bio | Unchanged ✅ |
| `GUI:UkrFeaturesZelenskyy` | Air defence and war economy | **No economy mechanic** | Still false ❌ |
| `TOOLTIP:UkrBioHrom` | Machines instead of men… | Fully true | Unchanged ✅ |
| `GUI:UkrFeaturesHrom` | Unmanned systems | Accurate | Unchanged ✅ |
| `TOOLTIP:UkrBioMelnyk` | More infantry, sooner… | **False** (no cost/time modifiers) | Still false ❌ |
| `GUI:UkrFeaturesMelnyk` | Mass mobilisation | **No mobilise OCL wired** (architect R8) | Still over-promises ❌ |

`ISSUES-CATALOGUE` #14 (five faction-select tips / B-05): **DONE** — strings present; not re-opened.

### 3.2 Academy (rank science panels)

Ukrainian copy exists for the **authored** science tree (`ToolTipUkrTerritorialDefence`, `Recon`, `Salvage`, `MotorPool`, drone branch, equipment licences, sustainment ladder, etc. — see `csf-r8-live.tsv` ~7899–7937).

**Onboarding gap (identity, not missing CSF):** base/Hrom/Melnyk rank-3 panels still sell retail **`Command_PurchaseScienceEmergencyRepair1/2/3`** (neutral “Emergency Repair” strings, not GLA-named) per `UkraineCommandSet.ini:537–553`. Zelenskyy template uses `Ukr_Command_PurchaseScienceSustainment1/2` instead (`:562–577`). This is a **product/onboarding consistency** issue: three generals see vanilla repair sciences while Zel sees Ukrainian sustainment wording.

Latent sciences (`ToolTipUkrArtillery1/2`, etc.) have copy but remain **unsellable** (Round 7 T8) — not a missing-key problem.

---

## 4. `ISSUES-CATALOGUE.md` — text-related rows still open

| # | Report | Text relevance | Status |
|---|---|---|---|
| 4 | Click-portrait GLA | UI texture, not CSF | held A-12e |
| 10 | Palace upgrades feel GLA | **B-09** — upgrade names/tooltips + Anthrax re-theme | in flight |
| 11 | Winter coats vs worker shoes | CSF **present** (`UPGRADE:UkrWinterCoats`, `ToolTipUpgradeUkrWinterCoats`); button on Officers' House set | **text landed**; B-09 palace re-theme (#10) still in flight |
| 18 | Map side budget / placeholder strings | map CSF, not faction overlay | backlog |
| 20 | Pale/samey icons | art, not L5 | part fixed |
| 38 | Sokol hero portrait + tooltip pronouns | **B-07** | in flight |

Audio (#12) and worker *models* (#8) are out of L5 scope but affect perceived “GLA-ness.”

---

## 5. Tools — monolith path hardcoding (text lane)

| Tool | Monolith / dev-machine path? | Round 8 on Linux VM |
|---|---|---|
| `CheckTextCoverage.ps1` | Uses relative defaults | **Works** with `-CsfPath` / `-IniDir` absolute paths; fails with repo-relative default if CWD wrong |
| `CsfEdit.ps1` / `CsfVerify.ps1` | No `UkraineFaction.ini` hardcode | OK |
| `CsfDump.ps1` | Path param only | OK |
| `CheckDisplayNames.ps1` | Defaults `C:\Users\libby\Default Project\...`; invokes `CsfDump.ps1` at same hardcoded root | **BROKEN** here (`$env:TEMP` null + wrong `CsfDump` path) — false **54× UNRESOLVED** |
| `ApplyTextRetarget.ps1` | Sim overlay still walks `Object\UkraineFaction.ini` | Legacy; faction is split — use `IniSource.ps1` pattern for audits |

**Recommendation (report-only):** align `CheckDisplayNames.ps1` with `CheckTextCoverage` (inline CSF reader or repo-relative `CsfDump` + `$env:TMPDIR` fallback). Until then, do not treat its FAIL output on cloud agents as product truth.

---

## 6. Delta vs Round 7 baseline

| Item | Round 7 end state | Round 8 |
|---|---|---|
| CSF bytes / label count | 980 447 B, 6801 labels | **Identical counts**; SHA matches post-R7 tree |
| `GUI:UkrFeaturesUkraine` | Fixed off “deep strike” | **Confirmed** `"Drones and donated armour"` in live CSF |
| Gate CLEAN | Yes | **Yes** |
| Advert-vs-build lies | 4 routed to L1/L3 + L5 judgement | **Unchanged** except Features line; Melnyk/Zel/features/mobilisation/pickup/Igla spawner still listed in §2–§3 |
| Proposed `CheckLabelConsumers` gate | Not shipped | Still absent |

---

## 7. Routed actions (no L5 writes this cycle)

| Priority | Lane | Action |
|---|---|---|
| P0 | L1 | Repoint Igla `SpawnTemplateName` to a Ukrainian infantry template (or new object + `OBJECT:` key) — eliminates in-match **“Stinger Soldier”** |
| P1 | L5 | Reword `TOOLTIP:UkrBioMelnyk`, `GUI:UkrFeaturesMelnyk`, `GUI:UkrFeaturesZelenskyy` **or** ship mechanics Melnyk/Zel adverts claim |
| P1 | L1/L5 | Mobilisation: fix nexus behaviour **or** narrow `ToolTipUkrMobilisationPoint` |
| P2 | L1/L5 | Pickup weapon vs tooltip |
| P2 | integrator | `CheckDisplayNames.ps1` portability |
| P3 | L5 | B-09 CSF when upgrade package lands (#10–11) |

---

## 8. Reproduce (read-only)

```bash
cd /agent/repos/generals-ukr-mod
powershell -NoProfile -ExecutionPolicy Bypass -File tools/CheckTextCoverage.ps1 \
  -CsfPath /agent/repos/generals-ukr-mod/mod/uk/Data/English/generals.csf \
  -IniDir /agent/repos/generals-ukr-mod/mod/uk/Data/INI \
  -DumpOut /agent/repos/generals-ukr-mod/mod/work/review-ring/round8/csf-r8-live.tsv
# Expect: RESULT: CLEAN; reachable label set: 251; 0 foreign hits
sha256sum mod/uk/Data/English/generals.csf
# Expect: aee352d24a76a4da131d581e65ed99ac86f66e0ccc9b4b00e38302fee173cdb0
```

---

## 9. Verdict

> **GREEN on identity gates, YELLOW on truth-in-advertising.**  
> Round 7’s coverage claim holds statically; the friend-facing risk is unchanged: false general cards, a mobilisation tooltip that describes a different unit class, GLA-named Igla crew, and B-09 upgrade text still in flight.

**Measurable residual GLA in player-reachable strings: `0`.**  
**Measurable in-match GLA risk not covered by the gate: ≥1 (`Stinger Soldier` spawn).**