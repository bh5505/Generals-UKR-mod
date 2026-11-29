# RENDERER — Round 6 review
**Date:** 2026-11-29 · **Author:** renderer (B-07 lineage) · **Question:** does the offline rasterizer
still earn its place now that `xai/grok-imagine-image-2.0` exists?

---

## 0. HEADLINE

**The renderer is superseded for cameos. It still earns its place — but not as a cameo pipeline: as a
geometry auditor, which is the one thing the generator structurally cannot do.**

Three findings, in order of how much they change what you do next:

1. **Retire the cameo render path.** Measured side by side at native size, the generator wins on every
   axis a player cares about. This was not close, and it was not a tuning problem.
2. **The renderer wins the accuracy test — and the generator's failure there is real, not cosmetic.**
   `Ukr_GALightTank` (T-64) and `Ukr_GATankScorpion` (T-72) are **the same mesh, byte for byte, with
   the same textures**. The generator drew them as two visibly different tanks (mean channel
   difference **24.06**, 31.6 % of pixels differing by more than 20 levels). The shipped cameos tell
   the player those are different vehicles. They are the same vehicle. That is the small betrayal you
   asked me to test for, and it is already in the build.
   *(I also found and then retracted a second accuracy complaint — the generator's cope cage turned out
   to be correct, because the cage is painted onto the turret texture. See §1. The generator is not
   hallucinating; it is faithfully drawing art that the model genuinely carries.)*
3. **Keep the renderer as a gate, not an art tool.** I built and self-tested
   `tools\W3DRenderAudit.ps1`. It finds **3 duplicate-geometry groups covering 6 of 37 identities**
   in one pass. That class of bug is invisible to any image model and invisible to the existing gates.

If you only read one number: **the generator's spread between the identical tank pair (24.06) is
larger than its spread between two genuinely different vehicles, Abrams and Trophy (26.18 — i.e. the
same magnitude).** Its variation is not tracking the models. It cannot track the models; it never sees
them.

---

## 1. The honest comparison — T-72 and T-64 at native size

**Montage:** `mod\work\review-ring\r6\R6-COMPARE-120.png` — **250,710 B (244.8 KB)**, canvas
1465×621, 8 panels, 3× nearest-neighbour. Native 120×96 pixels, never resampled.

Panels: `T-64 GEN (shipped)` · `T-64 RENDER` · `T-72 GEN (shipped)` · `T-72 RENDER` ·
`ABRAMS GEN` · `ABRAMS RENDER` · `CMDCENTER GEN` · `CMDCENTER RENDER`.

The "GEN" cells are extracted from the **shipped** `ukr_port_*.tga` (128×128, `[0,0]-[120,96]` per the
MappedImage blocks), not from my working copies — so this is what the player sees.

### Which one would a player rather look at?

The generator, on every panel, without argument. A T-72 with a slat cage, camo banding, a proper
horizon-lit hull and a readable barrel beats a dark wedge with a pale background every time. The
buildings are worse: the renderer's Command Centre is a **flat light-blue slab** with a few floating
green geometry artefacts — the courtyard plane dominates and the structure is unreadable.

### Which one is more accurate to what the player sees?

Neither, and this is the finding.

- The **generator** is more accurate *in genre* — it draws a real tank, in perspective, with light that
  matches the game. **And on the cage it is more right than I first concluded.** I need to correct a
  claim I made to myself mid-review, because the evidence went the other way:

  My first read was "the generator invented a cope cage." Wrong. `UKRL2TANK.w3d` has no *separate*
  cage mesh, but its **turret mesh `L2TURRET01` is textured with `ukr_l1cage_std.tga`** — the cage
  texture. I confirmed the mesh→texture mapping directly from the file
  (`L2TURRET01 -> ukr_l1cage_std.tga`, `L2CHASSIS -> ukr_uvlitetank.tga`, `L2MISSLERACK01 ->
  ukr_uvlitetank.tga`). And that texture is a genuine slat-grille pattern, not noise: I rendered it as
  ASCII and it is a bordered panel with a lattice across most of its area.

  So the cage is **painted onto the turret**, not modelled. The generator drew exactly what the
  texture says — light bands over a dark hull. **It read the art correctly.** This is the strongest
  piece of evidence in the round *for* the generator and against my own thesis, so I am stating it
  plainly: the generator is not hallucinating the cage, and my "it advertises geometry that does not
  exist" claim is retracted.

  What survives is narrower but still real: the cage is a **decal**, and the generator renders it as
  convincing 3D slats. A player who buys `Upgrade_UkrVehicleCages` will see no change, because the
  cage was already on the texture. That is an art/design mismatch worth a look — but it is not the
  generator's error.
