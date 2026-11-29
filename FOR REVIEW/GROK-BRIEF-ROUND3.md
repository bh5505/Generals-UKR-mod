# UkraineMod - ART OUTSOURCING BRIEF (round 3)

Thank you - your last pack fixed the two biggest problems. The science purchase panel
and the powers tray were completely blank in game and now they are the best art in the
mod. **All 198 UI icons in the game now have real tonal range and none are blank.**

This pack is the remaining imagery that is still not good enough. It is a much smaller
job than round 2, and it is the last thing standing between this mod and looking
finished.

---

## PRIORITY 1 - THE LOADING SCREEN (biggest single surface in the game)

**`ukr_ui_factionpage.png` - 799x599 pixels, opaque.**

This image fills the screen behind the loading bar and is reused as the score screen
background. Right now it measures 147 colours - it is the least detailed large surface
in the mod, and it is the FIRST thing a player sees when they start a match. A friend
loading into his first game sees this image and nothing else for ten seconds.

**What it should be:** a wide, atmospheric illustration of a Ukrainian defensive
position at dusk. Concretely:
- Foreground: a trench line or sandbagged emplacement, a soldier in silhouette
  watching the horizon, rifle across his knees
- Middle ground: a command post building with its blue-and-yellow dome, a tryzub
  emblem on the wall, generator cables and a radio mast
- Background: open steppe going to a low horizon, dusk sky with a warm band on the
  horizon fading to deep blue overhead, a few distant smoke columns
- Palette: the same olive/khaki military tones as your icons, with the Ukrainian
  yellow #FFD500 and blue #0057B7 reserved for the dome, the emblem and a flag
- **Rich, illustrated, painted**: this needs 400+ distinct colours. It is a large
  canvas and it is seen at full screen, so it can carry real detail and modelling.
- No text. No logos. No UI elements. Just the scene.

Deliver at exactly **799x599**, PNG.

---

## PRIORITY 2 - THE COMMAND BAR PLATE

**`ukr_cb_base.png` - 799x200 pixels, opaque.**

This is the metal plate that runs along the bottom of the screen behind every build
button. It measures 32 colours today, which is far too flat for a surface that occupies
a quarter of the screen for the entire match.

**What it should be:** a command-console plate, not a flat rectangle.
- Dark gunmetal steel with visible brushed texture and subtle vertical panel seams
- A bevel along the top edge catching light from above
- Faint scratches, wear, and oil smudges - this is field equipment, not a showroom
- A thin dark recessed channel running horizontally where the button rows sit
- Small yellow and blue accent marks at the left and right ends only, sparingly
- **Target 300+ distinct colours** - the wear and texture is where the detail lives

Deliver at exactly **799x200**, PNG. It must tile cleanly horizontally (the leftmost
and rightmost columns should be similar in tone, though not identical).

---

## PRIORITY 3 - MODEL SKIN TEXTURES (71 files, smaller individually)

These are the surfaces wrapped onto the 3D buildings and props in the game world. They
are seen at close camera zoom, so they need to read as real materials.

They are currently 3-19 colours each: flat fills with no grain, wear, or variation.
Each is a small square (128x128 or 64x64) and must **tile seamlessly** - the edges
must match so a repeated pattern shows no seams.

**The rule for every one of these: add surface texture.** Metal gets brushed grain and
rust at the edges; cloth gets a weave and dirt; sandbags get burlap texture and
stitching; signage gets chipped paint. Target **80+ distinct colours** in each.

### Sandbags and earthworks (128x128)
- `ukr_pmsandbags2.png`, `ukr_pmsandbags2_d.png` - burlap sandbags stacked, visible weave, dirt in the seams
- `ukr_arm_pmsandbags2.png`, `ukr_arm_pmsandbags2_d.png` - same, damaged version with a split bag and spilled sand
- `ukr_ccxsandbag.png` (256x256) - a larger sandbag wall section

