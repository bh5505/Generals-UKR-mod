# RELEASE MANAGER — ROUND 8 AUDIT

**Branch:** `cursor/org-audit-round8-eb88`  
**Mode:** read-only — no deploy, no `Generals.exe`, no new tags  
**Baselines:** `ORG.md` §3.9 / §5.2, `RELEASE-DOD-2026-11-29-ROUND6.md`, `RELEASE-DOD-20261128-2207.md`, `mod/dist-src/VERSION.txt`, `mod/README.md`, GAP reports (Round 6–7), `INTEGRATOR-v2.31-HANDOFF.md`, `QA-LEAD-ROUND8.md`

---

# HEADLINE

**NO-SHIP — do not hand friends the installer bundle or claim “release ready” until `DeployMod.ps1` has repopulated `mod\dist\` with the packed tree, installed SHA matches dist, `README`/`VERSION.txt` describe the same bytes, and QA signs off on a fresh sandbox install. The ship tree at `v2.31-liutyi-fires` is internally consistent (1,481 entries, gates green on the author’s Windows pack), but it is packed—not deployed—and portfolio DoD is still 0/50 with screenshot debt unchanged.**

---

## Recommendation

| Audience | Verdict |
|---|---|
| Friends / LAN guests | **NO-SHIP** — no committed `mod\dist\UkraineMod.big`; `VERSION.txt` names a build the integrator never pushed to install on the dev machine |
| Host with an already-working `v2.31` folder copy | **CONDITIONAL** — same rules as Round 6: ship the **whole folder** (with populated `cwd\` + 18 retail `.big`), not the bare installer scripts from git alone; compare `UkraineMod.big` size **228,933,648** bytes, not prose in `mod\README.md` |
| Release manager / integrator | **FREEZE THEN SHIP** — run the checklist in §7 |

---

## 1. Version tags vs live tree

| Measure | This audit (2026-11-30) | Notes |
|---|---|---|
| `git tag -l` | **0** tags | Entire tag history lives under `mod\versions\`, which is `.gitignore`d — this clone cannot enumerate snapshots |
| Newest tag named in shipped docs | **`v2.31-liutyi-fires`** | `mod/dist-src/VERSION.txt` (committed): packed **2026-11-29 14:37:45**, 1,481 entries, **228,933,648** B, SHA-256 `8C614B518C8D733D52AF75B6CA225B5269C0BA49B5D9A9B74B6C9501DF236264` |
| Git commits after that pack time touching `mod/uk` | **0** (only `889e699` initial migration) | Post-pack commits on this branch are harness/audit-only (`6211bba` Round 8 dispatch, ACP wiring, etc.) |
| Integrator handoff | Pack verified, **deploy deliberately skipped** | `mod/work/queue/done/INTEGRATOR-v2.31-HANDOFF.md`: installed `.big` SHA **≠** dist SHA on the author machine; “Release tag … is the rollback point, **not** a release tag” until deploy completes |
| Round 6 baseline | 49 tags through **`v2.21-round6-baseline`** | Superseded by `v2.31` narrative above for content; Round 6’s **`v2.22-ai-corrected` ghost tag** in `VERSION.txt` is fixed in the committed `dist-src` file |

**Tree vs tag on content:** a fresh `BigPack.ps1` of `mod\uk` on this VM produced **1,481 files, 228,933,648 bytes** — same geometry as `VERSION.txt`. `CheckBigPayloads.ps1` against that scratch archive: **1,481 / 1,481 byte-identical, RESULT: PASS**. Whole-archive SHA on repack was `1bf90a59…` (differs from `VERSION.txt` hash) — index ordering can change the file hash without changing entry payloads; friends must compare **size + entry count** or a payload gate, not assume reproducing the exact SHA on another OS.

**`WriteDistVersion.ps1 -Check`:** **NOT RUN** — requires `mod\dist\UkraineMod.big`, which is absent from this clone (also gitignored).

---

## 2. Distribution artefact

| Check | Result |
|---|---|
| `mod\dist\UkraineMod.big` in repo | **Absent** (`.gitignore`) |
| `mod\dist-src\UkraineMod.big` | **Absent** (gitignored); only installer/readme/`VERSION.txt` committed |
| Scratch pack (this session) | **Present** at audit time via `tools/BigPack.ps1 -OverlayDir mod\uk` → 1,481 entries, 228,933,648 B |
| Entry histogram (sample) | `BigIndex.ps1`: 1,481 entries; root prefixes match prior release audits (Art / Data / Maps / Window) |
| `CheckBigPayloads` (scratch vs `mod\uk`) | **PASS** — 0 mismatches |
| `CheckDeployParity.ps1` | **NOT RUNNABLE** here — hardcodes Windows install + `mod\dist` paths; both missing on Linux cloud VM |
| Authoritative parity state | **FAIL / unknown** until Windows release runs deploy — integrator documents **installed ≠ dist** after pack |

**Gates run on `mod\uk` with Linux paths (representative, not full suite):**

| Gate | Result |
|---|---|
| `ValidateBuildable.ps1` | **PASS** — 70 objects, 304 slots, 0 failures |
| `CheckShipHygiene.ps1` | **PASS** — 1,481 files, 0 failures |
| `CheckTextCoverage.ps1` | **CLEAN** — 0 GLA/placeholder on reachable strings |
| `Check-DuplicateCameos.ps1` | **PASS** — 204 cells, 203 distinct images (Round 6’s 19-cell debt cleared) |
| `ValidateFaction.ps1` | **FAIL on Linux** — 790 “bad animation” hits (retail baseline not on VM); integrator reported **PASS** on Windows pack |
| `Run-GateSuite.ps1` (full, default paths) | **Mostly FAIL** on Linux — expected path drift; integrator v2.31 handoff: **40/40 PASS** on author pack |

Round 6 deploy blockers **`CheckShipHygiene` (.bak / `.mp3`)** and **installer `cwd` with zero `.big`** are **addressed in source**: hygiene **PASS** on current tree; `Install-UkraineMod.ps1` now copies retail `.big` into shadow `cwd` and **throws** if count is 0 (lines 306–356). **Not re-executed** in a sandbox install this round (no Windows game dir).

---

## 3. Install path and README honesty

| Claim | Truth (measured) |
|---|---|
| `mod\README.md` L3–6: “fully playable”, “user-verified”, `mod\work\STATUS.md` | **Overstated / broken link** — `mod/work/STATUS.md` **missing** on this branch |
| `mod\README.md` L8–12: dist archive `88C45B2D…`, 224,358,000 B, 1,458 entries; `VERSION.txt` still `v2.12` | **Stale and self-contradictory** — committed `dist-src/VERSION.txt` is **`v2.31-liutyi-fires`**, 228,933,648 B, 1,481 entries; README top paragraph was not updated for the v2.31 pack |
| `mod\README.md` L141–145: Patriot, Abrams “buildable with wired construct buttons” | **Consistent with static gates** — `ValidateBuildable` PASS; `Ukr_Command_ConstructUkrAbrams` / Patriot still on command sets |
| `mod\README.md` L151–159: Ukraine AI unreliable except 22 patched maps | **Still true** — `GAMEPLAY-ROUND8.md`, `INTEGRATOR-v2.31-HANDOFF.md` (`CheckAICommandSets` FAIL, not in 40-gate deploy suite) |
| `mod\dist-src\READ-ME-FIRST.md` | **Better** — defers numbers to `VERSION.txt`; does not repeat the README’s wrong hash |
| “Hand friend `mod\dist\`” | **Unbuildable from git alone** — dist artefact not in repo; friend needs a **zip of a full deployed folder** including `UkraineMod.big` and populated `cwd\` |
| Round 6 **Abrams/Patriot unbuildable** (GAP cycle 002) | **Retired** for Abrams/Patriot — buttons exist; README “known limitations” no longer lists them as unbuildable |

**Cosmetic / identity debt (friend-visible, not install-blocking):** GAP-OFFICER Round 7: gold **five-pointed star** on command bar and load/score art (`ukr_cb_logo.tga`, `ukr_ui_factionpage.tga`); `CheckForbiddenSymbols` in suite, **not** in `DeployMod.ps1` (per `QA-LEAD-ROUND8.md`).

---

## 4. Definition of Done — portfolio

Source: `RELEASE-DOD-20261128-2207.md` (still the only per-object ledger), reaffirmed by `QA-LEAD-ROUND8.md`.

| Criterion (`ORG.md` §5.2) | Status |
|---|---|
| C1–C3 (art resolve, merged manifest, Ukrainian text/wiring) | **50 / 50** static (unchanged) |
| C4 — in-game screenshot, looked at | **2 / 50** lenient (`Ukr_GLACommandCenter`, `Ukr_GLAInfantryWorker`); **0 / 50** strict (no damaged-state proof) |
| C5 — version tag covering work | **Partial** — tag **named** in `VERSION.txt` for pack; **no git tag**; `mod\versions\` not in clone; v2.31 **not deployed** to install |
| **5-of-5 “delivered”** | **0 / 50** |

**Screenshot + tag debt:** integrator explicitly: **“No screenshot exists for any of this”** for v2.31 Liutyi/upgrade work. `mod/work/qa/` and `IN-GAME-PROOF.md` are **missing** on this branch — capture doctrine only in review-ring step files and `QaCap.ps1` headers.

**Release manager self-check (`ORG.md` §3.9):** *Can a person who has never seen this repo install from the README alone?* **No** — README points at a non-existent `STATUS.md`, cites wrong archive hashes, and `mod\dist` is not reproducible from the repo without running Windows pack/deploy tooling on a game install.

---

## 5. What must be true before anyone ships to friends

Minimum bar (merge Round 6 evening rules with v2.31 state):

1. **`Release.ps1` or `DeployMod.ps1` without `-SkipGates`** — populate `mod\dist\UkraineMod.big` + friend-facing scripts; prove **installed SHA == dist SHA** (integrator step 2–4 in handoff).
2. **Sandbox installer test** — fresh `Install-UkraineMod.bat`: shadow `cwd\` must report **18** retail `.big` + mod `.scb`; shortcut must include `-mod UkraineMod -noshellmap -setCwd "…\cwd"`.
3. **`WriteDistVersion.ps1 -Check` passes** after deploy — `VERSION.txt` hash/size match the `.big` in the folder you zip.
4. **Ship the zip of the whole `UkraineMod` user-data folder**, not git checkout alone — include `UkraineMod.big`, `cwd\`, maps under `Maps\` if using LAN transfer.
5. **Rewrite `mod\README.md` opening paragraph** — one true size/hash/tag line aligned with `VERSION.txt`; remove dead `STATUS.md` link or restore the file.
6. **QA sign-off** — at least smoke boot + one match on patched map; capture protocol back in tree if audits will keep citing DoD.
7. **Honesty list for friends** — duplicate cameos cleared (gate green), but star heraldry, AI gaps on non-map games, and 48/50 objects without human screenshot proof remain player-visible risks.

Optional but recommended before calling it a “version”:

- Wire or run `CheckForbiddenSymbols` on the ship path (star device).
- Resolve `CheckAICommandSets` FAIL (Zelenskyy T-64 teams) or document as known issue in `READ-ME-FIRST.md`.
- Reconcile `Release.ps1` header (“24 gates”) with measured **28** deploy gates (`QA-LEAD-ROUND8.md`).

---

## 6. Delta from Round 6 release audit

| Round 6 finding | Round 8 state |
|---|---|
| Installer `cwd` without `.big` → init crash | **Fixed in source** (`Install-UkraineMod.ps1`); not re-proven by execution here |
| `VERSION.txt` names nonexistent tag / wrong SHA | **Improved** in `dist-src` for v2.31 content geometry; **dist artefact not in repo** to verify end-to-end |
| `CheckShipHygiene` FAIL (.bak, `.mp3`) | **PASS** on current `mod\uk` |
| Duplicate cameos FAIL | **PASS** (203/204 distinct) |
| DoD C4 not met | **Still not met**; qa subtree missing on branch |
| NO-SHIP installer | **Still NO-SHIP** until deploy + sandbox proof; **folder handoff** rule unchanged |

---

## 7. Evidence index (this session)

- Fresh pack: `tools/BigPack.ps1` → 1,481 / 228,933,648 B; `tools/CheckBigPayloads.ps1` **PASS**
- `tools/BigIndex.ps1` on scratch archive → 1,481 entries
- `tools/ValidateBuildable.ps1`, `CheckShipHygiene.ps1`, `CheckTextCoverage.ps1`, `Check-DuplicateCameos.ps1` — results in §2
- `git tag -l` → 0; `git log -- mod/uk` since v2.31 pack timestamp → migration only
- Read-only: `mod/dist-src/VERSION.txt`, `mod/dist-src/Install-UkraineMod.ps1`, `INTEGRATOR-v2.31-HANDOFF.md`, peer audits under `mod/work/review-ring/round8/` and `RELEASE-DOD-*`

---

**Ship / no-ship (one line):** **NO-SHIP** for distribution until Windows deploy closes the pack→dist→install chain and docs match bytes; **conditional folder copy** only for hosts who already hold the v2.31-sized archive and a verified `cwd\` layout.