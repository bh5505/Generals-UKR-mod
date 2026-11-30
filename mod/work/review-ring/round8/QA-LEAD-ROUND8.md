# QA / TEST LEAD — ROUND 8 (static audit)

**Branch:** `cursor/org-audit-round8-eb88`  
**Mode:** read-only static audit — **no `Generals.exe`, no deploy**  
**Ran:** `Run-GateSuite.ps1 -SelfTest` (completeness guard PASS); gate inventory via `tools/*.ps1` on Linux `pwsh`

---

## Headline

**62 `Check*.ps1` gates exist; 49 run in `Run-GateSuite`, 28 hard-block `DeployMod`; only 29 expose `-SelfTest`. ORG’s `CheckCameos` / `CheckSciences` are still absent. DoD evidence debt is unchanged at best: 2 of 50 player-facing objects with a human-looked in-game screenshot (0/50 under strict build+damage). `mod/work/qa/` and `CAPTURE-PROTOCOL.md` are not on this branch — capture doctrine lives only in `tools/QaCap.ps1` headers and `mod/work/review-ring/qa-*-steps.txt`. Game lease file absent on this VM (`mod/work/.gamelock` missing).**

---

## 1. Gate inventory

| Bucket | Count | Notes |
|---|---:|---|
| `tools/Check*.ps1` | **62** | Completeness guard: **62 on disk, 49 in suite, 13 excluded, 0 unaccounted** (`Run-GateSuite.ps1 -SelfTest`, 2026-11-30) |
| `tools/Validate*.ps1` | **3** | `ValidateFaction`, `ValidateBuildable`, `ValidateCommandSets` — **none** declare `-SelfTest` |
| Other validate-class | **1** | `W3DValidate.ps1` (per-model; not in suite map) |
| Non-`Check*` deploy gate | **1** | `IniSanity.ps1` wired only in `DeployMod.ps1` |
| Suite helper (not `Check*`) | **1** | `Resolve-TeamConditions.ps1` in `Run-GateSuite` list |

### 1.1 Wired into `Run-GateSuite.ps1` (49)

Includes **3× `Validate*`**, **`IniSanity`**, **`Resolve-TeamConditions`**, and **44× `Check*`** (see `tools/Run-GateSuite.ps1` `$gates` array, lines 35–127).

Post–2026-11-29 additions (14) worth naming: `CheckModuleSemantics`, `CheckForbiddenSymbols`, `CheckAICommandSets`, `CheckModelFiles`, `CheckUnknownBlocks`, `CheckDrawStates`, `CheckMappedImageDecl`, `CheckImageSources`, `CheckCsfFatal`, `CheckAiBuildList`, `CheckIndexTokens`, `CheckModelCase`, `Check-BuildListCCFirst`, `CheckMoneyPlate`.

### 1.2 Wired into `DeployMod.ps1` (28 hard gates)

Pre-pack gate block invokes, in order:

`CheckSubObjects`, `ValidateFaction`, `ValidateBuildable`, `ValidateCommandSets`, `CheckTextCoverage`, `CheckCombatModules`, `CheckCombatWiring`, `CheckShipHygiene`, `CheckObjectFields`, **`IniSanity`**, `CheckModuleFields`, `CheckDuplicates`, `CheckDisplayNames`, `CheckUiRefs`, `CheckWndRefs`, `CheckW3DDrawRules`, `CheckIniFields`, `CheckBalance`, `CheckMappedImageRects`, `CheckMappedImageTextureSize`, `CheckOrphans`, `CheckReferences`, `CheckReachability`, `CheckEvaBlocks`, `CheckBlockNesting`, `CheckDeployParity`, `CheckMappedImageLoadPath`, `CheckDebugOverlay`.

`Release.ps1` header still says “**24 wired gates**” — stale; measured **28** invocations.

### 1.3 Deploy vs suite gap (ship risk)

**21 suite gates do not run on deploy**, including Round 7–relevant:

- `CheckForbiddenSymbols` (Soviet star device) — **not in `DeployMod`**
- `CheckBigPayloads` — **suite only** (Round 7 RED: CSF byte drift)
- `CheckModuleSemantics`, `CheckAICommandSets`, `Check-DuplicateCameos`, `Check-PlaceholderArt`, `CheckLiutyiFires`, `CheckShipHygiene` overlap: **ShipHygiene is in Deploy**; duplicate-cameo / big-payloads / forbidden-symbol gates are **not**

A green `DeployMod` does **not** imply a green full `Run-GateSuite`.

### 1.4 Explicitly excluded from suite (13)

Documented in `Run-GateSuite.ps1` `$excluded` (lines 133–147): e.g. `CheckDeployParity` (deploy-time), `Check-CellFraming` (ranker, never fails), `Check-BlankCameo` (false positive today), `CheckPortraitRender` (capture instrument), `CheckPolyArgs` (broken on good input), `CheckBigIntegrity` (needs built `.big`).

