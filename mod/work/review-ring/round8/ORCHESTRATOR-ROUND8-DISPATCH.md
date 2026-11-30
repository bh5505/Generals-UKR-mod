# ORCHESTRATOR — ROUND 8 DISPATCH — 2026-11-30

**Role:** orchestrator (decisions / briefs / merges only — not a worker).
**Branch:** `cursor/org-audit-round8-eb88`
**Baseline:** `GAP-OFFICER-ROUND7.md` (2026-11-29)
**Fleet floor:** 12 concurrent agents (`DISPATCH-DOCTRINE.md` §2) — **met at spawn.**

## Why this cycle

User asked to spin up an audit of all org-chart areas and continue addressing open items.
Round 7 left the highest-severity holes on *shell/identity* surfaces and a HIMARS-as-SCUD
chain; several domains were rated GREEN without a fresh adversarial pass.

## Spawn roster (registered at spawn)

| # | Role | Output path | Agent ID | Status at spawn |
|---|---|---|---|---|
| 1 | gap-officer | `round8/GAP-OFFICER-ROUND8.md` | `bc-cc1b7101-c9e7-58f3-80bd-1eaa39dec909` | ACTIVE |
| 2 | architect | `round8/ARCHITECT-ROUND8.md` | `bc-bfbf798e-18a2-51ce-aec5-acf2b69c135c` | ACTIVE |
| 3 | integrator | `round8/INTEGRATOR-ROUND8.md` | `bc-08b7c0d7-5c0c-5ec9-91e9-c192fa4c7d17` | ACTIVE |
| 4 | art-director | `round8/ART-DIRECTOR-ROUND8.md` | `bc-c9622f08-d469-51c0-8c46-7fba8f3eb338` | ACTIVE |
| 5 | qa-lead | `round8/QA-LEAD-ROUND8.md` | `bc-13ac17be-5f4e-58b3-983e-1ae72b4453e5` | ACTIVE |
| 6 | gameplay | `round8/GAMEPLAY-ROUND8.md` | `bc-9ac772b4-720f-5834-9d6e-88a9f22a8d36` | ACTIVE |
| 7 | text-lead | `round8/TEXT-LEAD-ROUND8.md` | `bc-bccf032f-d81d-5872-b97f-0e7c660f457b` | ACTIVE |
| 8 | release | `round8/RELEASE-ROUND8.md` | `bc-caf3973e-8b64-5f87-8ddf-116f53547f56` | ACTIVE |
| 9 | audio-lead | `round8/AUDIO-LEAD-ROUND8.md` | `bc-0d40f6ca-e28e-53fc-82de-5f1001939a40` | ACTIVE |
| 10 | renderer | `round8/RENDERER-ROUND8.md` | `bc-5a26e500-1bf4-539b-8b47-32a710b3e8d6` | ACTIVE |
| 11 | red-team | `round8/RED-TEAM-ROUND8.md` | `bc-013dd299-2663-5aff-8e95-1f5f4b86747d` | ACTIVE |
| 12 | ui-shell (proposed) | `round8/UI-SHELL-ROUND8.md` | `bc-6e3b5c71-5b25-5c71-bf71-46f20a95e4af` | ACTIVE |

Mark IDLE/DONE the moment each reports. Never leave ACTIVE after finish (roster hygiene, doctrine §6).

## Standing constraints for every brief

- **No `Generals.exe`** this cycle (Linux cloud VM; exclusive resource; user machine doctrine).
- **No product writes** during audit — reports only under `mod/work/review-ring/round8/`.
- **`ukrmod-ops` skill absent** in this environment; briefs pointed at `AGENTS.md` + `ORG.md`.
- Lanes: only integrator writes L1/L2/L3; only text-lead L5; art L6/L7; audio L9.

## Seed open items (from Round 7 — to be confirmed/falsified)

1. Command-bar / faction-page **Soviet star** → tryzub (`art-director`)
2. `MutiPlayer_ScoreScreen` still retail (`ui-shell` / `art-director`)
3. `GameinfoUkr` 24×22 badge (`art-director`)
4. HIMARS = green SCUD + poison death (`gameplay` propose / `integrator` write)
5. Load-screen null portrait / ZH `LoadScreenImage` dead (`ui-shell` / `integrator`)
6. `ROUND7-B3-E1` Zelenskyy LightTank vs decoy slot (`architect` decision)
7. `AUDIO-MUSIC-SCRIPT-L4` SCB blocked (`audio-lead` / unowned binary)
8. AI Script-not-defined / factory blocks (`gameplay` / `qa-lead`)
9. Gate blindness to image content (`qa-lead`)
10. Version-tag / deploy parity debt (`release`)

## Orchestrator next actions after reports land

1. Mark roster DONE; synthesize `ROUND8-SYNTHESIS.md` (headline + ranked actions).
2. Escalate only decisions (B3 trade, UI_SHELL role approval, ship/no-ship).
3. Spawn *fix* agents only for items with a clear owner + falsifiable DoD — not more audits.
