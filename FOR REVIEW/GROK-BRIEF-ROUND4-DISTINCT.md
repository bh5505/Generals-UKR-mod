# UKRAINEMOD - ICON ART PACK 5 (60x48 CELLS + 120x96 PORTRAITS)

You are drawing UI icons for a Command & Conquer: Generals Zero Hour total-conversion mod
called **UkraineMod**. The Ukrainian faction replaces the GLA. Everything below is measured
from the mod's own shipped art, not guessed, so please follow the numbers.

**There is exactly one job in this pack: draw 25 specific pictures.** Each one is a single
icon at a single exact pixel size. Nothing else in the mod needs art right now.

---

## 0. HOW THIS WILL BE CHECKED (read this before you start)

I will run a script over every file you deliver. A file fails if ANY of these is true:

1. **Fewer than 40 distinct colours.** I count pixels. Under 40 = rejected, no discussion.
   (Last round, 80 of 202 files came back as 4-12 colour flat tiles. That is the failure
   mode this rule exists to stop.)
2. **Any single colour covers more than 55% of the image.** A flat fill with an outline
   fails this. So does a "silhouette on a plain background".
3. **Two files are byte-identical.** I MD5 every file and compare all pairs.
4. **Wrong pixel size.** Not "close" — exact.
5. **Not opaque.** Alpha must be 255 everywhere. No transparency, no soft edges.

A crude drawing that has form PASSES. A clean flat shape FAILS. That is the whole bar.

---

## 1. WHAT "HAS FORM" MEANS (the only style rule that matters)

Look at any of the good icons in this mod and you see the same four things:

- **A lit face, a mid tone, and a shadowed face** on every solid object.
- **One light source, upper-left.** Highlights on the upper-left edges, shadow lower-right.
- **A darker outline around the silhouette**, not a black cartoon stroke — a desaturated
  darker version of the object's own colour, 1-2 px at this size.
- **A ground shadow** under the object: a soft dark ellipse, roughly centred, fading out.
  It is what makes a 60x48 icon sit on the button instead of floating.

**Background:** a dark neutral vignette, not a flat colour and not a sky.

- Top of the cell: dark warm grey-green around `#3A3D2E`
- Bottom of the cell: near-black around `#131511`
- Smooth vertical gradient between them, plus very fine grain (see §2).
- The subject sits in the lower two-thirds; the top of the cell is mostly empty dark space.
  That empty space is deliberate — it is where the game's own highlight/shadow overlays go.

**Palette.** The faction's art is olive/khaki metal against dark green-black. Measured from
the shipped icons:

| role | hex | where it goes |
|---|---|---|
| oliv e-dark (main hull shadow) | `#3A3D2E` | shadowed faces, undersides |
| olive mid (main hull) | `#5A5C42` | the largest lit surface |
| olive light (highlight) | `#86885F` | upper-left faces, edges catching light |
| steel | `#6E7276` | barrels, tools, tracks |
| steel light | `#9AA0A4` | barrel tops, cutting edges |
| ink (deep shadow / outline) | `#1A1B14` | silhouette outline, bores, gaps |
| flag blue (accent only) | `#0057B7` | a taped patch, a small panel, a lens |
| flag yellow (accent only) | `#FFD700` | a taped strip, one small marker |

**Blue and yellow are ACCENTS, not fills.** Across the shipped art they average **0.2% of
pixels each**. If more than about 4% of your icon is flag blue or flag yellow, it will look
like a flag sticker and will not match the rest of the set. Use them for a taped strip, a
lens, a small painted panel — never for a large surface.

**Value range.** Measured on the shipped 60x48 icons: the darkest 5% of pixels sit near luma
**15-22**, the median near **29-31**, and the brightest 5% near **110-115**. So: dark overall,
with a small number of genuinely bright highlights. Do not produce a mid-grey average icon.

---

## 2. TECHNIQUE

- Illustrate, do not photograph. Painted/rendered plastic-model look, like a 1990s strategy
  game icon.
- Model the subject in three dimensions in your head: it is seen from slightly ABOVE and
  three-quarters on, so you see the top surface AND two sides.
- Grain: very fine ±3 noise over the whole image. This is required — it is what stops a
  digital gradient from reading as a plastic sheet.
- At 60x48 an icon is tiny. **One clear silhouette beats three clever details.** If the
  subject has a feature you cannot show in about 6 pixels, leave it out and make the
  silhouette stronger instead.
- Naming: deliver PNG, 8-bit, RGBA, opaque, exactly the filename and size in the tables.

---

## 3. THE 8 SMALL ICONS — 60 x 48 px each

