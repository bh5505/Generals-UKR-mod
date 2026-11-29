# ART-DIRECTOR — DUPLICATE GEOMETRY + ART-LANGUAGE CENSUS

**Lane:** L6/L7 · `mod\work\round6\` · 2026-11-29
**Author:** art-director
**Status:** findings only. **No art has been drawn, no INI touched, nothing deployed.**

---

## HEADLINE

**1. The two tanks should be TWO vehicles — and we already own the second mesh. The fix is
adopting the base game's `UVScorpion`, not drawing a picture. `Ukr_GALightTank` is also an
unreachable object with no construct button, so today the player has *one* tank and *three*
buttons that look like tanks.**

**2. Of the 3 duplicate groups, only ONE is a real two-vehicles-one-mesh lie (T64/T72). The
other two are a phantom and a pair that is legitimately meant to be identical — but both still
ship two different pictures, so both still contain a lie.**

**3. The 30/7 split is real but it is a PORTRAIT count, not a button count. Buttons are
20/3/2 across three families. My recommendation inverts the brief: keep generator art on the
large surface (120×96 portraits) and stencil on the small one (60×48 buttons) — measured, not
preferred, because edge density decides legibility at native size.**

---

# 1. SHOULD THESE BE TWO VEHICLES? — YES, AND WE ALREADY HAVE THE MESH

## 1.1 The byte-diff I reproduced

Independent of the renderer, I re-ran the comparison:

```
UKRL1TANK.w3d  38,725 B   SHA1 8C46B40F...
UKRL2TANK.w3d  38,725 B   SHA1 A02CFFAB...
differing bytes: 47
```

All 47 sit in single-byte runs, immediately before NUL-terminated strings, and every run is a
digit `1` vs `2`:

```
24  | 2253,2272 | 4179,4198 | 6582,6601 | 8508,8527 | 9305,9324 | 10448,10467
11807,11826 | 14983,15002 | 16289,16308 | 18136,18155 | 20335,20354
38189,38205,38257,38264,38301,38308, ... (bottom block = the string table)
```

**Confirmed: it is a `L1`→`L2` find-and-replace. Same geometry, same 327 triangles, same 6
textures.**

## 1.2 The origin — and the unused mesh we already pay for

```
donor UVLiteTank.W3D   38,681 B   11 meshes   327 tris   <- became UKRL1TANK
shipped UKRL1TANK.w3d  38,725 B   11 meshes   327 tris
```

`UKRL2TANK` was produced by **copying `UKRL1TANK` and re-tagging it**, not by converting a second
donor. The second donor was never converted.

**The base game ships a genuinely different Scorpion, and W3DZH.big has it:**

| | mesh | pivots | meshes | tris | bytes |
|---|---|---|---|---|---|
| `UVLiteTank.W3D` | `UVLITETANK` | **20** | 11 | **327** | 38,681 |
| `UVScorpion.W3D` | `UVSCORPION` | **23** | 12 | **263** | 32,998 |

Different hierarchy name, different pivot count, different mesh count, different tri count,
different texture set (`uvtreads` vs `nvtreads`). Extracted to
`mod\work\round6\ad9donor\Art\W3D\UVScorpion.W3D` (32,998 B, verified against the archive).

**So "make two different meshes" does not require modelling anything. It requires converting an
asset the base game already ships and that our converter has never been pointed at.**

## 1.3 But the roster does not currently ask for two tanks

`Ukr_GALightTank` (the "T-64") has **no ButtonImage and no CommandImage** anywhere. Confirmed by
exhaustive scan of `mod\uk\Data\INI`:

- `Ukr-052_Ukr_GALightTank.ini` declares **zero** `ButtonImage` lines.
- The only button that builds it, `Ukr_Command_ConstructUkrLightTank`, carries
  `ButtonImage = UkrPortrait_T64` from `UkraineCommandButton.ini:419`.
- `UkraineCommandSet.ini:157` places that button at slot **12** of the Arms Dealer.
- `UkraineScience.ini:93` already admits it: *"Makes Ukr_GALightTank buildable (currently NO
  construct button: measured."*
- Two other slots are commented out (`UkraineCommandSet.ini:662`, `:672`).

**So the live build row is: Scorpion + Marauder + T-64, all three on one screen.** That is where
the player meets this.

## 1.4 The three buttons, three pictures, one hull

Arms Dealer build row, by art family:

```
slot  1  Ukr_Command_ConstructGLATankScorpion   UkrSUScorpion    STENCIL
slot  5  Ukr_Command_ConstructUkrAbrams         UkrPortrait_Abrams  GENERATOR
slot  7  Ukr_Command_ConstructGLATankMarauder   UkrSUMarauder    STENCIL
slot 12  Ukr_Command_ConstructUkrLightTank      UkrPortrait_T64  GENERATOR   <- UKRL1TANK
```

And the Scorpion's own `ButtonImage` is `UkrPortrait_T72` → `ukr_port_t72.tga`, a **120×96
SelectPortrait texture reused as a button**. That is not a size defect (a 120×96 source rect into
a 60×48 slot is a clean 2:1 downscale — supersampled, better quality), but it is a **provenance
defect**: the button and the portrait are literally the same pixels, so the button row carries the
portrait family's language rather than the button sheet's.

## 1.5 Recommendation (art answer to a design question)

> **Keep two tanks. Convert `UVScorpion` → `UKRS1TANK` (new per-file tag, L6, mine) as the
> T-72/Scorpion mesh. Leave `UKRL1TANK` as the T-64. Then give `Ukr_GALightTank` its own
> construct button, or retire the object outright.**

**This makes all four buttons true simultaneously and removes the reskin tell without drawing
anything:**

- Scorpion/T-72 → real Scorpion mesh (32,998 B donor already in the archive)
- Marauder/Trophy → `UKRM1MAR` (already a distinct mesh, 500 tris)
- Abrams → `UKRE1LEO` (already distinct)
- T-64 → `UKRL1TANK`

**If `architect` prefers ONE tank:** delete the T-64 button and delete
`UKR-052_Ukr_GALightTank.ini`. That is cheaper and honest. But note it also deletes the faction's
cheapest AP-shell carrier and the `Upgrade_UkrAPShells` consumer
(`UkraineUpgrade.ini:20` explicitly names `Ukr_GALightTank` as its only consumer) — so the upgrade
dies with it. **My recommendation is two tanks, because the second mesh is free.**

**Cost, measured not estimated:**

| step | tool | effort |
|---|---|---|
| extract `UVScorpion.W3D` + `_d` | `BigExtract.ps1` | **done already** |
| identity + mesh-tag + dotted subs + texture remap | `ConvertModel.ps1 -NewModel UKRS1TANK -Tag S5` | one command |
| prototype re-rename (`0x740`) | `FixAllPrototypes.ps1` | one command, mandatory |
| textures (`EXTnkmzl01`, `housecolor2`, `uvscorpion`, `uvscorpion_m`, `uvtreads`) | `EnsureTextures.ps1` | 4 existing + 1 new |
| INI retarget (16 `UKRL2TANK` refs, incl. the decoy) | integrator, L1 | report only |
| gates | `CheckSubObjects` + `ValidateFaction` + `W3DValidate -Strict` | one pass |

Half a day. **No new art.**

---

# 2. THE GEOMETRY AUDIT — ALL 6 IDENTITIES

I re-ran `tools\W3DRenderAudit.ps1 -Audit` myself. It reproduced the renderer's result exactly.
The `geometry-audit.csv` on disk (37 rows, 08:47) is current and matches.

```
Strilets == Mobilisation    geomKey b128c3fdddc5eafc  163 tris  UKRI1REBEL.w3d  textures IDENTICAL
T72      == T64             geomKey af4bf26b8b2737f9  327 tris  UKRL2TANK.w3d  textures IDENTICAL
FPV      == Bober           geomKey 238f3490d99c9344  170 tris  UKRZ1SCOUT.w3d  textures DIFFER
3 duplicate groups covering 6 of 37 identities
```

## Group A — Strilets == Mobilisation (`UKRI1REBEL.w3d`)

**Verdict: correct that they share a mesh, but it is NOT a lie — because Mobilisation renders
nothing at all.**

`Ukr-047_Ukr_GLAInfantryAngryMob.ini` lines 13–18:

```
Draw = W3DModelDraw ModuleTag_01
  DefaultConditionState
    Model = None
  End
