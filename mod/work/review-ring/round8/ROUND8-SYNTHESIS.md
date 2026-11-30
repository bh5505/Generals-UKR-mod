# ROUND 8 SYNTHESIS — 2026-11-30

**Orchestrator.** Sources: 11/12 role audits under `mod/work/review-ring/round8/` (art-director still pending; star status taken from Gap Officer + Red Team).  
**Ship call:** **NO-SHIP** ([Release](bc-caf3973e-8b64-5f87-8ddf-116f53547f56)).

---

## Headline

**The faction’s in-match identity crisis from Round 7 (Soviet star) is stale on the live texture tree; what remains is a retail shell around a mostly Ukrainian interior, two weaponless “fighters,” an AI that still cannot script attacks, and gates that PASS broken input.** Portfolio Definition of Done is still ~**2/50** screenshots / **0** git tags / no `mod/dist/UkraineMod.big` on this VM.

---

## Domain colour (authoritative for Round 8 decisions)

| Domain | R8 | One line |
|---|---|---|
| Models / W3D hygiene | **GREEN** | 463 UKR w3d; `CheckSubObjects` PASS ([Renderer](bc-5a26e500-1bf4-539b-8b47-32a710b3e8d6)) |
| Heraldry textures | **GREEN*** | Star hashes gone; tryzub on disk (*content gate not runnable on Linux) |
| Cameos (pixels) | **GREEN** | Duplicate-cameo census clean |
| Cameo **gate** | **RED** | Vacuous PASS at `-MinColours 256` ([Red Team](bc-013dd299-2663-5aff-8e95-1f5f4b86747d)) |
| Text (reachable CSF) | **GREEN** | 0 GLA reachable; advert-vs-build ~8 lies remain ([Text Lead](bc-bccf032f-d81d-5872-b97f-0e7c660f457b)) |
| HIMARS mechanism | **AMBER** | Weapon/poison/goo fixed; SCUD tex + siren open ([Gameplay](bc-9ac772b4-720f-5834-9d6e-88a9f22a8d36)) |
| Combat correctness | **BLACK** | `Ukr_Sokol` + `Ukr_GAVehicleTechnical` = `CAN_ATTACK`, no `WeaponSet` |
| Skirmish AI | **RED** | Empty Ukraine script library; `CheckAICommandSets` 2 FAIL (Zel T-64) |
| Friend-facing shell | **RED** | Score / picker / load portrait / main menu retail ([UI Shell](bc-6e3b5c71-5b25-5c71-bf71-46f20a95e4af)) |
| Audio EVA/voices | **GREEN**/AMBER | EVA 43/43; in-match music still USA via SCB ([Audio Lead](bc-0d40f6ca-e28e-53fc-82de-5f1001939a40)) |
| Release / DoD | **RED** | NO-SHIP; 0 tags; dist `.big` absent here |
| Gate honesty | **AMBER** | 3 gates PASS broken input; `CheckCameos`/`CheckSciences` still missing ([QA Lead](bc-13ac17be-5f4e-58b3-983e-1ae72b4453e5)) |

\*Confirm with art-director report when it lands.

---

## Locked decisions

| ID | Decision | Owner to execute |
|---|---|---|
| **R8-B3** | APPROVE Zel Arms Dealer slot 5 → LightTank (both sets) | **integrator** L3 |
| **R8-UI** | Recommend standing `UI_SHELL_DESIGNER` | Product Owner |
| **R8-STAR** | Do **not** re-work star removal; brief score/badge/HIMARS shell instead | art-director / ui-shell |
| **R8-SHIP** | NO-SHIP until deploy + SHA parity + QA sandbox | release |

---

## Ranked fix briefs (spawn after art-director DONE)

| Pri | Work | Lane | Owner | Falsifiable DoD |
|---:|---|---|---|---|
| 1 | Apply **R8-B3** (2 lines × 2 sets) | L3 | integrator | `CheckAICommandSets` 2→0 |
| 2 | WeaponSet for Sokol + Technical (or strip `CAN_ATTACK`) | L1 propose→integrator | gameplay → integrator | `CheckCombatWiring` / object has PRIMARY weapon |
| 3 | `MutiPlayer_ScoreScreen` MappedImage + texture | L8 | ui-shell + art-director | name resolves; capture end-of-match |
| 4 | HIMARS residual: replace `SCCScudStorm_GLA` + `ScudStormInitiated` | L8/L9 | art / audio → integrator wiring | no `*_GLA` reticle; non-SCUD initiate sound |
| 5 | Gate honesty: fail-closed empty cameo check; armour name resolve; wire `CheckForbiddenSymbols` into DeployMod | tools | qa-lead | `-SelfTest` inject FAIL |
| 6 | Fix advert-vs-build CSF lies (~8) | L5 | text-lead | CheckTextCoverage + manual list closed |
| 7 | Load-screen Ukraine `GeneralPersona` (NUM_GENERALS trap) | L10 propose → integrator | architect → integrator | load portrait non-null capture |
| 8 | Ukraine SCB script library / music Set (blocked package) | script | gameplay (+ audio for music cue) | `AUDIO-MUSIC-SCRIPT-L4` unblocked with round-trip |

**Do not spawn in parallel on the same lane.** Integrator drains queue age-order. No `Generals.exe` on this Linux VM — captures stay with the Windows host / qa-lead lease.

---

## Queue residue (integrator)

| Package | Status |
|---|---|
| `AUDIO-MUSIC-SCRIPT-L4.txt` | blocked (no SCB round-trip owner) |
| `ROUND7-B3-E1.md` | **unblocked by R8-B3** — ready to merge |

---

## Catalogue drift to fix (docs only)

- `ISSUES-CATALOGUE.md` still marks **B-07 IN FLIGHT**; renderer says cameo-raster path **retired** Round 6 — update catalogue when text-lead/art touch docs.
- `mod/README.md` cites missing `STATUS.md` — release/docs debt.

---

## Fleet hygiene

11/12 reports landed. Art-director still ACTIVE. Side branches `cursor/renderer-round8-audit-e8d6` and `cursor/ui-shell-round8-audit-e4af` are obsolete once reports are on `cursor/org-audit-round8-eb88` — do not open separate PRs for them.
