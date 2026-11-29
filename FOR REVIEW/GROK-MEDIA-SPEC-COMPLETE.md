# UKRAINE MOD — COMPLETE MEDIA PRODUCTION SPEC

**Give this whole file to Grok. It covers everything: music, voices, and art.**
**Bring the produced files back unchanged — they are drop-in.** Written 2026-11-29 against shipped `v2.26a`
and read from the game files, not estimated.

There are **three jobs** in this file. They are independent — you can do one, two or all three.

| Job | What | Effort | Impact |
|---|---|---|---|
| **A** | Music (2 files) | medium | **highest** — the first ten seconds of any match |
| **B** | Voices (5 required, 38 optional) | low | high — the most-heard audio in the game |
| **C** | Art — 5 upgrade icons | low | medium — seen on every Arms Dealer / Barracks menu |

---

# PART 0 — THE THREE RULES THAT DECIDE WHETHER ANY OF THIS WORKS

The engine is from **2003**. It is strict and it fails **silently** — a wrong filename or format plays
nothing, with no error message, and nobody notices until someone loads the game.

1. **Exact filenames, exact case, exact folder.** These are lookups, not labels.
2. **Exact formats.** WAV must be uncompressed PCM. MP3 must be CBR, never VBR.
3. **No silence padding.** Trim to the sound. Padding causes audible lag when the engine fires an event.

**And do not normalise everything to one loudness.** The volumes in this spec are calibrated against the
retail mix. Flattening them makes the game sound wrong even if every file is technically correct.

---

# JOB A — MUSIC (2 files, highest impact)

## A.1 `UKR_Theme.mp3`

| parameter | value |
|---|---|
| filename | **`UKR_Theme.mp3`** |
| container | MP3, **CBR** (constant bitrate). NOT VBR. |
| bitrate | **192 kbps** |
| sample rate | **44100 Hz** |
| channels | **Stereo** |
| duration | **90–150 seconds** |
| peak | **at or below −1 dBFS**; aim −3 dBFS typical |
| limiting | **do not** brick-wall limit — leave headroom |

## A.2 `UKR_Score.mp3`

Same as A.1 except **duration 20–40 seconds**.

It may be a shortened arrangement of the theme but **must not be the same file**, and it should be
harmonically neutral so it does not clash with the theme underneath it.

## A.3 Musical direction — this is what makes it Ukrainian

- **Mode: Dorian.** In D: **D E F G A B C**. The defining notes are **B natural (not B♭)** and **C natural
  (not C♯)**. A minor with a raised 6th is the sound.
- **Metre: 2/4**, strong accent beat 1, lighter beat 2. **A 4/4 with a backbeat on 1 and 3 reads as Western
  pop — that is the single most common way this goes wrong.**
- **Tempo: 70–80 BPM**, felt in 2.
- **Phrasing: asymmetric.** Folk phrasing breathes in 3, 5, 7 bars. At least one phrase should be an odd
  length. A perfectly square melody reads as a hymn.
- **Movement: at least 20% of intervals should be LEAPS, not steps.** The first attempt was 97% stepwise
  with one leap in 35 intervals — measured — and it sounded like a chorale. Leaps are the fix.
- **Instruments to evoke:** sopilka (wooden flute), drymba (jaw harp), bandura (plucked zither), tsymbaly
  (hammered dulcimer), low strings, light frame drum.
- **Mood:** resolute and forward-moving. Not mournful, not jingoistic.

**Explicitly avoid:** Russian/Soviet harmonic idiom (harmonic minor with raised 7th), balalaika, military
snare marches, Hollywood trailer percussion.

## A.4 Licensing
**Original audio only, or provable public-domain / CC0.** If a model generated it, say which. If a sample
library was used, it must permit redistribution inside a free game mod.

---

# JOB B — VOICES

## B.1 Format — identical for both voice types

| parameter | value |
|---|---|
| container | **WAV, uncompressed PCM** |
| sample rate | **22050 Hz** — do NOT use 44100, the engine resamples badly |
| bit depth | **16-bit** |
| channels | **Mono** |
| peak | **−3 dBFS** (≈0.7 full scale) |
| padding | **none** — trim silence to under 30 ms |

## B.2 The announcer (EVA) — Ukrainian, 5 required

**One speaker. Ukrainian. Calm, controlled, slightly detached.** A professional military announcer — not
panicked, not a newsreader. **Do not whisper, shout, or add reverb or radio crackle.**

Duration: **0.8–1.6 seconds** each.