These appear on the build bar and the upgrade buttons the player clicks constantly. At
60x48 the subject should fill roughly 80% of the cell width.

**Note on three of them:** `UkrSURebel`, `UkrSAScout` and `UkrPortrait_Strilets` are the
cells that currently OWN their shared drawing (the rebel rifleman, the winged drone, the
rifleman portrait). **Do not redraw those three.** They already show the right subject. Every
other member of their group is in this list and needs its own drawing.

### 3.1 `UkrSUWorker.png` — 60x48 — construction worker

**Currently this button shows a rifleman.** It must be obviously a different person.

A construction worker in a winter jacket, standing, facing three-quarters left. Pale blue
hard hat (this is the single most important shape — make it read). Orange hi-vis vest over
an olive winter jacket. Gloves. Holds a pipe wrench down at his side, no rifle anywhere on
him. Muddy work trousers. The orange vest is the only strongly saturated thing in the cell.

Do NOT: give him a weapon, a helmet, camouflage, or a bandolier.

### 3.2 `UkrSUSaboteur.png` — 60x48 — saboteur

**Currently the same rifleman.** Must read as a different role at a glance.

A figure crouched low and turned away, dark charcoal hooded jacket with the hood up, face
mostly in shadow with only a sliver of jaw visible. A satchel charge held against the chest
with one hand — a fat canvas block with a visible seam and a detonator stub on top. Coiled
wire hanging from that hand. No rifle.

Do NOT: make him a ninja, give him a cloak, or make him identical to the rebel.

### 3.3 `UkrSUHijacker.png` — 60x48 — vehicle thief / hot-wire man

**Currently the same rifleman.** Must read as a different role at a glance.

A lean figure in a close-fitting dark knit cap, leaning forward toward an unseen vehicle
door on the left edge of the cell — you see only a suggestion of a door frame and window
edge. Bolt cutters held low in one hand, jaws open. Dark jacket, one shoulder patch in flag
blue. Weight on the front foot, reaching. No rifle.

Do NOT: show a whole car, or give him a weapon.

### 3.4 `UkrSASpGunship.png` — 60x48 — larger strike drone

**Currently the same winged aircraft as the scout.** Must be visibly a bigger, meaner machine.

A larger strike drone in three-quarter view from slightly above. Swept wings, twin tail
booms or a broad tail, a fatter fuselage. **One munition hanging under each wing on a pylon**
— these are the read; make them clearly visible dark cylinders with fins. Matte olive-grey,
darker and heavier than the scout. A shallow sensor turret under the chin.

Do NOT: make it the same silhouette as the scout with parts recoloured.

### 3.5 `UkrSUGPS01.png` — 60x48 — ground GPS / relay station

**Currently the same winged aircraft.** This is the most important subject to get right,
because it is NOT an aircraft at all.

A ground unit on a tripod: three splayed legs, a short mast, a small dish or flat antenna
panel tilted up, and a cable running down from the mast to a battery box sitting on the
ground beside it. Olive-green painted metal, weathered, a blue taped band on one leg.
Everything sits low and wide — the silhouette is a triangle of legs, not a wing.

Do NOT: put wings, a rotor or a fuselage on it.

### 3.6 `UkrSSScudStorm.png` — 60x48 — fixed heavy rocket battery

**Currently the button shows the bare background — no drawing at all.**

A fixed multi-tube launcher emplacement on a concrete pad. Five or six heavy tubes clustered
and angled up together, mounted on a squat armoured base, sandbags or a low blast wall to one
side, an ammo crate beside it. This is a structure, not a vehicle — no wheels, no cab.

Do NOT: make it a truck, or make it the same shape as the wheeled launcher.

### 3.7 `ukr_unit_recon.png` — 60x48 — recon drone build button

**Currently renders the bare background — no drawing at all.** This is the button a player
presses to build a reconnaissance drone, so it needs to read as a small quadcopter.

A small reconnaissance quadcopter seen from slightly below and three-quarters, hovering.
Four arms with visible rotors (blurred-disc suggestion is fine, do not draw four sharp
blades), a central body, and a **ball sensor turret slung underneath with a bright lens**.
Landing skids. Matte olive with a flag-blue taped arm.

Do NOT: make it a fixed-wing aircraft — that is the Scout's icon.

### 3.8 `ukr_upg_mig.png` — 60x48 — aircraft armour upgrade

**Currently renders the bare background — no drawing at all.** This is the upgrade that
improves the jet's survivability, so the subject is *protection on an airframe*, not a jet
in flight.

