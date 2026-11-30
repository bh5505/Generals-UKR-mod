# INTEGRATOR — review round 8 (read-only integration-debt audit)

**Date:** 2026-11-30  
**Agent:** Integration Engineer (auditor)  
**Branch:** `cursor/org-audit-round8-eb88`  
**Baselines:** `mod/work/review-ring/INTEGRATOR-2026-11-29-ROUND6.md`, `mod/work/queue/done/*`, `mod/work/queue/ROUND7-B3-E1.md`, `mod/work/queue/AUDIO-MUSIC-SCRIPT-L4.txt`  
**Constraints honoured:** no merges, no product INI edits, no deploy, no game launch.

---

## HEADLINE

**Queue residue is 2 integration-facing packages (plus `README.md`), not 0 — both self-declare blocked/deferred.**  
**Model debt on disk is flat vs round 6 / v2.31 handoff: 463 produced, 433 referenced in split faction INI, 30 orphan `.w3d`; `mod/dist/UkraineMod.big` is absent on this VM so deployed/packed counts are not re-measured here.**  
**Split faction is healthy (71 `Ukr-NNN_*.ini`, no monolith); 54 maintainer scripts still hardcode `UkraineFaction.ini` without `IniSource.ps1`.**  
**Round 7 L1/L2/L3 packages P1–P3 are merged on disk; B3 (Zelenskyy T-64) and E1 (superweapon EVA) remain open per `ROUND7-B3-E1.md`.**  
**Gate suite wires 54 scripts via `Run-GateSuite.ps1` (62 `Check*.ps1` on disk, 13 excluded, 0 unaccounted); 29 wired gates have `-SelfTest`, 25 do not — last claimed full-suite green was v2.31 pack (40/40), but `CheckAICommandSets` now fails by design (2 gaps).**

---

## 1. Queue residue (`mod/work/queue/`, excluding `done/`)

| File | Age (authored / mtime) | Lane | Status | Why blocked or deferred |
|---|---|---|---|---|
| `AUDIO-MUSIC-SCRIPT-L4.txt` | 2026-11-29 (audio-lead); tree mtime 2026-11-30 | L4-adjacent — `Data/Scripts/SkirmishScripts.scb` (not L9; no ORG writer) | **Blocked** | In-match music requires `MUSIC_SET_TRACK` script branches; `DumpScbScripts.ps1` cannot parse shipped SCB (`unknown value type 48`); no byte-identical round-trip gate for `PlayerScriptsList`; asymmetric risk to AI/skirmish data. Load-screen fix (`UkrTheme` in `PlayerTemplate`) already on disk — in-match work deferred to a script round with proof. |
| `ROUND7-B3-E1.md` | 2026-11-29 (integrator); tree mtime 2026-11-30 | **B3:** L3 (`CommandSet`); **E1:** L4-adjacent (`SpecialPower` + audio decision) | **Deferred** | **B3:** Zelenskyy Arms Dealer sets full — only fix is spend duplicate slot-5 HIMARS decoy for `Ukr_Command_ConstructUkrLightTank`; needs **architect** sign-off (player-visible trade). **E1:** swap `ScudStormInitiated` → `AirRaidSiren` in `UkraineSpecialPower.ini:7` needs **audio-lead** approval; not in approved list from P2. |
| `README.md` | — | Meta | N/A | Merge-queue protocol doc (`ORG.md` §2.1); not a package. |

**`done/` (6 packages, not blocking freeze):** `AUDIO-MUSIC-L4.txt`, `AUDIO-VOLUNTEER-L1.txt`, `GAMEPLAY-ROUND7.md`, `INTEGRATOR-v2.31-HANDOFF.md`, `P1-ARMSDEALER-SLOTS.md`, `P2-HIMARS-DEGLA.md`, `P3-DEPLOY-PARITY.md`.

---

## 2. Integration debt — models

Measured with `tools/IniSource.ps1` → `Resolve-FactionIni` over `/agent/repos/generals-ukr-mod/mod/uk/Data/INI/Object` (Linux paths).

