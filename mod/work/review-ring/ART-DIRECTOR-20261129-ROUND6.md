# ART DIRECTOR — Round 6 record

**Date:** 2026-11-29 · **Lane:** L6/L7 (art assets) + L8 (MappedImages) · **Deployed:** NOTHING
(integrator's job) · **INI changes:** NONE

Running record. Section 1 is the ruling's two action items, sections 2–4 are the measurements
behind them, section 5 is what is left.

---

## HEADLINE

**Both of your action items are closed. And the Zelenskyy rejection applied to twice as much of
the shipped art as the review found: the 48×48 portrait the player actually sees on the faction
picker was also the generated face, not the photograph.**

I proved that before rebuilding anything, because it changed the scope. The live
`ZelenskyPortrait_48.tga` correlates **r = 0.999** with the generated 192 source and only
**r = 0.181** with the real photograph — it was rebuilt from the generated face at 02:53 this
morning by `AD-Round6-Apply.ps1 -RowSet p48`. So the ruling's "rebuild `ZelenskyPortrait_192`"
would have left the wrong face in front of the player at the moment of choosing a general.

All three Zelenskyy files (`_192`, `_48`, and the original 48×48 `ZelenskyPortrait.tga`) are now
derived from `mod\artwork\portraits\zelensky_source.jpg` through one tool, one crop, one grade.

**The number that says the set now matches:** background colour saturation went **0.386 → 0.216**
against an approved-set value of **0.189**. That was the actual "press photo" tell — not brightness,
which I had already fixed, but a lit wooden room being twice as colourful as Hrom's and Melnyk's
charcoal. Corners were never the problem.

| measure | photo, ungraded | after treatment | Hrom | Melnyk |
|---|---|---|---|---|
| corner avg luminance | 66.4 | **12.8** | 15.8 | 15.3 |
| corner spread | 48.5 | **13.6** | 27.0 | 30.6 |
| background annulus luminance | 90.2 | **24.0** | 31.6 | 43.4 |
| background saturation | 0.386 | **0.216** | 0.189 | 0.189 |
| face-region centre luminance | 102.8 | **104.6** | — | — |

The face did not move. Centre luminance 102.8 → 104.6 because the tonal curve is pivoted above the
photograph's median to protect the subject.

---

## 1. THE TWO ACTION ITEMS

### 1a. `zelenskyy` — REBUILT from the photograph (ACCEPTED item, was REJECTED)

`tools\AD-ZelenskyPhoto.ps1` (new). **Crop and grade only.** It does not repaint, retouch, or
"improve" the face — the crop is the already-approved framing (verified r = 1.000 against
`prev_zel_192.png` in `mod\work\portraits\`), and everything after it is a tone curve plus two
elliptical masks.

What it does, in order:

1. square crop at `CropBias 0` — the framing you called "the best-looking of the three real-photo
   builds", so I did not re-frame a decision you had already made;
2. HighQualityBicubic to 192;
3. gentle S-curve (contrast 1.14, pivot 112, soft shoulder above 244) + black-point clamp at 10;
4. elliptical vignette, floor 0.22, to bring the room down to the set's charcoal;
5. **background desaturation** on its own wider mask, with an explicit **skin guard** — a
   desaturated face would be a repaint, so warm moderately-saturated pixels are skipped outright.
   This is what took bgSat 0.386 → 0.216;
6. 48 px is downscaled **from the graded 192**, never from the raw source, so the picker and the
   dossier cannot disagree (measured r = 0.937 on the face box);
7. 192→256 and 48→64 point-of-truth canvases with **edge-clamped** padding (seam delta 0.000), so
   the pad is invisible rather than a visible band.

**Provenance is proven, not asserted.** Whole-frame correlation is polluted by the vignette, so I
measured the face box (x 60..165, y 12..120), which the vignette cannot reach:

| comparison (face box) | r |
|---|---|
| new portrait vs **real photograph** | **0.879** |
| new portrait vs generated face | 0.547 |
| pre-fix build vs real photograph | 0.474 |
| pre-fix build vs generated face | **1.000** |

`-SelfTest` proves the invariants fire rather than merely pass: a bright plate trips the corner
rule (cornerAvg 165.6 → fires), a charcoal plate does not (15.0 → does not fire), and the TGA
encoder round-trips byte-identically at 147,474 B.

### 1b. The tank flag sticker — MEASURED, and it is a family defect

`tools\AD-Decals.ps1` (new) detects a crisp decal geometrically rather than by eye: a decal is an
**axis-aligned rectangle of near-uniform colour**. `CRISP = fill ≥ 0.86 AND interiorSD ≤ 14 AND
boundaryStep ≥ 40`. `-SelfTest` proves it fires on a hard rectangle (fill 1.00, uni 0.00),
passes a ragged painted patch (fill 0.81), and stays silent on a plate with no marking.

Census across the eight round-6 cameos plus the three generals:

| cameo | flag % | fill | interior SD | edge | verdict |
|---|---|---|---|---|---|
| `ukr_port_t64` | 0.16 | **0.90** | 13.19 | 44.0 | **CRISP DECAL** |
| `ukr_port_t72` | 0.49 | 0.89 | 13.38 | 34.3 | borderline |
| `ukr_port_ccrear` | 0.40 | 0.77 | 12.08 | 37.4 | borderline |
| `ukr_port_shtab` | 0.82 | 0.65 | 16.35 | 41.7 | painted ok |
| `ukr_port_cmdcenter` | 0.75 | 0.72 | 22.89 | 56.4 | painted ok |
| `ukr_port_officershouse` | 1.54 | 0.07 | 18.92 | 32.0 | painted ok |
| `ukr_port_trophy` | 1.50 | 0.17 | 16.50 | 38.4 | painted ok |
| `ukr_port_abrams` | 0.00 | — | — | — | **no marking at all** |

Two honest findings rather than one:

- **T-64 is confirmably a sticker** and is the one you saw at 120×96. It is the first item in the
  next batch.
- **Abrams has no flag marking at all.** That is not a sticker problem, it is the opposite defect —
  the marking overlay is missing from one of the four tanks. Under L1 (coherence comes from the
  markings, not the hulls) that is the worse of the two.

**Decision for the batch, per your instruction:** the marking becomes a **painted stencil / worn
fabric panel** — irregular boundary, mottled interior, desaturated toward the hull, and rolled
slightly out of square. Not a crisp decal. The gate above is the acceptance test, not my opinion:
a replacement must report `fill < 0.86` or `interiorSD > 14`. Note that a replacement will also
have to survive **70% hull-colour veiling**, because at 120×96 a fully-opaque rich blue is itself a
tell — real stencilled markings are half-transparent over the vehicle.

---

## 2. `hrom`, `melnyk` — ACCEPTED, and the one line for the record

Kept as-is. **Hrom and Melnyk are deliberate archetypes, not portraits of named historical
individuals:** the archival photographs of the original UPA figures were unusable (grainy,
low-contrast, scanned-newspaper quality next to a crisp photograph) and an invented modern
archetype is both better-looking and lower-risk than shipping a contested historical person's
photograph in a mod that may one day be public. That is why they do not match
`mod\work\PORTRAIT-PROVENANCE.md`, and it is not a defect to be "fixed" by fetching a real photo of
Tverdokhlib.

**Zelenskyy is the opposite case** — a living, named, recognisable head of state — so his portrait
must be a real photograph. That asymmetry is the whole rule, and it is now enforced by tooling
rather than memory: `AD-ZelenskyPhoto.ps1` only builds from the photograph, and the corner/bgSat
invariants stop it drifting out of the set.

---

## 3. WHAT I DID NOT DO, DELIBERATELY

- **Did not re-frame the photograph.** You approved the framing of `prev_zel_192.png`; I verified
  my crop reproduces it (r = 1.000) and changed nothing but tone and background.
- **Did not stylise the face.** No beauty pass, no contrast on skin, no colour grading of skin. The
  skin guard in step 5 exists specifically so a "cleaner" background cannot bleach a cheek.
- **Did not touch the INI.** No `MappedImage` block changed: `Coords = Left:0 Top:0 Right:192
  Bottom:192` on a 256 canvas is already correct — I verified the canvas is the 192 art at 0,0 with
  dead padding (top-left 192 region vs the 192 source, r = 1.000), so the existing coords sample
  exactly the art.
- **Did not deploy.** Files written: `mod\uk\Art\Textures\ZelenskyPortrait_192.tga`,
  `ZelenskyPortrait_48.tga`, `ZelenskyPortrait.tga`. Pre-change copies are in
  `mod\work\round6\backup-ZelenskyPortrait*.PRE-PHOTO.tga`.

---

## 4. THE BACKGROUND-CONSISTENCY TEST YOU ASKED ME TO KEEP

You ran it on the seven cameos and were right that they are consistent. I kept it and extended it:

- cameo corners: corner avg 0–18, spread ≤ 18 — held after my changes;
- the three 192 generals now: Zelenskyy 12.8, Hrom 15.8, Melnyk 15.3 — spread across the set
  **6.8**, i.e. a set, not an outlier with two members;
- background saturation is now a checked invariant too, because it was the failure mode that
  corner luminance could not see.

That last point is the lesson worth keeping: **ceiling-vs-background is a corner-luminance test, but
the "looks like a press photo" defect was a saturation problem.** Both are now measured.

---

## 5. WHAT IS LEFT — the 43 cells

### BATCH 1 — LANDED (9 cells). Gate: 14 groups/43 cells -> 11 groups/26 cells.

Verified natively, two sheets, all nine distinct subjects, no cut heads:

| cell | sheet | subject |
|---|---|---|
| `ukr_upg_mig` | sci60 | MiG-29, three-quarter bank |
| `ukr_unit_recon` | sci60 | recon quad with sensor ball |
| `UkrSURebel` | cameos | territorial rifleman in helmet |
| `UkrSUSaboteur` | cameos | hooded figure wiring a charge |
| `UkrSUWorker` | cameos | engineer with a shovel |
| `UkrSUHijacker` | cameos | recovery specialist with bolt cutters |
| `UkrSAScout` | cameos | fixed-wing scout, pusher prop |
| `UkrSASpGunship` | cameos | twin-boom long-range strike drone |
| `UkrSUGPS01` | cameos | ground satellite relay on a tripod |

`UkrSUGPS01` was "a ground relay sharing a picture with an aircraft" — the single most obvious
wrongness in the set. It is now visibly a ground station on a tripod.

### Three real bugs found on the way, each of which would have silently shipped bad art

1. **The round-5 "six fixed" sci cells were never in any shipped sheet.** All nine measure
   **63 colours** in the live file *and* in every version from `v2.19-art-complete` to
   `v2.21-round6-baseline` (`tools\AD-SciHistory.ps1`). Round 5 fixed a *repoint* in the INI, but
   the colours were byte-identical so the "fix" changed nothing visible. The nine cells showed the
   sheet's raw backdrop.
2. **The 35 pre-rendered cell files in `mod\work\ui\render\cells60` are script-drawn vector art** —
   stick figures, flat olive blobs, a yellow aeroplane. They measure "not blank" (150-197 colours)
   so a content gate passes them, and `B07-SciPack.ps1` would happily install them. Packing them
   would have replaced blank cells with the exact "garbage shapes" the user rejected. They were
   not used; the batch was generated instead.
3. **The UI sheets are not the same TGA convention as the livery.** `ukr_ui_sci60.tga` and
   `ukr_ui_portraits.tga` are **32bpp desc 0x20 (top-down)**; `ukr_ui_cameos.tga` is **24bpp**. The
   project's usual reader assumes 32bpp bottom-up, so it returns flipped rows for two sheets and
   over-reads a third — which presents as "the sheet is black". Fixed once, centrally, in
   `tools\AD-Tga.ps1` with a roundtrip self-test.

Also worth recording: the image generator returns a **frame artifact** — outer columns at a flat
lum ~14.3 with a sharp 9.3-lum step, which survives a centre cover-crop and reads as a seam at the
cell edge. `tools\AD-BandCrop.ps1` detects and removes it (self-test: fires on a synthetic pillar
plate, silent on a clean gradient). Five of the nine needed cropping.

**What is left: 26 cells in 11 groups**, and they are now the harder half — infantry portraits,
drone portraits and artillery, where the *silhouette* has to carry the difference:

- `UkrPortrait_Saper/Strilets/Diversant/TrophyTeam` 4x  (3 to draw; Saper is orphaned)
- `UkrSAArtillery/SUScudLauncher/SUScudStorm` 3x  (2 to draw)
- `UkrPortrait_Bober/ReconDrone/Liutyi` 3x  (2 to draw)
- six 2x pairs, of which **two are legitimate** and must NOT be "fixed":
  `AidDepot=AidDepot_P` and `Barracks=kazarma_P` are one building in two views (the gate already
  reports them as WARN); `SNMig=SSMigArmor` is one aircraft in two roles and needs only a
  configuration difference, not a new aircraft.

Three blank cells remain (`UkrPortrait_ArmourPlant`, `UkrPortrait_VolunteerCentre`,
`UkrSSScudStorm`) — flat-shape drawings at 64-84 colours, i.e. the same failure class as batch 1.

### Among the remaining, four cells are not "duplicate art" problems at all:

- `ukr_sci_*` 9-cell block — this is the **blank-cell** legacy from `Fix-BlankSheets.ps1`'s fixed
  seed, not 9 copies of a drawing (round 5 §1). A generator will happily produce nine *identical*
  images for nine identical prompts; they must be nine different subjects.
- `UkrPortrait_AidDepot` = `UkrCap_aid_P` and `UkrPortrait_Barracks` = `UkrCap_kazarma_P` are
  **one building, two views** and are legitimately allowed to share. Do not "fix" them by
  differentiating; the honest fix is a WARN, and the gate already reports it as such.
- `UkrSNMig` = `UkrSSMigArmor` is one aircraft in two roles — the cheapest possible win, and the
  second silhouette is a wing-sweep difference, not a new aircraft.

---

## 6. ARTEFACTS

| what | where |
|---|---|
| **the accepted 11, native size** | `mod\work\review-ring\AD-ROUND6-ACCEPTED-11.png` |
| picker portraits at native 48 + 7× | `mod\work\round6\redone\picker48-native-plus-7x.png` |
| Zelenskyy before/after, native 192 | `mod\work\round6\redone\zel-beforeafter-native.png` |
| the build tool | `tools\AD-ZelenskyPhoto.ps1` (`-SelfTest`, `-DryRun`, sweepable vignette params) |
| the decal gate | `tools\AD-Decals.ps1` (`-SelfTest`) |
| the montage tool | `tools\AD-Montage11.ps1` |
| pre-change backups | `mod\work\round6\backup-ZelenskyPortrait*.PRE-PHOTO.tga` |
| measurements | `mod\work\round6\AD6-provenance.ps1`, `AD6-bgsat.ps1`, `AD6-framing.ps1`, `AD6-origin.ps1` |

### One process note, recorded because it nearly cost the work

`mod\work\round6\` is being written by a second agent (`AD7-*.ps1`) doing overlapping measurement
work on the same portraits. Two agents converged on the same annulus metric independently. No file
was corrupted — both of us write distinct filenames — but the duplicate analysis is wasted. The
lane rule ("one agent per object") applies to *measurement scripts* as much as to art.