A single **delta wing from directly above** with a visible **patch panel bolted over one
section** — rivet dots, a slightly different tone, a raised edge — plus a few other small
scabbed repairs and a flag-blue taped strip. Behind the wing, a hint of intake and tail.
The point of the icon is "armoured airframe", so the patched area should be the brightest,
most detailed part of the cell.

Do NOT: draw a whole aircraft in silhouette, and do not copy the in-flight jet used for the
F-16 build button.

---

## 4. THE 17 PORTRAITS — 120 x 96 px each

These are the pictures in the info panel when a player selects a unit or a building. **They
are exactly twice the size of the small icons in each direction, so the same lighting and
palette rules apply — but you have 4x the pixels, so the subject can carry real detail:
panel lines, individual bricks, faces, weathering.**

Framing: the subject fills the frame, seen three-quarters on from slightly above, cropped at
the frame edges if need be. Same dark vignette background and ground shadow as the icons.

### 4.1 Infantry

Two of the four infantry portraits currently show **one** picture — a rifleman — and that
drawing has to stay with `UkrPortrait_Strilets`. (`UkrPortrait_Saper` also shares it but is
never displayed, so it is not in this pack.) These two must be genuinely different people,
not recolours.

| filename | subject | must be obvious at a glance |
|---|---|---|
| `UkrPortrait_Diversant.png` | **saboteur**, crouched in a doorway, hood up, face in shadow, a satchel charge and coiled wire on the ground beside him, a suppressed pistol at his thigh | hooded, crouching, no rifle, dark |
| `UkrPortrait_TrophyTeam.png` | **recovery crew**: TWO figures, one unhooking a tow chain from a captured burnt-out hull that fills the background, tools on the ground | two people + a wreck in shot |

### 4.2 Tanks (four vehicles, one drawing currently)

`UkrPortrait_T72` keeps the existing drawing: the shipped picture IS a T-72, so that one is
correct. The other three are different vehicles and must look like different vehicles —
different hull proportions and turret shapes, not one tank relabelled.

| filename | subject | distinguishing shape |
|---|---|---|
| `UkrPortrait_T64.png` | T-64, Ukrainian service | low rounded-cast turret, small road wheels clustered at the rear, a heavy brow over the gunner's sight, ERA blocks on the glacis, flag-blue taped band on the barrel |
| `UkrPortrait_Abrams.png` | M1 Abrams, supplied | tall slab-sided angular turret with a distinct rear bustle, wide tracks, large flat glacis, a distinctively big gun mantlet |
| `UkrPortrait_TrophyTank.png` | a **captured, damaged** hull | T-72 family shape but visibly knocked out: thrown track lying beside it, turret slightly askew, soot and rust streaks, a hatch hanging open, one road wheel missing |

### 4.3 Drones (three portraits, one drawing currently)

`UkrPortrait_Liutyi` keeps the existing winged drawing. The other two need their own.

| filename | subject | distinguishing shape |
|---|---|---|
| `UkrPortrait_Bober.png` | Bober ("beaver") loitering munition | a long slender delta wing with a **prominent straight tail fin**, a small pusher propeller at the very back, a single underslung payload — long and shark-like, viewed from the side above |
| `UkrPortrait_ReconDrone.png` | small quadcopter recon drone hovering | four arms and rotors clearly spread, a ball camera turret slung under the middle, landing skids — a cross/X silhouette seen from a shallow angle |

### 4.4 Buildings and home front

| filename | subject | must show |
|---|---|---|
| `UkrPortrait_ArmourPlant.png` | repair/armour workshop | an open-fronted industrial shed with a **rolled-up shutter over the door** and a vehicle nose visible in the bay, an overhead crane rail, a vehicle hull jacked up on the apron outside, a welder's sparks at the door, a spare road wheel leaning on the wall |
| `UkrPortrait_VolunteerCentre.png` | volunteer centre / recruitment office | a small-town civic building, plastered walls, a low-pitch roof, a **plain doorway with two people queuing outside** and a folding table by the door, a hand-painted sign board over the door (no readable text — use blocks of colour), sandbags at the base of one window, a flag pole |
| `UkrPortrait_Volunteer.png` | mobilisation / volunteer drive | a figure stepping forward with a raised arm and a duffel bag, seen from a low angle so they read as confident, other figures behind forming a loose queue, the volunteer-centre doorway behind them lit warm |

### 4.5 Vehicles and works

| filename | subject | must show |
|---|---|---|
| `UkrPortrait_HimarsMobile.png` | HIMARS on the road, launcher **stowed** | the same truck family as the existing HIMARS portrait but in a genuinely different configuration: the launcher pod lowered flat along the chassis, seen from the front three-quarters on a road, wheels turned as if manoeuvring, cab windows catching light. The existing drawing shows the pod ELEVATED, so the difference must be unmistakable |
| `UkrPortrait_RebuildSite.png` | fortification / rebuild site | a half-built concrete obstacle line: freshly poured anti-tank blocks, timber formwork still nailed around two of them, a cement mixer and a stack of rebar, a hazard diamond on a post, boot prints in mud |

