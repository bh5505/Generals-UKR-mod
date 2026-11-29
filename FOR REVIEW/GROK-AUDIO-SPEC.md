# UKRAINE MOD — AUDIO PRODUCTION SPEC

**Give this whole file to Grok. Bring the produced files back unchanged. They are drop-in.**
Written 2026-11-29 against the shipped `v2.26a` build. Every format, filename and volume below was read
from the game files, not estimated.

---

# PART 0 — READ THIS FIRST (it prevents the whole job failing)

You are producing audio for a **2003 RTS game** (Command & Conquer: Generals — Zero Hour). The engine is
old, strict, and silently ignores files that do not match. Three rules decide whether this works:

1. **Exact filenames. Exact case. Exact folder.** The engine looks up files by name from a packed archive;
   one wrong character and it plays nothing, with no error.
2. **Exact format.** WAV files must be **uncompressed PCM**. MP3 must be **CBR** (not VBR). The decoder is
   from 2003 and rejects modern encoding features.
3. **Short clips, no silence padding.** Leading or trailing silence causes audible lag when the engine
   fires an event. Trim to the sound, not to a round number.

**Do not normalise everything to the same loudness.** This game expects dynamic range between events; the
volumes in Part 3 are calibrated against the retail mix. Flattening them makes the game sound wrong.

---

# PART 1 — MUSIC (2 files, the highest-impact item)

Two tracks. These play on the load screen and the score screen, and are the first and last thing a player
hears.

## 1.1 `UKR_Theme.mp3` — the main theme

| parameter | value |
|---|---|
| filename | **`UKR_Theme.mp3`** (exact, including case) |
| container | MP3, **CBR** (constant bitrate) — NOT VBR, NOT joint-stereo-with-issues |
| bitrate | **192 kbps** |
| sample rate | **44100 Hz** |
| channels | **Stereo** |
| duration | **90–150 seconds** |
| loudness | peak **at or below −1 dBFS** (0.89 full scale). Aim for −3 dBFS typical peak. |
| normalisation | **Do not** brick-wall limit. Leave headroom. |

## 1.2 `UKR_Score.mp3` — the score/credits theme

| parameter | value |
|---|---|
| filename | **`UKR_Score.mp3`** |
| container | MP3, **CBR**, 192 kbps |
| sample rate | **44100 Hz** |
| channels | **Stereo** |
| duration | **20–40 seconds** |
| loudness | same as above |

**It may be a shortened version of the theme, but it must not be the same file.** The shipped score track is
mode-neutral (only D, F, A) intentionally, so it cannot clash with the theme underneath it.

## 1.3 Musical direction — this is the part that makes it Ukrainian

The current theme was rewritten into the **Ukrainian Dorian idiom** and measured. Match or improve on it:

- **Mode:** Dorian. In D: **D E F G A B C**. The notes that make it Ukrainian rather than Balkan are
  **B natural (not B♭)** and **C natural (not C♯)**. A minor with a raised 6th is the sound.
- **Metre:** **2/4**, not 4/4. Strong accent on beat 1, lighter on beat 2. **A 4/4 with a backbeat on 1 and 3
  reads as Western pop and is the single most common way this goes wrong.**
- **Tempo:** **70–80 BPM**, felt in 2.
- **Phrasing:** **asymmetric.** Folk phrasing breathes in 3, 5, 7 bars, not in tidy 4-bar blocks. At least
  one phrase should be an odd length. **A perfectly square melody reads as a hymn, which is exactly what the
  first attempt sounded like** (97% stepwise motion, one leap in 35 intervals — measured, and wrong).
- **Melodic movement:** **at least 20% of intervals should be leaps**, not steps. Steps alone = chorale.
- **Instrumentation to evoke (real or sampled):** sopilka (wooden flute), drymba (jaw harp), bandura
  (plucked zither), tsymbaly (hammered dulcimer), plus low strings and light frame drum.
- **Mood:** resolute and forward-moving. Not mournful, not triumphant-jingoistic. Think "people who intend to
  win", not "funeral" and not "marching band".

