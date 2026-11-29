# ART DIRECTOR — ROUND 7

**Date:** 2026-11-29, 08:15
**Tree state measured:** texture sheets stable since 04:20 (no writes since). Only file I changed:
`mod\uk\Art\Textures\ukr_ui_gameinfo.tga` (07:53:30).
**Montage:** `mod\work\review-ring\ad7\AD7-ROUND7-MONTAGE.png` — **108,314 bytes (105.8 KB)**, 814×396, every cell native 1:1.

---

# HEADLINE — the answer to your question

**No. A friend would still say "reskin", and I can name the exact reason in one number.**

I measured the shipped sidebar — the buttons a player actually clicks, one canonical general,
deduplicated to distinct pictures, weighted by how often each row is on screen:

| | share of opaque pixels on the sidebar |
|---|---|
| **BLUE** (Ukrainian flag) | **0.18 %** |
| **GOLD** (Ukrainian flag) | **0.13 %** |
| **SAND / OLIVE** (GLA desert palette) | **29.45 %** |
| grey / desaturated | 28.92 % |
| everything else | 41.32 % |

The faction's own flag colour is **0.31 % of its own interface.** The GLA sand palette — the
thing `DESIGN-LAW.md` L1 and L3 exist to forbid — is **29.45 %**, roughly **95×** more present.

That is not an icon-quality problem. That is the faction wearing a desert camo it was never
supposed to have. Every single weak cell in this report is downstream of it.

**Your eye lands on that before it lands on any individual icon.** At 60×48 in a bronze
stencil panel, a sand-coloured truck and a sand-coloured bunker are two brown smudges. You do
not read "Ukraine". You read "GLA, with a trident on the door".

### It is not that the flag is missing from the game

It is present, and correctly: `ukr_cb_levelup.tga` measures **72.3 % blue / 17.6 % gold**, and the
minimap watermark `ukr_ui_watermark.tga` is **49.8 % blue / 44.5 % gold**. So the player *does* see
the flag — on a level-up strip and a watermark.

**The flag lives in the chrome. It never reaches the unit icons.** That is a layout/art-direction
failure, not a missing asset.

### The root cause, measured

The project's stencil drawing library declares its palette in its own header
(`tools\StencilLib.ps1` lines 3–13):

```
background plate   #14160f   (near-black OLIVE)
inner frame        #4a5240
2-3 tone bodies    #6b7a5a #5d6b4e #59614d #4a5240 #3d4338 #39422f
accents            #FFD500 (yellow)  #c0392b (red)  #9fb4d8 (steel)  #c9a227 (gold)
```

Four of the five body tones are yellow-green olive. The one accent it is allowed is `#FFD500`.
**`#0057B7` — the flag blue — appears nowhere in the library or in any stencil build script**
(`Select-String` over `Stencil*.ps1` returns zero hits). The cameo system was commissioned in an
olive palette with gold as its only accent, and 47 cells were then drawn with it. `UkraineMod`
has a stricter palette law than its own art pipeline obeys.

**Fixing this is not 47 redraws.** The screen prints confirm what the atlases measure: they are
a *monochrome bronze sketchbook* (60×48 cells: `blue 0.2 % / sand 27.2 %`; the 120×96 portrait
sheet: `blue 0.1 % / sand 14.5 %`). Two moves fix the dominant read without redrawing bodies:

1. **Recolour the body tones from olive into the flag-blue family, keep the gold accent.** One
   palette edit in `StencilLib.ps1` plus a re-bake of the three atlases. Every silhouette,
   composition and label stays exactly as approved. Cost: one automated re-render of the atlas,
   not 47 drawings.
2. **Put the flag on the six cells a player sees on turn one.** That is the difference between
   "sand army with a trident decal" and "Ukraine".

I did the second one's cheapest and most visible instance tonight (the lobby badge, §2). The
first is the plan the remainder of tonight should go into, and it is a decision for you because
it changes every icon at once.

---

# 1. The mixed-art-language question — RESOLVED, and it is six, not three

You asked for the split by count and whether the shipped sheet is one language or three.

**Counted on the button surface only**, one canonical general, deduplicated by distinct picture
(66 distinct pictures across all build/power/science rows):