### 4.6 Building info-portraits (the `UkrCap_*` cells)

These are the **info-panel** pictures for the command centre, the barracks and the supply
stash. Each currently reuses its own button cameo's drawing — and one button cameo
(`UkrCap_cc_P`) is the one that keeps that drawing. These two are **the same building as
their button**, so they are allowed to be similar, but an info-panel picture is a full
scenic frame, not an icon: draw **wider, establishing views** of the same structure with
surroundings (vehicles parked, personnel, fences, ground detail) at 120x96.

| filename | subject |
|---|---|
| `UkrCap_kazarma_P.png` | the barracks as a full compound: the long low two-storey block with flag-blue/yellow painted eaves bands, a parade apron in front, a truck and a stack of crates at one side, a sentry at the door |
| `UkrCap_aid_P.png` | the supply stash as a working depot: stacked pallets and crates under a lean-to, a forklift or hand truck, a queue of soldiers collecting boxes, tyre ruts in the mud |

### 4.7 Three more building info-portraits

The building-portrait group also contains the command centre, the officers' house and the
staff HQ — three different buildings sharing one picture. `UkrCap_cc_P` keeps the domed
headquarters drawing, so these three need their own structure.

| filename | subject | must show |
|---|---|---|
| `UkrPortrait_CmdCenter.png` | the command centre, establishing view | the domed building with flag poles at a wider distance: sandbagged emplacement at the gate, antenna mast on the roof, a staff car parked, cable runs on the ground, barrier blocks |
| `UkrPortrait_OfficersHouse.png` | officers' house | a **different** building from the headquarters: a two-storey brick house with a hipped roof, balconies, a walled garden, a staff car and a sentry at the gate — civic, not military |
| `UkrPortrait_Shtab.png` | staff HQ | a **different** structure again: a hardened command post — a low bunker half-buried in an earth berm, with a heavy door, camo netting over the entrance, a radio mast with guy wires, a map board visible through a slit window |

---

## 5. WHAT *NOT* TO DO

These are real regressions from previous rounds. Each one was rejected.

- **Do not deliver flat tiles.** A fill plus an outline is the single most common failure.
- **Do not deliver the same image under two names.** I hash every file.
- **Do not deliver a recolour of another file.** Moving the same silhouette and changing its
  hue fails the "recognisably its own thing" test even when the hash differs.
- **Do not add text, numbers, or watermark slogans.** No readable lettering anywhere — the
  mod supplies its own labels. Signs and banners should be blocks of colour.
- **No Soviet or Russian iconography.** No red stars, no hammer-and-sickle, no gold onion
  domes, no "Great Patriotic War" memorial styling. This distinction is the entire point of
  the mod. Ukrainian identity is the tryzub (trident), the blue/yellow flag, and Cossack or
  insurgent visual tradition.
- **No GLA colours.** No desert tan, no sand, no bright olive-drab toy green. The faction
  palette is the dark olive/steel in §1.
- **Nothing cheerful.** Grim, patched, improvised and battle-worn is correct for this faction.

---

## 6. DELIVERY

- PNG, 8-bit, RGBA, **alpha 255 everywhere**, exactly the filenames and sizes above.
- **25 files total: 8 at 60x48, 17 at 120x96.**
- One zip. Flat folder, no subdirectories.

### Checklist before you send — run it yourself

For each file:

- [ ] exact size (60x48 or 120x96), exact filename
- [ ] fully opaque
- [ ] 40+ distinct colours
- [ ] no single colour over 55% of the image
- [ ] has a lit face, a mid tone and a shadowed face
- [ ] has a ground shadow
- [ ] light from upper-left
- [ ] flag blue + flag yellow together under ~4% of pixels
- [ ] does not look like any other file in the pack
- [ ] would a player say "that's the thing" — or "that's a coloured blob"?

The last line is the real test. Everything above it is just how I will check it.

---

## APPENDIX - why this list is 25 and not 80, in case it helps

Of the mod's 203 defined icon cells, 54 are never displayed by anything — dead definitions
including all 10 rank badges and three 192x192 general portraits. Making art for those would
change nothing a player sees, so they are not in this pack.

The 25 above are the ones on screen: 5 that currently render as an empty background, and 20
that currently share a picture with a different subject. Fixing all 25 closes every
player-visible icon defect in the faction.
