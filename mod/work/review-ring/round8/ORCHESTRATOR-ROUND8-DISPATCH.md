# ORCHESTRATOR — ROUND 8 DISPATCH — 2026-11-30

**Role:** orchestrator (decisions / briefs / merges only — not a worker).
**Branch:** `cursor/org-audit-round8-eb88`
**Baseline:** `GAP-OFFICER-ROUND7.md` (2026-11-29)
**Fleet floor:** 12 concurrent agents (`DISPATCH-DOCTRINE.md` §2) — **met at spawn.**

## Why this cycle

User asked to spin up an audit of all org-chart areas and continue addressing open items.
Round 7 left the highest-severity holes on *shell/identity* surfaces and a HIMARS-as-SCUD
chain; several domains were rated GREEN without a fresh adversarial pass.

## Spawn roster (hygiene: mark DONE at report)

| # | Role | Output path | Agent ID | Status |
|---|---|---|---|---|
| 1 | gap-officer | `round8/GAP-OFFICER-ROUND8.md` | [Gap Officer](bc-cc1b7101-c9e7-58f3-80bd-1eaa39dec909) | **DONE** |
| 2 | architect | `round8/ARCHITECT-ROUND8.md` | [Architect](bc-bfbf798e-18a2-51ce-aec5-acf2b69c135c) | **DONE** — B3 **APPROVED** |
| 3 | integrator | `round8/INTEGRATOR-ROUND8.md` | [Integrator](bc-08b7c0d7-5c0c-5ec9-91e9-c192fa4c7d17) | **DONE** |
| 4 | art-director | `round8/ART-DIRECTOR-ROUND8.md` | [Art Director](bc-c9622f08-d469-51c0-8c46-7fba8f3eb338) | **DONE** — star FIXED |
| 5 | qa-lead | `round8/QA-LEAD-ROUND8.md` | [QA Lead](bc-13ac17be-5f4e-58b3-983e-1ae72b4453e5) | **DONE** |
| 6 | gameplay | `round8/GAMEPLAY-ROUND8.md` | [Gameplay](bc-9ac772b4-720f-5834-9d6e-88a9f22a8d36) | **DONE** |
| 7 | text-lead | `round8/TEXT-LEAD-ROUND8.md` | [Text Lead](bc-bccf032f-d81d-5872-b97f-0e7c660f457b) | **DONE** |
| 8 | release | `round8/RELEASE-ROUND8.md` | [Release](bc-caf3973e-8b64-5f87-8ddf-116f53547f56) | **DONE** — **NO-SHIP** |
| 9 | audio-lead | `round8/AUDIO-LEAD-ROUND8.md` | [Audio Lead](bc-0d40f6ca-e28e-53fc-82de-5f1001939a40) | **DONE** |
| 10 | renderer | `round8/RENDERER-ROUND8.md` | [Renderer](bc-5a26e500-1bf4-539b-8b47-32a710b3e8d6) | **DONE** — 463 W3D |
| 11 | red-team | `round8/RED-TEAM-ROUND8.md` | [Red Team](bc-013dd299-2663-5aff-8e95-1f5f4b86747d) | **DONE** |
| 12 | ui-shell (proposed) | `round8/UI-SHELL-ROUND8.md` | [UI Shell](bc-6e3b5c71-5b25-5c71-bf71-46f20a95e4af) | **DONE** — recommends approve K role |

## Decisions locked this cycle (orchestrator)

| ID | Decision | Trade-off | Source |
|---|---|---|---|
| **R8-B3** | **APPLIED** Zelenskyy Arms Dealer slot 5 → LightTank (both sets) — `CheckAICommandSets` **2→0 PASS** (`69410f1`) | Loses one of two HIMARS decoys | [Integrator B3](bc-79139717-3201-5eaf-9f51-d464aa8036c4) via [Architect](bc-bfbf798e-18a2-51ce-aec5-acf2b69c135c) |
| **R8-UI** | **Recommend** standing `UI_SHELL_DESIGNER` (Product Owner approval) | Adds a permanent owner for score/picker/load/menu frames | [UI Shell](bc-6e3b5c71-5b25-5c71-bf71-46f20a95e4af) |
| **R8-STAR** | Round 7 Soviet-star headline is **stale** on live textures (hash/mtime); still need content-gate proof (`CheckForbiddenSymbols` blocked on Linux `C:` paths) | Do not re-brief art for star removal; brief art for score/badge/HIMARS shell instead | [Gap Officer](bc-cc1b7101-c9e7-58f3-80bd-1eaa39dec909) |

## Priority stack after landed reports (impression order)

1. `MutiPlayer_ScoreScreen` (ui-shell / art-director)
2. Army picker imagery (architect + ui-shell)
3. Load-screen persona / null portrait (architect rule → integrator)
4. Main menu/shell (ui-shell)
5. Sokol + Technical weaponless `CAN_ATTACK` (gameplay → integrator)
6. Apply **R8-B3** (integrator L3) — cheap, gated
7. AI script library / SCB (gameplay; `AUDIO-MUSIC-SCRIPT-L4` blocked)
8. HIMARS residual: `SCCScudStorm_GLA` + `ScudStormInitiated` (art L8 / audio L9)
9. Ship pack + git tag (release) — blocked here: no `UkraineMod.big` on VM
10. `CheckCameos` / `CheckSciences` + wire `CheckForbiddenSymbols` into deploy (qa-lead)

## Standing constraints

- **No `Generals.exe`** this cycle (Linux cloud VM).
- **No product writes** until synthesis closes and fix briefs issue.
- **`ukrmod-ops` skill absent** — briefs use `AGENTS.md` + `ORG.md`.

## Next orchestrator actions

1. ~~Wait for remaining audits~~ — **12/12 DONE**.
2. ~~Write `ROUND8-SYNTHESIS.md`~~ — done; star confirmed FIXED by art-director.
3. **Fix wave #1 COMPLETE:** R8-B3 (`69410f1`), WeaponSets (`282ff28`), text advert+Pickup MG (`19cd359`/`17f4779`), QA gate harden (`59fecbc`). Next optional: MP score screen / HIMARS residual E1 / shell (need art + audio).
