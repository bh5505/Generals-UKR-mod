# A12f-Report.ps1 - append the STENCIL PASS section to RENDERED-CAMEOS.md
$p = 'mod\work\ui\RENDERED-CAMEOS.md'
$t = [IO.File]::ReadAllText($p)
if ($t.Contains('# STENCIL PASS')) { Write-Host 'section already present - not duplicating'; exit 0 }

$section = @'


---

# STENCIL PASS — the icons rebuilt in the project's own SVG language (2026-11-28)

**Lead: 122 distinct stencil cells re-rendered into all four shipped sheets — 37 portrait
identities at 120×96, 46 build-button cameos at 60×48 (plus the one 69×48 cell), 30 science
icons, 4 upgrade icons.** Every drawn glyph from the render era is gone from the portrait and
cameo sheets; the science and upgrade sheets are now stencil too.

## Why this pass exists (the user's verdict, restated)

> "the icons you created in the proposal document were infinitely better than whatever you've
> been putting in the game so far."

That is correct, and my own numbers from the render pass said why: at 60×48 a photoreal render
averages to mush. The reference SVGs work because they are **flat 2-3 tone silhouettes with one
accent colour, a thick uniform ink outline, corner crosshairs and a near-black olive plate** —
legible at icon scale. This pass adopts that language wholesale.

## The language, extracted from `proposal\art\*.svg` (measured, not guessed)

| element | value | source |
|---|---|---|
| background plate | `#14160f` | all four unit SVGs |
| inner frame | `#4a5240`, stroke 2 in a 96-box → 1.9 in our 120-box | `unit-fpv.svg:3` |
| corner crosshairs | `#8fa476`, 8-arm cross in a 96-box → 10-arm in ours | `unit-fpv.svg:4` |
| body tones | `#6b7a5a` light, `#5d6b4e`/`#59614d` mid, `#4a5240` shade, `#3d4338`/`#39422f` dark | `unit-patriot.svg`, `unit-militia.svg` |
| ink outline | `#20241c`, stroke 1.5 in a 96-box → 1.9 in ours | every reference |
| single accent | `#FFD500` yellow, `#c0392b` red, `#9fb4d8` steel, `#c9a227` gold | `unit-fpv.svg:20-22`, `unit-liutyi.svg:22` |
| captions | **dropped** — in-game icons carry no labels | brief |

Design box is **120×96** (the portrait size, exactly 2× the cameo size), so one drawing serves
both at native resolution: drawn 4× supersampled, reduced to 120×96 and 60×48 by area average.
No upscales.

## Numeric verification — new vs reference vs the render pass

Measured with one probe (`tools\StencilProbe.ps1`) on the packed 60×48 cells.

| set | mean edge (Sobel) | mean boundary contrast | palette compliance | legibility (12×12) |
|---|---|---|---|---|
| **the four reference SVGs** (rasterised identically) | **70.6** | **163.0** | **99.4 %** | baseline |
| **this stencil set** (122 cells) | **72.1** | **206.2** | **98.9 %** | **max 0.884, 0 pairs ≥ 0.9** |
| render pass (for contrast) | 81 | 281 | n/a | 0.875 / 0.884 |

Read honestly: the render pass had higher *edge* numbers because photographic texture is noisy.
The stencil set deliberately sits **on top of the reference baseline** (70.6 → 72.1 edge,
163 → 206 boundary) and matches its palette compliance to 0.5 pp. **The icons are siblings of
the references by measurement, not by assertion.**

### The thumbnail legibility test (the user's criterion)

At 12×12, across **79 distinct drawings = 3,081 pairs**:

- colour-aware max pairwise correlation **0.884** (`T72` vs `SciSPG`), **0 pairs ≥ 0.9**
- luminance-only max **0.896** (`ReconDrone` vs `FPV`), **0 pairs ≥ 0.9**

Full matrix: `mod\work\ui\stencil-legibility-matrix.csv`.

Getting there took six differentiation rounds. The first pass had **37 pairs ≥ 0.9** because the
same drawing served several cells (one per sheet) and because three infantry/two tank subjects
shared a silhouette. Each round gave a reused drawing a real identity instead of a recolour:

