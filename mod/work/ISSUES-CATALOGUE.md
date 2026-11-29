# USER-REPORT CATALOGUE — cycle 005 (2026-11-28)

Every issue the user reported this session, with status and owner. The review bar: nothing
ships until the orchestrator is satisfied, per the user's instruction.

| # | Report | Status | Owner |
|---|---|---|---|
| 1 | Game crashed mid-play (twice: once with dumps, once silent) | **ROOT-CAUSED v2.10**: v2.2 Civilian AI rebind → unguarded `duplicateAndQualify` at match start; rolled back. The silent second crash: possible concurrent-instance conflict (agent game launches during user play — forbidden since) | DONE |
| 2 | Leleka recon drone "couldn't get it to fly anywhere" | **ROOT-CAUSED + FIXED v2.11**: it carried the retail special-power payload locomotor (`Speed=0` by design). New `Ukr_LelekaLocomotor` (hover, speed 45) | DONE |
| 3 | Unavailable build buttons show no shade difference | Evidence interrupted before capture; mechanisms verified correct statically | **A-12e (held — game idle until user confirms done playing)** |
| 4 | Click-portrait still GLA in bottom-right panel | Same session; also incomplete. Queue image being Ukrainian proves the names resolve — needs in-game truth | A-12e (held) |
| 5 | Worker build menu imagery "TERRIBLE" (pale, samey, grass-tile) | **IN FLIGHT — B-07**: offline W3D renderer replaces ALL drawn art with real model renders (36 identities, both sizes) | B-07 |
| 6 | Two more build menus "terrible" | Same root (drawn sheets) — same fix | B-07 |
| 7 | "Still seeing GLA imagery" (Saper portrait, red headband) | Same fix | B-07 |
| 8 | Some workers look GLA, some Ukrainian | Hypotheses: general-variant workers verified converted (UKRW2/3/4); construction-scene worker sub-objects inside building A4/A6 models not audited; supply trucks; possibly correct enemy GLA. **Needs diagnosis** | **A-15 (resume)** |
| 9 | Patriot Battery "Requires Command Post" though player starts with one | **ROOT-CAUSED, fix pending**: playing a general starts with a general-variant CC; the Patriot object's prerequisite names only the base CC. Same bug class likely hits LightTank/Abrams/Igla post and every object with single-name building prereqs. Multi-name precedent exists (AD lines) | **A-15 (resume)** |
| 10 | Palace upgrades "all feel too GLA" | **IN FLIGHT — B-09**: re-theme Fortified Structure + Camouflage to Ukrainian identity, replace Anthrax Beta | B-09 |
| 11 | "Instead of worker shoes… winter coats. Russia has always killed their power before winter" | **IN FLIGHT — B-09**: new `Upgrade_UkrWinterCoats` (worker speed effect preserved), own button/icon/csf | B-09 |
| 12 | Audio "reverted to GLA bits" — wants GLA lines repurposed with Slavic accent | The 207-field residue (known). User direction: **synthesise our own lines, Slavic-accented, re-point the voice events** | **B-08 (new)** |
| 13 | Armour Plant build freeze (A-19b escalation) | Suspected mis-attribution to the #1 crash; A-12e re-test incomplete | A-12e (held) |
| 14 | 5 Ukraine faction-select tips (B-05) | **DONE v2.12** - 4 labels replaced, round-trip verified | DONE |
| 15 | Hole SOLD-state anim + BombTruck pivot (cosmetic, documented) | Low priority, documented | backlog |

## Standing rules for the teams
- The user's game machine is THEIRS. No agent launches `Generals.exe` until the user says the session is over.
- Every fix lands through the gate pipeline (24 gates). Nothing ships without parity.
- The orchestrator reviews every deliverable; unsatisfactory work goes back, per the user's instruction.

