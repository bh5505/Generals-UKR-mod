# GOAL.md — the project's persistent objective

This file is the source of truth for `/goal`. It survives context compaction and restarts.
Read it at the start of every goal turn. Update `## Progress log` as work lands. Do not
rewrite `## The objective` without the user's explicit instruction.

---

## The objective

Build the **Ukraine faction for C&C Generals: Zero Hour** — a fourth faction plus three
generals — to the standard set by the original proposal (`proposal/zelenskyy-proposal.html`)
and its research corpus (`research/*.md`), shipped as a patch-safe `.big` overlay that never
touches the game install.

**The proposal's own promises are the acceptance criteria.** From its sell sheet, verbatim
intent:

> Ukraine is the asymmetric faction: cheap swarm drones, conscripted masses, borrowed Western
> steel, and the best air defense in the game — against the odds, by design.
>
> **Real weaknesses, not free wins.** Weakest air in the game, heavy armor behind a $2000
> upgrade, militia that can literally desert, an income depot you must defend. Every surplus
> has a named counter. Balanced to the existing 9.

Generals: Zelenskyy (civilian commander — troops dig in, Patriots hold the sky, decrees raise
the economy, one reform order promotes the whole field army), Hrom (unmanned forces), Melnyk
(territorial forces).

Signature hardware from the proposal: the HIMARS Battery (6-rocket precision salvo, weaker
than a nuke, sharper than a Scud Storm, hits the enemy **economy**), the Liutyi deep-strike
drone (first unit to hit an enemy Command Centre from across the map, with a stockpile cap
and long flight), two infiltrators (Sokol — the kinetic hero in the Burton/Kell slot with C4,
kill-drivers and cliff traversal; Vesna — the Black Lotus class with hack/steal/disable plus
a Drone Jammer that eats incoming FPVs).

---

## Completion criteria (each must be PROVEN, not asserted)

1. **Playable end to end.** A full skirmish can be won with each of the four Ukraine factions
   against each stock AI. Evidence: captured session logs, not claims.
2. **Identity.** Zero stock-faction imagery, audio or text in any player-visible surface.
   Enforced by the gate set plus the architect's census; evidence in a review page.
3. **Quality.** Art matches or beats the stencil/illustration language of
   `proposal/art/*.svg` — the user's stated reference. Measured: legibility metrics +
   side-by-side against the reference SVGs.
4. **AI.** All four Ukraine generals are AI-capable on the patched map set, and stock
   factions are unregressed. Evidence: in-game sessions.
5. **Balance.** `CheckBalance` clean; the proposal's "every surplus has a named counter"
   holds — each strength listed with its counter.
6. **Patch safety.** Install, verify, uninstall cleanly; TheSuperHackers weekly patching
   keeps working; GLA/USA/China unbroken (the GLA-regression audit stays green).
7. **Distribution.** One archive plus installer plus verifier plus readme, hash-matched,
   that a friend can run without help.
8. **No silent gaps.** Every known limitation is written down in the readme and in
   `mod/work/ISSUES-CATALOGUE.md`, with an owner or an explicit decision to accept it.

---

## Working rules (binding)

- **The user's machine is theirs.** No agent launches the game while they play. Ask when unclear.
- **Every deferential shortcut is pre-declared.** One-owner-per-file; agents without write
  access report exact old→new strings.
- **Every deploy:** full gate pipeline + parity + version tag + dist sync.
- **Every deliverable is reviewed** against the 100% bar; weak work goes back with a harder
  brief, never silently merged.
- **New dispatches run on `console-commandcode/deepseek/deepseek-v4.1-flash`.**
- **Image budget:** never read a capture into an agent's context; numeric probes only.
- **Honesty over comfort.** Retail-inherited defects are labelled as such; legends are
  labelled as legends; a documented atrocity is not a game mechanic.

---

## Progress log

Newest first. Each entry: date — what changed — evidence pointer.

- **2026-11-30** — Post-GitHub pause resume inventory written. All pre-migration
  in-flight processes mapped against open PRs #1–#6 and Round 8 audits.
  Evidence: `mod/work/PAUSED-PROCESSES-RESUME.md`. Unlocked: R8-B3 (Zelenskyy
  T-64). Blocked: SCB writer (AI attack + in-match music). Conflict: Flow PRs
  #4/#5 — merge only one.
- **2026-11-28** — Cycle 005 wave deployed. Real model renders replaced drawn art (v2.14);
  decoy fleet shipped (v2.15a); full voice rollout: 137 clips, 107 clone events, 227 fields,
  zero retail voice refs (`mod/work/audio/VOICE-ROLLOUT.md`); Winter Coats + Palace re-theme +
  Cope Cages with real consumers (`mod/work/UPGRADES-005.md`); 16 prerequisite-variant fixes
  incl. the Patriot/Command-Post blocker (`mod/work/PREREQ-AUDIT.md`); 22 AI-patched maps
  (`mod/work/AI-UKRAINE-PHASE2.md`); purchase-panel icon mis-mapping fixed (v2.16);
  gate hygiene: six broken gates repaired, 24/24 wired gates green
  (`mod/work/QA-CYCLE005.md`).
- **2026-11-27** — Crash root-caused by symbol-resolved stack (v2.2 AI rebind →
  `ScriptList::duplicateAndQualify`); rolled back (v2.10). Leleka flight fixed (v2.11).
  A-15 defect list applied (v2.8). Chrome, portraits, score screen completed (v2.3–v2.7).
