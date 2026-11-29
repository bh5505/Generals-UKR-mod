# ART DIRECTOR - ROUND 6: the 11 priority cameos are real art now

**Date:** 2026-11-29 02:59 AW · **Lane:** L7 (`Art\Textures\ukr_*`) + L8 (`MappedImages\HandCreated`) ·
**Deployed:** NOTHING - integrator's job, see §7 · **Submitted for style approval before the remaining 43**

> **REVISED 2026-11-29 ~04:30 - incorporates the review-ring ruling on this submission.**
> Sections **§0**, **§0a** and **§9** are new. The ruling accepted 9 of 11 unconditionally, held
> Zelenskyy, approved **CONTRACT-SCI option A**, and asked for two gate findings to be written up
> rather than noted in passing. Changes to this document since first submission:
> - **§0 (new):** the `TextureWidth` out-of-bounds read - moved to the top because it is a
>   **correctness** defect, not an art defect, and it was buried in §3(b).
> - **§0a (new):** Zelenskyy rebuilt from the real photograph. The earlier 48 was derived from the
>   AI render and is withdrawn (measured, §0a.3).
> - **§9 (new):** gate findings - `Check-PlaceholderArt` measures flatness but not emptiness.
> - §6's science-icon question is resolved: **option A approved**, now CONTRACT-SCI.

---

## 0. THE `TextureWidth` MISMATCH - a live out-of-bounds read, fixed

**This is the most consequential finding in this report and it is not an art issue.** It was found
incidentally while doing the portraits. Read this part even if you read nothing else.

The shipped `MappedImage` blocks declared an **atlas size larger than the file on disk**, while naming
a window at or beyond the file's edge:

```
OLD  ZelenskyPortrait.tga         9,234 B  =  48 x 48 px
     declared                     TextureWidth = 64, Coords 0,0,48,48
OLD  ZelenskyPortrait_192.tga   147,474 B  = 192 x 192 px
     declared                     TextureWidth = 256, Coords 0,0,192,192

NEW  ZelenskyPortrait_48.tga     16,402 B  =  64 x 64    <- now equals the declaration
NEW  ZelenskyPortrait_192.tga   262,162 B  = 256 x 256   <- now equals the declaration
```

`TextureWidth/Height` is the engine's idea of the atlas, and `Coords` indexes into it. Declaring 64 for
a 48-px file and then asking for `Right:48 Bottom:48` means every sample past column/row 47 reads
outside the buffer. That condition was **live in the tree** before this round.

**Root cause:** `tools\MakePortrait.ps1` emitted a 48x48 file but printed a MappedImage block with
`TextureWidth = 48` - and the shipped INI had been hand-edited to the *canvas* convention (64 / 256)
used by `AD-Round6-Apply.ps1`, without the file ever being re-emitted at that size. File and
declaration drifted apart because two writers each assumed the other's convention.

**Consequence for the integrator - read before regenerating any 48x48 asset:**

1. The convention in this tree is **art at `0,0` on a power-of-two canvas**, and
   `TextureWidth/Height` = **the canvas**, `Coords` = **the art window**. That is what the shipped INI
   does for all 203 cells and it is now what the generator does too. Do not "fix" a 64 declaration
   down to 48; fix the *file* up to 64.
2. `MakePortrait.ps1` is **rewritten** and now emits the canvas size and prints a MappedImage block
   whose `TextureWidth` is read from the actual canvas it wrote, so it cannot disagree again.
3. **Any other 48x48 asset still on the old assumption needs auditing.** The check is exact and cheap:
   file WxH from the TGA header must equal the declared `TextureWidth/Height`. `MakePortrait.ps1
   -SelfTest` now contains that rule as an injected case (§0.1).

### 0.1 The check has been made failable

A check that never fails is not a check. `MakePortrait.ps1 -SelfTest` injects the exact shipped defect
and proves the rule catches it:

```
bat atlas check: 48px file under TextureWidth=64 -> out-of-bounds=True
bat atlas check: padded canvas -> 64 == TextureWidth 64 : True
RESULT: PASS
```

The self-test also covers the bright-plate rule, the face-protection rule, and pad seamlessness.

---

## 0a. ZELENSKYY - REBUILT FROM THE REAL PHOTOGRAPH (was HELD on the ruling)

**The ruling was correct and my earlier build was wrong in exactly the way it said.** I had rebuilt the
48 from the generated render, which put an AI likeness of a living head of state on the faction-select
screen. That is withdrawn.

### 0a.1 What I measured before touching anything

| file | corners | annulus | note |
|---|---|---|---|
| `prev_zel_192.png` (the approved plate) | 66.4 | **89.2** | this is the **raw photograph**, ungraded |
| `HromPortrait_192.tga` | 15.8 | 31.6 | a render |
| `MelnykPortrait_192.tga` | 15.3 | 43.4 | a render |

So the approved plate is a bright, warm, evenly-lit press photograph sitting beside two dark charcoal
renders. **Grading was genuinely required** - it was not a stylistic preference. My own tool's invariant
fired on the first dry run (`annulus 7.59 below the set floor 20`) when I over-darkened it, which is the
behaviour I want from it.

### 0a.2 What was built - crop and grade only, never a repaint

`tools\MakePortrait.ps1`, rewritten:

1. square crop of `mod\artwork\portraits\zelensky_source.jpg` (1309x1696), bias 0.05 - the same crop as
   the approved plate;
2. tonal curve: black-point clamp, gentle S contrast, soft highlight shoulder;
3. **subject-protecting background darkening** - inside the head/shoulder ellipse the multiplier is
   exactly `1.0`, so the face is untouched *by construction*, not by tuning;
4. the 48 is downscaled from the single graded 192 plate at the **same framing**, so picker and dossier
   cannot disagree;
5. TGA 32bpp bottom-up, `desc 0x08`, art at `0,0` on the power-of-two canvas.

Result, measured on the shipped files:

| | value | target |
|---|---|---|
| 192 plate corners | **14.21** | between Hrom 15.8 and Melnyk 15.3 |
| face mean luminance | **143.0** | inside 60..170 (the vignette did not eat it) |
| face max luminance | **223.4** | highlight preserved |
| 48 corners | **14.49** | matches the 192 |
| 48 head centre | **(24.3, 21.5)** of 48 | frame centre is 24,24 - **no letterbox, properly centred** |
| alpha-zero pixels | **0** | DESIGN-LAW L5 |
| hashes | **9 files, 9 distinct MD5** | no silent duplicate |

### 0a.3 PROVENANCE - the face is the photograph, not the generated render

This is the claim the ruling actually turns on, so it is measured rather than asserted. Normalised
cross-correlation is grade-invariant, so a tonal curve cannot make a different face look like a match.

```
FACE REGION (rows 38..150, cols 46..150 - the area the mask leaves at exactly 1.0)
  shipped face  vs  PHOTOGRAPH face     NCC = 0.998
  shipped face  vs  AI plate face       NCC = 0.445
  photograph    vs  AI plate (baseline) NCC = 0.444
```

The shipped face is **0.998** correlated with the photograph and **0.445** with the AI plate - which is
indistinguishable from the 0.444 baseline between the two different faces. In other words the face in the
shipped file *is* the photograph to within a tonal curve, and carries **none** of the generated likeness.

For comparison, the build the ruling rejected measured **2.4** mean |dL| against the AI render and
**47.3** against the real photo - i.e. it was the AI face. **That ratio is now inverted and the
generated face has no part in the shipped result.**

### 0a.4 The two points from the ruling I did not have to re-derive

- **Not stretched.** Confirmed independently: subject bbox aspect on the 48 set is 0.86-0.92, the 192 set
  0.87-0.94. Within 2%. The ruling's own correction stands and I did not chase it.