**Explicitly avoid:** Russian/Soviet harmonic idiom (the harmonic minor with a raised 7th used in Soviet
war-film scoring), balalaika, military snare marches, and anything that sounds like a Hollywood trailer.

## 1.4 Licensing — do not skip this

**You must produce ORIGINAL audio, or audio you can prove is public-domain / CC0.** If you generate from a
model, say which model. If a sample library is used, it must permit redistribution inside a free game mod.

**Do not** use a recording you found online unless its licence explicitly permits redistribution. A takedown
on a mod for a LAN party is not worth it.

---

# PART 2 — EVA VOICE (the announcer)

**This is the voice that says "base under attack". It plays dozens of times per match and it is the single
most-heard audio in the game.**

## 2.1 Format — strict

| parameter | value |
|---|---|
| container | **WAV, uncompressed PCM** |
| sample rate | **22050 Hz** (do NOT use 44100 — the engine resamples badly) |
| bit depth | **16-bit** |
| channels | **Mono** |
| duration | **0.8–1.6 seconds** per line |
| peak | **−3 dBFS** (approximately 0.7 full scale) |
| padding | **none** — trim leading and trailing silence to under 30 ms |

## 2.2 Who speaks, and in what language

**One speaker. Ukrainian for the announcer lines.** The game's UI text is English, but the announcer speaks
Ukrainian — that is deliberate and is the point of the faction.

**Tone: calm, controlled, slightly detached.** A professional military announcer, not a panicked operator and
not a newsreader. Urgency is carried by the *words*, not by volume.

**Do not whisper, do not shout, do not add reverb or radio crackle.** The engine adds its own processing.

## 2.3 The lines — 5 required, in priority order

These are the five that matter most. **If you can only produce one, produce line 1 three times and pick the
best take.**

| # | filename | language | what to say | delivery |
|---|---|---|---|---|
| **1** | `EvaUkr_BaseUnderAttack.wav` | **Ukrainian** | **«База під атакою»** | Urgent but controlled. Slight downward push on "атакою". Do not shout. |
| **2** | `EvaUkr_UnitLost.wav` | **Ukrainian** | **«Втрачено підрозділ»** | Flat, matter-of-fact, slightly regretful. Heard often; must not become annoying. |
| **3** | `EvaUkr_InsufficientFunds.wav` | **Ukrainian** | **«Недостатньо коштів»** | Neutral, almost bored. It fires repeatedly. Bored is correct, irritated is wrong. |
| **4** | `EvaUkr_GeneralLevelUp.wav` | **Ukrainian** | Choose a natural Ukrainian phrase for "promotion" / "general rank achieved" | Confident, a small lift. This is a reward sound. |
| **5** | `EvaUkr_BuildingLost.wav` | **Ukrainian** | **«Втрачено будівлю»** | Same register as #2 but heavier. A building costs more than a man. |

**Note the language split carefully:** these five are the **announcer** and are **Ukrainian**. Part 4 below
is **unit voices**, which are **English with a Ukrainian accent**. Do not mix them up.

## 2.4 Optional — the remaining 38 announcer lines

If the five work well, the shipped set has 43 total. Ask for the full list before producing; do not invent
lines the game will never trigger. **The five above are the return on effort; the other 38 are polish.**

---

# PART 3 — UNIT VOICES (the barks)

These are the short responses when a player clicks a unit. **English with a Ukrainian accent** — a soldier
speaking English as a second language, not an American.

## 3.1 Format — identical to Part 2

**WAV, PCM, 22050 Hz, 16-bit, mono, 0.5–1.2 seconds, peak −3 dBFS, no padding.**

## 3.2 The events per unit