---

## 2. `-SelfTest` coverage

| Metric | Count |
|---|---:|
| `Check*.ps1` mentioning `$SelfTest` | **32** |
| `Check*.ps1` with `[switch]$SelfTest` param | **29** |
| `Validate*.ps1` with `-SelfTest` | **0** |

Notable **wired suite gates without `-SelfTest`** (AGENTS.md “never failed is not a check” risk):  
`CheckSubObjects`, `ValidateFaction`, `ValidateBuildable`, `ValidateCommandSets`, `CheckTextCoverage`, `CheckCombatModules`, `CheckCombatWiring`, `CheckObjectFields`, `CheckDuplicates`, `CheckDisplayNames`, `CheckUiRefs`, `CheckReferences`, `CheckEvaBlocks`, `CheckMappedImageLoadPath`, `CheckMappedImageRects`, `CheckWndRefs`, `CheckOrphans`, `CheckBigPayloads`, `CheckAIHasArmy`, `Resolve-TeamConditions`, `CheckImageSources`, `CheckDrawStates`, `CheckUnknownBlocks`, `CheckModelFiles`, `CheckForbiddenSymbols` (has `-SelfTest` but **requires Windows paths** — failed on Linux cloud when invoked).

**This session:** `Run-GateSuite.ps1 -SelfTest` → **PASS** (T1–T6). Did **not** run full suite (runtime + many gates assume Windows/game paths).

---

## 3. ORG §5.3 “must exist” gates

| Gate | In `ORG.md` §5.3 | On disk? | Wired deploy | Wired suite |
|---|---|---|---|---|
| `CheckReachability` | exists | yes | yes | yes |
| `CheckDeployParity` | exists | yes | yes | excluded (deploy) |
| `CheckTextCoverage` / `CheckIniFields` | exists | yes | yes / yes | yes / yes |
| **`CheckCameos`** | **still named missing** | **no** | no | no |
| **`CheckSciences`** | **still named missing** | **no** | no | no |

Partial substitutes (not ORG replacements): `CheckUiRefs`, `Check-PlaceholderArt`, `Check-DuplicateCameos`, `Check-BlankCameo` (excluded, false positive).

---

## 4. Gates blind to content / never-fired class

Evidence from gate headers and Round 7 gap officer (filename/dimension checks missed the **gold star** until human crop):

| Class | Examples | What Round 7 showed |
|---|---|---|
| Dimension / flatness / duplicate hash | `CheckMappedImageTextureSize`, `Check-PlaceholderArt`, `Check-DuplicateCameos` | Star on `ukr_cb_logo.tga`, `ukr_ui_factionpage.tga` shipped |
| “Note-level, never fails” | `CheckModelCase`, `CheckUnknownBlocks` (retail twins) | Green deploy while wrong |
| Historically unwired / no verdict | `CheckOrphans` (fixed in comments), `Check-CellFraming` | False confidence |
| No image-semantics before 11-29 | — | **`CheckForbiddenSymbols` added**; wired suite, **not deploy** |
| No in-game / no rect gate | `CheckPortraitRender` excluded | Mis-labelled `R7-C4-loading.png` captured **match**, not load screen |
| No persona / ZH load path | — | Null portrait rect (`n-match-load.png` analysis, `GAP-OFFICER-ROUND7.md` §2) |
| No score-screen override | — | Retail `MutiPlayer_ScoreScreen` (Round 7 RED) |

**Content gate status now:** `CheckForbiddenSymbols.ps1` targets the star device (correlation ≥ 0.75). Textures **still present** on tree (131090 B / 4194322 B, mtime 2026-11-30). Until art fix or deploy wiring, star can pass static review if suite is not run.

---

## 5. Evidence debt (produced vs delivered)

Source of truth: `mod/work/review-ring/RELEASE-DOD-20261128-2207.md` (still the only per-object DoD ledger found).

| Metric | Value |
|---|---:|
| Player-facing deliverables | **50** (70 `Ukr-NNN` blocks minus rubble/pads) |
| C1–C3 (model, merged manifest, Ukrainian text/cameo wiring) | **50 / 50** |
| **C4 — looked-at in-game screenshot** (lenient: one state) | **2 / 50** (`Ukr_GLACommandCenter`, `Ukr_GLAInfantryWorker` via `IN-GAME-PROOF.md`, cited in release DoD) |
| **C4 strict** (build-complete **and** damaged, looked at) | **0 / 50** |
| **5-of-5 “delivered”** | **0 / 50** |
| **4-of-5 (missing C4 only)** | **40 / 50** → “produced, not proven” |

**Round 8 tree gap:** `mod/work/qa/` directory **missing** on this branch (`IN-GAME-PROOF.md`, `captures/`, `CAPTURE-PROTOCOL.md` referenced in `QaCap.ps1` and release audits but not present). Step lists remain under `mod/work/review-ring/qa-*-steps.txt`.