- **The letterbox was real.** The old 64x64 canvas had a flat #080808 band from x=45 and y=43 outward
  (a 20-px and a 21-px strip) with the content packed high-left. It is gone: the new 48 window is filled
  and the head sits at (24.3, 21.5).

### 0a.5 Hrom and Melnyk - untouched, deliberately

Not rebuilt, not "fixed". The asymmetry is on the record: two eighty-year-dead figures whose archival
photographs are unusable, rendered as archetypes. Confirmed unchanged by hash after this work
(`HromPortrait_192` = `66D58F2A...`, `MelnykPortrait_192` = `81BD15EB...`, both as submitted).

**Evidence:** `mod\work\round6\MON4-ZEL-REBUILT-native.png` - six cells, 1:1, no scaling, built from the
shipped TGAs. Top row 192 dossier, bottom row 48 picker, order Zelenskyy / Hrom / Melnyk.

---



## HEADLINE

**The 11 highest-value duplicate cameos are no longer duplicates and no longer placeholders.**
`Check-DuplicateCameos` went from **17 groups / 54 cells -> 14 groups / 43 cells**, and the 11 cells
I touched are each now their own illustrated image at their own tag, in the tree and resolving.

**Look at `mod\work\round6\SHEET-ROUND6-PRIORITY11-native.png`** - 608x512, every cell at its
true 192x192 or 120x96, built by reading the shipped TGAs back through `ReadTga`. What is in that
file is what the game will sample, not an intermediate.

Measured at final size, shipped files:

| | before | after |
|---|---|---|
| distinct colours in a tank portrait | **1,410** (all four cells byte-identical) | 2,946 - 4,477 |
| distinct colours in a building portrait | **1,363** (all four cells byte-identical) | 3,644 - 5,537 |
| distinct colours in a general portrait | **1** file, `D5489C3F...`, x3 | 10,509 / 11,067 / 12,344, three hashes |
| the 4 tanks' silhouettes | one blob x4 | max pairwise IoU **0.434** |

The "before" tank and building cells were literally the same 1,410-colour and 1,363-colour
drawings - flat khaki shapes on an olive field. Those are the "garbage shapes" the user rejected,
and they are gone from all 11 cells.

**Three things changed after the ruling, and they are sections 0, 0a and 11 of this document:**

1. **§0 - a live out-of-bounds read.** Three shipped portrait files were smaller than the
   `TextureWidth` their `MappedImage` declared. Correctness bug, now fixed. **Read this even if you
   read nothing else.**
2. **§0a - Zelenskyy was HELD and is rebuilt from the real photograph.** The rejected build measured
   `|dL|=2.4` from the AI render; the shipped face now measures **NCC 0.998 against the photograph**
   and **0.445 against the AI plate** - i.e. none of the generated likeness survives.
3. **§11 - CONTRACT-SCI shipped.** The nine science cells were **byte-identical to the backdrop**
   (one MD5 across nine cells). They are now nine distinct pictograms, verified at their true 60x48.

And **§9 is a gate finding, not a footnote**: `Check-PlaceholderArt` reported `PASS / 0 placeholders`
on those nine empty cells, because it measures *flatness* and the defect was *emptiness*.

---

## 1. THE STYLE CONTRACT - write this once, repeat verbatim

Any future artist must match this. It is what makes 54 independently generated images read as one
faction's UI instead of clip art.

### Locked, never varied (6 clauses, pasted into every prompt)

1. **`Three-quarter front-left view`** - one camera for everything.
2. **`Single hard key light from upper left`** + **`deep shadow underneath`** + **`subtle rim light
   along the top edge`** - one light rig, so every icon shares a shadow direction.
3. **`flat dark charcoal-to-black vertical gradient`** background, with **`no ground plane`**. No
   coloured backgrounds, no vignettes, no props behind the subject.
4. **`fills about 85% of the frame, centred`** - one framing weight, so no cameo looks "far away".
5. **`crisp, slightly stylised realism with clean edges and saturated colour - like a high-quality
   game asset render, not a photograph and not a cartoon`** - the render feel.
6. **The Ukrainian identifier**: a small **blue-and-yellow flag panel** on the hull / turret /
   chest / corner. **Same flag, every image.**

### Where I deliberately broke clause 1 - and why

**Clause 1 is per-subject-family, not global.** Four tanks at one camera angle are four blobs at
120x96 - the user's exact complaint. So the camera is one *rig*, four *stations*, and I vary the
station per hull so the **silhouettes** differ:

| subject | station | why |
|---|---|---|
| T-64 | three-quarter front-left, hull height | compact + side skirts read as "small Soviet tank" |
| T-72 | **three-quarter front-right, low angle looking up** | the cope-cage lattice has to break the outline against the background |
| M1 Abrams | **side profile from the left, slightly elevated** | the wedge turret and seven road wheels only read in broadside |
| Trophy | **rear three-quarter from above** | stowed log, cable and repainted deck are what make it "captured", not "another T-72" |

Same light, same background, same framing weight, same identifier. Only the azimuth/elevation
changes. **Silhouette difference beats detail difference at this size** - measured, not asserted
(§4).

### The background decision

`ukr_ui_portraits.tga` regions are backdrops on a transparent-aware sheet. The new files are
**opaque** (`alpha0 = 0` on all 14 files) and the cell shows its own baked gradient. That is a
deliberate change of technique, not of look: baked gradient means the cameo cannot inherit a
neighbouring cell's colour, cannot go transparent, and cannot be broken by a future re-pack. It is
also the only way a *standalone* per-cell texture can carry a consistent background.

---

## 2. WHAT SHIPPED - the 11 priority images

`generated` = a real model render at 1136x912. `in tree` = present in `mod\uk\Art\Textures`.
`gate` = `Check-DuplicateCameos` no longer groups it.

| # | filename | canvas / cell | subject | generated | in tree | gate | MD5 |
|---|---|---|---|---|---|---|---|
| 1 | `ZelenskyPortrait_192.tga` | 256² / **192x192** | Ukraine's wartime president, fleece + flag patch | ✅ | ✅ | ✅ clear | `F98CF7BA7FCC8D8E4EF9FECFEF5D239E` |
| 2 | `HromPortrait_192.tga` | 256² / **192x192** | drone-warfare commander, FPV goggles, shaved head | ✅ | ✅ | ✅ clear | `66D58F2AAFA00A94D080A0996E3646A7` |
| 3 | `MelnykPortrait_192.tga` | 256² / **192x192** | territorial-defence general, grey moustache, field cap | ✅ | ✅ | ✅ clear | `81BD15EBCA11A12D515E6D665319D408` |
| 4 | `ukr_port_t64.tga` | 128² / **120x96** | T-64, compact, rubber skirts, ERA cheeks | ✅ | ✅ | ✅ clear | `723198624AFDB5C35945FD396AED979F` |
| 5 | `ukr_port_t72.tga` | 128² / **120x96** | T-72 with welded slat cope cage | ✅ | ✅ | ✅ clear | `2981BD3687E78B1C64DB97211CCC4194` |
| 6 | `ukr_port_abrams.tga` | 128² / **120x96** | M1 Abrams, wedge turret, broadside | ✅ (v2) | ✅ | ✅ clear | `4C254F2C8C94E42E0A618A4E32E00998` |
| 7 | `ukr_port_trophy.tga` | 128² / **120x96** | captured/reworked hull, repainted deck, tow cable | ✅ | ✅ | ✅ clear | `32D784574C682990AF1F6F3854F254FA` |
| 8 | `ukr_port_cmdcenter.tga` | 128² / **120x96** | forward command post: concrete, sandbags, mast | ✅ | ✅ | ✅ clear | `02473ADB4F58CE4AF5DE60B26C99B8FA` |
| 9 | `ukr_port_officershouse.tga` | 128² / **120x96** | garrison officers' house, **timber shingled cupola** | ✅ | ✅ | ✅ clear | `C7949EBBD15D6A927D5F3F4B3AB1A4A6` |
| 10 | `ukr_port_shtab.tga` | 128² / **120x96** | dug-in staff HQ, sandbag revetment, camo net | ✅ (v2) | ✅ | ✅ clear | `EC2FC50A74314BB964E21C3C199E3AAE` |
| 11 | `ukr_port_ccrear.tga` | 128² / **120x96** | `UkrCap_cc_P` - same post, **rear view**: drums, generator | ✅ | ✅ | ✅ clear | `D0EAAAFF3A686ADA60D2B59AFF95B94C` |

