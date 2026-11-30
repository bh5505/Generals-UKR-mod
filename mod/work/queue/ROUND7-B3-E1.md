# ROUND7-B3-E1 - the two GAMEPLAY-ROUND7 diffs that were NOT shipped

**Raised by:** integrator, 2026-11-29, when draining `GAMEPLAY-ROUND7.md`.
**Status: split.** B3 **shipped** R8 (`INTEGRATOR-R8-B3.md`). E1 still deferred pending audio-lead.

**Why this file exists at all:** the `.md` queue hole meant `GAMEPLAY-ROUND7.md` could never block a
freeze. That is fixed (`Freeze-And-Pack.ps1` T7c), and this file is the honest residue of the package
so the next freeze cannot silently forget it either.

---

## B3 - Zelenskyy has no producer for `Ukr_GALightTank` — **DONE (R8-B3, 2026-11-30)**

**Shipped:** integrator L3, architect-approved R8-B3. Slot 5 in both `Ukr_Zel_GLAArmsDealerCommandSet*`
is `Ukr_Command_ConstructUkrLightTank`; `CheckAICommandSets` 2 -> 0 gaps. Evidence: `mod/work/review-ring/round8/INTEGRATOR-R8-B3.md`.

~~**Measured state, this tree, 2026-11-29 10:20.** Both Zelenskyy Arms Dealer sets are completely full;
there is no spare slot, so the tank can only go where a **duplicate** decoy sits.

| Set | slot 3 | slot 5 | slot 6 |
|---|---|---|---|
| `Ukr_Zel_GLAArmsDealerCommandSet` (195-216) | `Ukr_Command_ConstructUkrSpyDrone` | `Ukr_Command_ConstructInflatableHimars` | `Ukr_Command_ConstructInflatableT72` |
| `Ukr_Zel_GLAArmsDealerCommandSetDelivered` (224-240) | `Ukr_Command_ConstructUkrSpyDrone` | `Ukr_Command_ConstructInflatableHimars` | `Ukr_Command_ConstructInflatableT72` |

`CheckAICommandSets.ps1` FAILS with exactly 2 gaps, both this:
`teamUkrWave2FastZelenskyy` and `teamUkrWave2MixedZelenskyy` cannot build `Ukr_GALightTank`.

**The proposed change** (spend slot 5 - the *second* of two HIMARS decoys - on the T-64, in both sets
and in the same commit, because the Delivered variant is a mirror):

```
both sets, slot 5:
-     5 = Ukr_Command_ConstructInflatableHimars
+     5 = Ukr_Command_ConstructUkrLightTank
```

**The trade, stated plainly:** Zelenskyy loses one of two 55-hp HIMARS decoys (the slot-6 T-72 decoy and
the base set's slot-9 decoy are untouched) and gains a T-64 that survives `Upgrade_UkrHimarsDelivery`.
Gate: **2 -> 0**, the AI build list goes fully green.

**Do NOT apply without `architect` sign-off.** It is a player-visible roster trade, not a bug fix.
This is the one thing in the whole round-7 submission where a general loses something.~~

---

## E1 - the faction's only superweapon still announces with a GLA EVA line (1 line, L4-adjacent)

**File:** `mod\uk\Data\INI\SpecialPower\UkraineSpecialPower.ini:7`

```
-  InitiateSound       = ScudStormInitiated
+  InitiateSound       = AirRaidSiren
```

**Where it stands, verified:** neither token is defined in `mod\uk\Data\INI` - both resolve from
retail, which is expected for an `AudioEvent` reference. `AirRaidSiren` is asserted present at
retail `SoundEffects.ini:70`.

**Why it was held:** `P2-HIMARS-DEGLA.md` recorded it as "NOT in the approved list". It is one line and
it is the last GLA audio tell on the faction's signature weapon, so it is cheap - but "cheap" is not
"approved", and an unapproved audio swap on the superweapon is exactly the kind of change that ships
without anyone having heard it.

**Rules:** `audio-lead` owns L9 voice content, but this is an `InitiateSound` field in an L4-adjacent
SpecialPower block that the integrator writes. Route the decision through `audio-lead`
(`mod\work\ORG.md` §2.1 lists `Eva.ini`/`Voice.ini`/`Speech.ini`/`SoundEffects.ini` as L9, and this is
none of those).

---

## What is actually left for a future round, in one line

One line of L4-adjacent audio (the superweapon siren / E1, needs audio-lead approval). B3 is closed.
