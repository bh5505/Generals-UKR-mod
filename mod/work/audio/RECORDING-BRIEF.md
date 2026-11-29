# RECORDING BRIEF — five voice lines, and (optionally) one tune

**For a human with a USB microphone. Total time: about ten minutes for the five lines.**
Written by `audio-lead`, 2026-11-29, as the purchase order behind the EVA decision in
`review-ring\AUDIO-LEAD-DORIAN.md` §8.6.

You do not need a studio. You do not need to read music. You need a quiet room, a USB microphone,
and a Ukrainian speaker for Part 1.

---

## WHY THIS EXISTS IN ONE PARAGRAPH

The shipped EVA is a text-to-speech synthesiser. Measured against the retail GLA EVA it has **10.88x
less energy above 3.6 kHz** and its unit sets are **0.92x separable** — a Strilets and a Volunteer
sound closer to each other than two takes of the same line. That energy is **absent from the source,
not buried in the mix**, so no amount of processing recovers it. **Five human lines fix more than a
hundred synthesised ones.** That is why this is a recording job and not a programming job.

---

# PART 1 — THE FIVE EVA LINES

## Who

**One Ukrainian speaker, in Ukrainian.** The EVA is the voice in the player's ear — the calm
announcer, female or male, either works. Do not use English for these five; the language is the
point.

> **If you only record one line, record #1 three times.** Line 1 is the most-heard line in the game.

## What to say

These are already the shipped Ukrainian texts. Read them as written; do not translate.

| # | Event | Ukrainian | Say it like |
|---|---|---|---|
| **1** | Base under attack | **«База під атакою»** | **Urgent but controlled.** This is the line that has to cut through gunfire. Slight downward push on «атакою». Do not shout. |
| **2** | Unit lost | **«Втрачено підрозділ»** | Flat, matter-of-fact, slightly regretful. You will hear this often; it must not become annoying. |
| **3** | Insufficient funds | **«Недостатньо коштів»** | Neutral, almost bored. It fires repeatedly. Bored is correct; irritated is wrong. |
| **4** | Strilets select | **"Yes, command?"** | **English**, and this one is a *soldier*, not an announcer. Relaxed, half a beat of confidence. **Read the note below — say this, not "Strilets here."** |
| **5** | HIMARS select | **"HIMARS here."** | **English**, crew voice, clipped and professional. `HIMARS` = HIGH-marz. |

**Note the language split — it is deliberate and it is not a mistake:**
- **#1–#3 are the EVA:** Ukrainian.
- **#4–#5 are unit barks:** English, spoken by a Ukrainian soldier. A slight Ukrainian accent is
  **correct and wanted** — this is a Ukrainian army answering in English, not an American.

### The sharing problem on #4 and #5 — read this before recording

I checked which unit actually hears each line, and **#4 is shared with a unit it does not describe.**
This is a real constraint on the script, not a trivia note.

| line | the voice event it plays | which units use that event |
|---|---|---|
| **#4** | `UkrRebelVoiceSelect` | **`UkrStrilets` (`Ukr-043`) AND `UkrPidryvnyk` (`Ukr-046`)** — a demolitions specialist |
| **#5** | `UkrScudLauncherVoiceSelect` | `UkrHimarsMobile` (`Ukr-058`) **and** `UkrInflatableHimars` (`Ukr-067`) — a decoy |

**So #4 must be a line that fits both a rifleman and a demolitionist.** That is why the script is
**"Yes, command?"** and not "Strilets here." — the unit named in the line would be wrong half the
time it plays, and nothing in INI can split them without a new voice event (a wiring job I would do
before you record, not after). **"Yes, command?" is correct for both and needs no follow-up work.**

**For #5, "HIMARS here." is safe** — both objects are HIMARS, one real and one an inflatable decoy,
and a crew voice saying "HIMARS here" is right for a decoy too.

If you would rather record "Strilets here, command.", **say so and I will build a separate voice
event for the Pidryvnyk first.** But that is a change to the mod, and the version that needs no
change is the one in the table.

## How, in the room

1. **Quiet room.** No fan, no fridge hum, no traffic. A bedroom with the door shut and a duvet
   behind you is better than a big room with reverb.
2. **Microphone about a hand-span from your mouth (15–20 cm), slightly off to one side** so
   plosives (`п`, `б`, `д`) do not pop. Do not speak directly into the grille.
3. **Record the room for 5 seconds first, saying nothing.** This is the noise floor and I need it
   to clean the takes. **Do not skip this.**
4. **For each line, record 3 takes.** Pause two seconds between takes. Do not stop and restart the
   recorder — I want one continuous file per line if possible.
5. **Do not normalise, compress, EQ, de-noise or "enhance" anything.** Whatever your recording app
   does to make it sound better, turn it off. I will do that work, and I need your raw file.
6. **Do not add reverb or "studio" effects.** Dry is correct.

## What to send