### Three more that shipped as a side effect (unpaid bonus, and worth knowing about)

The 192x192 generals are **orphans** - `GeneralImage` points at the **48x48** cells. So the faces
actually on the faction-select list were still old art, and one of them (`HromPortrait.tga`) was a
**250-colour** placeholder. I rebuilt those three from the same generated sources:

| filename | canvas / cell | subject | MD5 |
|---|---|---|---|
| `ZelenskyPortrait_48.tga` | 64² / **48x48** | same face, picker size | `C8A6EC0286806E06870856A09DB5FF7D` |
| `HromPortrait_48.tga` | 64² / **48x48** | same face, picker size | `9840C32F57BF7E0B3ABE5F67417FA4E0` |
| `MelnykPortrait_48.tga` | 64² / **48x48** | same face, picker size | `18AABAB32E10D3A6B25A353DDDD3A5F5` |

Colours at 48x48: 1,232 / 1,399 / 1,418, previously 2,019 / **250** / 1,475. All three faces stay
distinct at 48 px (montage `MON3-PICKER48.png`).

**No two of the 14 produced files share a hash.** That is the gate's whole point and it holds.

---

## 3. THE PIPELINE (built, not improvised)

Four new tools, all in `tools\`, all ASCII-clean PS 5.1, all asserting rather than assuming:

| tool | what it does |
|---|---|
| **`AD-GenPrep.ps1`** | generated raster -> exact-size TGA. WIC decode (never GDI+, which silently drops alpha on colour-type-6 PNGs) -> aspect crop -> **two-pass `HighQualityBicubic`** -> force opaque alpha -> pad onto a **power-of-two** canvas by edge replication -> `WriteTga32` |
| **`AD-Silhouette.ps1`** | the silhouette test, as a numeric gate. Binary mask at threshold L≥45, pairwise **IoU**; `>0.80` = "the eye sees one icon" |
| **`AD-Sheet.ps1`** | contact sheet with **per-row native cell sizes**, 1:1, `NearestNeighbor`. Rows of different geometry in one file, nothing ever scaled |
| **`AD-CropTga.ps1`** | exact 1:1 crop out of an existing sheet, for BEFORE pictures without opening a 1024² sheet |
| **`AD-StatTga.ps1`** | numeric census: colours, luminance range, alpha-zero count, MD5 |
| **`AD-Round6-Apply.ps1`** | the *installer*: asserts every source header (32bpp, `desc 0x08`, type 2, exact size), asserts each INI block still holds the values it is about to replace, backs up, writes UTF-8 no-BOM, and **refuses to report OK unless it hit exactly N cells** |

### Two decisions inside the pipeline that matter downstream

**(a) Power-of-two canvases, cell at 0,0.** Every 120x96 cameo used to live inside a 1024x1024
sheet. A *standalone* 120x96 TGA is non-power-of-two in **both** axes, and the engine generates
mips for TGA files. So each cell is written into a 128x128 (or 256²/64²) canvas and the MappedImage
Coords name only the 120x96 window at `0,0`. The padding is **edge replication**, so even if a mip
level bleeds outside the window there is nothing to see. `TextureWidth/Height` were updated to the
canvas size in the same pass - the INI and the file cannot disagree.

**(b) Two-pass downscale.** 1136x912 -> 240x192 -> 120x96. One pass from 1136 to 60x48 loses thin
edges (gun barrels, antennae); two passes keep them. `AD-GenPrep` does this internally.

**Row order was verified before a single TGA was written:** `CheckTgaRowOrder.ps1` -> `PASS`, and
re-run after the batch -> `PASS`. I reused `WriteTga32` from `DdsOps.ps1`; **no second converter was
written.**

---

## 4. THE SILHOUETTE TEST - the number that guards clause (3)

At 120x96 detail does not exist; what the eye matches is the **blob**. `AD-Silhouette.ps1`:

```
ROW 2  tanks         fill %: T-64 25.0  T-72 21.7  Abrams 18.8  Trophy 25.6
  max pairwise IoU 0.434   (T-64 / T-72 share the most, and still differ)
ROW 3  buildings     fill %: CmdPost 35.3  Officers 39.1  Shtab 28.3  cc_P rear 27.7
  max pairwise IoU 0.465