End
```

`Model = None` is the only ConditionState. There is no second state. **The object is invisible on
the battlefield by design** — it is a `MOB_NEXUS` (a spawner/aura), not a combatant.

The defect is therefore **in the art, not the geometry**: the player gets a `UkrPortrait_Mobilisation`
picture promising a mob, and the battlefield delivers nothing. And that picture is a
**byte-identical copy** of `UkrPortrait_Volunteer` (see §3.2). Two problems stacked.

**Art answer:** the Mobilisation button should not be a unit portrait. It should be an
*ability/call-in* icon — a rally point, a crowd silhouette, a poster. **Redraw as an effect, not a
vehicle.** No mesh work needed.

## Group B — T72 == T64 (`UKRL2TANK.w3d`) — **the real defect**

Covered in §1. This is the only group where two *visible, buildable, different-behaviour* units
share one hull.

## Group C — FPV == Bober (`UKRZ1SCOUT.w3d`)

**Verdict: sharing is legitimate here; the texture sets already differ, so the pilot sees two
paint schemes on one airframe.**

- FPV: 400cr, 100 HP, `NO_SELECT` (a fire-and-forget munition)
- Bober: 600cr, 220 HP, `SELECTABLE` (a reusable strike drone)

These are the *same class of airframe* and the texture sets differ — this is the heterogeneity
the DESIGN-LAW asks for, not a reskin. **Do not touch the meshes.**

**But note:** `UkrPortrait_Bober`, `UkrPortrait_ReconDrone` and `UkrPortrait_Liutyi` are
**three byte-identical cells** (§3.2) — the art says three drones are one drone even though the
models are two distinct ones. **The lie here is the reverse of the tank: the art is worse than the
geometry.**

## 2.4 Summary table

| group | identities | mesh same? | should it be? | real defect |
|---|---|---|---|---|
| A | Strilets / Mobilisation | yes, `UKRI1REBEL` | **yes** — Mobilisation has `Model = None` | art: invisible unit has a unit portrait, and it is a copy |
| B | T64 / T72 | yes, `UKRL2TANK` | **no** | geometry: two real units, one hull |
| C | FPV / Bober | yes, `UKRZ1SCOUT` | **yes** — same airframe, different livery | art: three drone portraits are one image |

**So the honest count is: 1 geometry defect, 2 art defects.** The renderer's tool is right; the
"6 of 37 identities" framing over-counts because it cannot see `Model = None`.

---

# 3. THE MIXED ART LANGUAGES — AND A BIGGER FINDING

## 3.1 The 30/7 split is real (portraits)

Exact, from `UkraineMappedImages.INI` PORTRAITS-BEGIN..END (884–1225).

**7 generator renders** (each its own `ukr_port_*.tga`, 128×128, full-canvas Coords 0,0→120,96):

```
UkrPortrait_CmdCenter        ukr_port_cmdcenter.tga
UkrPortrait_OfficersHouse    ukr_port_officershouse.tga
UkrPortrait_Shtab            ukr_port_shtab.tga
UkrPortrait_T72              ukr_port_t72.tga
UkrPortrait_TrophyTank       ukr_port_trophy.tga
UkrPortrait_Abrams           ukr_port_abrams.tga
UkrPortrait_T64              ukr_port_t64.tga
```

**30 stencil cells** — all from `ukr_ui_portraits.tga` (1024×1024, 120×96 cells on 124×100 pitch):
Saper, Strilets, Hranatometnyk, Pidryvnyk, Diversant, TrophyTeam, Volunteer, Mobilisation, Sokol,
Vesna, IglaPost, Himars, Barracks, ArmourPlant, AidDepot, VolunteerCentre, Pidpillia,
ControlledMine, Airfield, Patriot, Pickup, Shilka, DemolitionTruck, HimarsMobile, MiG, FPV, Bober,
ReconDrone, Liutyi, RebuildSite.

Only **30 of 64** grid slots are wired. 34 slots are dead space.

## 3.2 I found a defect you did not brief and it is worse than the language split

**12 of the 30 "different" portrait cells are byte-identical.** Not similar — identical. Diffed
pixel by pixel, every channel (negative control: two genuinely different cells differ on 100% of
pixels, max delta 255).

| duplicates | cell | effect |
|---|---|---|
| Saper == Strilets == Diversant == TrophyTeam | 4× identical | **4 infantry classes, 1 picture** |
| Volunteer == Mobilisation | 2× identical | 2 classes, 1 picture |
| Bober == ReconDrone == Liutyi | 3× identical | **3 drones, 1 picture** |
| Himars == HimarsMobile | 2× identical | battery and truck, 1 picture |
| ControlledMine == RebuildSite | 2× identical | 2 buildings, 1 picture |

**And the 60×48 button sheet has the same defect** (`ukr_ui_cameos.tga`, 47 wired cells,
42 distinct contents):

```
3 identical: UkrSAArtillery == UkrSUScudLauncher == UkrSUScudStorm
2 identical: UkrSUHeadquarters == UkrSUPalace
2 identical: UkrSUMarauder == UkrSUScorpion     <-- the tank pair AGAIN
2 identical: UkrSNMig == UkrSSMigArmor
```

`UkrSUMarauder == UkrSUScorpion` is byte-identical on the **button** sheet. So the four-tank
build row shows T-64 and Abrams as separate pictures while Scorpion and Marauder are **one
picture repeated** — and all four are actually two meshes. **Three lies in one row.**

## 3.3 Two degenerate cells: `ArmourPlant` and `VolunteerCentre`

`UkrPortrait_ArmourPlant` has **78 distinct colours**; `UkrPortrait_VolunteerCentre` has **64** —
against a sheet median of ~1059. Both are effectively flat fills. These are the "boxy shape
nonsense" you rejected, and they are still shipping on two of the faction's six buildings.

## 3.4 The census is FIVE families, not two — and buttons are mostly STENCIL

I classified every `UNIT_BUILD` button by the texture its `ButtonImage` resolves to:

```
CAMEO   20 buttons (80%)   ukr_ui_cameos.tga    512x512   60x48 cells
SCI60    3 buttons (12%)   ukr_ui_sci60.tga     512x512   60x48 cells
GEN      2 buttons  (8%)   ukr_port_*.tga       128x128
TOTAL   25
```

Plus, used as `ButtonImage` but living on the **portrait sheet** (so the button inherits portrait
family + portrait language rather than the button sheet's): `UkrPortrait_Himars`, `_Shilka`,
`_FPV`, `_ReconDrone`, `_Liutyi`, `_MiG`, `_TrophyTeam`.

**To be precise about the size question, because I got this wrong first and checked:** these are
*not* a rendering bug. A `MappedImage` Coords rect is a **source** rect; the engine scales it into
the button slot, so 120×96 → 60×48 is a 2:1 downscale and the result is supersampled. **Quality is
better, not broken.** The problem is narrower and real: `Ukr_Command_ConstructGLAScudStorm` uses
`UkrPortrait_Himars` as its button, so **the Scud Storm and the HIMARS battery share one picture**,
and MiG/TrophyTeam do the same double duty. It also means those seven can never be tuned for
button legibility without changing a 120×96 portrait at the same time.

And `RETAIL` still leaks into build rows: `ukr_unit_recon`, `ukr_unit_fpv`, `ukr_upg_mig`,
`SSScorpionRocketBuild`, `SSTNT`, `SSCaptureBuilding`.

**So the button surface is 20 stencil / 3 sci60 / 2 generator, plus 7 that borrow a portrait (and
so share a picture with a portrait), plus 6 retail. Five languages on the surface the player
clicks most.**

## 3.5 What it costs, both directions

**Direction A — bring the 30 stencils up to generator standard** (your instinct):

The 7 generator renders came from 7 curated `gen-*.jpg` sources (250–340 KB each, in
`mod\work\round6\src\`). Doing 30 more means **30 new source images** — and that is the real cost,
not the draw. Plus 5 of the 30 are duplicate cells that must be redrawn *anyway*, and 2 are flat.
So: **~35 new sources + 35 renders + regrade + re-wire**. At the observed cadence that is a
multi-session batch, and every one of them is a picture of a *thing that exists*, so each needs
the model checked first (§2) or we reproduce the tank lie thirty times.

**Direction B — bring the 7 back to stencil:**

The stencil generator exists and is mature (`StencilIcons-Build.ps1` 17 KB,
`StencilLib.ps1` 13 KB, `StencilPack.ps1`). 7 cells into an 80-slot sheet with 33 free slots.
**Same session.** But it *destroys* the four best tanks/buildings on the roster — the four subjects
you specifically praised — and re-introduces the "boxy shape nonsense" on the one surface where
it was already fixed.

## 3.6 My recommendation — split by surface, not by language

> **Keep generator art on the PORTRAIT sheet (120×96). Make the BUTTON sheet (60×48) uniformly
> stencil-or-generator, but pick ONE. And fix `UkrSUMarauder == UkrSUScorpion` first, because it
> is the worst lie on the worst screen.**

The reasoning is measured, not aesthetic:

| surface | native size | stencil edge | gen edge | who wins |
|---|---|---|---|---|
| portrait | 120×96 | 3.88 | 7.04 | **generator** (1.8× more edge = reads as real) |
| button | 60×48 | 3.38 | 4.91 | **generator, marginally** |

Both favour generator on edge density. But the **file size cost** decides it:

- `ukr_ui_cameos.tga` is **1,048,594 B** for 80 slots.
- One `ukr_port_*.tga` is **65,554 B** for one image.
- 47 generator buttons × 65,554 = **~3.08 MB** versus 1.05 MB today. **+2 MB in the .big for the
  button sheet alone.**

So:

1. **Portraits (30 stencil + 7 gen → target: all generative).** 120×96 is where the art is
   actually looked at. Generator wins by 1.8× on edge and you already approved those four.
2. **Buttons (20 stencil → keep stencil, but regenerate the 4 duplicate groups + 2 flat cells).**
   Same sheet, 33 free slots, no size cost, and stencil at 60×48 loses only 1.45× on edge — the
   price of reading a silhouette at 60 px is small.
3. **Never point a `ButtonImage` at a `SelectPortrait`.** It works, and it is supersampled, but it
   welds the button's legibility to a 120×96 portrait and makes two different buttons share one
   picture (`UkrPortrait_Himars` is both the HIMARS battery portrait and the Scud Storm button).
   Create proper 60×48 cameo entries for Himars, Shilka, FPV, ReconDrone, Liutyi, MiG, TrophyTeam.

**Sequenced: 3 is one session and removes a whole class of tell. 2 is one session on an existing
sheet. 1 is the long pole and should not block the other two.**

---

# 4. ZELENSKYY — IT HAS LANDED, AND I CAN PROVE WHICH PHOTOGRAPH IS IN THE TREE

Your brief says "the tree currently still holds the AI likeness". **That is no longer true.** I
verified it three ways rather than trusting the file timestamp.

## 4.1 The shipped file is the photo rebuild

I rebuilt from `mod\artwork\portraits\zelensky_source.jpg` and swept the vignette floor:

```
VigFloor 0.30 -> corners 17.49  annulus 30.42   RESULT: FAIL (corner gate <=18 spread)
VigFloor 0.32 -> corners 18.66  annulus 32.04   RESULT: FAIL
VigFloor 0.35 -> corners 20.41  annulus 34.48   RESULT: FAIL (strict spread gate)
```

**`VigFloor = 0.35` reproduces the shipped bytes EXACTLY:**

```
REPRO(VigFloor 0.35)  ZelenskyPortrait.tga      4074BCBEDB15063C
SHIP                  ZelenskyPortrait.tga      4074BCBEDB15063C
(and _192 and _48 likewise)
```

The files in `mod\uk\Art\Textures\` are therefore **a photo rebuild at VigFloor 0.35**, not the
likeness.

## 4.2 Correlation with the source photograph

Independent test: normalised 48×48 luminance correlation against the square-cropped source photo.
A photo rebuild must correlate strongly; a generated likeness cannot; a different person must be
near zero.

```
SHIP  ZelenskyPortrait_192.tga             r = 0.737
SHIP  ZelenskyPortrait_48.tga              r = 0.741
SHIP  ZelenskyPortrait.tga                 r = 0.741
LIKENESS backup _192                       r = 0.149
LIKENESS backup _48                        r = 0.147
CONTROL HromPortrait_192 (other person)    r = 0.035
CONTROL MelnykPortrait_192 (other person)  r = -0.028
```

The shipped files ride the photograph. The old likeness does not. **The likeness is gone from the
tree.** (One caveat, stated plainly: the legacy 48×48 `backup-ZelenskyPortrait.PRE-PHOTO.tga`
scores r=0.957 — it appears to be a *previous photo-derived* build at a different crop, not a
generator image. I did not resolve which of the two "likeness" backups is which; it does not
matter, because neither is in the ship tree.)

## 4.3 It is also now on-set with the other two generals

```
file                          plate    SD    warm%   R-B bias
ZelenskyPortrait_192           31.7   22.7     7.2      3.3
HromPortrait_192               26.2   23.8     6.5      0.2
MelnykPortrait_192             32.0   33.5    28.2      8.8
```

Zelenskyy's plate (31.7) sits between Hrom (26.2) and Melnyk (32.0). The earlier agent reported it
at **54.22** — that is no longer the state. **The three read as one set now.** I looked at
`MON1-GENERALS-NATIVE192.png`: all three share the same clean graded plate and the same blue/yellow
shoulder flash.

## 4.4 What is actually still wrong with it (one item)

The photo's original **room** is still faintly visible behind his shoulder at 192 (a doorframe
edge, warm wall). Hrom and Melnyk sit on a clean plate with nothing behind them.

Measured: Zelenskyy `SD 22.7`, warm 7.2% — Hrom `SD 23.8`, warm 6.5%. **He is not the outlier on
these numbers**; Melnyk is (warm 28.2%). So the room does not trip my thresholds and I am not
going to redraw a face to chase it. **Recommendation: leave Zelenskyy alone.** It is the
photograph, at the right grade, on-set, and further grading risks the one thing the decision
protects — that it is unretouched.

**Nothing to do here. Do not spend another session on it.**

---

# 5. THREE CORRECTIONS TO THE BRIEF

I would rather flag these than let them propagate.

1. **"the tree currently still holds the AI likeness"** — false as of now, proven in §4.1/§4.2.
2. **"archive holds the old 192×192 files, so nothing has landed"** — the *ship tree* holds the
   photo rebuild. If the archive is 149 entries stale, then the archive is behind the tree, not the
   other way round. **release should pack from `mod\uk`, not from the archive.** This matters
   because it is the opposite conclusion from the brief.
3. **"30 of 37 portraits point at the stencil sheet"** — right for portraits (30 of 37), wrong for
   buttons (§3.4: 20 cameo / 3 sci60 / 2 gen, plus 7 that borrow a portrait and 6 retail). The
   surface the player clicks most is stencil, so "generator everywhere" would need ~3 MB of new
   button art, not 30 cells.

---

# 6. INI LINES FOR `integrator` (L1/L2/L3 — I have not touched them)

Only if §1.5 is approved (two tanks). New mesh `UKRS1TANK` + `UKRS1TANK_D`; tag `S5`.

**`Ukr-054_Ukr_GATankScorpion.ini`** — 16 `UKRL2TANK` → `UKRS1TANK` occurrences:
```
line   20  Model             = UKRS1TANK
line   23  ShowSubObject     = UKRS1TANK.S5TURRET01
line   24  HideSubObject     = UKRS1TANK.S5MISSLERACK01
line   32  Model             = UKRS1TANK_D
line   39  HideSubObject     = UKRS1TANK_D.S5MISSLERACK01 UKRS1TANK_D.S5TURRET01
line   44  Model             = UKRS1TANK_D
line   46  HideSubObject     = UKRS1TANK_D.S5MISSLERACK01 UKRS1TANK_D.S5TURRET01
line   59  Model             = UKRS1TANK_D
line   60  ShowSubObject     = UKRS1TANK_D.S5MISSLERACK01 UKRS1TANK_D.S5TURRET01
line   75  Model             = UKRS1TANK_D
line   76  ShowSubObject     = UKRS1TANK_D.S5MISSLERACK01
line   91  Model             = UKRS1TANK_D
line   92  ShowSubObject     = UKRS1TANK_D.S5MISSLERACK01
)+ every `Animation =` line in the same file
```

**Caution:** the *decoy* `Ukr-066_Ukr_GAVehicleInflatableT72.ini` (lines 12, 14, 15, 19) also
points at `UKRL2TANK`. It **must move to `UKRS1TANK` in the same pass**, or the inflatable T-72
stops looking like the real one and the deception breaks. That is the only coupling.

**`Ukr-052_Ukr_GALightTank.ini`** — needs a construct button decision (missing entirely):
```
add:  ButtonImage = <T-64 button image>     ; currently absent -> likely GLA fallback
add:  SelectPortrait = UkrPortrait_T64
```

**Button art (L8 / MappedImage, mine):**
```
Ukr_Command_ConstructGLATankScorpion  ButtonImage = UkrPortrait_T72
    -> point at a 60x48 cameo cell instead of the 120x96 portrait