| # | filename | say | delivery |
|---|---|---|---|
| **1** | `EvaUkr_BaseUnderAttack.wav` | **«База під атакою»** | Urgent but controlled. Slight downward push on "атакою". Do not shout. **Most-heard line in the game — if you record only one, record this three times and pick the best.** |
| **2** | `EvaUkr_UnitLost.wav` | **«Втрачено підрозділ»** | Flat, matter-of-fact, slightly regretful. Heard often; must not become annoying. |
| **3** | `EvaUkr_InsufficientFunds.wav` | **«Недостатньо коштів»** | Neutral, almost bored. Fires repeatedly. Bored is correct; irritated is wrong. |
| **4** | `EvaUkr_GeneralLevelUp.wav` | a natural Ukrainian phrase for "promotion / general rank achieved" | Confident, small lift. A reward sound. |
| **5** | `EvaUkr_BuildingLost.wav` | **«Втрачено будівлю»** | Same as #2 but heavier. A building costs more than a man. |

**Language split — do not mix these up:** the announcer speaks **Ukrainian**. Unit voices (B.3) speak
**English with a Ukrainian accent**.

## B.3 Unit voices — English, Ukrainian accent

**English spoken as a second language by a Ukrainian soldier.** Not American, not British.

Duration **0.5–1.2 seconds** each. Same format as B.1.

Events per unit (these are the filename stems the engine looks up):

| event | purpose | delivery |
|---|---|---|
| `VoiceSelect` | selected | short, "yes?" energy |
| `VoiceMove` | ordered to move | acknowledging, no argument |
| `VoiceAttack` | ordered to attack | harder, committed |
| `VoiceGuard` | ordered to hold | flat, obedient |
| `VoiceCreate` | unit finished building | first words, slightly raw |
| `VoiceTaskComplete` | finished a job | satisfied |

### The measured failure these must fix

The shipped unit voices are **0.92× separable** — two different units sound closer together than two takes
of the same line. **A player cannot tell a Strilets from a Volunteer by ear.** Fix it with:

- **a different physical register per class** — conscript young/light; veteran lower/slower; vehicle crew
  clipped and technical; drone operator flat and procedural
- **a different speaking rate per class** — fast and eager vs slow and heavy separates more than pitch does
- **different speakers where possible**

**Do not pitch-shift one recording into nine voices.** It reads as effects, not people.

## B.4 Two lines already correct — do not re-record
`ukrebcaa.wav` and `ukrebcab.wav` — *"Capturing the building."* / *"Flag going up!"* — exist and are wired
correctly. **Use them as the accent reference.**

## B.5 Optional — the other 38 announcer lines
43 exist in total. The five above are the return on effort; the rest is polish. **Ask for the full list
before producing** — do not invent lines the game never triggers.

---

# JOB C — ART: 5 upgrade icons that currently wear retail GLA art

**These five buttons show another faction's artwork.** A player sees five American/GLA symbols in a Ukrainian
build menu. They are the last borrowed art in the game.

## C.1 Format

| parameter | value |
|---|---|
| container | **TGA**, uncompressed, 32-bit (24-bit acceptable) |
| size | **60 × 48 pixels** — exact, this is the upgrade-icon cell |
| orientation | **bottom-up** (`desc` byte `0x08`). Do NOT set the top-down bit `0x20`. |
| background | **transparent** where there is no object (alpha 0), opaque on the subject |
| palette | steel/blue-grey body, **gold `#c9a227`** and **yellow `#FFD500`** accents, dark ink outline |

**One object per icon, filling ~80% of the frame.** These render at 60×48 in the build menu — the shape must
read as a silhouette at that size. **Do not draw a scene.**

## C.2 The five icons

| # | filename | button (engine name) | what the player is told it is | draw |
|---|---|---|---|---|
| **1** | `ukr_upg_kombat_atgm.tga` | `Ukr_Command_UpgradeKombatAtgm` | **"Kombat ATGM"** — a Ukrainian anti-tank guided missile | **A tube-launched ATGM on its launch rail**, seen 3/4. Long slim tube, small optical sight block on top, tripod legs below. Not a rocket pod. |
| **2** | `ukr_upg_field_repair.tga` | `Ukr_Command_UpgradeFieldRepair` | **"Vehicle Workshops / Field Repair"** — a recovery team and workshop that restores damaged vehicles | **A wrench crossed with a track link**, or a tow hook + wrench. Mechanical repair, not a medical cross. |
| **3** | `ukr_upg_antidrone_netting.tga` | `Ukr_Command_UpgradeAntiDroneNetting` | **"Anti-Drone Netting"** — camouflage netting that defeats drones | **A taut net panel on two poles**, diamond mesh clearly visible, with one drone silhouette caught above it. |
| **4** | `ukr_upg_demolition_charges.tga` | `Ukr_Command_UpgradeDemolitionCharges` | **"Demolition Charges"** | **A satchel charge with a visible fuse and a small detonator box.** Not a grenade, not a mine. |
| **5** | `ukr_upg_capture_building.tga` | `Ukr_Command_UpgradeCaptureBuilding` | **"Capture Building"** | **A hand raising a small flag on a pole**, or a door being breached with a flag planted. Must read as *taking* a structure. |