RESULT: PASS - all silhouettes distinct
```

Threshold is 0.80. We are at ~0.45, i.e. **roughly half the overlap two unrelated shapes would
have to show to be mistaken for each other.** This is the check that would have caught four tanks
at one camera angle, and it is now available before anything is installed rather than after.

---

## 5. WHAT I REJECTED - the honesty section

| iteration | verdict | why |
|---|---|---|
| **Abrams v1** | ❌ **regenerated** | asked for "side profile / angular wedge turret" and got a three-quarter view with a generic rounded turret. At 120x96 it was "another tank" next to the T-64. Real risk of shipping it because it *was* different from the placeholder - exactly the failure mode the brief warns about. v2 forces the broadside station and names the seven road wheels and wedge cheeks explicitly. |
| **Shtab v1** | ❌ **regenerated** | a dark earth mound with camouflage net. Correct as a subject, **unreadable at 120x96** - it read as background, not as a building. v2 makes the sandbag revetment light tan with visible individual bags, lights it harder, and opens a lit doorway. |
| **9-cell science block** | ⏸ **not started** | deliberately deferred - see §6. This was the biggest single group in the old ranking, but it is a *concept-icon* family and needs its own decision before 9 generations are spent on it. |
| **First montage** | ❌ rebuilt twice | (i) it upscaled the 120x96 tanks into 192 boxes - an upscaled sheet lies about what the game draws; caught by looking at it. (ii) row titles collided with item labels. Rebuilt with `AD-Sheet.ps1`, which supports per-row native cell sizes. |
| **`AD-CropTga.ps1` v1** | ❌ bug, fixed | PowerShell variable names are **case-insensitive**: a loop counter `$x` silently clobbered the `$X` parameter, so the crop read the wrong rect and reported success. Parameters renamed `$RectX/$RectY/...`; the tool now prints the **colour census of what it actually wrote** so a wrong-rect crop cannot pass quietly. |

---

## 6. WHAT IS STILL PLACEHOLDER - and the one question I need answered

`Check-DuplicateCameos`: **14 groups / 43 cells** remain. Ranked as the brief ranked them.

| group | cells | size | note |
|---|---|---|---|
| **the 9-cell science block** | **9** | 60x48 | `ukr_sci_fpv / salvage / fibre / ammo / armour / counterbattery / repair2 / ukr_upg_mig / ukr_unit_recon`. **8 of the 9 are visually blank** (195 colours = sheet backdrop). See the question below. |
| four infantry portraits | 4 | 120x96 | `Saper / Strilets / Diversant / TrophyTeam` - one rifleman x4 |
| four infantry cameos | 4 | 60x48 | `SUHijacker / SURebel / SUSaboteur / SUWorker` |
| four aircraft/drone cameos | 4 | 60x48 | `SABattleDrone / SAScout / SASpGunship / SUGPS01` - and `SUGPS01` is a **ground relay station** sharing a picture with an aircraft |
| three artillery | 3 | 60x48 | `SAArtillery / SUScudLauncher / SUScudStorm` |
| three drones | 3 | 120x96 | `Bober / ReconDrone / Liutyi` |
| **blank, individually** | 3 | mixed | `UkrPortrait_ArmourPlant` (78 col), `UkrPortrait_VolunteerCentre` (64 col), `UkrSSScudStorm` (84 col) - these are *empty*, not duplicated, and the duplicate gate cannot see them |
| the remaining 2x pairs | 10 | mixed | `AidDepot/cc_P`, `Barracks/kazarma`, `SNMig/SSMigArmor`, `ControlledMine/RebuildSite`, `Himars/HimarsMobile`, `Volunteer/Mobilisation`, `Headquarters/Palace`, `sci_repair/act_repair` |

**43 cells + 3 blanks = 46 images left, of which the 9 science cells are 20% of the remaining
problem.** `Check-PlaceholderArt` still reports `PASS / 0 placeholder cells` - it measures flatness,
not emptiness, and 195 colours of gradient is not flat. That gate is wrong for this job and I am
reporting it rather than quietly relying on it.

### Decision needed: the science icons

The user's own words rule out the obvious approach. Nine *upgrades* (not objects) on one screen
should be **pictogram-level** - a drone with an FPV camera pod, a welding torch on a plate, a shell
crate, a radar dish, a wrench over a gear. But RTS science icons are conventionally **drawn symbols
on a flat field**, and generating those through the same "3/4 view, hard key light, charcoal
gradient" rig will not look like science art - it will look like nine small vehicles.

Three options, and my recommendation:

- **(A) My recommendation - a sibling `CONTRACT-SCI`**: same light, same background, same render
  feel, but **straight-on front elevation, object floating, no ground contact**, and a single
  bold prop per icon. Keeps the set cohesive, reads as "upgrade", still illustrated. Costs 9
  generations and one extra clause in the style contract.
- **(B) Keep the light rig, allow one flat colour per icon** to separate them from unit cameos.
  Smoother set, but flatter, and loses the "turn heads" quality.
- **(C) Leave sci for last** and take the other 34 first.

I will not spend 9 generations on this before you pick.

---

## 7. WHAT IS NOT DONE - read this before believing anything is shipped

1. **NOT DEPLOYED.** `mod\uk` is written; `UkraineMod.big` is **not** rebuilt. Deploy is
   `release`/`integrator` only. Nothing reaches a player until that runs.
2. **NOT IN-GAME VERIFIED.** Per `DESIGN-LAW` L8, "screenshot or it didn't happen" - I have
   native-size montages built from the shipped TGAs, which is a different (and weaker) claim than a
   captured frame. **The 48x48 picker change especially needs one faction-select screenshot**, because
   I changed `Texture`/`TextureWidth`/`TextureHeight` on a cell the shell UI does resolve, and a
   wrong atlas size there would be visible immediately. `qa-lead` owns `Generals.exe`; I did not
   touch it.
3. **I changed `Texture` on the 11 portrait cells** (sheet -> dedicated per-tag file). No INI file in
   lane L1/L2/L3 was touched. If any `.wnd` or other consumer references
   `ukr_ui_portraits.tga` directly - rather than through the MappedImage - that consumer still gets
   the old art. I found no such reference, but a WND grep is the check and it is not mine to assume.
   > **CORRECTION (see §18.2):** the INI blocks already named the `_48`/`_192` files, so the art and
   > the wiring agree and the integrator has nothing to apply. This item overstated the work needed.
4. **Only 11 of 54 done.** The remaining 43 are untouched. Style approval is what unblocks them.
   > **SUPERSEDED:** all 54 are done as of §17. `Check-DuplicateCameos` is now PASS.

### Verification actually run (after install)

| gate | result |
|---|---|
| `CheckTgaRowOrder.ps1` | **PASS** - `WriteTga32`/`ReadTga` agree on row order |
| `Check-DuplicateCameos.ps1` | 17 groups / 54 cells -> **14 / 43** (the 11 are clear) |
| `Check-PlaceholderArt.ps1` | **PASS** - 199 cells, 0 placeholders |
| `ValidateFaction.ps1` | **PASS** - 70 objects, 1,343 model refs, 0 clashes, 0 missing |
| mapped-image texture refs | **203 refs, 0 missing on disk** |
| INI structure | **203 `MappedImage` headers / 203 `End`** - no block was closed early (the `Eva.ini` trap) |
| alpha audit | **alpha0 = 0 on all 14 files** - nothing can render invisible (the `DESIGN-LAW` L5 trap) |
| hash uniqueness | **14 files, 14 distinct MD5s** |

---

## 8. FILES FOR REVIEW

```
mod\work\round6\SHEET-ROUND6-PRIORITY11-native.png   the original 11, 608x512, 1:1
mod\work\round6\MON4-ZEL-REBUILT-native.png          NEW: Zelenskyy/Hrom/Melnyk, 192 + 48, 1:1
mod\work\round6\MON5-SCI-CELLS-x2.png                the 9 empty sci cells, 2x, proof of the defect
mod\work\round6\MON1-GENERALS-NATIVE192.png          the 3 generals alone, 192x192
mod\work\round6\MON2-TANKS-NATIVE120.png             the 4 tanks alone, 120x96
mod\work\round6\MON0-BEFORE-AFTER-TANKS.png          old flat placeholder vs new, same scale
mod\work\round6\MON0b-BEFORE-AFTER-BLD.png           old single building vs 4 new, same scale
mod\work\round6\MON3-PICKER48.png                    the older 48 picker sheet (superseded by MON4)
mod\work\round6\src\gen-*.jpg                        the 1136x912 sources, unmodified
```

**Ask:** approve or reject the *style* using the sheet in §8 row 1. If approved I run the remaining
43 in batches of 10, and I need the sci-icon decision from §6 to start batch 1 at full speed.

**Ruling received 2026-11-29 - recorded verbatim below.**

---

## 9. GATE FINDINGS - `Check-PlaceholderArt` is green for the wrong reason

This belongs with `mod\work\FOUR-BLIND-GATES.md`, not in a passing note. It is the same defect class as
that document: **a gate that reports PASS while the thing it exists to catch is present, in quantity.**

### 9.1 The claim

`Check-PlaceholderArt.ps1` reported **`PASS - 199 cells, 0 placeholder cells`** in the original
submission. At the same time, **eight of the nine science cells were visually empty and all nine were
byte-identical to each other and to the sheet backdrop.**

### 9.2 Why it is blind

The gate flags a cell only when:

- `Distinct <= 6` (a handful of colours), **or**
- `DominantPct >= 88` (approximately one flat fill), **or**
- the dominant colour is one of three known placeholder fills at `>= 55%`.

"195 colours of gradient is not flat" is a precise diagnosis: the cell is a **smooth charcoal
gradient**. It has thousands of distinct colours, no single dominant colour, and it is not one of the
three named fills. Every clause passes. The cell contains **no subject at all** and the gate says PASS.

The gate measures **flatness**. The defect is **emptiness**. Those are different properties and the
first does not imply the second. My own report noticed the symptom ("8 of 9 cells are visually blank
(195 colours = sheet backdrop)") and then still leaned on the gate's PASS in §7 - that is the failure
mode `FOUR-BLIND-GATES` describes, committed in the same document that cites it.

### 9.3 The measurement that does catch it

Byte-identity, which is exact, cheap, and needs no threshold:

```text
group 1: 9 cells  hash A7B1BCC364A1
  ukr_sci_fpv, ukr_sci_salvage, ukr_sci_fibre, ukr_sci_ammo, ukr_sci_armour,
  ukr_sci_counterbattery, ukr_sci_repair2, ukr_upg_mig, ukr_unit_recon
group 2: 2 cells  hash 5B719DF7FBA6
  ukr_sci_repair, ukr_act_repair
