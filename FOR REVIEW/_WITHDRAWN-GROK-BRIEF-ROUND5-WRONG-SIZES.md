# GROK BRIEF — ROUND 5 — the images that close the art gate

Self-contained. Paste this whole file. No other context needed.

---

## Context

I am building a Ukraine faction for Command & Conquer Generals Zero Hour. It is playable and ships, but
**17 groups of buttons and portraits currently show the SAME image for different things** — so a player
cannot tell a T-72 from an Abrams, or one infantry squad from another. Our own gate fails on it, and it
is the single biggest thing making the faction feel unfinished.

Every image below is a **real button the player clicks** or a **portrait the player sees**. I have already
deleted nothing and I am not looking for filler — I need the ones listed, drawn to look like the thing.

## House style (all images)

- Reads at **native size, unzoomed** — these are small buttons, not illustrations.
- Bold silhouette, strong rim light from upper-left, dark background. Assume the image is displayed on a
  dark control bar.
- **At least 40 distinct colours.** Flat two-tone or gradient-blob art is rejected.
- **No single colour may cover more than 55% of the image.**
- No text, no letters, no numbers, no watermarks, no frames or borders — the game draws its own border.
- Centred, filling roughly 85% of the frame.
- Photographic-ish or painterly both fine; chunky "script-drawn shapes" are not. Think the density and
  light of real Generals Zero Hour cameos.

## Hard output rules

- **PNG, exact pixel size as listed, opaque, no alpha needed.**
- **No two output files may be identical.** This is the whole point of the round.
- One file per named subject. Name them exactly as written.

---

## GROUP 1 — the 9-cell science/upgrade block (worst offender, 9 things share 1 image)

All **60×48**. Each is an upgrade icon the player buys. They must be distinguishable at a glance
because they read as a row in the science menu.

| filename | subject |
|---|---|
| `ukr_sci_repair2.png` | Combat repair: an engineer's hands with a power tool over an armoured vehicle hull, sparks |
| `ukr_upg_salvage.png` | Salvage: a heap of recovered parts — tank road wheels, a bent armour plate, a crate of bolts |
| `ukr_upg_ap.png` | Armour-piercing ammunition: a row of AP shells, tungsten tips visible, dark green casings |
| `ukr_upg_armour.png` | Composite armour: a thick sloped armour plate with a cutaway showing layered laminate |
| `ukr_upg_cbt.png` | Combat training: a training field with sandbags, pop-up targets, and a rifle resting on them |
| `ukr_upg_fibre.png` | Fibre-optic drones: a spool of thin glowing fibre cable unrolling toward a small drone |
| `ukr_upg_mig.png` | MiG upgrade: a MiG fighter in profile, hardpoints loaded, heat shimmer behind it |
| `ukr_unit_recon.png` | Reconnaissance: a small quadcopter drone with a camera gimbal, sky behind |
| `ukr_unit_fpv.png` | FPV drone: a fast racing-style quadcopter in aggressive motion, motion-blurred props |

## GROUP 2 — the four infantry cameos (4 things share 1 image)

All **60×48**. This is what the player sees when choosing what to build. Must read as four different
people at 60 pixels wide.

| filename | subject |
|---|---|
| `UkrSUHijacker.png` | Hijacker: a figure in a hooded jacket crouched by a vehicle door, hand on the handle |
| `UkrSURebel.png` | Rebel: a standing irregular fighter, old AK, mismatched civilian clothes, bandolier |
| `UkrSUSaboteur.png` | Saboteur: a figure kneeling over a satchel charge on a pipeline, wire in hand |
| `UkrSUWorker.png` | Sapper/worker: a construction engineer with a hard hat, tool belt, holding a shovel |

## GROUP 3 — the four vehicle portraits (4 tanks share 1 image)

All **60×48**. Three-quarter front view, so the hull shape carries the difference.

| filename | subject |
|---|---|
| `UkrPortrait_T72.png` | T-72: low Soviet dome turret, round infrared searchlight on the right of the gun |
| `UkrPortrait_TrophyTank.png` | Captured/trophy tank: same hull family but visibly repainted and up-armoured with improvised blocks — must look *scavenged*, not factory-fresh |
| `UkrPortrait_Abrams.png` | M1 Abrams: tall flat-sided turret, big angular composite cheeks, distinctly Western |
| `UkrPortrait_T64.png` | T-64: very low squat turret, distinctive autoloader hump, small profile |

## GROUP 4 — the four building portraits (4 buildings share 1 image)

All **60×48**. Exterior, three-quarter view, each must be a different *kind of building*.

| filename | subject |
|---|---|
| `UkrPortrait_CmdCenter.png` | Command post: a fortified multi-storey HQ with antennas and a sandbagged entrance |
| `UkrPortrait_OfficersHouse.png` | Officers' house: a smaller two-storey brick building with a flagpole and a porch |
| `UkrPortrait_Shtab.png` | Staff HQ: a low bunker-like command building with camo netting and a map table visible through a window |
| `UkrCap_cc_P.png` | Command centre build icon: the same HQ shown as a *construction* icon — scaffolding, a crane hook, partial structure |

## GROUP 5 — the four drone cameos (4 drones share 1 image)

