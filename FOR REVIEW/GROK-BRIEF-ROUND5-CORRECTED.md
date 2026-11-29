# GROK BRIEF — ROUND 5 (CORRECTED BY ART DIRECTOR) — the images that close the art gate

Self-contained. Paste this whole file. No other context needed.

> **This file replaces `GROK-BRIEF-ROUND5-CLOSE-THE-GATE.md`. Do not send the old one.**
> The old brief had the wrong pixel size for **25 of its 54 subjects** and would have produced a
> fifth round of rejected art. Corrections are marked **[FIXED]** and the reasoning is in
> §"Why the sizes changed" at the end.

---

## Context

I am building a Ukraine faction for Command & Conquer Generals Zero Hour. It is playable and ships,
but **17 groups of buttons and portraits currently show the SAME image for different things** — so a
player cannot tell a T-72 from an Abrams, or one infantry squad from another. Our own gate fails on
it, and it is the single biggest thing making the faction feel unfinished.

Every image below is a **real button the player clicks** or a **portrait the player sees**. I have
already deleted nothing and I am not looking for filler — I need the ones listed, drawn to look like
the thing.

---

## ⚠ READ THIS FIRST — the thing that killed rounds 1–4

Rounds 1–4 failed because the art was **drawn as illustration and then shrunk**. At 60×48 an
illustration becomes a coloured blob. Four rules override everything else in this brief:

1. **Silhouette first, at final size.** Design the shape at 60×48 (or 120×96), not at 512×512.
   If the subject does not read as a black silhouette at final size, change the pose — do not add
   detail.
2. **One object, filling ~85 % of the frame, one light.** Two objects side by side at this size is
   mud. If the subject line lists two things, make one of them dominant and the other small and
   clearly separated.
3. **Value contrast, not colour contrast.** These are drawn on a *dark* control bar. The subject
   must be **lighter than its background**, with a rim light from the upper-left. A dark subject on
   a dark field is invisible even if it is the right shape.
4. **No text, ever.** No letters, digits, labels, unit designations or watermarks. The game draws
   its own labels and border, and text at 60×48 becomes unreadable grey mush.

### The colour test (this is what the last buyer rejected)

- **At least 40 distinct colours** across the cell.
- **No single colour may cover more than 55 % of the cell.** (Background counts.)
- **Do not ship a 3–5 colour flat-shaded icon.** Flat two-tone reads as "programmer art".
- Gradients are fine but **must not be a single radial blob** — the cell needs real light falloff
  *and* real edge definition.

---

## Hard output rules

- **PNG, exact pixel size as listed per row.** Opaque (alpha 255). No transparency needed.
- **No two output files may be identical.** This is the whole point of the round. Verify by hash
  before sending.
- One file per named subject. Name them **exactly** as written.
- Where a row is marked **[KEEP SILHOUETTE]**, match the existing in-game unit's real shape; the
  point is recognition, not invention.

---

## GROUP 1 — the 9-cell science/upgrade block — **60×48** ✔ sizes were already correct

Nine upgrades that all currently share one image. They read as a **row** in the science menu, so
they must be distinguishable from each other at a glance and **must not share a colour scheme**:
give each one a different dominant hue.

| filename | subject | dominant hue |
|---|---|---|
| `ukr_sci_repair2.png` | Combat repair: gloved hands + power tool on a vehicle hull, spark spray | warm orange |
| `ukr_upg_salvage.png` | Salvage: heap of road wheels, a bent plate, a crate of bolts | rust brown |
| `ukr_upg_ap.png` | AP ammunition: three shells upright, tungsten tips catching light | cold steel + brass |
| `ukr_upg_armour.png` | Composite armour: thick sloped plate, cutaway showing laminate layers | grey-green |
| `ukr_upg_cbt.png` | Combat training: sandbags, pop-up target, rifle leaning | sand |
| `ukr_upg_fibre.png` | Fibre-optic drones: spool of glowing filament running to a small quad | cyan |
| `ukr_upg_mig.png` | MiG upgrade: MiG in profile, hardpoints loaded | sky blue |
| `ukr_unit_recon.png` | Reconnaissance: small quadcopter, camera gimbal below | pale blue |
| `ukr_unit_fpv.png` | FPV drone: racing quad in aggressive motion, blurred props | acid green |

**Note:** `ukr_sci_repair2.png` is currently *orphaned* (referenced by nothing). Draw it anyway —
it will be rewired. `ukr_sci_repair.png` and `ukr_act_repair.png` (Group 8) are separate and also
need distinct drawings.

## GROUP 2 — the four infantry cameos — **60×48** ✔ sizes were already correct

This is what the player sees when choosing what to build. Four different *people* at 60 px wide.
**Pose carries the difference, not the kit** — four soldiers all standing with a rifle will read as
one soldier.

