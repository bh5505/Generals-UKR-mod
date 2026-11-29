# P3-DEPLOY-PARITY - report only, NOT APPLIED (release lane, not mine)

**Raised by:** integrator, 2026-11-29
**Status:** informational. No action taken, and none should be taken by me.

## The finding

`mod\dist\UkraineMod.big` was **deployed at 08:32:53** while both of my packages were being applied
to `mod\uk`. `mod\dist\VERSION.txt` says:

```
Tag        : v2.26-round7-fixes
Summary    : Round 7: Arms Dealer command sets (Spy Drone restored in all six, T-64 to Hrom),
             HIMARS de-GLA weapon swap + goo/poison removal, ...
Packed     : 2026-11-29 08:32:53
```

The `release` agent deployed a tree that was **mid-edit**. That is not a rule I can enforce (deploy
is not my lane), but it produced a concrete, testable question: does the shipped `.big` match the
intended fix?

## Verified: the deployed pack contains the functional fixes

`CheckBigPayloads.ps1` compares all 1,476 archive entries against the source tree.

| file | archive | v2.26 snapshot | my final tree | verdict |
|---|---|---|---|---|
| `CommandSet\UkraineCommandSet.ini` | 36,385 | 36,385 | 37,591 | **comments only** |
| `Object\Ukr-035_Ukr_HimarsBattery.ini` | - | 50,158 | 50,158 | **SHA-256 identical** |
| `Weapon\UkraineWeapon.ini` | - | 26,524 | 26,524 | **SHA-256 identical** |
| `ObjectCreationList\UkraineOCL.ini` | - | 3,419 | 3,419 | **SHA-256 identical** |

Diff of the archived command-set file against my final tree: **22 changed lines, 0 of them code.**
Every line is a `;` comment - documentation I added at 08:31 and 08:34, after the pack was cut at
08:32:53.

So the shipped build has:

- Spy Drone restored in all six Arms Dealer sets (slot 3 no longer overwritten)
- T-64 at slot 12 for base and Hrom, both variants
- the HIMARS decoy relocated to slot 9 (base) / kept at slot 5 (Zelenskyy)
- the weapon swap, all three poison paths gone, 72 goo lines gone, bio-bomb flare gone
- reticle `Color` omitted, `NumberOfShots = 9`

**What ships is functionally what I intended.** The only difference is stale comments.

## The one real problem: the comments that ship are WRONG

The archived file still contains the *pre-edit* comment block at line ~660 that says:

```
;   Ukr_GLAArmsDealerCommandSet          uses 1-4, 7-11, 13, 14 -> 5, 6, 12 free
;   Ukr_Zel_GLAArmsDealerCommandSet      uses 1-4, 7-14   -> 5, 6 free
;   Ukr_Hrom_GLAArmsDealerCommandSet     uses 1-5, 7-11, 13, 14 -> 6, 12 free
```

That is now false: those sets have **no** free displayable slot. A future agent reading the deployed
file would conclude slots 5/6/12 are available for Zelenskyy's T-64 and be wrong. My live tree
corrects it; the pack does not.

## Recommendation for `release`

Repack from the current tree and re-run `WriteDistVersion.ps1`. This is a **comment-only** delta, so
it is safe with no gate risk, but it should be the release agent's decision, not mine.

**Bigger process point:** deploy happened while I held open write handles on four L1/L3 files. A
deploy during a merge window will always capture a partially-applied package. Either the deploy lane
should read a queue drain marker, or `release` should not run while a package is in flight. Flagged
to the orchestrator, not fixed here.


---

## INTEGRATION RECORD - integrator, 2026-11-29 10:47

**Closed with no integrator action required, and none taken.** This is a release-lane report.

Its one actionable ask - "repack from the current tree and re-run WriteDistVersion.ps1" - is satisfied
by the 2.28 repack shipped in this pass. The comment-only delta it documented is now in the archive,
and CheckBigPayloads is back to 0 mismatches.

Its process point ("a deploy during a merge window will always capture a partially-applied package")
is not fixed by this file; the standing answer is 	ools\Freeze-And-Pack.ps1, which packs from a
digest-verified staging image (d1 == staging == d2) rather than from the live tree, and refuses while a
package is undrained. That is what -Ship does and it is the only supported path to a release here.