**Lighting and framing must match the existing icon set:** single key light from upper left, dark plate,
one object centred. These sit beside icons that already follow that convention, and one icon in a different
style is more noticeable than a bad icon.

## C.3 Organisation

Put them in a folder `art/upgrades/` with the exact filenames above. **Do not add a background plate** — the
game draws the frame.

---

# PART D — DELIVERY

## D.1 Folder structure — create exactly this

```
delivery/
  music/
    UKR_Theme.mp3
    UKR_Score.mp3
  eva/
    EvaUkr_BaseUnderAttack.wav
    EvaUkr_UnitLost.wav
    EvaUkr_InsufficientFunds.wav
    EvaUkr_GeneralLevelUp.wav
    EvaUkr_BuildingLost.wav
  unit_voices/
    <unit>_VoiceSelect.wav
    <unit>_VoiceMove.wav
    ...
  art/upgrades/
    ukr_upg_kombat_atgm.tga
    ukr_upg_field_repair.tga
    ukr_upg_antidrone_netting.tga
    ukr_upg_demolition_charges.tga
    ukr_upg_capture_building.tga
  NOTES.md
```

## D.2 `NOTES.md` — required, or the files cannot be shipped

One block per file:

```
filename   : UKR_Theme.mp3
produced by: <model / performer / library>
licence    : <CC0 | CC-BY | original | other — must permit redistribution in a free mod>
duration   : <seconds>
peak level : <dBFS>
sample rate: <Hz>
notes      : <e.g. "generated then hand-edited", "recorded on a phone">
```

**A file without provenance cannot be shipped, even if it is perfect.** If a licence is unclear, say so and
it will be replaced rather than guessed at.

## D.3 Do not

- **Do not** convert to OGG — the engine does not read it.
- **Do not** use VBR MP3.
- **Do not** deliver 44100 Hz for voices — 22050 Hz always.
- **Do not** normalise the whole set to one level.
- **Do not** pad with silence to reach a round duration.
- **Do not** rename files to something tidier.
- **Do not** set the TGA top-down bit.

---

# PART E — WHAT HAPPENS WHEN THE FILES COME BACK

So "plug and play" is concrete:

1. **Music** → `Data\Audio\Tracks\`. `UkrMusic.ini` already says `Filename = UKR_Theme.mp3` and
   `UKR_Score.mp3`. **Same filenames = no code change.** Plays on load and score screens immediately.
2. **Announcer** → `Data\Audio\Speech\English\`. `Speech\EvaUkrainian.ini` already declares each
   `DialogEvent` with its filename and `Volume = 90`. **Same filenames = no code change.**
3. **Unit voices** → `Data\Audio\Sounds\`, wired through `Voice\UkrVoiceRollout.ini`.
4. **Upgrade art** → `Art\Textures\`, plus a one-line `MappedImage` change per icon on this end. **That part
   does need a small edit** — the icons are currently pointing at retail sheets, so five new image
   definitions get written. That is five lines and it is handled here.
5. **Then a pack and deploy** — 5 minutes — verified by SHA-256 against the shipped archive.

**So the contract is: filename + format + folder.** Everything else already exists on this end.

---

# PART F — IF YOU ONLY READ ONE THING

| job | the three facts that matter |
|---|---|
| **A music** | MP3 **CBR 192 kbps, 44100 Hz, stereo, 90–150 s**; **Dorian with B natural and C natural**; **2/4 at 70–80 BPM**, asymmetric, ≥20% leaps |
| **B announcer** | WAV **22050 Hz, 16-bit, mono, ≤1.6 s**; **Ukrainian**; calm and detached |
| **B unit voices** | same format, **≤1.2 s**; **English, Ukrainian accent**; different register AND rate per class |
| **C art** | TGA **60×48, 32-bit, bottom-up (`0x08`)**, transparent background, one object ~80% of frame |
| **every file** | exact filename and case, **no silence padding, peak −3 dBFS**, provenance in `NOTES.md` |

**Highest value for effort: `UKR_Theme.mp3`.** If the music is right, the faction stops sounding like a
reskin in the first ten seconds. Everything else is refinement.