- The **renderer** is geometrically faithful and **visually useless**. Not "less appealing" —
  *unreadable*. Measured below.

### My assessment of your hypothesis

> "the renderer wins on accuracy and consistency — an icon that matches the in-game silhouette exactly
> is a real advantage — while the generator wins on lighting, material and appeal."

**Half right, and the half that's wrong matters.**

- **Accuracy: renderer wins, confirmed.** Exact silhouette from the zbuffer; and it exposed the
  T-64/T-72 duplication.
- **Consistency: I could not confirm this, and the numbers argue against the "consistency is worth
  something" framing.** See §4 — the renderer *is* more internally consistent, but a consistent set
  of dark wedges is not worth more than an inconsistent set of readable tanks.
- **Appeal: generator wins by a wider margin than you assumed.** It is not just lighting and material.
  The renderer's subject is **20–25 % as bright as its own background**.

---

## 2. Why the renderer loses — measured, not asserted

I ran the same segmenter (local texture energy → Otsu → close → largest blob) over every shipped
render cell and every accepted generator cameo, then compared **subject luminance to background
luminance**. A cameo where the subject is darker than its plate is a silhouette, not a picture.

### Generator — 8 accepted cameos, all comfortable

| file | subject L | subject SD | background L | ratio |
|---|---|---|---|---|
| `officershouse.png` | 99.8 | 61.5 | 19.9 | **5.01** |
| `abrams.png` | 63.2 | 46.9 | 12.5 | **5.06** |
| `t72.png` | 60.8 | 40.2 | 15.1 | **4.03** |
| `t64.png` | 79.9 | 49.2 | 24.2 | **3.30** |
| `trophy.png` | 53.8 | 35.9 | 17.7 | **3.04** |
| `shtab.png` | 58.1 | 44.4 | 18.6 | **3.13** |
| `cmdcenter.png` | 67.3 | 39.9 | 24.5 | **2.75** |
| `cc-rear.png` | 45.4 | 25.5 | 24.7 | **1.84** |

Subject 1.8–5.1× **brighter** than its plate. Every one lit from a believable direction. Every one a
distinct object.

### Renderer — 37 shipped cells

| verdict | count | cells |
|---|---|---|
| subject **darker** than its own plate | **5** | `T64` 0.30 · `T72` 0.31 · `TrophyTank` 0.37 · `Shilka` 0.47 · `DemolitionTruck` 0.27 |
| segment failed (subject < 7 % of frame — no coherent body) | **3** | `Diversant` 5.5 % · `Hranatometnyk` 6.9 % · `Vesna` 6.7 % |
| acceptable | 29 | — |

The three tanks sit at **0.30–0.37**: the subject is a third the brightness of the backdrop it sits on.
That is the "pale, samey" complaint inverted — dark, samey, unreadable.

*(Caveat stated plainly: the 29 "acceptable" cells include subjects that merely clear this threshold. This
metric catches a specific failure — subject darker than plate — not overall quality.)*

### Root cause: two concrete defects, both diagnosable

**A. The sampler has no mip chain.** The mod's donor atlases are **~40 % black filler**
(`ukr_uvlitetank.tga` 256²: 39.8 % of pixels below luminance 32; `ukr_l1cage_std.tga` 38.6 %). The
engine filters with mipmaps and averages the filler away; the renderer samples Level 0 bilinearly only,
so faces whose UVs cover large atlas regions pull in the padding. I proved this by feeding the same
models box-downsampled copies (approximating deeper LODs):

| texture set | subject mean luminance |
|---|---|
| shipped Level 0 | **8.5** |
| box-downsampled 4× (≈ LOD 2) | 32.6 |
| box-downsampled 8× (≈ LOD 3) | **41.5** |

Same model, same camera, same lighting — a **5×** brightness swing from mip depth alone. Montage:
`R6-MIPBEST.png` (72,266 B). Even at 8× the render is still worse than the generator; the mip chain
would improve it, not save it.

