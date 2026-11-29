# Package 1 - Arms Dealer command sets (L3) - APPLIED

**Package id:** `P1-ARMSDEALER-SLOTS`
**Lane:** L3 - `mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini` (sole writer: integrator)
**Applied:** 2026-11-29 08:2x
**Backup:** `mod\work\backup\integ-20261129-082122\CommandSet\UkraineCommandSet.ini`

## What was applied

All six Arms Dealer sets. Approved interaction: **delete/move the second slot-3 decoy**, per the
orchestrator's ruling (option "Move to slot 9"), plus **Fix B** (Hrom gains the T-64 at slot 12).

| Set | slot 3 (SpyDrone) | decoy | slot 12 |
|---|---|---|---|
| `Ukr_GLAArmsDealerCommandSet` | **restored** | moved 3 -> **9** | T-64 (already) |
| `Ukr_GLAArmsDealerCommandSetDelivered` | **restored** | dropped (slot 9 = M142 here) | T-64 (already) |
| `Ukr_Zel_GLAArmsDealerCommandSet` | **restored** | kept at **5** (3rd copy dropped) | Shtab (unchanged) |
| `Ukr_Zel_GLAArmsDealerCommandSetDelivered` | **restored** | kept at **5** | Shtab (unchanged) |
| `Ukr_Hrom_GLAArmsDealerCommandSet` | **restored** | moved 12 -> **9** | **T-64 (new)** |
| `Ukr_Hrom_GLAArmsDealerCommandSetDelivered` | **restored** | dropped (slot 9 = M142 here) | **T-64 (new)** |

## Deviations from the brief, and why

1. **Fix A was not a literal delete.** The brief said "delete the second
   `3 = ...InflatableHimars`" in all six. In the base-general and Hrom sets that line is the decoy's
   *only* home, so a literal delete would have removed the A-26 HIMARS decoy from both generals
   entirely. Orchestrator ruled: move to slot 9 (documented-retired / free pre-upgrade in every base
   set, and overwritten by the Delivered variant). SpyDrone outcome is identical; decoy preserved.
2. **Zelenskyy's slot-3 line was dropped, not moved.** Zelenskyy already carries the decoy at slot 5
   (and had a redundant third copy at 3). Moving 3 -> 9 as well would have *tripled* it. Slot 5
   kept, slot 3 restored to the Spy Drone.
3. **Two stale comment blocks corrected**, not left to lie: "slot 6 is this set's only free slot" and
   "slots 6 and 12 are this set's free slots (measured 2026-11-28)" were both false after the move.

## Not applied (deliberately - brief scope)

`B3` (Zelenskyy Light Tank at slot 5) and `C1` (RPG Trooper prereq
`Ukr_GLATunnelNetwork` -> `Ukr_GLABarracks`) are in `mod\work\queue\GAMEPLAY-ROUND7.md` but were
outside the approved scope for tonight. They are the remaining 6 gaps.

## Gates - verbatim

`CheckAICommandSets.ps1`: **before 8 gaps -> after 6 gaps**

Cleared: `teamUkrWave2FastHrom` and `teamUkrWave2MixedHrom` (Light Tank now reachable for Hrom).
Remaining 6: 2 x Light Tank (Zelenskyy only) + 4 x RPG Trooper (base, Zelenskyy, Hrom, Melnyk).

```
RESULT: FAIL - 6 command-set gap(s)
```

`CheckBlockNesting.ps1 -SkipFreshPack`:
```
RESULT: PASS - every column-0 block header has a matching End, and no End closes nothing
```

`ValidateFaction.ps1`:
```
objects : 70   model refs checked : 1343   hierarchy clashes : 0
missing hlod/refs : 0   bad animations : 0
RESULT: PASS - every model resolves, no hierarchy collisions, all our animations exist
```

`CheckSubObjects.ps1`:
```
models scanned : 462   bad sub-object names : 0   unresolved hide/show : 0
RESULT: PASS
```

## Deploy note (important)

`mod\dist\UkraineMod.big` was packed at **08:32:53**, i.e. *during* this merge, by the `release` agent.
The pack nonetheless contains this package's functional change: the archived
`UkraineCommandSet.ini` differs from my final tree by **22 lines, all of them comments, 0 code**.
See `mod\work\queue\P3-DEPLOY-PARITY.md`. The shipped build has no stale slot-3 decoy line.

## Invariants checked

- 41 `CommandSet` headers / 41 column-0 `End` - BALANCED.
- CRLF=758, bare LF=0 - line endings preserved (file is CRLF throughout).
- **Duplicate slots across all six sets: 0.** Verified by `verify-slots.ps1` (in this directory),
  which parses each block and reports per-slot collisions rather than assuming.
- No slot index > 14 in any set (15-18 are parsed but never displayed).
- `Ukr_Command_ConstructInflatableHimars` still referenced: 8 lines -> 6 (net -2, both redundant).
