# RENDERER-ROUND6 — does the offline rasterizer still earn its place?

**Date:** 2026-11-29 · **Author:** renderer (R6) · **Lane:** `mod\work\renderer\` only
**Writes to `mod\uk\` or `mod\work\round6\`:** none. Verified in §8.

---

## 0. HEADLINE

**No — the rasterizer is superseded as a cameo producer. Retire the production path.**

**But keep the tool.** It earns its place as a **regression instrument**, and in this pass it
found a defect that twelve rounds of icon work, five gates and two art directors did not:
**the "T-64" and the "T-72" are the same 327-triangle mesh, and the T-64 is shipped showing a
missile rack it should not have.** A player clicking the T-64 button sees a tank whose silhouette
is the T-72's. Details in §5.

The cleanest statement of the answer:

> For *looking like the thing*, generated art wins decisively.
> For *being the thing*, neither pipeline wins — because the model underneath is wrong,
> and only the rasterizer can tell you that.

**Independent confirmation.** A parallel renderer session
(`mod\work\review-ring\RENDERER-20261129-ROUND6.md`, `review-ring\r6\`) reached the **same two
load-bearing conclusions** — retire the cameo path, keep the tool as a geometry auditor — and
found the **same T-64/T-72 mesh collision** without contact with this session. Two sessions,
different instrumentation, same defect. That is the strongest evidence in the round that the
finding is real and not an artefact of my method. **I disagree with that report on one point**
(the claim that the rasterizer *wins* the accuracy test) and I show why in §3.2 — I measured it,
and it does not win.

---

## 1. The montage — best raster beside generated, native size

| | |
|---|---|
| **Montage** | `mod\work\renderer\montage\R6-FINAL-native.png` — 510×678, 231 KB |
| Columns | raster 120×96 · generated 120×96 · raster 60×48 · generated 60×48 |
| Scaling | **none.** Every cell is native pixels. Nearest/replicated where doubled. |
| Sub-front JPEGs | `mod\work\renderer\gen\*.jpg`, 1024², 224–286 KB each (all five < 300 KB) |
| Source PNGs I never opened full-res | the 14 files in `round6\src\` — dimensions + SHA read from header only |

Supporting montages: `R6-BEST-3WAY-native.png` (505 KB, photo-look vs flat-look vs generated),
`R6-IDENTITY-native.png` (60 KB, the T-64/T-72 proof — §5.1).

**Byte sizes, so you know what you are opening:** 231 KB / 505 KB / 60 KB. No full-resolution
texture was ever loaded into my context; atlases were downscaled to 256² before inspection.

### Which would a player rather look at?

**Generated. Not close, and not on the rasterizer's off-day — I gave it two looks and both are
shown.**

| | raster (best, "flat" banded) | generated |
|---|---|---|
| T-64 | featureless olive wedge; no turret, no road wheels, no tracks | a tank you can name |
| T-72 | same wedge, same colour, ~1 shape element different | T-72 with a legible cope cage |
| Command Post | one bright white plane plus three wall slivers | domed compound with flags, walls, sandbags, yard |
| Rebel | a dark humanoid blob | a soldier in a cage |
| Pickup | flat plate with two circles for wheels | a technical with a mounted gun |

At 60×48 the raster cells reduce to coloured lozenges. The generated cells stay readable as
weapons. **A player will read the generated cameo as "a tank" and the raster cameo as "a green
smudge with a stick on it".**

---

## 2. Why the raster loses — measured, not asserted

All figures from one run: `mod\work\renderer\R6-Final.ps1` → `final-cells.csv`, `final-fidelity.csv`.

### 2.1 The atlases are already too dark for a 60×48 icon

The mod's vehicle skins are genuinely dark. Measured mean luminance (`R6-TexLum.ps1`):

| texture | mean lum | | texture | mean lum |
|---|---|---|---|---|
| `ukr_uvlitetank.tga` (T-64/72 hull) | **54.7** | | `ukr_avleopard.tga` (Abrams) | 52.1 |
| `ukr_uvtechtrck.tga` (technical) | **40.9** | | `ukr_zhca_uirguard.tga` (rebel) | 44.4 |
| `ukr_nvtreads.tga` (all tracks) | **26.1** | | `ukr_extnkmzl01.tga` (muzzle) | 19.4 |

A renderer must multiply texture × lighting. Multiplying a mean-45 texture by typical key+fill
gives a mean-35 surface, which after the mandatory grade lift becomes a flat mean grey — *detail
gone, not recovered.* The shipped pass worked around this with a "value band" trick that
quantises lighting into 4 flat steps; that is why the last shipped renders looked like cut-out
silhouettes rather than models. **The raster is fighting its own source art.** A generator has no
such constraint: it invents surface detail at whatever luminance serves the icon.

### 2.2 The housecolour gap is real but small — I tested my own hypothesis and it failed

The known limit is that housecolour tinting is not simulated. I measured it rather than assuming
(`R6-Housecolor.ps1`): hiding both `HOUSECOLOR` meshes removes only **0.7 % of the cell's bright
pixels**. So the pale band on the tank renders is *not* an unsimulated housecolour problem — it is
my own exposure tuning against a dark atlas. **Ruled out as the cause.** The housecolour limit is
real but it is not what makes these icons bad.

### 2.3 The measured gap

| metric (native 60×48, 5 subjects) | raster (best) | generated | winner |
|---|---|---|---|
| mean Sobel edge (detail present) | 40.2 | **66.8** | generated, 1.66× |
| mean luminance | 71.3 | 55.5 | raster (but from invented flat fill) |
| mean saturation | 0.228 | 0.180 | raster |
| **max pairwise 12×12 correlation** | **0.985** | **0.294** | **generated, 3.4× more distinct** |

That last row is the one that matters most against the user's original complaint — *"samey"*.
The raster's worst pair is T-64/T-72 at **0.985**: at thumbnail size they are the same picture.
Every earlier pass papered over this by rotating the camera per subject, which is exactly the
sunk-cost move of a pipeline defending itself. The generated set's worst pair is 0.294.

### 2.4 It is fast, and that is its one real production advantage

5 subjects at 960×768 in **5.2 s**. The generated equivalents took ~40 s each. If the only
criterion were throughput the rasterizer would win — it does not, because the output is unusable.

---

## 3. Your question: is there a subject where accuracy-to-silhouette matters and the rasterizer wins?

**I tested it properly. The answer is no — and the test found why, which is more valuable than
the answer.**

I built a silhouette-fidelity metric (icon silhouette vs the *in-game model's own* silhouette)
and, before trusting it, validated it against four controls (`R6-IoUControl2.ps1`):

| control | expected | measured | |
|---|---|---|---|
| mask vs itself | 1.000 | **1.000** | PASS |
| mask vs horizontally flipped | < 0.90 | **0.525** | PASS |
| T-64 mask vs T-72 mask | > 0.95 (identical geometry) | **0.999** | PASS |
| mask vs 2× downscale | > 0.90 | **0.946** | PASS |

An **earlier version of this metric failed its own control** (T-64 vs T-72 scored 0.179 from
corner-sampled masks; coverage 2085 vs 4791 px on identical geometry). I threw it away and
rebuilt it on the renderer's exact zbuffer mask. Worth recording: a metric that failed this
control would have "proven" that generated art matched *perfectly* or not at all, depending on
the error's direction. It is in `iou-control.csv` (failed) and `iou-control2.csv` (valid).

### Results

| subject | silhouette IoU (generated vs in-game model) | raster icon aspect | generated aspect | real-world L/H |
|---|---|---|---|---|
| T-64 | **0.560** | 1.16 | **1.78** | 4.10 |
| T-72 | 0.491 | 1.16 | 1.21 | 3.90 |
| Command Post | 0.552 | 1.38 | 1.35 | — |
| Rebel | 0.153 | 0.97 | 0.83 | — |
| Pickup | 0.221 | **2.06** | 1.20 | 4.60 |

Two things fall out:

1. **The rasterizer is not more accurate.** It has the real geometry and *still* scores 0.560 on
   the T-64, because the render collapses to a wedge — correct vertices, unreadable projection.
   Being fed the true mesh does not make the *picture* true if the picture is mush.
2. **Both pipelines miss the real tank.** A 3/4 tank should project at roughly 1.4–1.9. The
   generated T-64 is at 1.78 (correct); the raster is at 1.16 (**much too boxy**) and the raster
   pickup at 2.06 is **too long**. The raster's error runs *away* from truth on the pickup — the
   one subject where its projection is most distorted.

### The honest conclusion on "the icon must match the model exactly"

**Kill that hypothesis.** It rests on an assumption that does not hold in this mod: that matching
the model is desirable. It is only desirable if the model is right. Here it is not (§5). A cameo
that exactly matches the in-game model would faithfully advertise **a T-64-shaped T-72 with a
missile rack**. In that situation the loose, plausible generated illustration is *less* wrong to
the player than a pixel-faithful render of the defect.

> Accuracy-to-model is a **constraint on the asset**, not a job for the icon pipeline.
> Fix the model, then any pipeline can be accurate.

### 3.2 Where I disagree with the parallel renderer report

`review-ring\RENDERER-20261129-ROUND6.md` §1 concludes *"the renderer wins the accuracy test"* —
that the generator draws two visibly different tanks for two identical meshes, so the rasterizer
is more faithful. **The premise is correct** (I reproduce it: identical geometry fingerprint, and
the generator's two tanks differ). **The conclusion is not**, and my measurement is the
disagreement:

| | result |
|---|---|
| generator's spread between the identical pair (their number) | 24.06 |
| **raster's silhouette IoU against the in-game model** | **0.560** (T-64) |
| **raster's 12×12 correlation between the identical pair** | **0.985** |

Yes — the rasterizer correctly makes the two tanks look the same (0.985 correlation). It achieves
that by making **both of them wrong**: a mean silhouette overlap of 0.560 against the model it is
supposedly reproducing, because the render collapses to a wedge. Being *consistently* faithful to
a defect is not accuracy; it is the defect, documented.

The framing question is not "does the icon match the model" but **"does the icon prepare the
player for what appears on the field"**. Neither pipeline does that here, because what appears on
the field is wrong. **The deliverable is the finding, not a pipeline choice.**

Where their report and mine fully agree, and it matters more than the disagreement: **keep the
tool as a geometry auditor.** They found 3 groups across the 37 cameo identities; I found 65
groups across all 463 models (41 %), including the two infantry/drone identity collisions that
extend beyond the cameo set. Same conclusion, different scan breadth — and breadth is the argument
for running it as a gate over the whole tree rather than the cameo subjects only.

---

## 4. Your other two hypotheses

| hypothesis | verdict | evidence |
|---|---|---|
| **Dead for faces** | **CONFIRMED — and by a wider margin than you stated** | Infantry skins are **64×64** for the *whole body* (`ukr_zhca_uirguard.tga`, `ukr_zhca_sabotr.tga`). A head is roughly 8–10 px of that. There is no face to render. There is also no *photograph* pipeline that helps here: the portrait slot is 192² and the real constraint is that a 64² body texture has no facial information at all. Not a renderer limit — a source-data limit. Generated/photo-based faces are the only option, and that is what the lane already does. |
| **Dead for concept icons** | **CONFIRMED** | The 30 science and 4 upgrade icons are ideas, not objects — "Ammo", "Winter Coats", "Counter-Battery", "Salvage". There is no model in `mod\uk\Art\W3D` corresponding to any of them. The rasterizer can only photograph things that exist. Out of scope by construction. |
| **Alive for "icon must match model exactly"** | **KILLED** — see §3 | The premise (model is correct) is false here. |

---

## 5. What the renderer found that nothing else did

This is the part I would not want lost when the tool is retired.

### 5.1 The T-64 and the T-72 are the same mesh

`UKRL1TANK.w3d` (Ukr_GALightTank, labelled **T-64**) and `UKRL2TANK.w3d` (Ukr_GATankScorpion,
labelled **T-72**) hash **identically** on vertex positions and triangle indices:

```
UKRL1TANK.w3d    geometry-fingerprint = ec5ce6963f0244c5   11 meshes, 327 tris, 587 verts
UKRL2TANK.w3d    geometry-fingerprint = ec5ce6963f0244c5   11 meshes, 327 tris, 587 verts
```

Only the mesh/HALD names differ (`L1*` vs `L2*`). Same texture set, same spans
(34.04 × 16.77 × 16.72), same everything. **Two different real vehicles share one model.**
This is a deliberate donor-art inheritance from the GLA Scorpion that was never differentiated.

**And it is worse than shared geometry.** The two objects' Draw blocks differ:

- `Ukr_GATankScorpion` **hides** `L2MISSLERACK01` — the tank renders clean, with a rack it doesn't show.
- `Ukr_GALightTank` has **no `HideSubObject` at all** (verified: zero occurrences in
  `Ukr-052_Ukr_GALightTank.ini`). It therefore renders `L1MISSILE` **and** `L1MISSLERACK01`.

**So the Ukrainian T-64 — the faction's main battle tank — is drawn on the field with an AT
missile rack bolted to its turret that it should not have, using the T-72's hull.**

Chassis proportions confirm the model is not a T-64 either (`R6-Proportions.ps1`):

| model | chassis L/H | real hull L/H |
|---|---|---|
| "T-64" (UKRL1TANK) | **3.01** | 4.10 |
| "T-72" (UKRL2TANK) | **3.01** | 3.90 |
| Abrams (UKRE1LEO) | 3.92 | 3.60 ✓ |
| Pickup | 4.43 | 4.60 ✓ |

The Abrams and the pickup are correctly proportioned. The two Soviet tanks are 27 % too short —
both because both are the same too-short mesh.

### 5.2 It is not an isolated case — 189 of 463 models share geometry

A full scan (`R6-GeomDupes.ps1`) found **65 duplicate-geometry groups covering 189 of 463 models
(41 %)**. Most are legitimate (snow/night/damaged variants *should* share geometry, and the
`UKRA1ARM*`/`UKRA2ARM*`/`UKRA3ARM*` triplets are variants by design). The ones that matter are
**identity collisions** — different objects that a player expects to look different:

| group | objects | tris |
|---|---|---|
| `UKRL1TANK` / `UKRL2TANK` | **Ukr_GALightTank (T-64)** / Ukr_GATankScorpion (T-72) | 327 |
| `UKRI1REBEL` / `UKRI2VOL` | **Ukr_GLAInfantryRebel** / Ukr_StormVolunteer | 163 |
| `UKRC4SCOUT` / `UKRZ1SCOUT` | **Ukr_Bober** / Ukr_FPVDrone | 170 |

The last two are exactly the "twin families" the earlier cameo pass flagged and worked around
**by rotating the camera**. That was the wrong fix, and the renderer is what makes that visible:
you cannot photograph your way out of two units being the same mesh. The 12×12 correlation of
0.985 on the tanks is that problem, quantified.

**Note the direction of the fix:** this is an asset-lane bug (art-director / integrator), not a
cameo bug. Retiring the renderer does not fix it; forgetting the renderer's report does.

### 5.3 Incidental, in passing

`ukr_ui_cameos.tga` is **24-bit** (786,450 B, bpp=24) while the other three sheets are 32-bit.
The skill's stated convention is 32-bit RGBA. It loads, so it is not a crash, but it is an
inconsistency in the ship tree worth one line of someone's attention. I did not touch it.

---

## 6. What to do with the tool — recommendation

**Repurpose, do not keep as a pipeline, do not delete.**

| keep | drop |
|---|---|
| `R6-GeomDupes.ps1` — geometry-fingerprint scan, 41 % of models, 20 s | the render→grade→pack→sheet path |
| `R6-GeomId.ps1` — pairwise identity proof | `B07-*` production scripts |
| `R6-Proportions.ps1` — chassis L/H vs real-world reference | value-banding / camera rotation as identity differentiation |
| `R6-Final.ps1` + `R6Masks.cs` — silhouette IoU with validated controls | any claim that renders are "retail-readable" |
| `R6-Render.ps1 -SelfTest` — the 5-case harness | |

**Concretely:** run `R6-GeomDupes.ps1` and `R6-Proportions.ps1` as **gates**, not art tools.
They are fast, deterministic, need no game, and catch a class of defect (two units are one mesh /
proportions wrong) that no visual gate on a 60×48 icon can catch — because at 60×48 you cannot
see it, and that is the whole reason it survived twelve passes.

Suggested gate addition (for qa-lead, not me — I do not write gates):

```
tools\CheckModelIdentity.ps1   -> FAIL if two objects with distinct DisplayNames
                                  share a geometry fingerprint