All **60×48**. Each must be a visibly different airframe.

| filename | subject |
|---|---|
| `UkrSABattleDrone.png` | Armed strike drone: a fixed-wing UAV with a visible munition under the wing |
| `UkrSAScout.png` | Scout drone: a small hand-launched fixed-wing UAV, light and unarmed |
| `UkrSASpGunship.png` | Drone gunship: a larger multi-rotor carrying a belly-mounted gun pod |
| `UkrSUGPS01.png` | GPS/jammer unit: a ground station — a tripod antenna array with a rugged laptop, not an aircraft |

## GROUP 6 — three artillery icons (3 share 1 image)

All **60×48**.

| filename | subject |
|---|---|
| `UkrSAArtillery.png` | Artillery support: a towed howitzer in profile, barrel elevated |
| `UkrSUScudLauncher.png` | Launcher vehicle: a large 8×8 transporter-erector with a single big missile raised |
| `UkrSUScudStorm.png` | Heavy rocket battery: a multi-tube launcher vehicle firing, exhaust and smoke |

## GROUP 7 — the three general portraits at 192 (3 share 1 image)

**192×192 each.** These are the three generals at the picker. They must be three DIFFERENT people —
different face shape, different age, different uniform. Currently they are one identical file.

| filename | subject |
|---|---|
| `ZelenskyPortrait_192.png` | A lean, younger wartime president in an olive fleece, short beard, tired but direct, looking at camera |
| `HromPortrait_192.png` | A stockier, older commander in a field uniform, clean-shaven, weathered, unsmiling |
| `MelnykPortrait_192.png` | A sharp-featured officer in dress uniform with visible rank insignia, thin face, formal bearing |

**Important:** these three must also be consistent with the existing 48×48 versions
(`ZelenskyPortrait.tga`, `HromPortrait.tga`, `MelnykPortrait.tga`) — same three people, higher
resolution. If you cannot match them, say so rather than inventing three new faces; a mismatch is worse
than the current state.

## GROUP 8 — the remaining pairs (each is 2 things sharing 1 image)

All **60×48** unless noted.

| filename | subject |
|---|---|
| `UkrPortrait_ControlledMine.png` | A controlled mine: a buried charge with a command cable running off-frame |
| `UkrPortrait_RebuildSite.png` | A rebuild site: rubble and a GLA-style rebuild hole with scaffolding |
| `UkrPortrait_AidDepot.png` | Aid depot: a warehouse with stacked crates and a Red-Cross-style relief canopy (no real logos) |
| `UkrCap_aid_P.png` | Aid depot *construction* icon: the same warehouse half-built, crane hook above |
| `UkrSNMig.png` | MiG in flight, three-quarter rear, afterburner lit |
| `UkrSSMigArmor.png` | The same MiG but showing reinforced/armoured airframe — visible plate patches on the fuselage |
| `UkrSUHeadquarters.png` | Headquarters building: the main HQ compound, flagpole, gate |
| `UkrSUPalace.png` | Palace: an ornate captured palace building, distinctly grander than the HQ |
| `UkrPortrait_Barracks.png` | Barracks: a long low troop hut with bunk beds visible through the door |
| `UkrCap_kazarma_P.png` | Barracks *construction* icon: the same hut with scaffolding and a partial roof |
| `UkrPortrait_Saper.png` | Sapper portrait: an engineer with a mine detector and wire cutters |
| `UkrPortrait_Strilets.png` | Rifleman portrait: a soldier with a modern rifle, helmet, chest rig |
| `UkrPortrait_Diversant.png` | Saboteur portrait: a figure in dark clothing with a suppressed weapon |
| `UkrPortrait_TrophyTeam.png` | Trophy team portrait: two soldiers beside a captured vehicle, one holding a recovery strap |
| `UkrPortrait_Bober.png` | Bober drone portrait: a low, wide, boat-shaped strike drone |
| `UkrPortrait_ReconDrone.png` | Recon drone portrait: a small catapult-launched UAV on its rail |
| `UkrPortrait_Liutyi.png` | Liutyi drone portrait: a long-winged one-way attack drone, distinct from the others |
| `UkrPortrait_Himars.png` | HIMARS: the launcher truck with the rocket pod raised |
| `UkrPortrait_HimarsMobile.png` | HIMARS on the move: same truck but pod lowered, wheels turned, clearly travelling |
| `UkrPortrait_Volunteer.png` | Volunteer: a civilian in a hoodie and jeans holding a rifle, untrained stance |
| `UkrPortrait_Mobilisation.png` | Mobilisation: a column of new recruits in mixed civilian/military kit, queueing at a table |
| `ukr_sci_repair.png` | Repair (science icon): a wrench crossed with a track link |
| `ukr_act_repair.png` | Repair (action icon): the same wrench but with motion lines / sparks, clearly an *action* |

---

## What to send back

One PNG per row, exact filename, exact size. If you cannot do one, say which and why — a missing file is
fine, a duplicate is not.

**Priority if you cannot do all of them:** Group 1 (9-cell science block), Group 3 (4 tanks),
Group 7 (3 general portraits). Those are the ones a player sees most and the ones most obviously broken.