| filename | subject | silhouette that must read |
|---|---|---|
| `UkrSUHijacker.png` | Hijacker: hooded figure **crouched** at a vehicle door, hand on handle | low, compact, bent |
| `UkrSURebel.png` | Rebel: **standing** irregular, old AK, civilian jacket, bandolier | upright, thin, ragged |
| `UkrSUSaboteur.png` | Saboteur: **kneeling** over a satchel on a pipeline, wire in hand | low, wide, reaching down |
| `UkrSUWorker.png` | Sapper/worker: hard hat, tool belt, **shovel over shoulder** | upright, bulky, diagonal |

## GROUP 3 — the four vehicle portraits — **[FIXED] 120×96, not 60×48**

These are **object portraits**, drawn in the selected-unit panel and at general select. The real
frame is **120×96** (the old brief said 60×48 — that alone would have made every tank mushy).
Three-quarter front view so the **hull and turret silhouette** carries the difference.

| filename | subject | what must distinguish it |
|---|---|---|
| `UkrPortrait_T72.png` | T-72: low dome turret, **round IR searchlight** beside the gun | dome + the lamp |
| `UkrPortrait_TrophyTank.png` | Captured/up-armoured tank: same family but **improvised blocks, scavenged, repainted** | asymmetric add-on armour |
| `UkrPortrait_Abrams.png` | M1 Abrams: **tall flat-sided turret**, big angular cheeks, Western | tall slab turret |
| `UkrPortrait_T64.png` | T-64: **very low squat** turret, small profile, autoloader hump | lowest of the four |

> **The current state is the failure to beat:** all four are one GLA-olive tank with no Ukrainian
> marking. The fix is not "more detail" — it is **four different turret silhouettes**, and a
> blue/yellow marking on each so they are visibly *ours*.

## GROUP 4 — the four building portraits — **[FIXED] 120×96, not 60×48**

| filename | subject | what must distinguish it |
|---|---|---|
| `UkrPortrait_CmdCenter.png` | Command post: fortified multi-storey HQ, antennas, sandbagged entrance | tallest, antenna farm |
| `UkrPortrait_OfficersHouse.png` | Officers' house: **smaller two-storey brick**, flagpole, porch | domestic scale, pitched roof |
| `UkrPortrait_Shtab.png` | Staff HQ: **low bunker**, camo netting, map table through a window | low + wide, netting |
| `UkrCap_cc_P.png` | Command centre **construction** icon: same HQ, scaffolding, crane hook, partial | unfinished = visible frame |

**[FIXED]** `UkrCap_cc_P.png` lives on a different sheet (`ukr_cap_portraits_a.tga`) but is the
**same 120×96** size. Do not draw it at 60×48.

## GROUP 5 — the four drone cameos — **60×48** ✔ sizes were already correct

Each must be a visibly different **airframe**, not four quadcopters.

| filename | subject |
|---|---|
| `UkrSABattleDrone.png` | Armed strike drone: **fixed-wing** UAV, munition visible under the wing |
| `UkrSAScout.png` | Scout drone: **small hand-launched fixed-wing**, light, unarmed |
| `UkrSASpGunship.png` | Drone gunship: **large multi-rotor** with a belly gun pod |
| `UkrSUGPS01.png` | GPS/jammer unit: **a ground station** — tripod antenna + rugged laptop. Not an aircraft. |

`UkrSABattleDrone.png` is currently *orphaned*; draw it anyway, it will be rewired.

## GROUP 6 — the three artillery icons — **60×48** ✔ sizes were already correct

| filename | subject |
|---|---|
| `UkrSAArtillery.png` | Towed howitzer in profile, barrel elevated |
| `UkrSUScudLauncher.png` | Large 8×8 transporter-erector, **one** big missile raised |
| `UkrSUScudStorm.png` | Multi-tube launcher **firing** — exhaust and smoke |

`UkrSAArtillery.png` and `UkrSUScudStorm.png` are currently *orphaned*; draw both.

## GROUP 7 — the three general portraits — **192×192** ✔ sizes were already correct, ⚠ SUBJECT CHANGED

**This group needs different art than the old brief asked for.** All three 192×192 files are
currently **byte-identical**, and — critically — the image they contain is the **faction emblem**,
not a person. They are also **currently referenced by nothing** (`ORPHAN`): the general-select
screen is using the 48×48 portraits.

The old brief asked for three painted faces here. **I am redirecting this group**, for two reasons:
a 192×192 painted face that must also match an existing 48×48 photo will not match, and the old
brief itself said a mismatch is worse than the current state.

| filename | subject | why |
|---|---|---|
| `ZelenskyPortrait_192.png` | **Faction emblem**: tryzub on a blue disc, gold, centred, ~90 % of frame | base-faction logo, matches retail's `GLA_Logo` convention |
| `HromPortrait_192.png` | **Emblem variant A**: tryzub on a blue disc with a steel-grey ring | general 1 |
| `MelnykPortrait_192.png` | **Emblem variant B**: tryzub on a blue disc with a gold ring | general 2 |