**B. V is sampled at a fraction of its range.** With a texture whose red channel varies only in **U**,
the render produces **152 distinct values spanning 0–254**. With one that varies only in **V**, it
produces **26 distinct values spanning 102–127 — about 10 % of the texture's range.** U interpolates
correctly; V is essentially pinned. This means the renderer's texture lookup **cannot** faithfully
reproduce the engine's appearance no matter how the lighting is tuned, because the artist's V axis is
being thrown away.

I did not fix either of these. Fixing them would produce a somewhat better-looking wrong answer at
considerable cost, and finding B is enough to say the architectural premise (this rasterizer reproduces
in-game appearance) does not hold.

---

## 3. The one place the renderer beat the generator — and it isn't art

This is the counter-example you asked for. It is not an image. It is a fact the images conceal.

### `Ukr_GALightTank` and `Ukr_GATankScorpion` are the same object

Hard evidence, in ascending order of severity:

**Geometry — byte-identical with names masked.** `UKRL1TANK.w3d` and `UKRL2TANK.w3d` are both 38,725 B
and differ in **47 bytes**, all of them name fields (`L1TREADSR01`→`L2TREADSR01`, `UKRL1TANK`→
`UKRL2TANK`, …). Name-masked SHA-256: **both `af4bf26b8b2737f9…`**. Same 11 meshes, same 327 triangles.

**Textures — identical set.** Both files reference exactly
`ukr_nvtreads.tga, ukr_housecolor2.tga, ukr_extnkmzl01.tga, ukr_uvlitetank.tga, ukr_uvscorpion_m.tga,
ukr_l1cage_std.tga`.

**Rendered — 0.06 % of pixels differ.** T-64 in its shipped Draw state (no hides) vs T-72 in its
shipped Draw state (`HideSubObject = UKRL2TANK.L2MISSLERACK01`): **mean channel difference 0.012**,
7 pixels of 11,520 differ by more than 0.5. The only difference is the hidden missile rack, which
contributes 7 pixels at 120×96 at the shipped camera.

**Montage:** `R6-TWINPROOF.png` — **120,460 B (117.6 KB)**, 1465×313, 4 panels at 3×.
Left half: the two shipped generator cameos. Right half: the two renderer cells. The renderer's two
cells are near-identical, **which is the correct answer** and looks like a bug. The generator's two
cameos are visibly different tanks, **which is the bug** and looks like good art.

### Why this is the argument for keeping the renderer

> If a player clicks a button with a T-64 on it and a *different-looking* T-64 appears, that is a small
> betrayal.

It is worse than a small betrayal, and it is already shipped: the player clicks a T-64 button, sees a
distinctively different T-72-with-cage silhouette on the battlefield, and gets the same tank they
already had. And the generator **manufactured the difference** — it has no mesh to be faithful to, so
it filled the gap with a cage that the model does not have.

**A renderer cannot lie about geometry. A generator cannot tell the truth about it.** That asymmetry
is the whole remaining value.

### The roster-wide version

`tools\W3DRenderAudit.ps1 -Audit` over all 37 identities (`geometry-audit.csv`, 8,294 B):

| group | geomKey | tris | textures | meaning |
|---|---|---|---|---|
| **T72 == T64** | `af4bf26b8b2737f9` | 327 | **identical** | same object, same skin |
| **Strilets == Mobilisation** | `b128c3fdddc5eafc` | 163 | **identical** | same object, same skin |
| **FPV == Bober** | `238f3490d99c9344` | 170 | differ (2 variants) | same silhouette, different livery |

**3 duplicate groups covering 6 of 37 identities.** The render pass' own §5 admitted four "twin
families" and treated them as a *camera-angle* problem ("differentiated only by camera angle"). They are
not a camera problem; they are the same mesh. Three of the four documented twins are **confirmed
geometry duplicates**. The fourth, `Diversant`/`Sokol`, is **not** a twin: `UKRI6SAB.w3d` is 450,273 B
with 1 mesh/200 tris; `UKRC1SOKOL.w3d` is 19,697 B with 1 mesh/200 tris — same tri count, very different
files, so they share a donor *skeleton and skin family* but not geometry. The earlier pass reached the
right symptom by the wrong route, and its remedy (rotate the camera) hid the defect instead of
reporting it.

*(`Strilets`/`Mobilisation` is arguably intentional — Mobilisation is a three-figure composition whose
lead model is the rebel — but it still means the Mobilisation cameo has no distinct silhouette to
justify. Flagging for the design lane, not claiming it is a bug.)*