## Added 28 Nov (user, pre-bed)
| 16 | "The AI Ukrainian army did nothing when I was playing against it" | FIXED statically (A-25: 22 patched maps, crash vector structurally eliminated); in-game test queued for the morning session | A-25 |
| 17 | **"Ukraine vs Ukraine says I win immediately, game over"** | **MECHANISM LOCATED, NOT PINNED.** The engine defeats a player the instant they own ZERO objects (`VictoryConditions.cpp:145` sets both NOUNITS\|NOBUILDINGS; `hasSinglePlayerBeenDefeated` then tests `!player->hasAnyObjects()`). So the AI opponent is spawning with nothing. ~15 static candidates ruled out with source evidence (Owner=, Side=, models, sciences, commandsets, INI nesting, duplicates, AI build lists, ally/team collision, side-count overflow) - see `mod\work\INSTANT-WIN-FINDINGS.md`. Remaining fork is map (`Player_N_Start` waypoint missing) vs template (`newObject` fails). **Blocked on one datum only the user can supply** | orchestrator (blocked) |
| 18 | `Mountain Guns` + `Rocky Rampage` carry only 3 of 4 Ukraine sides (`FactionUkraineZelenskyy` missing) | Verified 2026-11-28. Cause: their civilian `$al`/`$en` placeholder strings and extra base-faction teams consume the last of the 16-side budget. Bounded (20/22 maps complete). Documented in `mod\work\SIDES-BUDGET.md` | backlog |
| 19 | 198 of 198 UI cells now non-flat; art issued as v2.20-art-merge | **DONE + DEPLOYED**, parity PASS, installed == dist verified 2026-11-28 15:27 | DONE |
| 20 | **"Icons look pale, samey, garbage" — MEASURED AS A REAL DEFECT** | **PART FIXED (22 of 88 cells).** Was 198 cells / **133** distinct images / 88 duplicated. Rank badges (10) and general medallions (12) are heraldry, not organic subjects, so they were rendered here and **judged good by eye** (`FOR REVIEW\heraldry-preview.png`): bevelled rings, gold tridents, per-general motifs, a real rank ladder. Now **198 cells / 153 distinct / 63 duplicated**. Two attempts at the rest were **made and reverted as net losses** — see `mod\work\DISTINCTNESS-VS-QUALITY.md`; the B-07 model renders are distinct but look like T-pose mannequins, i.e. the "boxy shapes" the user already rejected. Remaining 20 groups genuinely need illustrated art → `FOR REVIEW\GROK-BRIEF-ROUND4-DISTINCT.md` | **part fixed - needs art** |
| 21 | CheckBalance reported as a failing gate | **NOT A GATE FAILURE - A HARNESS BUG.** The driver passed `-SkipFreshPack` to a gate that does not accept it; the resulting error was counted as FAIL. `CheckBalance` actually reports **9 passed, 5 warning, 0 failed, RESULT: PASS**. Fixed by `tools\Run-GateSuite.ps1`, which probes each gate's parameters before invoking it. Full suite: **25 PASS / 0 FAIL** before the two new art gates were added | DONE |
| 22 | BALANCE-006 findings 1-4 (F-16 timer, Dobrobat cost, fake T-72 crushing, M142 timer) | **APPROVED + FIXED 2026-11-28.** Adjudicated with `tools\Adjudicate-BALANCE006.ps1` (was: all four NOT APPLIED). Now: F-16 approval 1700->600, M142 delivery 840->600, `Ukr_StormVolunteer` BuildCost 450->250, fake T-72 KindOf gained `DONT_AUTO_CRUSH_INFANTRY`. 4 lines, 3 files; INI gates all PASS after | DONE |
| 23 | "Minefield has no build slot / slot retirement pending" | **NOT PENDING - already done by A-28.** Slot 2 of all four worker sets sells `Command_ConstructUkrMinefield`; Dragon's Teeth is slot 8. The retired item is the 400cr single-mine `Ukr_Command_ConstructGLADemoTrap` (object kept, slot retired). My earlier "no build slot" reading used the wrong button names and was wrong | DONE (corrected) |
| 17 | Fake vehicles: "super cheap, destroy very easily, move like the real thing - Ukraine makes fake tank fleets to fool Russian satellite recon" | IN FLIGHT - A-26 (inflatable T-72 + HIMARS decoys) | A-26 || 18 | "The special Ukraine infantry unit (the Jarmen Kell equivalent) - make it a sexy blonde Ukrainian chick pic" | IN FLIGHT - B-07: painted hero portrait (Sokol as a blonde Ukrainian woman sniper, retail general-portrait genre) + tooltip pronouns; rename option (Sokol -> Lastivka) flagged for the user | B-07 |