| round | what changed | pairs ≥ 0.9 |
|---|---|---|
| initial | one drawing per subject, reused across sheets | 37 |
| 1 | per-cell scene seeds; figure poses (`-Pack -Kneel -Accent`); Abrams/T-72/EW splits | 32 |
| 2 | battle drone, vehicle cages, trophy tank, diversant | 22 |
| 3 | MiG-armour, territorial, motorpool, Black Lotus, ERA kit | 16 |
| 4 | demolition truck, Abrams front-quarter, HIMARS raised, composite cutaway, welding | 9 |
| 5 | T-64 dome, trophy flag, HIMARS emplacement, radar array | 5 |
| 6 | composite vertical stack, T-64 top-3/4, Saper tool, RPG dominant tube, Strilets upright rifle, Shilka AA posture | **0** |

Note the design decision this implies: **the same subject on two sheets is one drawing** (an
identity's portrait and its build cameo are deliberately identical art). The probe de-duplicates
those; what it measures is *distinct subjects*.

## What each icon depicts (the subject mapping)

Per the purchase-button repoint. Nothing is a generic glyph.

| science / upgrade | subject drawn |
|---|---|
| Recon | Leleka recon quad with sensor gimbal **+ scan cone** (distinct from the unit cameo) |
| Drone branch | FPV quad (yellow body, red shaped charge) / armed battle quad with missile rails |
| Artillery / SPG | HIMARS pod on a truck / tracked SPG with a long barrel |
| Counter-Battery | radar dish + incoming arc + impact reticle |
| Ammo | supply crates + two APFSDS rounds |
| Armour | tank **under a slat cage** (the upgrade, drawn large) |
| Air / MiG armour | MiG in plan / jet from below with bolt-on belly plates |
| Territorial | recruiting board with two presenting candidates |
| EW | jamming mast + a spectrum trace with one band blacked out |
| Deep strike | winged missile + target reticle |
| Salvage | crane hook over a stripped hull |
| Motor pool | hull on jack stands, bonnet up, wheel off |
| Relay / Fibre | drone daisy-chain / cable spool with a drone at the loose end |
| Sustainment 1-3 | welding seam + sparks / winch + snatch block / jerrycan feeding a vehicle |
| Winter Coats | worker close-up: hood up, quilted body, yellow trim |
| Roof Cages | the **cage roof as the subject**, sandbags under it |
| Net & Paint | camo net over a treeline + paint pot |
| Cope Cages | heavy welded slat cage over a turret corner |

Build-button cameos are the unit/building themselves (Command Post, Kazarma, Aid Depot, Arms
Dealer, Palace, Tunnel, Mine, Aerodrome, Patriot, all vehicles, all infantry, all four drones),
plus the 23 support/upgrade cells the earlier pass left untouched (`SSAPShells`,
`SSCompositeArmor`, `SSEMP`, `SSGLAAmbush`, `SSHideBomb`, `SSJunkRepair`, `SSMigArmor`,
`SSRadarVanScan`, `SSRepair`, `SSScudStorm`, `SSSpySat`, `SUGPS01`, `SUJermanKell1`,
`SAScout`, `SASpGunship`, `SABattleDrone`, `SARadarUpgrade`, `SNBLKLotus2`, `SNInferno`,
`SAArtillery`, `SUScudStorm`, and both `SUInflatable*` decoys — the decoys intentionally reuse
their real counterpart's art, which is what a decoy *is*).

## Gates (all four sheets)

| gate | result |
|---|---|
| `ProbeMappedRects` | **PASS** — 202 rects, 0 with no ink |
| `ProbeAlpha` portraits | **PASS** — 262144/262144 opaque, 0 blank cells |
| `ProbeAlpha` cameos | **PASS** — 65536/65536 opaque, 0 blank cells |
| `ProbeAlpha` sci60 | **PASS** — 65536/65536 opaque, 0 blank cells |
| `ProbeAlpha` upg60 | **PASS** — 65536/65536 opaque, 0 blank cells |
| `CheckMappedImageLoadPath` | **PASS** — 0 failures |
| `IniSanity` | **PASS** — 0 problems / 89 INI files |
| `CheckShipHygiene` | **PASS** — 0 failures |
| 12×12 thumbnail legibility | **PASS** — max 0.884, 0 pairs ≥ 0.9 |

**Zero INI changes.** Sheet names, sizes, pitches and every rect coordinate are untouched:
`ukr_ui_portraits.tga` 1024² (120×96 on 124/100), `ukr_ui_cameos.tga` 512², `ukr_ui_sci60.tga`
512², `ukr_ui_upg60.tga` 512² (all 60×48 on 62/50).

## Honest limits

1. **`UkrPortrait_Sokol` stays painted, not stencil.** As the earlier brief required, the hero
   portrait is the retail-general-portrait genre (painted illustration), and
   `portrait-zelenskyy.svg` — which I read before drawing — is itself painted, not stencil. The
   Sokol *cameo* (60×48) is stencil; its 120×96 hero portrait is being produced in the painted
   genre and is not part of this pass.
2. **Two deliberate art-sharing cases remain** and the probe de-duplicates them: an identity's
   portrait and build cameo are the same drawing by design, and the two `Inflatable*` decoys
   reuse their real counterpart's art (that is the joke).
3. **The stencil language is geometric by construction.** Curves are few; silhouettes are
   prisms, wedges and figure blocks. That is the reference style, not a limitation of the tool.
4. **A pre-existing ship-tree artefact was moved, not deleted.** `UkraineFaction.ini.pre-split`
   (862 KB, 10:47, another agent's refactor backup) was failing `CheckShipHygiene`; it now lives
   at `mod\work\backup\UkraineFaction.ini.pre-split` with its SHA-256 unchanged
   (`965D7615…`) and verified identical after the move.
5. **Not verified on screen.** No game launch (per the rules). All nine gates are numeric; the
   final on-bar look should be confirmed in the orchestrator's screenshot pass.
6. **The rasteriser is WPF + GDI+.** `System.Windows.Media.Geometry` parses the SVG path
   mini-language and GDI+ rasterises; both are present on this machine and needed no external
   tool (`inkscape`/`magick`/`rsvg-convert` are all absent here). The reference SVGs and the
   icons go through the *same* rasteriser, which is what makes the comparison fair.

## Artifacts

| artefact | path |
|---|---|
| Stencil drawing library (palette, frame, primitives, SVG path flattening) | `tools\StencilLib.ps1` |
| Reference-SVG rasteriser | `tools\StencilFromSvg.ps1` |
| Icon primitives (figure/tank/truck/building/air) | `tools\StencilIcons.ps1` |
| Identity + building + vehicle + infantry + air icons | `tools\StencilIcons-Build.ps1` |
| Science + upgrade icons | `tools\StencilIcons-Sci.ps1` |
| The 23 remaining support cells | `tools\StencilIcons-More.ps1` |
| Registry + build driver (122 cells → 120×96 and 60×48) | `tools\StencilBuild.ps1` |
| Packer (backup-once, all four sheets) | `tools\StencilPack.ps1` |
| Legibility probe (colour + luminance at 12×12) | `tools\StencilProbe.ps1`, `tools\A12f-Legibility2.ps1` |
| Reference baseline measurement | `tools\A12f-Benchmark.ps1` |
| Legibility matrix (3,081 pairs) | `mod\work\ui\stencil-legibility-matrix.csv` |
| **One montage** (portraits / cameos / science / upgrades) | `mod\work\ui\render\STENCIL-PASS-montage.png` |
| Native cells | `mod\work\ui\render\stencil\<Name>_120.tga`, `_60.tga` |
| Old sheets (preserved) | `mod\work\ui\backup\ukr_ui_{portraits,cameos,sci60,upg60}_drawn.tga.bak` |

Re-run:

```
powershell -File tools\StencilBuild.ps1     # draw all 122 cells
powershell -File tools\StencilPack.ps1      # backup-once + pack four sheets
powershell -File tools\A12f-WideCell.ps1    # the one 69x48 cell
powershell -File tools\A12f-PackWide.ps1    # paste it
powershell -File tools\StencilProbe.ps1     # per-cell numbers
powershell -File tools\A12f-Legibility2.ps1 # 12x12 thumbnail legibility
```
'@

$t = $t + $section
[IO.File]::WriteAllText($p, $t)
Write-Host ('appended STENCIL PASS section (' + $section.Length + ' chars)')
Write-Host ('report now ' + (Get-Item $p).Length + ' bytes')