| rendering language | images | share | what it is |
|---|---|---|---|
| `stencil-60` (`ukr_ui_cameos`) | 25 | 37.9 % | drawn stencil, 60×48 cell |
| `stencil-120` (`ukr_ui_portraits`) | 16 | 24.2 % | drawn stencil, 120×96 cell, downscaled by the engine |
| `sci60` (`ukr_ui_sci60`) | 10 | 15.2 % | second drawn family, different plate |
| `generator-120` (`ukr_port_*`) | 6 | 9.1 % | generated raster render |
| **none** | 5 | 7.6 % | **`ButtonImage` points at a retail GLA MappedImage we do not define** |
| `upg60` (`ukr_ui_upg60`) | 4 | 6.1 % | third drawn family, third plate |

**And on the 120×96 portrait slots (43 of them, the surface a player looks at longest):**
`stencil-120` 30 (70 %) / `generator` 8 (19 %) / `capture` 5 (12 %).

### So: the shipped sheet is SIX art languages, not three.

Your "three" was measured on portraits. On the *button* surface the true count is six distinct
renderings across three separate drawn plates (`cameos`, `sci60`, `upg60`), plus generated
renders, plus **five cells that render pure retail GLA art**, plus seven cells where a 120×96
portrait is being used as a 60×48 button (so the button inherits the portrait's language).

**Verdict: mixed, and worse than reported.** It is visible at a glance because the three drawn
plates have *different backdrop greens and different plate borders*, so the row visibly changes
paper partway across.

### The five retail-GLA leaks are a real defect, not a stylistic one

These `ButtonImage` values resolve against the **base game**, not our tree:

| CommandButton | ButtonImage | row | genuine? |
|---|---|---|---|
| `Ukr_Command_UpgradeKombatAtgm` | `SSScorpionRocketBuild` | Armour Plant — every match | ✗ |
| `Ukr_Command_UpgradeDemolitionCharges` | `SSTNT` | Barracks — every match | ✗ |
| `Ukr_Command_UpgradeCaptureBuilding` | `SSCaptureBuilding` | Barracks — every match | ✗ |
| `Ukr_Command_UpgradeFieldRepair` | `SSJunkRepair` | sub-building — often | ✗ |
| `Ukr_Command_UpgradeAntiDroneNetting` | `SUcamo` | sub-building — often | ✗ |

All five MappedImages **exist in retail** (`SSUserInterface512.INI` etc.), so they do not fail
any "texture resolves" gate. They render retail GLA artwork inside the Ukrainian control bar.
Three of them are on rows seen every match. **This is the single most embarrassing thing in the
build and it is cheap to fix** — five new 60×48 cells, no new concepts.

### Also: one picture, two jobs (invisible to the duplicate gate)

The duplicate gate hashes a cell. It cannot see that one cell is wired to two different buttons.
Measured on the canonical general:

| MappedImage | used by |
|---|---|
| `UkrPortrait_Himars` | `Ukr_Command_PurchaseScienceHimars` **+** `Ukr_Command_ConstructGLAScudStorm` |
| `ukr_upg_mig` | `Ukr_Command_UpgradeMiGArmour` **+** `Ukr_Command_ConstructUkrF16` |
| `ukr_upg_armour` | `Ukr_Command_UpgradeReactiveArmour` **+** `Ukr_Command_UpgradeCompositeArmour` |
| `UkrSAACommand` | `Command_ConstructUkrShtab` **+** `Ukr_Command_ConstructAmericaAirfield` |
| `UkrSURebel` | `Ukr_Command_ConstructGLAInfantryRebel` **+** `Command_ConstructUkrVolunteer` |
| `UkrPortrait_AidDepot` | Supply Stash **+** two separate Sustainment sciences |
| `UkrPortrait_FPV`, `UkrSSScudStorm`, `ukr_act_repair`, `UkrSSGLAAmbush` | power + its shortcut twin |

A HIMARS battery and a Scud Storm sharing one picture means the Scud Storm button shows a
HIMARS. That is the same class of lie as the Marauder/Scorpion duplicate you already know about,
and no gate covers it. **Recommendation: add this check** — it is a 20-line join of CommandButton
→ ButtonImage, and it is exactly as failable as the duplicate gate.

---

# 2. THE LOBBY BADGE — verified, fixed, measured before and after

`gap-officer`'s reading was **real and it is ours**. I re-derived it and then added the control
he did not have: the **retail** GLA badge from the base game's own sheet, measured with the same
code.

| asset | blue | gold | **sand/olive** | mean RGB |
|---|---|---|---|---|
| **RETAIL `GameinfoGLA`** (control) | 0.00 % | **58.33 %** | 5.30 % | (156, 142, 115) |
| **RETAIL `GameinfoCHINA`** (control) | 2.08 % | 55.30 % | 7.58 % | (161, 130, 40) |
| **OURS, before** | 6.06 % | 13.83 % | **71.97 %** | (62, 60, 39) |
| **OURS, after (shipped)** | **50.00 %** | **50.00 %** | **0.00 %** | (127, 151, 93) |

The retail control matters: retail's badges are **half gold**, so a faction badge at 24×22 is
supposed to carry its faction colour. `gap-officer`'s "2.08 % blue / 0.00 % yellow" was measured
on **retail China's** control, not ours — ours was worse in a different way (**72 % olive**),
which is why his conclusion was right even though his number belonged to the control.

The bad pixels were the icon itself: a trident roundel drawn on an olive plate, mean RGB
(62, 60, 39) — a dark khaki blob with no flag in it.

### What shipped

`ukr_ui_gameinfo.tga`, 24×22, 32 bpp, descriptor `0x08`, **alpha-zero 0 px** (DESIGN-LAW L5),
**29 distinct colours**, MD5 `1F91CF025E34DA514AB961378BB43020`. A clean 50/50 flag: 11 rows
`#0057B7`, 11 rows `#FFD700`, exact 24-pixel bands, no seam.

Deliberately **no trident** at 24×22: I built a bold tryzub version (candidate B) and measured
it. At 24 px the glyph downsamples to ~10 px tall and the prongs collapse into mush — it scored
`olive 0.2 %` from anti-aliasing alone and read as a smudge. **A flat, exact flag is the only
thing that survives 24 pixels**, and a clean flag is a better first impression than a muddled
crest. Irreversible-looking, and it is not: previous file backed up to
`mod\work\review-ring\ad7\backup\ukr_ui_gameinfo.BEFORE-round7-20261129-081423.tga`.

**This is texture-only.** No INI edit: `MappedImage GameinfoUkr` already declares `24x22`, NONE,
full-rect coords. It lands on all four templates via `EnabledImage` and `SideIconImage`
(`UkrainePlayerTemplate.ini` lines 33/35, 66/68, 99/101, 132/134).

**Gates after install:** `Check-DuplicateCameos` PASS (199 cells / 198 distinct), 
`Check-PlaceholderArt` PASS (0 placeholders), `CheckTgaRowOrder` PASS.
**Not verified in-game** — that needs `qa-lead`'s `Generals.exe` lease, and the desktop screenshot
is the only proof that counts. **Please have them capture the lobby badge; I will not claim it
looks right until someone has looked at it.**

### `ukr_ui_flagwm.tga` — verified orphan, and correctly so

`gap-officer` is right that nothing references it: zero hits in the whole INI tree. But it is not
"the correct asset that should have been used". It is **160×96, 24 bpp, descriptor `0x20`,
2 colours, hard 50/50 split** — a placeholder flag, not art. `WatermarkUkr` instead uses
`ukr_ui_watermark.tga` (96×160, 32 bpp, rotated-90, 49.8 % blue / 44.5 % gold, with real crest
detail). **The live asset is the better one.** Recommendation: **delete `ukr_ui_flagwm.tga`** —
it exists only to look like a fix someone forgot to apply, and it cost a reviewer an hour.

---

# 3. The remaining weak cells — ranked by how often a player sees them

The duplicate gate catches *identical* pictures. Nothing catches *two different bad pictures*.
I built three measurements the gate structurally cannot make (`tools\Check-CellFraming.ps1`):
mean ink-run (thin = stick figure), interior ink after excluding the decorative border ring
(empty = placeholder), and subject bbox as a share of the cell (micro = lost object).

**Ranked by exposure, not severity** — exposure = how often the row is on screen.

| # | cell | what is wrong | how often a player sees it | fix cost | priority |
|---|---|---|---|---|---|
| 1 | `UkrSSGLAAmbush` | `EMPTY core 10.1 %`, ringShare 60.6 % — a decorative frame with a bit of olive debris; **no readable subject at all** | **every match.** Is both `Ukr_Command_Ambush` (CC row) *and* `Command_UkrDroneSwarm` (CC row + power tray) | 1 new 60×48 cell, either subject, or split into two | **P1** |
| 2 | `UkrSNInferno` | `EMPTY core 9.8 %`, ringShare 56.8 % — same failure | often (`SNInferno`, inferno-weapon row) | 1 new 60×48 cell | **P1** |
| 3 | `UkrSUJermanKell1` | `THIN meanRun 2.88 px` — **a stick figure**, exactly your words. Head-and-two-strokes | **every match** — `Command_ConstructUkrSokol`, Barracks row slot 6 | 1 new 60×48 cell | **P1** |
| 4 | `UkrPortrait_Pidpillia` | `ringShare 29.8 %` — an **empty ornate frame**; the tunnel mouth is two thin arcs | **every match** — `ConstructGLATunnelNetwork`, WORKER row slot 7 | 1 new 120×96 cell | **P1** |
| 5 | `UkrPortrait_Sokol` / `UkrPortrait_Vesna` | `EMPTY core 11.2 % / 11.3 %` — stick figures at 120×96 too (Sokol is one vertical line + a dot) | every match (Barracks/Sokol portrait), occasional (Vesna) | 2 new 120×96 cells | **P2** |
| 6 | `UkrSSRepair` | `MICRO bbox 13.2 %` — a wrench in the corner of an empty field | frequently (power tray, emergency repair) | 1 new 60×48 cell | P2 |
| 7 | `UkrSSSpySat` | `CLIPPED border 16.9 %`, `OFF-CENTRE Y −60.4 %` — the satellite brackets are cut off by the cell edge | frequently (SpySat power + shortcut) | crop/rederaw, 1 cell | P2 |
| 8 | `UkrSNBLKLotus2` | `CLIPPED 12.9 %`, `OFF-CENTRE X +60 %` — the whole figure sits in the right third | every match (Barracks slot 12, Black Lotus) | 1 cell | P2 |
| 9 | `UkrSSCompositeArmor` | `CLIPPED 13.6 %`, `OFF-CENTRE X −68 %` — armour plate bolted to the left edge | often (upgrade) | 1 cell | P3 |
| 10 | `UkrSSRadarVanScan` / `UkrSSAPShells` | `CLIPPED`, `OFF-CENTRE Y / X ≈ ±60 %` | often | 2 cells | P3 |
| 11 | `ukr_upg2_vehiclecages`, `UkrSAScout`, `UkrSUInflatable*`, `ukr_sci_recon` | `CLIPPED border 8–17 %` — subject bleeds off the cell | often | crop only, 5 cells | P3 |

**Fix cost totals:** 8 cells redrawn (P1–P2) is one focused session on the existing atlases, no
new concepts, no new files. Nothing here needs a new mesh.

**The nine round-7 crops broke the palette.** The `mod\work\round7\install-map.txt` batch
replaced 9 cells with crops whose median saturation is **0.12** against a stencil control median
of **0.44** — `ukr_upg_mig` 0.038, `UkrSAScout` 0.021, `ukr_unit_recon` 0.032. They are nearly
grey photographs sitting between saturated drawings. The pre-batch backup shows they were
*already* grey (before-sat 0.09 / 0.05 / 0.22), so **the batch did not cause it — it preserved
it**, and `UkrSAScout` got *worse* (0.05 → 0.02, colours 770 → 499). Those 9 are best reclaimed
as redrawn stencil, not re-cropped.

---

# 4. Things no gate covers — which reach a player, which only hurt tooling

| item | reaches a player? | evidence |
|---|---|---|
| **Letterbox in the 64×64 general frames** | **NO — not present** | Measured all three: opaque bbox is exactly `64×64 at (0,0)`, **0 empty rows, 0 empty cols**. There is no letterbox in the current files. Whatever produced that finding was reading a different revision. |
| **Generator flat-column frame artefact** | **YES — and it is live** | Confirmed as a real GDI+ bug, not a mystery: `PixelOffsetMode.HighQuality` on a scaled fill offsets the whole fill by **one source pixel** (8 device px at 8× supersample). Reproduced on the badge (`y15` filled, `y16..` lost the yellow entirely). **I hit it myself and had to work around it.** Any future generator render using that setting is shifted. |
| **`desc 0x20` atlases vs `0x08` cell renders** | **NO for the player; YES for every tool** | The engine honours the bit: `Targa::Load` XORs `TGAIDF_YORIGIN`, so `0x20` top-down and `0x08` bottom-up both render upright. But **retail's own UI sheets are `0x00`** (`scsmshelluserinterface512_001.tga`, `suuserinterface512_001.tga`, all 512²) while ours are `0x20`. Any reader assuming the project convention silently reads our atlases upside-down — I lost three measurements to this tonight before hard-coding the bit. **It is a standing trap: document `0x20` on every atlas, or normalise them to `0x08`.** |
| **32 bpp top-down vs one 24 bpp** | **NO — unreferenced** | The only 24 bpp UI sheet is `ukr_ui_flagwm.tga` (160×96, 2 colours) and it is the verified orphan above. Nothing samples it. |
| **Three drawn plates, three different backdrops** | **YES — this is the visible one** | `cameos` sand 27.2 %, `sci60` sand 7.6 %, `upg60` sand 1.5 %. The paper changes colour mid-row. This *is* the "three art languages" you can see at a glance. |

**The two that actually matter are the palette/language split (§1) and the generator pixel
offset** — the first because it is the whole reskin impression, the second because it will
silently corrupt any generated art until someone fixes the setting.

---

# 5. The gate I built, and the honest reason it is not a gate

I wanted to hand `qa-lead` a failable check for "distinct but bad". I built
`tools\Check-CellFraming.ps1` with four rules and **measured each against the retail tree**. All
four failed the project's own evidence standard — *"no false positives on retail; if a rule
fires on retail, the rule is wrong"*:

| rule | our witness (must flag) | retail counter-example (must not flag) | result |
|---|---|---|---|
| **THIN** | `UkrSUJermanKell1` stroke **2.88 px**, ink 14.4 % | `SUScudStorm` stroke **2.76 px**, ink 10.3 % (a rocket on a gantry — thin legs are *correct*) | **statistically identical** |
| **EMPTY** | `UkrSSGLAAmbush` ringShare **60.6 %**, core 10.1 % | `SSConvoy_L` ringShare **47.1 %**, core 4.4 % (sparse but a real convoy) | **overlaps** |
| **MICRO** | `UkrSSRepair` bbox **13.2 %** | `SNMig` bbox **9.5 %** (a jet in side profile — wide and short is correct) | **overlaps** |
| **UNDRAWN** | — | `SSOLGattling` etc. are fully transparent (alpha0 2842/2880): **unused slots, not defects** | real, but not framing |

**A drawing that is thin, sparse or small is sometimes right (a gantry, a convoy, a jet) and
sometimes wrong (a stick figure, an empty plate, a wrench in a corner). The difference is
semantic, not statistical.** No single aggregate I could construct decides it, and I am not
going to ship a gate that fails retail art and tells the next agent to "fix" a correct icon.

So the tool is a **review ranker**: it prints the suspect cells **sorted by exposure** and
**always exits 0**. `-SelfTest` still proves the five measurements are right on synthetic input
(thin / empty / micro / healthy / undrawn all behave, PASS) — the numbers are trustworthy, only
the verdict is a human's. The table in §3 is its output.

**What I recommend instead of a gate:** the *one-picture-two-buttons* check from §1. That one is
mechanical, has no false positives (two buttons pointing at one cell is a fact, not a judgement),
and catches a class of lie that is currently invisible.

---

# 6. What I could not fix, and why

- **The palette split (the headline).** Recolouring the stencil body tones would change 47
  approved cells at once. It is a **decision for you**, not an art-task: it changes the faction's
  whole look in one commit. My recommendation and its cost are in the headline. I did not take it
  unilaterally because the previous round approved this stencil language and reversing it on my
  own authority is exactly how a night produces churn instead of progress.
- **The 8 P1/P2 redraws.** Each needs a *new drawing* of a subject I can measure but not draw
  well (a Sokol soldier, a tunnel mouth, an Ambush position). Drawing them badly is how
  `UkrSUJermanKell1` happened. They need a generation pass or an artist, not another crop.
- **The 9 grey round-7 crops.** Their pre-batch state was already grey, so this is not a
  regression I can revert — reverting restores the *worse* `UkrSAScout`. They need redrawing.
- **The five retail-GLA `ButtonImage` leaks.** The cells must be created (5 × 60×48) before the
  wiring can change, and the wiring is `integrator`'s lane. **Handing over now:**
  >
  > `Ukr_Command_UpgradeKombatAtgm` → new `Ukr_upg_kombat` (60×48 on `ukr_ui_upg60`)
  > `Ukr_Command_UpgradeDemolitionCharges` → new `Ukr_upg_charges`
  > `Ukr_Command_UpgradeCaptureBuilding` → new `Ukr_upg_capture`
  > `Ukr_Command_UpgradeFieldRepair` → new `Ukr_upg_fieldrepair`
  > `Ukr_Command_UpgradeAntiDroneNetting` → new `Ukr_upg_antidrone`
  >
  > All five currently resolve to retail MappedImages and render base-game GLA art in our bar.
  > Until the art exists, the honest interim is to point them at an existing correct Ukrainian
  > cell rather than let retail through.
- **In-game verification of the badge.** I do not hold `Generals.exe`. Needs `qa-lead`.
- **The two-agent race on `mod\uk\Art\Textures`.** I watched it: hashes and mtimes were stable
  from 04:20 to 08:15 (cameos `D749E3B02D63`, sci60 `642C01EBF010`, portraits `7E4F29656885`).
  **No foreign write occurred during my window.** I named them so you can prove it.

---

# 7. Files for review

| file | what |
|---|---|
| **`mod\work\review-ring\ad7\AD7-ROUND7-MONTAGE.png`** | **108,314 bytes**, 814×396, all cells native 1:1 — no upscaling anywhere |
| `mod\work\review-ring\ad7\AD7-ROUND7-MONTAGE.png` rows | A badge before/after · B the 120×96 stick-figure/empty portraits · C the 60×48 clipped & off-centre cells · D well-framed controls for comparison |
| `mod\uk\Art\Textures\ukr_ui_gameinfo.tga` | **the one shipped change**, exactly 2130 bytes |
| `mod\work\review-ring\ad7\backup\ukr_ui_gameinfo.BEFORE-round7-20261129-081423.tga` | rollback |
| `tools\Check-CellFraming.ps1` | the review ranker + `-SelfTest` (PASS on 5 synthetic cases) |
| `mod\work\review-ring\ad7\AD7-census.csv` | 203 cells: language, colours, edge, sat, hash |
| `mod\work\review-ring\ad7\AD7-row.csv` | 308 CommandSet slots → ButtonImage → surface |
| `mod\work\review-ring\ad7\AD7-frame.csv`, `AD7-stroke.csv`, `AD7-ink.csv` | framing / thin / ink per cell |
| `mod\work\review-ring\ad7\AD7-rank.csv` | exposure × defect, the §3 table |
| `mod\work\review-ring\ad7\AD7-split.ps1` · `AD7-sidebar.ps1` · `AD7-noctf.ps1` | the headline numbers, re-runnable |
| `mod\work\review-ring\ad7\AD7-retailbadge.ps1` | the retail control that makes the badge finding defensible |
| `mod\work\review-ring\ad7\AD7-badge-build2.ps1` · `AD7-badge-install.ps1` | badge render + the assert-and-backup installer |

Zero `.bak` files under `mod\uk` (verified: 0). Nothing deployed. No INI touched.

---

# 8. The judgement, in one paragraph

Tonight's work fixed the first pixels a friend sees — the lobby badge is now an exact flag
instead of a 72 % olive blob, measured and reversible. But **the sidebar is still a bronze
sketchbook**, and that is the only remaining fact that matters: **0.18 % blue, 0.13 % gold,
29.45 % GLA sand.** A friend does not read the individual icons; they read the *palette* in
about a quarter of a second, and our palette still says desert militia. Until the stencil body
tones move from olive into the flag-blue family, no amount of per-cell polish will change the
verdict — and the moment they do, **47 icons change at once and the mod starts looking like a
Ukrainian faction instead of a recoloured GLA one.** That is the highest-value hour left in the
project, it is one palette edit plus an atlas re-bake, and it is your call.