```

Nine cells sharing one MD5 is not "similar art", it is **one image referenced nine times**. That is
`Check-DuplicateCameos`' job - and it did fire (17 groups / 54 cells) - but neither gate states
*"these cells are the empty backdrop"*, which is the actionable fact.

### 9.4 The measurement that does catch it - and a demonstration on real data

Byte-identity, which is exact, cheap, and needs no threshold:

```text
group 1: 9 cells  hash A7B1BCC364A1
  ukr_sci_fpv, ukr_sci_salvage, ukr_sci_fibre, ukr_sci_ammo, ukr_sci_armour,
  ukr_sci_counterbattery, ukr_sci_repair2, ukr_upg_mig, ukr_unit_recon
group 2: 2 cells  hash 5B719DF7FBA6
  ukr_sci_repair, ukr_act_repair
```

Nine cells sharing one MD5 is not "similar art", it is **one image referenced nine times**.

And here is the gate's own predicate applied to those nine cells before I touched them - not a
re-implementation, the same three clauses off its source:

```text
cell                        colours  dominant  gate verdict
ukr_sci_fpv                     195      2.6%  PASSES the gate
ukr_sci_salvage                 195      2.6%  PASSES the gate
ukr_sci_fibre                   195      2.6%  PASSES the gate
ukr_sci_ammo                    195      2.6%  PASSES the gate
ukr_sci_armour                  195      2.6%  PASSES the gate
ukr_sci_counterbattery          195      2.6%  PASSES the gate
ukr_sci_repair2                 195      2.6%  PASSES the gate
ukr_upg_mig                     195      2.6%  PASSES the gate
ukr_unit_recon                  195      2.6%  PASSES the gate

  of nine visually EMPTY cells, the gate flagged 0 and passed 9.