Each unit needs a small set. Use these exact filename stems (the engine's AudioEvent names):

| event | purpose | delivery |
|---|---|---|
| `VoiceSelect` | clicked / selected | short, "yes?" energy |
| `VoiceMove` | ordered to move | acknowledging, no argument |
| `VoiceAttack` | ordered to attack | harder, committed |
| `VoiceGuard` | ordered to hold | flat, obedient |
| `VoiceCreate` | unit finishes building | first words, slightly raw |
| `VoiceTaskComplete` | finished a job | satisfied |

## 3.3 Distinctiveness — this is the hard part and it was measured as failing

The shipped unit voices are **0.92× separable** — meaning two different units sound closer to each other
than two takes of the same line. **A player cannot tell a Strilets from a Volunteer by ear.**

**Fix this with casting and register, not with effects:**

- **Give each unit class a different physical register.** A conscript is young and light. A veteran is lower
  and slower. A vehicle crew is clipped and technical. A drone operator is flat and procedural.
- **Give each unit a different speaking rate.** Fast and eager vs slow and heavy is more distinguishable
  than pitch alone.
- **Use different speakers if possible** — even two voices across nine unit types beats one voice nine times.

**Do not** apply pitch-shifting to one recording to fake multiple speakers. It reads as effects, not people.

## 3.4 The two lines that are already correct — leave them alone

`ukrebcaa.wav` and `ukrebcab.wav` — *"Capturing the building."* / *"Flag going up!"* — exist and are wired
correctly. **Do not re-record them.** They are the reference for the accent you should match.

---

# PART 4 — DELIVERY

## 4.1 Folder structure — create exactly this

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
    <unitname>_VoiceSelect.wav
    <unitname>_VoiceMove.wav
    ...
  NOTES.md
```

## 4.2 `NOTES.md` — required, or the files cannot be integrated

For each file, state:

```
filename        : UKR_Theme.mp3
produced by     : <model / performer / library>
licence         : <CC0 | CC-BY | original | other — must permit redistribution>
duration        : <seconds>
peak level      : <dBFS>
sample rate     : <Hz>
anything unusual: <e.g. "generated then hand-edited", "recorded on a phone">
```

**A file without provenance cannot be shipped**, even if it sounds perfect.

## 4.3 Do not do these

- **Do not convert to OGG.** The engine does not read it.
- **Do not use VBR MP3.** Use CBR.
- **Do not deliver 44100 Hz WAVs for voices.** 22050 Hz, always.
- **Do not normalise the whole set to one level.** Part 2 and 3 are already levelled; match them.
- **Do not add silence to reach a round duration.**
- **Do not rename files to something "tidier".** The names are lookups, not labels.

---

# PART 5 — INTEGRATION ON THIS END (what happens when you return the files)

So you know what "plug and play" means concretely:

1. **Music** — files are copied to `Data\Audio\Tracks\`, and `UkrMusic.ini` already points at
   `Filename = UKR_Theme.mp3` and `UKR_Score.mp3`. **Same filenames = no code change.** Load and score
   screens pick them up immediately.
2. **EVA** — files go to `Data\Audio\Speech\English\`, and `Speech\EvaUkrainian.ini` already declares each
   `DialogEvent` with its `Filename` and `Volume = 90`. **Same filenames = no code change.**
3. **Unit voices** — wired through `Voice\UkrVoiceRollout.ini`. **Same filenames = no code change.**
4. **Then a pack and deploy**, which is 5 minutes, and a verification that the new bytes are in the shipped
   archive by SHA-256.

**So: filename + format + folder is the entire contract.** Everything else already exists on this end.

---

# PART 6 — THE SHORT VERSION, IF YOU ONLY READ ONE THING

| item | the three facts that matter |
|---|---|
| **Music** | MP3, **CBR 192 kbps, 44100 Hz, stereo, 90–150 s**, Dorian mode with **B natural and C natural**, **2/4 at 70–80 BPM**, asymmetric phrases, ≥20% leaps |
| **Announcer** | WAV, **22050 Hz, 16-bit, mono, ≤1.6 s**, **Ukrainian**, calm and detached |
| **Unit voices** | WAV, **22050 Hz, 16-bit, mono, ≤1.2 s**, **English with a Ukrainian accent**, different register AND rate per unit class |
| **Every file** | exact filename, exact case, **no silence padding, peak −3 dBFS**, and provenance in `NOTES.md` |

**The single highest-value item is `UKR_Theme.mp3`.** If the music is good, the faction stops sounding like a
reskin in the first ten seconds. Everything else is polish.