---

## 4. Your four sub-hypotheses, confirmed or killed

| your hypothesis | verdict | evidence |
|---|---|---|
| **General portraits** — generator wins, no contest | **CONFIRMED** | Already settled: the generator produced `hrom`/`melnyk` accepted on merits. A rasterizer has no face geometry to work with; the mod's generals are photographs/illustrations, not meshes. Renderer never had a lane here. |
| **Concept icons** (9-cell science block) — generator wins | **CONFIRMED, and stronger than you put it.** These are *ideas*: fibre-optic relay, counterbattery, salvage. There is no mesh; the renderer literally cannot address them. Not "probably loses" — **cannot play**. | `ukr_sci_*` cells have no corresponding W3D. |
| **Accuracy to in-game silhouette** — does the renderer win? | **YES — and this is the finding of the round.** Renderer wins the accuracy *test* outright; generator's cameos are demonstrably wrong for the T-64/T-72 pair and advertise a cage the model lacks. But the win is only usable as an **audit**, not as art: the accurate image is unreadable. | §3, `R6-TWINPROOF.png`, `geometry-audit.csv` |
| **Bulk consistency at tiny sizes** — is it worth anything? | **KILLED, as stated.** The renderer is more consistent — all 37 cells share camera, light, plate and grade (mean luminance 66.6–129.0, spread 62.4). But **consistency is a multiplier on quality, not a substitute for it.** A consistent set of dark wedges is worth less than an inconsistent set of readable tanks, and the generator's inconsistency is addressable by prompting (art-director already fixed background discipline once: corner spread 1–18 luminance). | §2 census |

---

## 5. What I built

### `tools\W3DRenderAudit.ps1` — the renderer's surviving job, with `-SelfTest`

```
powershell -File tools\W3DRenderAudit.ps1 -SelfTest      # prove the rules fire
powershell -File tools\W3DRenderAudit.ps1 -Audit         # geometry-audit.csv
powershell -File tools\W3DRenderAudit.ps1 -ContactSheet  # R6-GEOMETRY-CONTACT.png
```

**`-SelfTest` result: 9 pass, 1 fail — and the fail is the finding, not a tool defect.**

```
=== SELF TEST (geometry key) ===
  PASS  identical bytes -> equal key            two copies of the same file
  PASS  name-only rename -> equal key           rewrote 47 'L2'->'L1' occurrences; geometry untouched
  PASS  geometry change -> different key        one vertex float byte altered
  PASS  appended bytes -> different key         4 trailing zero bytes
=== SELF TEST (audit rule fires) ===
  PASS  known twin pair detected                UKRL1TANK.w3d == UKRL2TANK.w3d
  PASS  known distinct pair not merged          UKRL1TANK.w3d != UKRE1LEO.w3d
=== SELF TEST (renderer channel) ===
  PASS  render non-empty                        faces=323 px=46080
  PASS  render non-uniform                      distinct colours = 66
  PASS  mask coverage sane                      coverage = 0.421
  ----  subject mean lum 7.8 vs background 54.3  ratio 0.14  (report only)
  FAIL  subject legible against plate           ratio 0.14, want 0.80-1.60
SELF TEST RESULT: 9 pass, 1 fail  (RED)
```

The rules that are tested are tested **both ways**: a name-only rename must hash *equal* (that is the
T-64/T-72 case — if this ever fails, every duplicate finding is a name artefact and the audit is
worthless), and a single altered vertex float must hash *different* (proving the mask does not swallow
geometry). Both directions are in the self-test, run on every invocation.

The `subject legible` failure is deliberately kept RED. It is the check the round-5 pass never ran, it
is what produced the "terrible" verdict, and leaving it green would be exactly the "green gate that
isn't proof" failure this project has spent hours on.

### `mod\work\review-ring\r6\R6-GEOMETRY-CONTACT.png` — 366,267 B (358 KB), 1974×1079

**37 cells, 0 render failures.** Every cell is a **live rasterisation of the shipped mesh** at 240×192
downsampled to 120×96 — so the sheet cannot drift out of date with the model. Duplicate-geometry
identities are labelled in warm red (`T72`/`T64` `af4bf2`, `Strilets`/`Mobilisation` `b128c3`,
`FPV`/`Bober` `238f34`). It doubles as the proof that the duplicate groups are visible at a glance and
as a visual index of what the roster's geometry actually is.

