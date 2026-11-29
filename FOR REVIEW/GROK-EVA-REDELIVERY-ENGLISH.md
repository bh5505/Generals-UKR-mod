# UKRAINE MOD — EVA RE-DELIVERY (5 lines)

**Supersedes the announcer section of `GROK-MEDIA-SPEC-COMPLETE.md`. Everything else in that file stands.**

**The language was wrong in the last delivery. These five lines must be ENGLISH, spoken with a Ukrainian
accent.** The previous delivery was correct in quality and wrong in language — that was a mistake in my
brief, not in your work.

---

# WHY THE LANGUAGE CHANGED

The five Ukrainian clips you produced were technically excellent: **1.964% energy above 3.6 kHz against the
old robotic set's 0.182% — a 10.8× improvement, and 0.88× of the retail announcer.** The quality work is
good and it carries over.

But the user's recorded instruction, from 27 November, is:

> *"something in English with a Ukrainian accent so you can understand what is being said."*

The announcer says "base under attack" dozens of times per match. **It has to be understood during a
firefight.** Authenticity in this faction is carried by names, imagery and mechanics — not by making the
announcer unintelligible.

**So: same voice, same delivery, same quality — different words.**

---

# THE FIVE LINES

| # | filename | say exactly this | delivery |
|---|---|---|---|
| **1** | `EvaUkr_BaseUnderAttack.wav` | **"Base under attack."** | Urgent but controlled. Slight downward push on "attack". **Do not shout.** Most-heard line in the game. |
| **2** | `EvaUkr_UnitLost.wav` | **"Unit lost."** | Flat, matter-of-fact, slightly regretful. Heard often; must not become annoying. |
| **3** | `EvaUkr_InsufficientFunds.wav` | **"Insufficient funds."** | Neutral, almost bored. Fires repeatedly. Bored is correct; irritated is wrong. |
| **4** | `EvaUkr_GeneralLevelUp.wav` | **"Promotion. General rank achieved."** | Confident, a small lift. A reward sound. |
| **5** | `EvaUkr_BuildingLost.wav` | **"Building lost."** | Same register as #2 but heavier. A building costs more than a man. |

**Say the words exactly as written. Do not add words, do not add a second sentence, do not repeat the line.**
One line per file, once.

---

# FORMAT — unchanged from the last delivery, which was correct

| parameter | value |
|---|---|
| container | **WAV, uncompressed PCM** |
| sample rate | **22050 Hz** |
| bit depth | **16-bit** |
| channels | **Mono** |
| duration | **0.8–2.0 seconds** |
| peak | **−3 dBFS** |
| padding | **none** — trim leading and trailing silence to under 30 ms |

**The last delivery got every one of these right.** Repeat it exactly.

**One thing to watch:** the TTS may loop or pad to fill a fixed length. The clips in the last delivery ranged
**9.6–49.9 seconds** in some takes because of this. **Each file must contain the spoken line once, then stop.**

---

# VOICE

- **Accent: Ukrainian / Eastern European.** The last delivery achieved "noticeable Eastern
  European/Slavic accent" and that was correct and desirable — keep it.
- **Register: male, or female if it carries better.** Either works; pick whichever sounds like a calm
  military announcer rather than a newsreader.
- **Delivery: calm, controlled, slightly detached.** Professional, not panicked.
- **No music, no reverb, no radio crackle, no sound effects.** The engine adds its own processing. A faint
  background thump was audible in one test take — remove it.
- **No whisper, no shout.**

---

# DELIVERY

```
delivery/
  eva/
    EvaUkr_BaseUnderAttack.wav
    EvaUkr_UnitLost.wav
    EvaUkr_InsufficientFunds.wav
    EvaUkr_GeneralLevelUp.wav
    EvaUkr_BuildingLost.wav
  NOTES.md
```

`NOTES.md` must state, per file: filename, produced by, licence, duration, peak dBFS, sample rate, and
anything unusual. **Same as last time — that part was right and it is why the last delivery could be
integrated at all.**

---

# WHAT HAPPENS WHEN THEY ARRIVE

1. Files go to `Data\Audio\Speech\English\`.
2. **All five filenames already exist** as `DialogEvent`s in `Speech\EvaUkrainian.ini` with `Volume = 90`.
   **Same filenames = no code change.**
3. Loudness is solved on this end — the last set was normalised from 36–42% FS up to 94.8–97.4% with zero
   full-scale samples, and the same procedure applies.
4. Pack and deploy, verified by SHA-256 against the shipped archive.

**So the contract is the same: exact filename, exact format, no silence padding.** Everything else exists on
this end.

---

# THE ONE-LINE VERSION

**Five WAVs, 22050 Hz / 16-bit / mono / under 2 seconds, English with a Ukrainian accent, calm military
announcer — "Base under attack.", "Unit lost.", "Insufficient funds.", "Promotion. General rank achieved.",
"Building lost." — each said once, no padding, peak −3 dBFS.**