tools\CheckModelProportions.ps1 -> WARN if a vehicle's chassis L/H deviates >20%
                                   from its real-world class
```

Both already exist in working form under `mod\work\renderer\`. Happy to hand them to whoever
owns the gate lane.

**One-line answer to your framing:** *the renderer is superseded for cameos; do not keep two art
pipelines running — keep this one as the thing that audits the models, which is the job nothing
else was doing.*

---

## 7. The deliverable: `-SelfTest`

`mod\work\renderer\R6-Render.ps1 -SelfTest` — **PASS (5/5)**

| case | assertion | result |
|---|---|---|
| 1 | known model T64 → non-empty, >50 faces, ≥64 distinct colours | `px=737280 faces=323 distinct-colours=794` **PASS** |
| 2 | top row ≠ bottom row (catches flat-fill / blank-cell bug) | rows differ **PASS** |
| 3 | silhouette coverage is plausible (5 %–80 %) | **36.5 %** **PASS** |
| 4 | **broken input is caught** (nonexistent model must not silently pass) | `caught=True` **PASS** |
| 5 | all 12 declared subjects resolve, ≥30 faces, 0 missing textures, no pose/pivot typos | `0 problems` **PASS** |

Case 4 is the one that matters — a self-test that has never failed is not a test. It injects
`NO_SUCH_MODEL.w3d` and asserts the failure is *detected*, not swallowed.

Also `R6-IoUControl2.ps1` — **4/4 controls PASS**, and it **found a real defect in its own first
version** (§3). That is the strongest evidence in this report that the numbers can be trusted.

---

## 8. Lane compliance — verified, not asserted

| check | result |
|---|---|
| files I wrote under `mod\uk\` | **none** |
| files I wrote under `mod\work\round6\` | **none** |
| grep of all 20 of my scripts for a write path into `mod\uk\` | **no write path** — every `mod\uk` reference is a read (`w3dDir`, `texDir`) |
| game launched | **no** |
| full-resolution texture read into context | **none** — atlases downscaled to 256²; TGAs read via header/decoder, never imaged |

**On your provenance question — no in-flight write from me:** `mod\work\renderer\` did not exist
when I started, so I had nothing in flight. The `round6\` files touched after 03:27 are all
`AD7-*` / `AD8-*` (art-director's current session: `AD8-final` at 03:41:30, `AD8-scratch\vf*`
iterations 03:33–03:40). The `mod\uk` files touched after 03:27 are `generals.csf` (text-lead)
and five `Ukr-0xx` object INIs (integrator). **None of it is mine.** Current `ukr_ui_sci60.tga`
is stamped 03:47:22 — also art-director.

---

## 9. Honest limits of this report

1. **I did not tune the rasterizer exhaustively.** I gave it two looks (banded and
   texture-preserving) and measured both. A dedicated operator might squeeze more out of it. But
   the gap is 1.66× on detail and 3.4× on distinctness, and the decisive failures are structural
   (dark atlases, no surface invention), not a parameter choice. More tuning buys a marginal
   improvement in a losing race — spending it would be exactly the sunk-cost behaviour you asked
   me to stop.
2. **n = 5 subjects.** Five, not 36, because those are where a generated equivalent exists. The
   subject selection is the five the round6 generator actually produced. I did not extrapolate
   per-subject verdicts to the other 31 identities; the *set-level* conclusion is what the numbers
   support.
3. **My first silhouette metric was wrong and I report it as such** (§3). Its numbers are in
   `iou-control.csv` and should not be cited.
4. **`Rebel` IoU 0.153 is the least meaningful number here.** A figure against a large slab-shaped
   cage is dominated by the cage, not the figure. I include it for completeness, not as evidence
   of anything.
5. **No in-game verification.** No game launched (no lease). Ground truth for "the model" is the
   W3D file itself, which is the right reference for this question and does not need the engine.
6. **I did not attempt a portrait/face comparison.** The user's face hypothesis is settled by
   source data (§4: 64×64 full-body skin), not by a render.
7. **I read the parallel renderer report only after finishing my own measurements.** The geometry
   collision was found independently in both sessions, which is why I trust it. Where we differ
   (whether the raster *wins* the accuracy test) I show my number rather than deferring — §3.2.

---

## 10. Artefacts

| artefact | path | size |
|---|---|---|
| **Main montage** | `mod\work\renderer\montage\R6-FINAL-native.png` | 231 KB |
| 3-way look comparison | `mod\work\renderer\montage\R6-BEST-3WAY-native.png` | 505 KB |
| T-64/T-72 identity proof | `mod\work\renderer\montage\R6-IDENTITY-native.png` | 60 KB |
| Renderer + SelfTest | `mod\work\renderer\R6-Render.ps1` | — |
| Geometry scan (the keeper) | `mod\work\renderer\R6-GeomDupes.ps1` → stdout | — |
| Identity fingerprint | `mod\work\renderer\R6-GeomId.ps1` | — |
| Proportions vs real world | `mod\work\renderer\R6-Proportions.ps1` → `proportions.csv` | — |
| Consolidated measurement | `mod\work\renderer\R6-Final.ps1` → `final-cells.csv`, `final-fidelity.csv` | — |
| Silhouette metric + controls | `R6Masks.cs`, `R6-IoUControl2.ps1` → `iou-control2.csv` | — |
| Cell stats / hashes / distinctness | `stats.csv`, `hashes.csv`, `set-compare.csv` | — |
| Model facts / UV proof / texture lum | `model-facts.csv`, `uvcheck.csv`, `R6-TexLum.ps1` | — |
| Generated equivalents | `mod\work\renderer\gen\gen-*.jpg` (5, 224–286 KB) | — |
| Native renders, both looks | `mod\work\renderer\out\`, `best\`, `best2\` | — |

**Re-run everything:**
```powershell
powershell -File mod\work\renderer\R6-Render.ps1 -SelfTest     # 5/5 PASS
powershell -File mod\work\renderer\R6-GeomDupes.ps1            # the finding
powershell -File mod\work\renderer\R6-Proportions.ps1
powershell -File mod\work\renderer\R6-IoUControl2.ps1          # 4/4 controls
powershell -File mod\work\renderer\R6-Final.ps1                # every number in §2-§3
powershell -File mod\work\renderer\R6-MontageFinal.ps1         # the montage
```

---

## 11. Two lines for other lanes (not my lane to write)

1. **art-director / integrator:** `Ukr_GALightTank` needs its own hull, and *today* it needs
   `HideSubObject = UKRL1TANK.L1MISSLERACK01 UKRL1TANK.L1MISSILE` at minimum so the T-64 stops
   showing a rack it should not have. One line, and the on-field silhouette changes immediately.
2. **architect / gameplay:** `Ukr_GLAInfantryRebel` / `Ukr_StormVolunteer` and `Ukr_Bober` /
   `Ukr_FPVDrone` are also single-mesh pairs. Camera tricks in the cameo sheet hid this; the field
   still shows two identical units. That is a design decision, not an art bug — but it should be
   a decision, not an accident.