---

## 6. Game lock / lease (no launch)

| Item | Status |
|---|---|
| `mod/work/.gamelock` | **absent** on this VM |
| `Generals.exe` | not applicable (Linux cloud) |
| `tools/GameLock.ps1` | documents lease at `mod\work\.gamelock` (hardcoded Windows workspace in script); `Release-GameLease` kills **only** processes this lease started — AGENTS.md warns `GameLock.ps1` release path vs `QaCap` behaviour |

Round 7 audits referenced qa-lead holding lease on Windows; **no lock file artifact here.**

---

## 7. Capture protocol (static locate)

| Artefact | Location |
|---|---|
| Tool of record | `tools/QaCap.ps1` (CopyFromScreen, foreground assert, freshness / HUD clock guard) |
| Written protocol path cited in tool | `mod/work/qa/CAPTURE-PROTOCOL.md` — **not in repo on this branch** |
| Step files | `mod/work/review-ring/qa-evidence-steps.txt`, `qa-factionp-steps.txt`, `qa-picker*.txt`, `qa-match-steps.txt`, … |
| Meta gate | `Check-QaCapKeyGate.ps1` (suite **excluded** — proves harness bug, not mod) |
| Render gate | `CheckPortraitRender.ps1` (excluded — needs live capture) |

AGENTS.md traps still apply: PrintWindow black, frozen-frame hash theatre, `-noshellmap`, never read screenshot dirs into agent context.

---

## 8. Round 7 REDs vs gate coverage (snapshot)

From `GAP-OFFICER-ROUND7.md` and `int6-gates` / `rt6-gatesuite` citations:

| Round 7 RED | Gate today | Verdict |
|---|---|---|
| Heraldry / Soviet star | `CheckForbiddenSymbols` | Suite yes, **Deploy no**; textures still on disk |
| Load-screen null portrait (ZH) | — | **No gate** |
| Score screen retail | — | **No gate** |
| `CheckAICommandSets` (Zelenskyy T-64) | wired suite | **RED by design** (`ROUND7-B3-E1.md`) |
| `CheckShipHygiene` (.pre-round7.bak) | deploy + suite | Round 7 **FAIL** |
| `Check-DuplicateCameos` | suite only | Round 7 **FAIL** (13–14 groups) |
| `CheckBigPayloads` | suite only | Round 7 **FAIL** (CSF 34 B) |

---

## 9. Recommendation — next 3 gates to catch Round 7 REDs

Priority: defects that **passed deploy** or **have no static gate**.

1. **`CheckZhUkrainePersonas` (name TBD)** — Static INI gate: for each `PlayerTemplate` with `Side = Ukraine`, assert a matching `GeneralPersona` in `ChallengeMode.ini` with `StartsEnabled = yes`, and that `getBioPortraitLarge()` image refs resolve. **Catches:** Round 7 load-screen null portrait (`LoadScreen.cpp` ZH branch); falsifies trap #2 in gap report.

2. **`CheckScoreScreenMapping`** — Assert Ukraine templates do not leave `ScoreScreenImage` / engine path on retail-only surfaces; require shipped `MappedImage` or texture entries for faction score art. **Catches:** Round 7 “end-of-match presentation RED”.

3. **Wire + harden existing `CheckForbiddenSymbols` in `DeployMod.ps1`** (minimum ship fix) **and** implement **`CheckCameos`** per ORG §5.3 (ButtonImage / SelectPortrait → own `ukr_*` or declared waiver file). **Catches:** star class (deploy bypass today) and base-art cameo drift ORG still lists as missing.

Runner-up (evidence layer, not deploy): **`CheckCaptureSemantics`** — given a capture + WND rect, fail if rect statistics match known “null portrait” / “in-match mislabel” profiles (automate Round 7 `R7-C4-loading` vs `n-match-load` lesson). Depends on `QaCap` sidecars; pairs with restoring `mod/work/qa/`.

---

## 10. Gate counts (summary table)

| | Count |
|---|---:|
| `Check*.ps1` on disk | **62** |
| `Validate*.ps1` | **3** (+ `W3DValidate.ps1`) |
| `Run-GateSuite` executed list | **49** |
| `DeployMod` pre-pack gates | **28** |
| Suite excluded (documented) | **13** |
| Unaccounted `Check*` | **0** |
| `Check*` with `-SelfTest` | **29–32** |

---

## 11. Static runs this audit

| Command | Result |
|---|---|
| `pwsh -File tools/Run-GateSuite.ps1 -SelfTest` | **PASS** (62 / 49 / 13 / 0) |
| `tools/CheckForbiddenSymbols.ps1 -SelfTest` | **Not run to completion** — fails on Linux (`Join-Path` to `C:\` workspace in script) |

**Not run:** full `Run-GateSuite` (long; Windows/path assumptions), `DeployMod`, any game capture.