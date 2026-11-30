# RENDERER — Round 8 audit (read-only)

**Headline:** **463 `UKR*.w3d` on disk; sub-object / prototype hygiene is clean (`CheckSubObjects` PASS; `FixAllPrototypes -DryRun` changes 0 files). The B-07 *cameo raster path is strategically retired* (Round 6) while `ISSUES-CATALOGUE` still marks several user items **IN FLIGHT — B-07** — catalogue drift. The offline stack’s live job is **geometry audit** (`W3DRenderAudit.ps1`, `mod/work/review-ring/r6/geometry-audit.csv`: **3 duplicate-geometry groups / 6 of 37 identities**, T64/T72 still identical). Work-queue art is **generator / illustrated cells**, not more model renders.**

**Report path:** `mod/work/review-ring/round8/RENDERER-ROUND8.md`  
**W3D count (UKR*.w3d):** **463** (`mod/uk/Art/W3D/`, all files match `UKR*.w3d`; ship dir total `*.w3d` = 463)

---

## 1. Shipped geometry inventory

| Asset class | Path | Count |
|---|---|---|
| UKR models | `mod/uk/Art/W3D/UKR*.w3d` | **463** |
| UKR textures (TGA) | `mod/uk/Art/Textures/` (`ukr_*` + allies) | **700** audited |
| B-07 geometry roster (frozen) | `mod/work/review-ring/r6/geometry-audit.csv` | **37** rows (+ header) |

Prefix concentration (top families by filename): `UKRP1P` (56), `UKRH1S` (39), `UKRA1A/2A/3A` (35 each), `UKRF1A` (33), `UKRS1S` / `UKRB1M` (32 each).

---

## 2. Gate tools — sample runs (this VM, repo-relative paths)

### `tools/CheckSubObjects.ps1` — **PASS**

```
models scanned        : 462   (463 files; one file has no HLOD — doodad/prop skip)
bad sub-object names  : 0     (rule 1 — invisible model; dotted sub-objects + foreign 0x740 prefix)
unresolved hide/show  : 0     (rule 2 — DEBUG_CRASH class)
RESULT: PASS
```

**Availability:** present, wired in `tools/Run-GateSuite.ps1`. No `-SelfTest` switch on this script (AGENTS.md cites it as a hard gate).

### `tools/ValidateFaction.ps1` — **FAIL (expected noise on inherited anims)**

```
objects            : 70
model refs checked : 1343
hierarchy clashes  : 0
missing hlod/refs  : 5   (OCFlagGLA ×3, NBWall, EXAMineGroup)
bad animations     : 785
RESULT: FAIL (790 problems)
```

**Interpretation for renderer lane:** **0 hierarchy clashes** and **CheckSubObjects PASS** rule out the invisible-building / prototype-collision classes this audit cares about. The bulk of failures are `ANIM-BAD` on inherited retail hero/drone naming — `CheckModelFiles` (retail-baseline aware) is the gate that grades that class in the suite, not this offline audit.

**Availability:** present, wired in gate suite.

### `tools/W3DRenderAudit.ps1` — **partial self-test on Linux**

| Channel | Result |
|---|---|
| Geometry key + twin detection | **PASS** (4 key rules + UKRL1/L2 twin + distinct control) |
| `-SelfTest` renderer channel | **FAIL** on this VM: `Add-Type` compile of `tools/W3DRenderLib.cs` — `List<>` unresolved under PS Core `Add-Type`; also needs `$env:TEMP` set (null on default Linux pwsh) |

**Availability:** present; **not wired** in `Run-GateSuite.ps1` (diagnostic / geometry instrument, not a `Check*.ps1` gate). Round 6 explicitly repositioned it as the renderer’s surviving deliverable.

---

## 3. Texture alpha & prototype-rename traps — still relevant?

| Trap | Tool(s) on disk | Tree state (sampled) |
|---|---|---|
| **Undotted / wrong-prefix sub-objects** (invisible model / crash) | `CheckSubObjects.ps1`, `W3DValidate.ps1 -Strict`, `W3DReprefixSubs.ps1` | **0 defects** today |
| **0x740 collision-box prototypes keep donor GLA names** | `FixPrototypes.ps1`, `FixAllPrototypes.ps1`, `W3DPatch.ps1`, `W3DRebuild.ps1` | **`FixAllPrototypes -DryRun` → `files changed: 0`** — trap is **documented and guarded**, not currently firing |
| **All-zero-alpha TGA** (geometry present, nothing visible) | `TexAlphaAudit.ps1`, `FixTransparentTex.ps1`, `UiAlpha.ps1`; `W3DRenderLib.cs` notes converter alpha noise (`ta < 8`) | **`TexAlphaAudit` on 700 TGAs → `problem textures: 1`** — `ukr_ui_flagwm.tga` **24 bpp / NOT-32BPP** (orphan flag watermark; 0 INI refs per GAP officer notes) |
| **Global mesh-prototype key collision** | `W3DAppendPart.ps1` header comment; `CheckSubObjects` rule 1b | Clean on current tree |

**Verdict:** Traps remain **operationally relevant** for any new `ConvertModel` / construction donor — tools exist and comments in `FixPrototypes.ps1` / `FixAllPrototypes.ps1` still describe the Black Market `0x740` incident. Present tree passes structural checks without repair.

---