All three must be **visibly different at 48 px** (they get downscaled), so the **ring treatment is
the differentiator** — same tryzub, three different frames. Opaque, 192×192.

> If you would rather paint the three faces, say so and paint them — but they must be the *same
> three people* as `ZelenskyPortrait.tga` / `HromPortrait.tga` / `MelnykPortrait.tga` (all three
> already exist and are good). Do not invent new faces.

## GROUP 8 — the remaining pairs

**Sizes are mixed. Read the size column. [FIXED] — 24 of these were wrong in the old brief.**

| filename | size | subject |
|---|---|---|
| `UkrPortrait_ControlledMine.png` | **120×96** | Buried charge, command cable running off-frame |
| `UkrPortrait_RebuildSite.png` | **120×96** | Rubble + rebuild hole with scaffolding |
| `UkrPortrait_AidDepot.png` | **120×96** | Warehouse, stacked crates, relief canopy (no real logos) |
| `UkrCap_aid_P.png` | **120×96** | Same warehouse half-built, crane hook above |
| `UkrSNMig.png` | **60×48** | MiG in flight, three-quarter rear, afterburner lit |
| `UkrSSMigArmor.png` | **60×48** | Same MiG with visible **plate patches** on the fuselage |
| `UkrSUHeadquarters.png` | **60×48** | HQ compound, flagpole, gate |
| `UkrSUPalace.png` | **60×48** | Ornate captured palace, grander than the HQ |
| `UkrPortrait_Barracks.png` | **120×96** | Long low troop hut, bunk beds through the door |
| `UkrCap_kazarma_P.png` | **120×96** | Same hut with scaffolding and a partial roof |
| `UkrPortrait_Saper.png` | **120×96** | Engineer with mine detector and wire cutters |
| `UkrPortrait_Strilets.png` | **120×96** | Rifleman: modern rifle, helmet, chest rig |
| `UkrPortrait_Diversant.png` | **120×96** | Figure in dark clothing, suppressed weapon |
| `UkrPortrait_TrophyTeam.png` | **120×96** | Two soldiers beside a captured vehicle, one with a recovery strap |
| `UkrPortrait_Bober.png` | **120×96** | Low, wide, **boat-shaped** strike drone |
| `UkrPortrait_ReconDrone.png` | **120×96** | Small **catapult-launched** UAV on its rail |
| `UkrPortrait_Liutyi.png` | **120×96** | **Long-winged** one-way attack drone |
| `UkrPortrait_Himars.png` | **120×96** | HIMARS, rocket pod **raised** |
| `UkrPortrait_HimarsMobile.png` | **120×96** | Same truck, pod **lowered**, wheels turned, moving |
| `UkrPortrait_Volunteer.png` | **120×96** | Civilian in hoodie + jeans with a rifle, **untrained stance** |
| `UkrPortrait_Mobilisation.png` | **120×96** | Column of recruits in mixed kit, queueing at a table |
| `ukr_sci_repair.png` | **60×48** | Wrench crossed with a track link (a **science** icon) |
| `ukr_act_repair.png` | **60×48** | Same wrench + sparks/motion lines (an **action** icon) |

`UkrPortrait_Saper.png`, `UkrSNMig`'s partner `UkrSSMigArmor.png`, `UkrSUHeadquarters.png`,
`UkrSUPalace.png` and `ukr_sci_repair.png` are currently *orphaned*; draw them, they will be rewired.

---

## What to send back

One PNG per row, exact filename, exact size. Verify no two files hash the same. If you cannot do
one, say which and why — **a missing file is fine, a duplicate is not.**

**Priority if you cannot do all of them:**
1. Group 3 (four tank portraits) — the most-seen, most-obviously-broken set.
2. Group 1 (nine science icons) — a whole menu row of identical images.
3. Group 2 (four infantry cameos).

---

## Why the sizes changed (for the reviewer, not the artist)

The old brief said every subject was 60×48 except the three 192×192 portraits. That is wrong for
**25 of 54** subjects. Measured from `UkraineMappedImages.INI`:

- **Portraits** (`UkrPortrait_*`, `UkrCap_*`) are **120×96** — `Coords = Left:.. Top:.. Right:..`
  spans 120 × 96. Drawing them at 60×48 and letting the engine stretch them produces soft mush.
- **Cameos and science icons** (`UkrSU*`, `UkrS*`, `ukr_sci_*`, `ukr_upg_*`, `ukr_unit_*`) are
  **60×48** — correct in the old brief.
- The **three 192×192** files are correct at 192, but they are dead data holding the emblem, not
  portraits — hence Group 7's redirect.

Counts: 29 rows were already right, **25 were wrong**, 3 were mischaracterised. Getting this wrong
is silent: the engine stretches to the MappedImage rect and nothing errors.