| Metric | Count | Path / method |
|---|---:|---|
| **Produced** (`.w3d` on disk) | **463** | `mod/uk/Art/W3D/*.w3d` |
| **Referenced** (unique `Model =` in faction INI) | **437** | 71 split object files |
| **Produced ∧ referenced** | **433** | intersection |
| **Orphan produced** (shipped art, no `Model =`) | **30** | same as round 6 narrative (CC footprint variants, Liutyi attack states, `_D` damage meshes) |
| **Referenced, no file** | **3** | likely retail-only model names — not unresolved UKR meshes |
| **Deployed / in `.big`** | **not probeable here** | `mod/dist/UkraineMod.big` **missing** on this environment. v2.31 handoff (`done/INTEGRATOR-v2.31-HANDOFF.md`) reported **463/463** in pack with **0** referenced-but-not-packed; re-verify on a machine with `mod/dist/` after `Freeze-And-Pack` / `BigPack.ps1` (**absolute `-OverlayDir`** per `AGENTS.md`). Do **not** byte-grep INI inside `.big`. |

**Orphan policy unchanged:** parked meshes inflate archive size; engine does not load unreferenced names. `release` / art-director decide relocate vs ship.

---

## 3. Split-faction INI health

| Check | Result |
|---|---|
| `Ukr-NNN_*.ini` count | **71** (`Ukr-000_Prologue.ini` … `Ukr-070_Ukr_Minefield.ini`) |
| Monolith `UkraineFaction.ini` in tree | **Absent** (expected post-split) |
| `SplitFactionIni.ps1 -SelfTest` | **Not run green on this VM** (`$env:TEMP` null → self-test abort). Split tree is present; round-trip proof still belongs on the author Windows host. |
| Resolver | **`tools/IniSource.ps1`** — gates that dot-source it: **17** scripts (e.g. `ValidateFaction.ps1`, `CheckSubObjects.ps1`, `CheckModuleSemantics.ps1`, …) |

**Tools still assuming monolith path** (hardcoded `UkraineFaction.ini` default, **no** `IniSource` / `Read-FactionIni`): **54** scripts under `tools/`, including bisect/legacy writers (`BisectObjects.ps1`, `ModGen.ps1`, `IntegrateArt.ps1`, `ValidateCommandSets.ps1`, many `A19-*`, …). **Risk:** any manual run on Linux or post-split tree without `-Ini` directory override hits wrong path (`ValidateFaction` throws on `C:\Users\libby\...` here). **Production gates** increasingly use resolver; **one-off maintainer tools** do not.

**ORG.md §2.1 note:** lane table still names single `UkraineFaction.ini`; operational truth is **L1 = `Ukr-NNN_*.ini` set** (integrator still sole writer).

---

## 4. Open Round 7 L1 / L2 / L3 debts

| Item | Lane | Round 7 package | On-disk state (this tree) | Open? |
|---|---|---|---|---|
| **HIMARS de-GLA** | L1 + weapon | `done/P2-HIMARS-DEGLA.md` | `UkraineWeapon.ini`: `Ukr_HimarsSalvoRocket` uses `FireSound = TomahawkWeapon`; comments document rejected `HIMARSLaunch` | **Closed on disk** |
| **Arms Dealer slots** (spy drone restore, decoy moves, Hrom T-64) | L3 | `done/P1-ARMSDEALER-SLOTS.md` | `UkraineCommandSet.ini`: slot 3 = `ConstructUkrSpyDrone` on all six sets; base/Hrom decoy at slot 9; Hrom slot 12 = light tank; Zel slot 5 still **inflatable HIMARS** (intentional pending B3) | **Closed except Zel tank slot** |
| **Deploy parity** | process / release | `done/P3-DEPLOY-PARITY.md` | Documents mid-merge deploy risk; no INI debt | **Process debt for `release`**, not integrator queue |
| **B3 — Zelenskyy `Ukr_GALightTank`** | L3 | `queue/ROUND7-B3-E1.md` | `CheckAICommandSets.ps1` → **`RESULT: FAIL - 2 command-set gap(s)`** (`teamUkrWave2FastZelenskyy`, `teamUkrWave2MixedZelenskyy`) | **OPEN — deferred** |
| **E1 — superweapon `InitiateSound`** | L4-adjacent | `queue/ROUND7-B3-E1.md` | `mod/uk/Data/INI/SpecialPower/UkraineSpecialPower.ini:7` still **`ScudStormInitiated`** | **OPEN — needs audio-lead** |

No additional Round 7 L1/L2/L3 manifests remain outside `done/` except B3/E1 in `ROUND7-B3-E1.md`.