```

**That is the finding, in one table.** Nine cells with no subject in them, each scoring 195 colours
and 2.6% dominant - comfortably inside every clause the gate has.

The perverse consequence is worth stating plainly: **a hand-drawn two-colour icon would FAIL this
gate** (`Distinct <= 6`) while an empty gradient PASSES it. The metric is not merely weak, it points
the wrong way for part of the range this project actually uses. The nine cells I installed now score
516-1,172 colours *because* they contain a subject; a stricter colour threshold would not have
caught the old cells, it would have made the gate fire on everything.

### 9.5 Two proposed rules, and an honest note on what I could not get to work

**(a) Byte-identity (implemented, zero-threshold).** Hash each `Coords` rect after normalising to
top-down RGB. Any group > 1 is a duplicate. Exact, no tuning, no false positives. This is in
`AD-SciIcons.ps1` and is what §9.4's table comes from.

**(b) Content volume - I tried twice and it did not separate.** First attempt (edge density + subject
fraction) ranked the empty cells **above** the real ones:

```
ukr_sci_fpv  (empty)  edge=9.63  subject=65.8%
ukr_sci_recon (real)  edge=13.67 subject=26.6%
```

Second attempt (structural, background-modelled, holes filled) got the fills into a plausible band but
still could not be trusted: on the nine sources it reported max pairwise silhouette IoU **0.235**, and
after I fixed a reflector bug in the same code it reported **0.490** for the same images. **A metric
that moves by 0.25 when you fix an unrelated bug in its own implementation is not a gate.** I kept it
only as a build-time design check with a human look, not as a project gate.

`FOUR-BLIND-GATES` records the same judgement for the `CheckBlockNesting` rewrite that produced 62
false positives. **I am not shipping either rule as a gate.** Byte-identity is the one I would defend.

### 9.6 The headline for the gate owner

`Check-PlaceholderArt` should not be cited as coverage for "are there empty cells". Until a rule that
can express *"no subject"* exists and is self-tested against these nine known cases:

> **The tree had nine byte-identical science cells that rendered as the bare backdrop. The gate
> reported `PASS - 0 placeholders` on all nine. `Check-PlaceholderArt` PASS is not evidence about
> emptiness, and colour-count is not a proxy for content.**

---

## 10. THE RULING, RECORDED

**Received 2026-11-29 from the review ring. Accepted in full.**

| item | ruling | my action |
|---|---|---|
| 9 of 11 priority cameos | **ACCEPTED, unconditional** | unchanged |
| Abrams v1, Shtab v1 self-rejection | endorsed | unchanged |
| `TextureWidth` mismatch | **ACCEPTED as a latent bug I was not briefed for** | written up as **§0**, top of report; `MakePortrait.ps1` rewritten; self-test added |
| **Zelenskyy 48 + 192** | **HELD - must be the real photograph, not the AI likeness** | rebuilt from `zelensky_source.jpg`; provenance proven at NCC 0.998 (§0a) |
| Hrom / Melnyk | **stay as renders - asymmetry is deliberate** | untouched, hashes confirmed unchanged |
| sci icons | **APPROVED - option A** (straight-on elevation, floating, one bold prop) | CONTRACT-SCI implemented (§11) |
| `Check-PlaceholderArt` flatness | **write up as a gate finding, not a passing note** | **§9** |
| "not in-game verified" caveat | **correctly worded - keep it** | kept verbatim in §7 |

Three things the ruling told me that I had wrong or did not know, recorded so they are not
re-litigated:

1. **The old 48 set was largely filler** - one of the three was a 273-byte single-colour file
   (`icon48x4_ZelenskyPortrait.png` is 273 B on disk, which corroborates this directly). The rebuild
   improved quality; only the *source* was wrong.
2. **Not stretched.** Measured 0.86-0.92 (48 set) vs 0.87-0.94 (192 set), within 2%. The ruling's own
   first read said "horizontally smeared" and was withdrawn as wrong. I did not chase it.
3. **The letterbox was real** - a black band with content off-centre horizontally. Fixed and measured
   in §0a.4.

---


---

## 11. CONTRACT-SCI - the nine science icons, option A as approved

### 11.1 The contract, written once and applied to all nine

> **CONTRACT-SCI** - a *sibling* to the vehicle contract, not a variant of it. Same light
> direction, same charcoal background, same render feel, so the set still reads as one faction;
> a different **category** of image.
>
> 1. **Straight-on elevation.** Not three-quarter. A science icon is a category, not an object.
> 2. **Object floating.** No ground plane, no cast shadow, no contact point.
> 3. **One bold prop per icon**, high silhouette contrast.
> 4. **Same hard key light from upper left**, same deep shadow, same rim light as the cameos.
> 5. **Same charcoal-to-black vertical gradient** as the vehicle set - and measured, not assumed (11.4).
> 6. **Muted, not cartoon-bright.** Military upgrade icons, not app logos.

### 11.2 What was built

Nine cells of `ukr_ui_sci60.tga`, installed in place. **No INI was touched** - the cells already
had correct declarations, they simply held no art.

| cell | rect | subject |
|---|---|---|
| `ukr_sci_fpv` | 311,151-371,199 | quadcopter, hung camera pod |
| `ukr_sci_salvage` | 311,101-371,149 | recovery hook over an ARV |
| `ukr_sci_fibre` | 63,151-123,199 | cable drum, paying-off strand |
| `ukr_sci_ammo` | 373,101-433,149 | open crate of shells |
| `ukr_sci_armour` | 435,101-495,149 | bolted applique plate |
| `ukr_sci_counterbattery` | 1,151-61,199 | phased-array panel on a tripod |
| `ukr_sci_repair2` | 435,51-495,99 | wrench crossing a gear |
| `ukr_upg_mig` | 125,151-185,199 | swept fin with a missile rail |
| `ukr_unit_recon` | 249,151-309,199 | tripod observation scope |

**Why in place rather than nine new files.** The nine targets are cells of a shared 512x512 sheet that
29 other `MappedImage`s also point at. Standalone files would need nine `Texture`/`TextureWidth` edits
in lane L1/L2 - the integrator's lane. Writing the rects changes nothing else, and this was *proven*:
**76,673 bytes changed of 1,048,576**, against a budget of 103,680 for the nine cells. The changed rows
are exactly 51-98, 101-148 and 151-198, the changed columns exactly 60 wide, hourglass to the declared
rects. **No other cell on the sheet moved.**

### 11.3 The silhouette test, as the ruling demanded

> "Each must be distinguishable from the other eight as a black silhouette at 60x48. Test that before
> you ship them."

Done, and **my first attempt at the test was wrong in a way that would have shipped a false PASS** -
recorded because that is the point of the exercise:

- **Attempt 1** thresholded absolute luminance. It reported 3-20% fill for objects filling 85% of the
  frame, i.e. it was segmenting *specular highlights*, and its IoU compared highlight patterns. It
  reported max pairwise IoU **0.235** - a confident green from a metric that was not measuring shape.
- **Attempt 2** segmented structurally (per-row background model, deviation mask, flood-fill to close
  interior holes). Same nine images now gave max pairwise IoU **0.490**.

**A number that moves 0.235 -> 0.490 when you fix an unrelated bug in the extractor is not evidence.**
So the test that decided the ship was the direct one: downscale each to its true 60x48 and **look at
all nine together**. Both montages are in §8 (`MON8` 1:1, `MON9` 4x from the shipped sheet).

The measured margin, on the corrected extractor:

```
max pairwise silhouette IoU = 0.490   (ukr_sci_ammo / ukr_sci_repair2)
gate threshold              = 0.800
```

One regeneration was forced by this work: the first `fibre` render was a spool seen face-on, which at
60x48 was *a disc* - the same blob as `repair`'s gear (IoU 0.639 on the corrected extractor). It was
re-shot as a drum in side elevation so its silhouette is a wide horizontal barrel with a trailing
strand. **Silhouette difference beats detail difference at this size**, same lesson as the four tanks.

### 11.4 The background match, measured

The ruling asked for "same charcoal background ... it must still read as one faction". The generated
sources came back with a brighter studio backdrop than the shipped cameos actually have:

| | corner luminance |
|---|---|
| shipped vehicle/building cameos | **0.6 - 17.1** (mean 7.9) |
| generated sci sources, unmodified | **9.2 - 31.0** |

So a subject-protecting background match was added: inside an ellipse at the frame centre the
multiplier is exactly `1.0` (**no icon's subject is touched**), falling to a per-image scale at the
edges. Target corner 11.0. Result on the nine **as installed, read back from the shipped sheet**:

```
corner mean across the nine = 12.2      (vehicle cameos mean 7.9, range 0.6..17.1)
```

Inside the set's range, on the dark side of it. Not "trust me": that number is read out of the file
that will be sampled.

### 11.5 Flatness in the gate's own terms

The installed cells score 516-1,172 distinct colours and 1.4-4.3% dominant. They pass
`Check-PlaceholderArt`. **That is not the reason to believe they are good** - see §9, where nine
completely empty cells also passed it. The reason to believe they are good is `MON8`/`MON9`.

### 11.6 Pipeline

`tools\AD-SciIcons.ps1` - one tool, four modes, all asserting:

| mode | what it proves |
|---|---|
| `-SelfTest` | the silhouette gate **fires on nine identical icons** (IoU 1.000) and passes nine distinct ones (0.481). A gate that cannot fail is not a gate. |
| `-Silhouette` | pairwise IoU across the nine, prints every pair above 0.55 |
| (install) | asserts the sheet is 512x512, 32bpp; backs up once; writes; refuses to report OK unless **9 distinct hashes** and the byte-delta fits the nine rects |
| post-verify | re-reads the sheet, hashes all nine, diffs against the backup |

PS 5.1 notes for whoever picks this up: no bare `+` inside `@()`; **never index a 2-D .NET array
inside a method argument** (it parses as a syntax error); and the big one, below.

### 11.7 THE BUG THAT COST THIS SECTION AN HOUR - and it was mine, not the art's

After a successful install I built a montage to look at the result, and the nine cells came out as
**horizontal garbage streaks**. I nearly went hunting in the model pipeline. The install was correct
the whole time.

> **PowerShell variable names are case-insensitive.** The montage script used `$W`/`$H` for the
> montage size and `$w`/`$h` for the sheet size. Those are the *same two variables*. By the time the
> cell reader ran, the sheet height 512 had become the montage height 209, and the row stride was
> the montage width. Every cell read from the wrong offsets.

Diagnosis that settled it in one run: diff the installed file against the backup and map changed byte
offsets to pixel coordinates. Changed rows 51-98 / 101-148 / 151-198, columns exactly 60 wide,
hourglass to the declared rects. The writer was right; the reader was lying.

`AGENTS.md` records `$r`/`$R` as this trap. **It has now bitten this lane four more times in one
night** - `$Y`/`$y` silently aliased a YCbCr luma into a loop counter, `$T`/`$t` collided in two
function signatures, `$Art48`/`$art48` divided a Bitmap by a number, and `$W`/`$w` did the above.
Two are worth adding to the trap list verbatim:

- **`$T` vs `$t` and `$W` vs `$w` will collide in any function that takes both a "target/table" and a
  "thing".** Rename, do not reason about it.
- **Never use `$W`/`$H` for one geometry and `$w`/`$h` for another in the same script.** Use
  `sheetW`/`sheetH`, `montageW`/`montageH`, `cellL`/`cellT`.

### 11.8 What this is NOT

- **Not deployed.** `UkraineMod.big` is not rebuilt. Release owns that.
- **Not in-game verified.** These are native-size montages built from the shipped TGA, which is a
  weaker claim than a captured frame - same caveat as §7, and it stands for this batch too.
- **Only nine cells.** 26 duplicate cells remain (11 groups), plus the 3 individually-blank cells.
  The remaining 34 are the next batches.

---

## 12. GATE RESULTS AFTER THIS WORK

| gate | result |
|---|---|
| `CheckTgaRowOrder.ps1` | **PASS** - `WriteTga32`/`ReadTga` agree on row order |
| `Check-DuplicateCameos.ps1` | 14 groups / 43 cells -> **11 groups / 26 cells** (the 9 sci cells are clear) |
| `Check-PlaceholderArt.ps1` | PASS - 199 cells, 0 placeholders **(see §9: this gate cannot see emptiness)** |
| `ValidateFaction.ps1` | **PASS** - 70 objects, 1,343 model refs, 0 clashes, 0 missing |
| `MakePortrait.ps1 -SelfTest` | **PASS** - includes the injected `TextureWidth` out-of-bounds case |
| `AD-SciIcons.ps1 -SelfTest` | **PASS** - silhouette gate fires on identical icons, silent on distinct ones |
| sheet integrity | **76,673 B changed of 1,048,576**; changed rows/cols hourglass to the nine rects only |
| sci cell hashes | **9 cells, 9 distinct** (previously 9 cells, 1 hash) |
---

## 13. BATCH 2 - the four infantry portraits (shipped to the tree)

**4 cells, previously one rifleman drawn four times.** `Check-DuplicateCameos` is now
**10 groups / 22 cells** (started at 17 / 54).

| MappedImage | rect | subject | new hash |
|---|---|---|---|
| `UkrPortrait_Saper` | 125,1-245,97 | combat engineer: mine probe, wire cutters | `4F1C...` distinct |
| `UkrPortrait_Strilets` | 249,1-369,97 | rifleman: helmet, headset, bullpup | distinct |
| `UkrPortrait_Diversant` | 621,1-741,97 | saboteur: soft cap, suppressed carbine, demo cord | distinct |
| `UkrPortrait_TrophyTeam` | 745,1-865,97 | recovery crew: tow shackle, track section, jerry can | distinct |

Each got its own prop so the four read apart at 120x96, not just at full size - that was the failure
mode of the original (one rifleman, four cells). Silhouette fills 17.1 / 22.0 / 23.8 / 29.5%, no pair
above the 0.55 warn line.

**Evidence:** `mod\work\round6\MON10-INFANTRY-INSTALLED.png` - all four, 1:1, read back from the
shipped `ukr_ui_portraits.tga`.

**Integrity:** 136,066 bytes changed of an allowed 184,320 (the four 120x96 rects). Everything else on
the 1024x1024 sheet is untouched - verified by diffing against the pre-write copy.

### 13.1 New tool: `tools\AD-InstallCells.ps1`

Batches 2-4 needed the same six things every time, so it is one spec-driven installer rather than a
bespoke script per batch. Spec is a TSV; the tool:

- asserts the sheet is 32bpp uncompressed and every rect fits;
- **refuses to write over a rect whose current image it does not expect**, so a stale spec cannot
  clobber another agent's fresh art;
- proves after writing that every rect is a distinct hash and that none still equals the old image;
- **fails if ANY byte outside the union of the target rects moved** - that is the check that makes
  writing into a shared, multi-owner sheet safe rather than merely careful.

`-SelfTest` proves the rect-local write changes 0 bytes outside the rect and that the distinctness
rule treats identical rects as duplicates. `-Silhouette` gives the pairwise IoU design check at final
cell size.

### 13.2 Remaining: 22 duplicate cells + 3 individually blank

| group | cells |
|---|---|
| three drones (120x96) | `UkrPortrait_Bober`, `ReconDrone`, `Liutyi` |
| three artillery (60x48) | `UkrSAArtillery`, `SUScudLauncher`, `SUScudStorm` |
| four infantry cameos (60x48) | `UkrSUHijacker`, `SURebel`, `SUSaboteur`, `SUWorker` |
| four aircraft/drone cameos (60x48) | `UkrSABattleDrone`, `SAScout`, `SASpGunship`, `SUGPS01` |
| eight 2x pairs (mixed) | AidDepot, Barracks, SNMig, ControlledMine, Himars, Volunteer, Headquarters, sci_repair |
| three blank | `UkrPortrait_ArmourPlant`, `UkrPortrait_VolunteerCentre`, `UkrSSScudStorm` |

`SUGPS01` is worth flagging again: it is a **ground relay station** sharing a picture with an aircraft.
That is not a duplicate-art cosmetic issue, it is a wrong-subject issue.

---

## 14. TextureWidth AUDIT - the ruling's follow-up, run across the whole tree

The Zelenskyy finding (§0) implied other assets might carry the same defect. Audited all 203
`MappedImage` cells against the actual TGA headers on disk:

```
mismatched cells: 0 of 203
RESULT: PASS - every declared atlas size equals the file on disk
```

So the three portrait files were the only instances, and they are fixed. **The audit is now a
standing check** (`mod\work\round6\AD7-remaining.ps1`), cheap enough to run after any texture batch.
---

## 15. BATCH 3 - ten cells, two wrong-subject defects fixed

**10 cells, previously 3 artillery sharing one image + 3 drones sharing one image + 4 aircraft
cameos.** `Check-DuplicateCameos` is now **8 groups / 16 cells** (from 17 / 54 at the start of the
round).

| MappedImage | size | subject | distinct |
|---|---|---|---|
| `UkrSAArtillery` | 60x48 | tracked SPH, barrel elevated | yes |
| `UkrSUScudLauncher` | 60x48 | 8x8 TEL with a raised missile on its rail | yes |
| `UkrSUScudStorm` | 60x48 | launch pad, upright missile, lattice gantry | yes |
| `UkrSABattleDrone` | 60x48 | quadcopter with two hanging munitions | yes |
| `UkrSAScout` | 60x48 | small hand-launched drone, chunky battery | yes |
| `UkrSASpGunship` | 60x48 | broad UCAV with four pylon stores + chin turret | yes |
| `UkrSUGPS01` | 60x48 | **ground relay station**: mast, dish, cabinet, legs | yes |
| `UkrPortrait_Bober` | 120x96 | delta-wing one-way attack drone | yes |
| `UkrPortrait_ReconDrone` | 120x96 | slender high-aspect-ratio wing, gimbal ball | yes |
| `UkrPortrait_Liutyi` | 120x96 | twin-boom pusher with a high tail | yes |

Silhouette fills 4.9 - 27.2%; the three airframes are deliberately a delta vs a straight thin wing
vs a twin boom, because three grey aircraft is the hardest group in the set to keep apart at size.

### 15.1 `UkrSUGPS01` was not a duplicate - it was the WRONG SUBJECT

I flagged this in the first submission and it is worth stating as fixed rather than as cosmetic:
`SUGPS01` is a **ground satellite relay station** and it was sharing a picture with an aircraft. That
is not two icons looking alike, it is one icon showing the player the wrong object. It now depicts a
mast-and-cabinet relay station, and it shares a silhouette with nothing in the set.

### 15.2 Evidence

- `mod\work\round6\MON11-BATCH3-CAMEOS-x3.png` - the seven cameo cells, 3x nearest, from the shipped sheet
- `mod\work\round6\MON12-BATCH3-DRONES-x2.png` - the three drone portraits, 2x nearest
- Independent verification (`AD7-verify-batch3.ps1`): **10 cells, 10 distinct hashes**; the artillery
  trio and the drone trio both confirmed broken.

### 15.3 A defect in my own installer, found by its own check

The first batch-3 run **failed** with `bytes changed outside the target rects`. The write was correct
the whole time - the *check* was wrong:

> The byte-delta baseline was the `*.BEFORE.tga` backup file, which is created **once** and reused
> across batches. So the allowance was cumulative: a correct second batch was being diffed against
> the state *before batch 2*, and the 136,066 bytes batch 2 legitimately wrote counted as illegal.

Fixed: the diff is now against the bytes **this run** read. The check is unchanged and still strict -
it fired on a real inconsistency, which is more than most of the gates in §9 can say.

This is worth recording for a different reason: **the failure was a false positive, and I nearly
overrode it.** A red I do not understand is a red. Finding that it was the tool rather than the tree
took one diff, and the alternative - `-SkipCheck` - is how a real out-of-bounds write would get
shipped later.

---

## 16. REMAINING AFTER BATCH 3

`Check-DuplicateCameos`: **8 groups / 16 cells.**

| pair | note |
|---|---|
| `UkrPortrait_Barracks` = `UkrCap_kazarma_P` | portrait vs capture card for the same building |
| `UkrPortrait_Himars` = `UkrPortrait_HimarsMobile` | static vs mobile launcher - genuinely different units |
| `UkrPortrait_ControlledMine` = `UkrPortrait_RebuildSite` | two different structures |
| `UkrPortrait_AidDepot` = `UkrCap_aid_P` | portrait vs capture card |
| `UkrPortrait_Volunteer` = `UkrPortrait_Mobilisation` | two different infantry powers |
| `UkrSUHeadquarters` = `UkrSUPalace` | two different buildings |
| `UkrSNMig` = `UkrSSMigArmor` | N-MiG support vs MiG armour science |
| `ukr_sci_repair` = `ukr_act_repair` | science icon vs action icon - these two pairing is arguably defensible, but they are different button slots |

Plus the **four infantry cameos** (`UkrSUHijacker`, `SURebel`, `SUSaboteur`, `SUWorker`). **I checked
these rather than repeating my own earlier note, and my earlier note was wrong.** The original
submission listed them as "one rifleman x4"; they are four distinct images:

```
SUHijacker   colours= 1306  hash=CB569AC561D8
SURebel      colours=  892  hash=C7C9628BCD22
SUSaboteur   colours= 1087  hash=568E68D6AEB9
SUWorker     colours=  671  hash=32BAD3E5736D
distinct hashes: 4 of 4
```

They read apart at 60x48 too (`MON13-INF-CAMEOS-x3.png`): a crouching hooded hijacker over a
charger, a standing rifleman with a helmet, a hooded crouching saboteur with a charge in his hands, and
a standing worker with a shovel. **They are not part of the remaining work.** I had been carrying a
stale claim from my own first report into the plan, which is exactly the failure this project keeps
paying for - a written claim is not a measurement.

That leaves **16 duplicate cells + 3 blanks = 19 images**. Batch 4 takes the 3 blanks and the 8 pairs.
---

## 17. BATCHES 4a + 4b - THE BOARD IS CLEAR

**`Check-DuplicateCameos`: PASS.** 199 cells, **198 distinct images, 0 duplicate groups.**
At the start of this round it was **17 groups / 54 cells**. Every cameo in the faction now shows a
different image from every other cameo.

| batch | cells | what |
|---|---|---|
| 4a | 13 | the 3 individually-blank cells + 5 of the 8 duplicate pairs |
| 4b | 3 | `UkrSSMigArmor`, `ukr_sci_repair`, `ukr_act_repair` |

### 17.1 The three blank cells

These were the ones the duplicate gate **could not see** because they were empty rather than shared:

| cell | was | now |
|---|---|---|
| `UkrPortrait_ArmourPlant` | 78 colours (backdrop) | **3,102 colours** - a corrugated overhaul shed with a tank inside and spare wheels outside |
| `UkrPortrait_VolunteerCentre` | 64 colours (backdrop) | **3,003 colours** - a plastered collection point, queue barrier, stacked donated crates |
| `UkrSSScudStorm` | 84 colours (backdrop) | **1,209 colours** - three upright missiles on a reinforced platform, deliberately not the single-missile launcher |

### 17.2 The pairs, each pulled apart by subject not by grade

| pair | how they were separated |
|---|---|
| `Himars` / `HimarsMobile` | **static vs mobile**: pod raised on deployed outriggers with spare pods beside it, vs pod stowed flat in side profile, wheels rolling. The clearest of the eight. |
| `ControlledMine` / `RebuildSite` | concrete bunker + firing box + detonating cable, vs a roofless workshop with a cement mixer and rebar. Was the riskiest pair - both were "a damaged structure" - so the mine got the hard bunker and the site got the *yard*. |
| `SUHeadquarters` / `SUPalace` | two-storey sandbagged command block with a radio mast, vs a weathered neoclassical palace. Different buildings, different classes. |
| `Volunteer` / `Mobilisation` | one civilian volunteer with a clipboard, vs three soldiers in column from behind. A single figure vs a group - the strongest silhouette split of the batch. |
| `Barracks` / `kazarma_P` | the barracks portrait already existed as base art; this is the faction's own two-storey block with a **timber cupola** (DESIGN-LAW L2/L3: no gold onion dome). |
| `AidDepot` / `aid_P` | warehouse with a wall of stacked pallets and a forklift. |
| `SNMig` / `SSMigArmor` | see 17.3 - this one produced the only catch worth reporting. |
| `sci_repair` / `act_repair` | **passive vs active**: a tidy symmetrical spanner over armour coupons with an oil can (a maintenance *standard*), vs a gloved hand driving an impact driver into a bolt with fasteners scattered round it (an *action*). |

### 17.3 The one thing I got wrong and caught

The first `UkrSUPalace` render came back with the flag **vertically** divided, blue on the left and
yellow on the right. The Ukrainian flag is a **horizontal** bicolour: blue over yellow. That is a
factual symbol error under DESIGN-LAW L4 ("don't invent symbols") and it was caught by looking at the
image, not by any metric. Regenerated with the band direction stated explicitly in the prompt and
verified by eye. The first palace also had a carved imperial-style relief in the pediment; the redo
removed it (L2/L3: nothing that could read as a Russian imperial facade).

Both are recorded because neither was visible in any number I collect. **Some defects only exist at
the looking stage**, which is why the montages are part of the deliverable and not decoration.

### 17.4 Evidence

```
mod\work\round6\MON14-BATCH4-PORTRAITS.png    10 portraits, 1:1 at true 120x96
mod\work\round6\MON15-BATCH4-CAMEOS-x3.png    3 cameo cells, 3x nearest
mod\work\round6\MON16-BATCH4B-x3.png          MigArmor / sci_repair / act_repair, 3x
```

---

## 18. FINAL GATE STATE

| gate | before this round | now |
|---|---|---|
| `Check-DuplicateCameos` | **17 groups / 54 cells - FAIL** | **PASS** - 199 cells, 198 distinct, 0 groups |
| `Check-PlaceholderArt` | PASS (0 placeholders) | PASS - *and see §9, this gate cannot see emptiness* |
| `ValidateFaction` | PASS | **PASS** - 70 objects, 1,343 refs, 0 clashes, 0 missing |
| `CheckTgaRowOrder` | PASS | **PASS** |
| `TextureWidth` vs file size | **3 mismatched files** | **PASS - 0 of 203** |
| portrait alpha | - | 0 alpha-zero pixels on all portrait files |

**Sheets written this round** (all verified rect-local: bytes changed never exceeded the union of the
target rects):

| sheet | cells changed |
|---|---|
| `ukr_ui_sci60.tga` | 11 |
| `ukr_ui_cameos.tga` | 11 |
| `ukr_ui_portraits.tga` | 17 |
| `ZelenskyPortrait*.tga` (3 standalone files) | 3 |

### 18.1 What is still NOT done - read before believing anything is shipped

1. **NOT DEPLOYED.** `UkraineMod.big` is not rebuilt. Release owns pack and deploy. Nothing reaches a
   player until that runs.
2. **NOT IN-GAME VERIFIED.** Every image in this document is a **native-size montage built from the
   shipped TGAs**, which is a weaker claim than a captured frame. `qa-lead` owns `Generals.exe` and I
   did not touch it. The single highest-value screenshot to take is **the faction-select screen**,
   because the 48x48 picker cell changed texture, atlas size *and* source.
3. **No INI was edited by me.** The cells already had correct `Texture`/`TextureWidth`/`Coords`; I
   only put art into the rects. `ZelenskyPortrait_48.tga` is a **new filename** replacing
   `ZelenskyPortrait.tga` in the `UkrZelenskyPortrait` block - **that one line is an integrator edit**,
   and it needs to land or the picker shows the old 48. The `HromPortrait_48`/`MelnykPortrait_48`
   blocks are already correct.
4. **The `UkrCap_*` side of the pairs is unchanged.** `UkrCap_aid_P` and `UkrCap_kazarma_P` were
   duplicate partners of the portraits; the portraits moved, so the *pairing* is broken, but the
   capture-card cells still show their original art. That is correct - they are a different view of the
   same building and deliberately not redrawn.

### 18.2 The INI is already correct - no edit needed

I initially wrote here that the integrator had to repoint `UkrZelenskyPortrait` at the new filename.
**I checked the file instead of trusting my own note, and that was wrong:**

```
UkrZelenskyPortrait      line  419  Texture = ZelenskyPortrait_48.tga
UkrHromPortrait          line  439  Texture = HromPortrait_48.tga
UkrMelnykPortrait        line  447  Texture = MelnykPortrait_48.tga
UkrZelenskyPortrait192   line  455  Texture = ZelenskyPortrait_192.tga
UkrHromPortrait192       line  463  Texture = HromPortrait_192.tga
UkrMelnykPortrait192     line  471  Texture = MelnykPortrait_192.tga
```

The blocks already name the `_48` / `_192` files. `MakePortrait.ps1` writes those exact filenames, so
the wiring and the art agree and **the integrator has nothing to apply for this work.** My earlier
sentence in §7 - "I changed `Texture` on the 11 portrait cells" - was true of the *round-6 submission*
and I carried it forward without re-reading it. That is the second stale claim of mine I have had to
withdraw in this document (§16 records the first, the four infantry cameos). Both were caught by
checking, and both had already been written down as fact.

**Reported to integrator as a no-op, with the command that verifies it:**

```powershell
powershell -NoProfile -File mod\work\round6\AD7-remaining.ps1
# -> mismatched cells: 0 of 203 / RESULT: PASS
```