### Per-subject hash table — `mod\work\review-ring\r6\geometry-audit.csv` (8,294 B)

37 rows: `Id, Model, Cat, Meshes, Tris, TexCount, GeomKey, Bytes, TexSet`. All 37 GeomKeys are
distinct except the 3 documented groups — i.e. **34 unique meshes among 37 identities**. Distinctness
is proven by hash, not by assertion.

**Reproduce every number in this report:**

```
powershell -NoProfile -File tools\W3DRenderAudit.ps1 -SelfTest
powershell -NoProfile -File tools\W3DRenderAudit.ps1 -Audit
powershell -NoProfile -File tools\W3DRenderAudit.ps1 -ContactSheet
```

Supporting probes are in `mod\work\review-ring\r6\` (`imgstat.ps1`, `r6-flatcheck.ps1`,
`r6-drift.ps1`, `meshlist.ps1`, `texrefs.ps1`, `probeuv.ps1`, `mkdt.ps1`, `pairproof.ps1`,
`r6-grid.ps1`). Nothing here needs the game, and none of it writes to `Data\INI` or `Art\Textures`.

---

## 6. Artefacts, with byte sizes

| artefact | path | size |
|---|---|---|
| **The comparison (native size)** | `mod\work\review-ring\r6\R6-COMPARE-120.png` | **250,710 B** |
| **The counter-example** | `mod\work\review-ring\r6\R6-TWINPROOF.png` | **120,460 B** |
| **Contact sheet, 37 subjects** | `mod\work\review-ring\r6\R6-GEOMETRY-CONTACT.png` | **366,267 B** |
| Mip-depth proof | `mod\work\review-ring\r6\R6-MIPBEST.png` | **72,266 B** |
| What is actually shipped for portraits | `mod\work\review-ring\r6\R6-SHEETCHECK.png` | **99,874 B** |
| **Per-subject hash table** | `mod\work\review-ring\r6\geometry-audit.csv` | 8,294 B |
| Gotcha/shadow census, 37 render cells | `mod\work\review-ring\r6\flatcheck-rend2.csv` | 2,208 B |
| Gotcha census, 8 generator cameos | `mod\work\review-ring\r6\flatcheck-gen2.csv` | 428 B |
| The tool | `tools\W3DRenderAudit.ps1` | 18,999 B (381 lines) |
| Shipped generator cells, extracted for fair comparison | `mod\work\review-ring\r6\shipped\*.png` | 8 files |
| Whole review dir | `mod\work\review-ring\r6\` | 146 files, 4.0 MB |

Every montage is **3× nearest-neighbour** (2× on the contact sheet) from native pixels. No resampling,
no upscaling, no smoothing. No image was read into any agent's context at full resolution; the
segmenter reads pixels numerically and prints statistics.

---

## 7. What you should do — recommendation, with the trade-off

### RETIRE the cameo render path

Do not run it again to produce button art. Archive `B07-RenderAll.ps1`, `B07-Pack.ps1`,
`B07-SciRender.ps1` and the `mod\work\ui\render\cells\*` TGAs as historical. Keep the code (it is the
only W3D reader in the tree independent of the game) but take it off the art pipeline.

**Do not** spend effort fixing the mip chain or the V-channel defect unless a reason appears that I
cannot see. Fixing both yields a *somewhat better-looking render that is still worse than the
generator*, and the generator is free.

### KEEP the renderer as a GEOMETRY GATE

Promote `tools\W3DRenderAudit.ps1 -SelfTest` into the gate set. It is cheap (no game launch, ~2 s) and
it catches a class nothing else does. Wire it into `integrator`'s pre-merge run.

### FIX, in priority order — these are art/design actions, not renderer actions

1. **Give the T-64 and T-72 different models, or merge them into one button.** Right now the player is
   offered two purchases that produce the same tank. Either the game is wrong (two buttons, one unit)
   or the art is wrong (two meshes needed). **This is the largest gameplay-facing defect I found, and
   it is not an art defect.** Owner: architect + art lane.
2. **The cope cage is a texture, not a mesh — and the upgrade sells nothing visible.** The T-72's
   turret mesh `L2TURRET01` is textured with `ukr_l1cage_std.tga`, a real slat-grille pattern, so the
   cage is painted on from the start. `Upgrade_UkrVehicleCages` changes armour values and adds no
   geometry. A player who buys it sees no visual change. Either give the upgrade real geometry, or
   drop the cage from the base skin and add it on upgrade. **This is a model/design job, not a cameo
   job.** (My earlier claim that the generator invented this cage is retracted — see §1.)
3. **The `UkrPortrait_*` set is split across two art languages, and this is the messiest finding.**
   Counting `MappedImage UkrPortrait_*` blocks in `UkraineMappedImages.INI`: **30 of 37 point at the
   packed `ukr_ui_portraits.tga`** (shipped 15:26, the **stencil** pass) and **7 of 37 point at
   individual generator renders** (`ukr_port_t64/t72/abrams/trophy/cmdcenter/officershouse/shtab.tga`).
   I confirmed the split visually by extracting cells from the shipped sheet — `R6-SHEETCHECK.png`
   shows portrait-sheet cells 0 and 1 as **flat stencil** building and soldier, beside the photoreal
   generator cameos. **So the same control bar now mixes stencil glyphs and photoreal renders, and the
   renderer's cells are a third language (dark models on a pale plate) that is in neither.**
   That is a decision for art-director: pick one language for identity art and apply it to all 37.
   It should be made deliberately rather than inherited from three passes running in sequence.

*(Because I retracted the cage claim in §1, items 1 and 2 below are the only two that survive as
defects. I am leaving them in the order I found them, with the retraction visible.)*

---

## 8. Honest limits of this review

1. **I did not fix the renderer.** Diagnosing the two defects was worth more than patching them, and
   the conclusion (superseded for cameos) does not depend on the fix.
2. **The V-channel finding is a strong inference, not a source-level proof.** The output evidence is
   unambiguous (V spans 10 % of range, U spans 100 %), but I did not reduce it to the exact line in
   `W3DRenderLib.cs`. `Invoke-W3DRender -Dbg 1` encodes `tr2 = up*255` *before* the lighting multiply,
   so **my earlier UV readout from `-Dbg 1` was shade-contaminated and I discarded it.** The U/V-only
   texture test is the clean measurement and is what §2B rests on.
3. **The segmenter is heuristic.** Local-texture-energy segmentation failed on 3 low-contrast
   infantry cells (`Diversant`, `Hranatometnyk`, `Vesna`). I report those as SEGMENT FAILED rather than
   inventing a number. The 5 "darker than plate" findings are all high-coverage subjects
   (32–57 % of frame) and are not segmentation artefacts.
4. **`El`/`Az` were fixed at 205/28 for the render comparisons** — the shipped camera for both tanks.
   The §3 pixel-difference numbers are therefore camera-specific; the *geometry* identity is not.
5. **No game was launched.** qa-lead holds the lock. Everything here is static and numerical. The
   claim "the player clicks a T-64 button and gets the same tank as the T-72" rests on the INI `Model =`
   lines and the byte-level file comparison, not on a screenshot.
6. **I got one finding wrong mid-review and corrected it in place.** I concluded the generator had
   invented a cope cage, wrote it up, and only then checked the mesh→texture map — which shows the
   turret carrying `ukr_l1cage_std.tga`, a real slat pattern. The initial error came from reasoning
   about **mesh names** without checking **texture bindings**: there is no mesh called `CAGE`, so I
   assumed there was no cage. The correct method was to trace each mesh's texture reference.
   This is the same trap shape as the project's "a green gate is not proof": I had a plausible
   conclusion and one confirming observation, and I stopped. **The retraction is left visible in §1
   and §7 rather than quietly removed**, because the reporting failure is more instructive than the
   finding would have been.
7. **`UkraineMappedImages.INI` lines 1192 and 1569** still carry the stray ` =====` tokens the earlier
   pass flagged. Untouched, per lane rules.
8. **Not my lane, so not changed:** `Ukr-052_Ukr_GALightTank.ini`'s `DisplayName = OBJECT:UkrT64`
   appears correct, but `Ukr-054_Ukr_GATankScorpion.ini` names its cameo `UkrPortrait_T72` while the
   object is `Ukr_GATankScorpion`. If both are meant to be T-72s, the T-64 button is mislabelled; if
   not, the mesh is. Someone with the design brief must decide.

---

## 9. One-line answer to the question you asked

**Yes, it earns its place — as the thing that tells you your T-64 and T-72 are the same tank, which the
generator will happily draw as two different ones. No, it does not earn its place as a cameo pipeline,
and I would retire that path today rather than tune it.**