### Crates and containers
- `ukr_arm_crate.png`, `ukr_arm_crate_d.png`, `ukr_arm_crate_s.png` - wooden ammunition crates, plank grain, stencilled markings, metal corner brackets
- `ukr_utcrate.png`, `ukr_utcrate_r.png`, `ukr_arm_utcrate.png`, `ukr_arm_utcrate_r.png` - wooden supply crates, roped

### Signage (128x64 - these are the signs on buildings)
- `ukr_arm_sgn1.png` through `ukr_arm_sgn5.png` and their `_d` / `_e` variants (15 files) -
  painted metal signs on a barracks wall: unit designations, warning stripes, a tryzub
  stencil. Chipped paint, rust streaks running down from the fixings.
- `ukr_arm_sign.png`, `ukr_arm_signp.png`, `ukr_arm_signw.png`, `ukr_arm_sign_d.png`, `ukr_arm_sign_e.png`
- `ukr_arm_sgnb.png`, `ukr_arm_sgnb_d.png`, `ukr_arm_sgnb_e.png`

### Metal and structure
- `ukr_ntmetalbits01.png`, `ukr_ntmetalbits02.png`, `ukr_arm_ntmetalbits01.png`, `ukr_arm_ntmetalbits02.png` - scrap metal plate, rust, bolt heads
- `ukr_arm_slat.png`, `ukr_arm_slat_d.png`, `ukr_arm_slat_s.png` - the welded slat armour used on the Cope Cages upgrade: rusted steel bars
- `ukr_bkx_bluetrim.png` - a painted blue steel trim strip with wear on the edges
- `ukr_bkx_shutter.png` - a corrugated metal roller shutter, dented and rusted
- `ukr_arm_utgrill.png`, `ukr_utgrill.png` - a metal ventilation grille, dark interior behind
- `ukr_arm_utcolumn.png`, `ukr_utcolumn.png`, `ukr_utcolumn_e.png`, `ukr_arm_utcolumn_e.png` - concrete column, aggregate visible, stains
- `ukr_arm_utdrkwall.png`, `ukr_utdrkwall.png`, `ukr_utdrkwall_ds.png` - dark masonry wall, mortar lines, damp patches
- `ukr_arm_utlilwall_es.png`, `ukr_utlilwall_es.png` (128x32) - a low wall strip, snow-dusted
- `ukr_utwallg_rs.png` - a grey wall with rain streaks
- `ukr_aametalwall_e.png` - damaged metal wall panel, buckled

### Cloth and soft materials (128x128)
- `ukr_utcloth.png`, `ukr_utcloth_e.png`, `ukr_utcloth2_d.png`, `ukr_utcloth2_e.png` - canvas tent or tarp: visible weave, folds, dirt at the bottom where it meets the ground
- `ukr_arm_utcloth.png`, `ukr_arm_utcloth2.png`, `ukr_arm_utcloth2_d.png`, `ukr_arm_utcloth_e.png` - the same canvas, damaged versions torn
- `ukr_arm_utwoodstake.png`, `ukr_utwoodstake.png` - wooden stakes/posts, grain, split tops

### Foliage and small props
- `ukr_wirey.png`, `ukr_wirey2.png` (64x64), `ukr_wirey1.png` - barbed wire coils on a transparent or dark field
- `ukr_lakedusk.png` (128x128) - a dusk reflection on water: gradient sky reflected, ripples
- `ukr_utgold.png` - a decorative gilded element (the dome trim), with age and tarnish
- `ukr_cbdamagebits01.png` - scattered debris ruble pieces
- `ukr_ccxtower.png` (256x256) - the command post tower, concrete and steel

---

## TECHNICAL RULES (unchanged, and strict)

- **Exact pixel size per file**, exactly as listed above.
- **Opaque** for UI art; the two wire textures may use transparency.
- **Tiling textures must tile seamlessly** - no visible seam when repeated.
- **PNG**, one file per name, filename exactly as listed (case-sensitive).
- One zip, same layout as before.

## DONE MEANS

- Loading screen at 400+ colours, reads as a finished illustration at full screen.
- Command bar plate at 300+ colours, reads as worn metal at full width.
- Every model texture at 80+ colours with visible material grain, and tiles cleanly.
- The whole set looks like one game, not a collage.