---

## 5. Gate suite inventory (`tools/Run-GateSuite.ps1`)

Static parse of suite definition + `tools/Check*.ps1` on disk (2026-11-30).

| Bucket | Count |
|---|---:|
| `Check*.ps1` on disk | **62** |
| **Wired** in `Run-GateSuite.ps1` | **54** (includes `ValidateFaction`, `ValidateBuildable`, `ValidateCommandSets`, `IniSanity`, `Resolve-TeamConditions`) |
| **Excluded** (documented, not run) | **13** |
| **Unaccounted** `Check*.ps1` | **0** |

### 5a. Wired gates — `-SelfTest` coverage

| | Count |
|---|---:|
| Wired **with** `-SelfTest` (or `Invoke-SelfTest`) | **29** |
| Wired **without** `-SelfTest` | **25** |

**Wired, no `-SelfTest` (25):**  
`CheckSubObjects`, `ValidateFaction`, `ValidateBuildable`, `ValidateCommandSets`, `CheckTextCoverage`, `CheckCombatModules`, `CheckCombatWiring`, `CheckShipHygiene`, `IniSanity`, `CheckObjectFields`, `CheckDuplicates`, `CheckDisplayNames`, `CheckUiRefs`, `CheckReferences`, `CheckEvaBlocks`, `CheckMappedImageLoadPath`, `CheckMappedImageRects`, `CheckWndRefs`, `CheckRetailTwins`, `CheckOrphans`, `CheckBigPayloads`, `CheckUnknownBlocks`, `CheckDrawStates`, `CheckImageSources`, `CheckIndexTokens`.

### 5b. Excluded from suite (13)

`CheckDeployParity`, `Check-CellFraming`, `Check-QaCapKeyGate`, `Check-StartBuildingBlocks`, `CheckPolyArgs`, `Check-BlankCameo`, `CheckSelectPortraits`, `CheckPortraitRender`, `CheckTgaRowOrder`, `CheckSheetNotStale`, `CheckUndefinedVars`, `CheckBkx`, `CheckBigIntegrity` — reasons in `Run-GateSuite.ps1` header (deploy-state, false positive, diagnostic-only, or needs `.big`).

### 5c. PASS claims vs live red

| Source | Claim |
|---|---|
| `done/INTEGRATOR-v2.31-HANDOFF.md` | After pack: **40 gates, 40 PASS** on Windows tree with `UkraineMod.big` present |
| **This audit run** | `CheckAICommandSets.ps1` → **FAIL (2 gaps)** — gate is **wired** in current `Run-GateSuite.ps1` with explicit comment that red is honest for B3 |
| **This VM** | Full `Run-GateSuite.ps1` not re-run (many gates default to `C:\Users\libby\...`; no `mod/dist/UkraineMod.big`; `CheckSubObjects` / `ValidateFaction` fail on missing `C:` drive) |

**Interpretation:** a blanket "all green" headline is **stale** relative to current suite membership once `CheckAICommandSets` is wired; integrator handoff already noted AI gaps outside the old 40-count.

---

## 6. Recommendations (audit only — no action taken)

1. **Drain or escalate queue residue:** architect decision on B3; audio-lead on E1; define script owner + SCB round-trip gate before `AUDIO-MUSIC-SCRIPT-L4`.
2. **Re-pack / deploy on release lane** to refresh `.big` and close deploy-staleness (load music, post–round-7 INI) — not auditable here without dist artefact.
3. **Retire monolith defaults** in the 54 legacy `tools/*.ps1` paths or document "split-only; pass Object dir".
4. **Add `-SelfTest`** to high-cost wired gates without proof (`CheckSubObjects`, `ValidateFaction`, `CheckEvaBlocks`, …) per `AGENTS.md` §5.

---

## Return summary

| Field | Value |
|---|---|
| **Path** | `mod/work/review-ring/round8/INTEGRATOR-ROUND8.md` |
| **Headline** | 2 queued packages blocked/deferred; model debt 30 orphans / 463 produced; B3+E1 still open; 54-gate suite, 29 with SelfTest, AI command-set gate red |
| **Queue table** | 2 rows: `AUDIO-MUSIC-SCRIPT-L4.txt` (blocked, script), `ROUND7-B3-E1.md` (deferred, B3 architect + E1 audio) |