## 4. Offline renderer / cameo pipeline vs B-07 history (`ISSUES-CATALOGUE.md`)

### Catalogue rows still owned as **B-07 / IN FLIGHT**

| # | User report | Catalogue status |
|---|---|---|
| 5–7 | Worker build menus terrible; GLA imagery (Saper portrait) | **IN FLIGHT — B-07**: offline W3D renderer, 36 identities |
| 18 (dup id) | Jarmen Kell equivalent — blonde Ukrainian hero portrait | **IN FLIGHT — B-07** |
| 20 | Icons pale / samey | **PART FIXED** — B-07 renders “distinct but mannequin”; **20 groups need illustrated art** (`FOR REVIEW/GROK-BRIEF-ROUND4-DISTINCT.md`) |

### Round 6 renderer ruling (supersedes cameo *production*, not catalogue text)

`mod/work/review-ring/RENDERER-20261129-ROUND6.md`:

1. **Retire cameo render path** — generator wins on player-facing quality at native 120×96.
2. **Keep renderer as geometry auditor** — measured T-64/T-72 same mesh (mean channel diff 24.06).
3. **`W3DRenderAudit.ps1` built** with `-SelfTest` on geometry rules.

### Pipeline artefacts on disk vs missing work dir

| Item | State |
|---|---|
| `tools/W3DRender.ps1`, `tools/W3DRenderLib.cs` | Shipped in repo |
| `tools/B07-*.ps1` (14 scripts) | Shipped (`B07-RenderAll.ps1`, `Pack-B07Renders.ps1`, etc.) |
| `mod/work/ui/B07-identities.tsv` | **Absent** in this clone (`mod/work/ui/` directory does not exist) — roster paths in tools default here; geometry audit CSV is the frozen substitute |
| `mod/work/ui/render/cells/` | **Absent** — not in repo |
| `mod/work/review-ring/r6/geometry-audit.csv` | **Present** — last roster-wide audit artefact |

**Drift:** Campaign plan Day 2 still says “B-07 completes scene-background re-render”; Round 6 + issue #20 close the cameo render branch. **Catalogue B-07 rows are stale as a delivery vehicle**; remaining work is **distinct illustrated cells + hero portrait**, not another `B07-RenderAll` pass.

---

## 5. Open render / art-pipeline items (renderer touchpoints)

| Priority | Item | Owner / lane | Renderer role |
|---|---|---|---|
| **P0** | T64/T72 **identical geometry** (`GeomKey af4bf26b…` on `UKRL1TANK` + `UKRL2TANK`) | Art-director + integrator (mesh); **convert `UVScorpion` → new tag** per `AD-20261129-DUPLICATE-GEOMETRY-AND-LANGUAGE.md` | Re-run `W3DRenderAudit -Audit` after mesh split; **not** fixable by re-rendering |
| **P0** | FPV == Bober geometry dup (`UKRZ1SCOUT` / scout drone family) | Gameplay / art | Same audit |
| **P1** | Issue #20 — **63 duplicated UI cells** / 20 groups need **illustrated** art | Art-director / generator | Renderer **explicitly not** the path (mannequin renders rejected) |
| **P1** | Issue #5–7 build-menu / GLA portrait | Catalogue says B-07 | Replace with **generator or hand art**, not offline W3D cameos |
| **P1** | A-26 inflatable decoys (fake tank fleets) | Gameplay A-26 | New meshes — future `ValidateFaction` / sub-object pass after L6 delivery |
| **P2** | Wire or schedule `W3DRenderAudit -Audit` in CI | QA / release | 3 dup groups today; tool has geometry `-SelfTest` |
| **P2** | `TexAlphaAudit` not in gate suite | — | 1 non-32bpp orphan; run ad hoc on texture lane changes |
| **P3** | `W3DRenderLib` `Add-Type` on PS Core / Linux | Tooling | Blocks headless render self-test on cloud agents; Windows dev path assumed |

### Gate suite (wired, renderer-adjacent)

- `CheckSubObjects`, `CheckW3DFatal`, `CheckW3DDrawRules` — structural W3D INI pairing  
- `Check-DuplicateCameos` — pixel-level duplicate cells (addresses user “samey” complaint numerically)  
- `Check-PlaceholderArt` — blank cameo detection  

`W3DRenderAudit` and `TexAlphaAudit` remain **out of suite** (instruments, not `Check*.ps1` gates).

---

## 6. Layer exclusions (evidence)

| Layer | Ruled out? | Evidence |
|---|---|---|
| Sub-object / hide-show crash class | **Yes, on shipped W3D** | `CheckSubObjects` PASS |
| Active 0x740 prototype bleed on ship tree | **Yes** | `FixAllPrototypes -DryRun` → 0 files |
| Catalogue “B-07 will fix menus via renders” | **Superseded as strategy** | Round 6 renderer report + issue #20 mannequin rejection |
| Generator accuracy for distinct vehicles | **No — T64/T72 lie persists** | `geometry-audit.csv` identical `GeomKey` |

---

## 7. Return line (dispatch)

**Path:** `mod/work/review-ring/round8/RENDERER-ROUND8.md`  
**Headline:** 463 UKR W3D files; prototype/sub-object gates green; B-07 cameo renders retired but catalogue not updated; geometry dupes (especially T64/T72) remain the highest-signal open pipeline item.  
**W3D count:** **463**