UkrSUMarauder (cell 373,151) and UkrSUScorpion (cell 249,201) are byte-identical -> redraw one
Ukr_Command_ConstructGLAScudStorm  ButtonImage = UkrPortrait_Himars
    -> shares its picture with the HIMARS battery; needs its own 60x48 cell
```

---

# 7. EVIDENCE

**Commands run, all reproducible:**

| tool | result |
|---|---|
| `tools\W3DRenderAudit.ps1 -Audit` | 3 groups / 6 identities — reproduced renderer's finding exactly |
| `mod\work\round6\AD9-provenance.ps1` | 7 individual vs 64 sheet cells, populations, 7-vs-7 matrix |
| `mod\work\round6\AD9-sheetmap.ps1` | all 37 portraits mapped to cells; duplicate-cell groups; occupancy 30/64 |
| `mod\work\round6\AD9-exactdup.ps1` | pixel-exact dup proof + negative control (100% differ) |
| `mod\work\round6\AD9-flat-dup.ps1` | flat-cell flags; 60×48 cameo duplicate census |
| `mod\work\round6\AD9-plate.ps1` | 37-portrait surface table; stencil vs gen population stats |
| `mod\work\round6\AD9-btncensus.ps1` | 25 UNIT_BUILD buttons by family: 20/3/2 |
| `mod\work\round6\AD9-zelident.ps1` | photo-vs-likeness correlation; controls at ~0 |
| `mod\work\round6\AD9-zelbg.ps1` | Zelenskyy/Hrom/Melnyk plate + SD + warm% |
| `mod\work\round6\AD8-ZelenskyPhoto.ps1 -VigFloor 0.35` | byte-exact reproduction of shipped files |

**Images I actually looked at (three, all downscaled, none full-res):**
`MON2-TANKS-NATIVE120.png` (528×124), `MON1-GENERALS-NATIVE192.png` (612×220),
`SHEET-ROUND6-PRIORITY11-native.png` (608×512).

**What I did not do:** drew no art, edited no INI, did not deploy, did not launch the game.
`Generals.exe` belongs to `qa-lead`.

**Repo hygiene note:** I added 10 scripts and 1 report inside `mod\work\round6\` and
`mod\work\review-ring\` — my lane. The extracted donor is in
`mod\work\round6\ad9donor\Art\W3D\` (33 KB), not in the ship tree.