- **Format: WAV, 44 100 Hz, 16-bit, mono or stereo.** Not mp3, not m4a, not a phone voice memo if
  you can avoid it — those throw away exactly the top end that is already our problem.
- **Raw and unprocessed.** No fade-ins added, no silence trimmed off the ends.
- **File names:** `eva1_base_under_attack_take1.wav` … `take3.wav`, `eva2_unit_lost_take1.wav`, etc.
- **One `.txt`** listing who recorded it and the date, and whether you are willing to be credited.

## Levels — what to aim for

The shipped clips sit at **peak −0.2 dBFS, RMS −16 dBFS**. Do not try to hit that by eye; just:

- **do not clip.** If the meter touches the top and goes red, you were too loud — move back and
  redo that take. A clipped take is unusable and I cannot repair it.
- **aim for peaks around three-quarters up the meter** and let me raise it. Too quiet is
  recoverable; too loud is not.
- **the five-second room tone must not be silent-silent.** It needs to be real, recorded noise.

## What makes a take UNUSABLE (this is the important list)

I will reject a take, with no argument, if:

1. **It clips** — any flat top on the waveform. Unrecoverable.
2. **There is talking, music, a phone, a TV, a notification, a keyboard, or a dog in the
   background.**
3. **There is reverb** — if it sounds like a bathroom or a hall, it cannot be matched to the other
   clips.
4. **It was processed** — noise-reduced, normalised, compressed, or "enhanced" by an app. It has to
   match 43 other clips; I cannot match an unknown filter chain.
5. **It is the wrong language** — English for #1–#3, or an American accent for #4–#5.
6. **The wrong word is said.** `«підрозділ»` is a whole unit, not a person. `«коштів»` is funds
   (money), not "costs" in the abstract.
7. **It is a phone voice memo at 8 kHz** — that deletes the top end entirely, which is the one thing
   this recording exists to supply.

**A rejected take costs you nothing but a re-read.** Send everything; picking is my job.

---

# PART 2 — OPTIONAL: THE MUSIC (this is the higher-value ask)

**If you can do only one of Part 1 or Part 2, do Part 2.** The five voice lines are a patch; the
music is the thing the player hears for the whole match.

**The single best task is not a recording. It is one public-domain score.**

- Go to **IMSLP** (imslp.org) or **Wikimedia Commons**.
- Search **`hopak`** or **`kolomyika`**.
- Pick one with a clearly stated **public domain** or **CC0** licence.
- **Download the PDF** and put it in `mod\work\audio\source\`.

That is the whole job. A PD *score* removes the two questions I cannot answer by ear — whether the
mode is right and whether the metre is right — because a published transcription settles both
authoritatively. I can then render an honest performance of a real tune instead of inventing one.

**If instead you can get a real recording**, the spec is:

| | |
|---|---|
| Format | **44.1 kHz, 16-bit WAV**, stereo |
| Length | **90–150 seconds**, one tune, clean final cadence, **no fade-out** |
| Tempo / metre | **60–80 BPM in 2/4** |
| Instruments | solo or small group: **sopilka** (flute), **drymba** (jaw harp), bandura, violin, bubon (frame drum) |
| Licence | **CC0 / public domain ideal. CC-BY acceptable** (I will credit). **Unusable:** "free for personal use", YouTube rips, streaming rips — this is a redistributed package |
| Processing | none. No reverb, no EQ, no normalising. The room is part of it |

**If you would rather pay someone:** **£80–250** buys a solo sopilka player 90–120 s in 2/4 at
68–76 BPM, dry close mic, one WAV. That beats the synth outright and is the best money on this list.

**Cost to me of any of the above: under an hour.** The Dorian theme currently shipped is a competent
mock-up — the floor, not the ceiling. It gets retired without argument the moment a clean recording
or a PD score arrives. **I will not defend it on sunk cost.**

---

## What I will do with what you send

1. Check every take against the unusable list above and tell you which survived and which did not.
2. Trim, match levels to the existing 43 clips (peak −0.2 dBFS, RMS −16 dBFS), and convert to the
   engine's format (mono, 22 050 Hz, 16-bit).
3. Wire them through `Data\INI\Speech\EvaUkrainian.ini` and the voice INIs — lane L9, mine.
4. Re-measure the two numbers that justify this whole exercise: energy above 3.6 kHz, and
   separability between voice sets. **Before and after, reported.**
5. Tell you plainly if it did not work.

---

## Appendix — the other 38 EVA lines, if you want to do the lot

The five above are ranked by audible payoff per minute of your time. The full shipped set is 43
clips, all at peak −0.2 dBFS / RMS −16 dBFS, 1.03–2.40 s, and the Ukrainian texts are in
`mod\work\audio\gen-eva-tts.ps1` (the `'Event' = '\uXXXX…'` table). If you want to record all 43, the
rules above are identical and I would take them in the same format. **But five done well beats
forty-three done in a hurry**, because a session that is rushed produces takes that do not match each
other, and matching is the whole point.
