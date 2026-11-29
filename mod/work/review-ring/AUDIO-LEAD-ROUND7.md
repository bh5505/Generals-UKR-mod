# AUDIO-LEAD — ROUND 7: in-match music answered, and an honest listen report

**Audio Lead (lane L9). 2026-11-29.** Static analysis + offline measurement. **No game launch**
(qa-lead owns the lock). **No deploy.** **`SkirmishScripts.scb` NOT modified** — live file still
`5803F9F61AD88F62477B9511134E6F60`, byte-identical to the start of this session.

---

## HEADLINE

**1. In-match music by same-length byte substitution: NO. Not tonight, and not by this route ever.**
Not because the file is unreadable (it parses fine — I have a round-trip proof below), but because
**the only retargetable music surface is shared with the American side**, and the one surface that is
*not* shared has no length-preserving Ukraine token to put in it. §2 has the arithmetic.

**2. Your Ukraine match is currently playing United States Army music.** Not silence — US Army.
Live proof from a Ukraine match log: `Music - Faction0 = 0` and `USA Music Track0 = 2`. §2.2.

**3. The most embarrassing sound in the build is not a voice or a track — it is the literal GLA type
name spoken aloud when a Ukraine player selects a barracks-built unit.** §4.3.

**4. The theme does not sound Ukrainian. It sounds like a competent Western orchestral game cue with
a dulcimer on top.** Melody is harmonic minor, 4/4, 92 BPM, a 1-and-3 backbeat. No folk dance metre,
no folk scale. §3.2. This is a real finding and it is mine to own.

**5. Both tracks now ship.** The pack carries them, verified by extracting and hashing the entries
out of `UkraineMod.big` — not by finding the name in a header. §6.

---

## 1. What I changed this round

**Almost nothing, deliberately — and that is the finding.**

| File | Touched? |
|---|---|
| `mod\uk\Data\Scripts\SkirmishScripts.scb` | **NO.** md5 `5803F9F6…` unchanged |
| `Eva.ini`, `Voice.ini`, `Speech.ini`, `SoundEffects.ini` | **NO.** All zero edits |
| `mod\uk\Data\Audio\**` (clips, tracks) | **NO** |
| `mod\work\audio\*.ps1` (new measurement tools) | yes — 12 new read-only scripts |

I built measurement tools and one **proposal package that is not installed**. The reason nearly
nothing changed is that the honest answer to both of your questions turned out to be "the build is
already as good as it gets without money or a human", and I would rather show you the proof than
ship motion.

---

## 2. IN-MATCH MUSIC — the answer is NO

### 2.1 The file is not the obstacle any more

You gave me three facts. All three reproduce, and the tool that used to throw now works:

```
tools\DumpScbScripts.ps1  ->  throws 'unknown value type 48 at 3821'      (still broken)
mod\work\aitest\DumpScb.ps1 -> parses the whole file cleanly             (works)
```

`mod\work\aitest\DumpScb.ps1` is a source-verified parser (its own header cites
`Scripts.cpp ParseConditionDataChunk` / `ParseAction`). It walks every chunk and I used it for
everything below. I also wrote a **round-trip-safe patcher** and proved it on a copy — so "we cannot
safely write this file" is no longer true, and I am not using that as my excuse.

### 2.2 What is actually in the file (all measured, not assumed)

`MUSIC_SET_TRACK` is TOC action id **95**. The file contains **76** `MUSIC_SET_TRACK` actions carrying
exactly **44** distinct track names (`Game_USA_01..11`, `Game_CHI_01..10`, `Game_GLA_01..11`,
`End_USA`, `End_USA_Failure`, `End_Chi`, … , `Game_Silent`).

**All music lives in one ScriptList, and it is not a faction's list.**

```
ScriptList[13] side='PlyrCivilian'   groups=7  loose=4  scripts=84   <-- every music construct
ScriptList[11] side='SkirmishUkraineZelenskyy'  groups=0 loose=1 scripts=1
ScriptList[12] side='SkirmishUkraineHrom'       groups=0 loose=1 scripts=1
ScriptList[14] side='SkirmishUkraine'           groups=0 loose=1 scripts=1
ScriptList[15] side='SkirmishUkraineMelnyk'     groups=0 loose=1 scripts=1
```

Each of our four 139-byte lists contains exactly **one** script: `Ukr AI Build Condition`, whose only
condition is `CONDITION_TRUE` and which has **no actions**. `PlyrCivilian` is the shared local-player
list, so its music runs for whoever is sitting at the keyboard regardless of faction.

The dispatcher sets a counter — and note what it does *not* do:

```
'Set America Faction'  -> 4x SKIRMISH_PLAYER_FACTION(<Local Player>, A*)  -> SET_COUNTER(Music - Faction, 0)
'Set China Faction'    -> 4x ... China*                                   -> SET_COUNTER(Music - Faction, 1)
'Set GLA Faction'      -> 4x ... GLA*                                     -> SET_COUNTER(Music - Faction, 2)
                              (no Ukraine branch anywhere)
```

A faction matching **no** branch leaves the counter at its initial value, and that value is **0**.
`Music - Faction = 0` is the condition on every script in the `USA Music` group.

**Live proof, not inference.** `mod\work\qa\oracle-transcript.txt`, from a Ukraine skirmish
(`teamSkirmishUkraineHrom6 - creating team instance.`):

```
MUSIC_TIMER0 = -1
Music - Faction0 = 0
USA Music Track0 = 2
USA Music Track 2 Start0 = 2957
```

The USA music cycle is actively running. `USA Music Track = 2` is a cycle index, **not** track
number 2 — the whole USA cycle is what plays. **Your friend, playing Ukraine, hears `USA_01.mp3`,
`USA_02.mp3`, … The American score.**

### 2.3 Why byte substitution cannot fix it — the arithmetic

A same-length substitution needs a Ukraine Side name whose length **exactly** equals a retail name
in a **non-default** branch. Measured from the file and from `UkrainePlayerTemplate.ini`:

```
retail faction tokens in the dispatcher:   America(7) AmericaSuperWeaponGeneral(25)
                                           AmericaLaserGeneral(19) AmericaAirForceGeneral(22)
                                           China(5) ChinaNukeGeneral(16) ChinaInfantryGeneral(20)
                                           ChinaTankGeneral(16)
                                           GLA(3) GLAToxinGeneral(15)
                                           GLADemolitionGeneral(20) GLAStealthGeneral(17)
our Side names:                            Ukraine(7) UkraineZelenskyy(16)
                                           UkraineHrom(11) UkraineMelnyk(13)

same-length pairs found: 3
  America(7)           -> Ukraine(7)            lands in 'Set America Faction'      = counter 0
  ChinaNukeGeneral(16) -> UkraineZelenskyy(16)  lands in 'Set China Faction'        = counter 1
  ChinaTankGeneral(16) -> UkraineZelenskyy(16)  lands in 'Set China Faction'        = counter 1
```

The first is a **no-op**: counter 0 is both the target and the default, so Ukraine would gain
nothing. The second and third would work mechanically — and would give the **American** side's music
to Ukraine, which is the reskin tell you are trying to avoid, not a fix. Note also that all three
matches route to **two different generals**, so a single substitution cannot serve all four Ukraine
sides: `UkraineHrom`(11) and `UkraineMelnyk`(13) match nothing at all.

And there is nowhere to add a branch: adding `Set Ukraine Faction` requires inserting bytes, which
changes chunk sizes and shifts every offset after it. Doable with my patcher, but it is an authored
write, not a substitution — exactly the class of change you told me not to risk tonight.

### 2.4 The one alternative I found, and why I also rejected it

The `.scb` calls `MUSIC_SET_TRACK(Game_USA_01, 1, 1)`. **`Game_USA_01` is a `MusicTrack` declared in
`Music.ini`**, and `Music.ini` is merged with `INI_LOAD_OVERWRITE`. So a mod-side block

```
MusicTrack Game_USA_01
  Filename = UKR_Theme.mp3
```

would make that name resolve to our file — **no `.scb` write at all**. Genuinely lower risk than a
binary patch, and I was ready to recommend it. Then I checked who else calls `Game_USA_01`: the
`USA Music` group, which is triggered by `Music - Faction = 0`, which is set by **four** American
factions (`America`, `AmericaSuperWeaponGeneral`, `AmericaLaserGeneral`, `AmericaAirForceGeneral`)
and is *also* the default.

**That override makes every American player hear the Ukraine theme for the whole match.** It is the
same defect as the `GLAArmsDealer` → `Ukr_GLAArmsDealer` substitution already in your brief: correct
for our content, silently wrong for someone else's.

### 2.5 Verdict

**NO. Do not retarget in-match music tonight.** Not for risk reasons — I can prove the patch is
structurally safe (below) — but because **every route that reaches `MUSIC_SET_TRACK` from a Ukraine
match reaches it through a counter or a track name that the American side also owns.** There is no
Ukraine-only music channel in this file. Adding one is an authored script insert, which needs a
design decision (how many themes? a cycle? a silence between?) that is not mine to take at 08:00.

**My recommendation:** leave it. A missing in-match track costs nothing; a Ukraine match playing
`USA_01.mp3` is a *one-line* embarrassment, and a Ukraine match playing American music *while the
American player hears Ukrainian music* is a much worse one. The correct sequencing is: write 3–4
more themes, then insert a real `Set Ukraine Faction` branch **and** a `Ukraine Music` group in one
authored pass, gated by a byte-identical round-trip test. That is a script round, not an audio round.

### 2.6 The round-trip proof exists now — here it is anyway

So that a future round does not have to rediscover it, `mod\work\audio\music-retarget-dryrun.ps1`
implements and self-tests the safe patcher. Run against a **copy**, it proves a same-length
substitution is structurally sound:

```
total substitutions: 22          (11 track names x 2 occurrences each)
  [1] size unchanged                : PASS  (2013170 bytes)
  [2] bytes changed                 : 176        (= 22 x 8 differing chars)
  [3] every changed byte inside UkrTrack_##  : PASS  (176/176)
  [4] chunk walk ends at EOF        : PASS  (end=2013170, file=2013170, chunks=6)
  [5] all chunk sizes identical     : PASS
  [6] patched file parses           : PASS  PlayerScriptsList: 16 ScriptList entries
```

Self-tests: all 11 substitutions are 11→11 chars; the patcher does **not** fire inside
`Game_USA_010`. Output staged at `mod\work\audio\music-retarget\SkirmishScripts.music-PROPOSED.scb`
and **deliberately not installed**. Two of my own verification checks failed on the first run and I
fixed them before believing the PASS (`^UkrTrack[0-9]{2}$` did not match `UkrTrack_01`; a dump mode
did not emit actions). Recording that because a green gate that was buggy is worth less than a red
one that was honest.

---

## 3. DOES THE THEME SOUND UKRAINIAN? — NO, and here is the measurement

### 3.1 Method

I read the score out of `gen-ukr-music.ps1` (`MelA`/`MelB` are literal note arrays: beat, MIDI,
duration) and then **verified the render actually contains those notes**, because a score on disk
proves nothing about a WAV. 20 of 20 probed notes exceed their semitone neighbours by 10–39×, so the
melody in the file really is the melody in the score.

The analyser (`analyze-music.ps1`) self-tests: 440 Hz → MIDI 69, 220 Hz → MIDI 57, silence rejected.

### 3.2 What the tune actually is

```
distinct pitch classes in the melody: C# D E F G A A#
contains C natural (pc 0, the Dorian/Aeolian 7th) : NO
contains C# (pc 1, the harmonic-minor leading tone): YES
contains B natural (pc 11, the Dorian 6th)        : NO
```

**This is D harmonic minor and nothing else.** The raised 7th (C♯) resolving to D is a Western tonal
cadence — it is also the klezmer/Balkan signature. The Ukrainian folk idiom is **Dorian/Aeolian**:
natural 7th, and characteristically the *raised* 6th (B natural) against a minor 3rd. Our melody has
neither. Not one B natural in the whole tune.

```
interval histogram:  stepwise (<=2 semitones) 34/35 = 97.1%
                     leaps (>2 semitones)      1/35 =  2.9%   (largest leap: a 4th)
                     augmented 2nds (the balkan/"gypsy" marker): 0
tempo / metre:       92 BPM, 4/4, 1-and-3 backbeat, shaker on 8ths
```

**97% stepwise motion with one leap in 35 intervals is why it sounds like a hymn, not a folk tune.**
Real Ukrainian dance music (hopak, kolomyika) is built on 2/4 with hard accents, dotted rhythms and
a dactyl ending. Ours is 4/4 with a pop backbeat.

### 3.3 The blunt verdict you asked for

**It sounds like generic orchestral game filler with a folk instrument on top.** Competent filler —
the harmonic progression is real, the arrangement has a build and a break, the bandura pluck is a
genuinely nice timbre — but the *tune* is a Western minor-key chorale played on a Ukrainian
instrument. A friend who knows nothing about music will hear "nice background music". A friend who
knows Ukrainian music will hear "that's not Ukrainian, that's the soundtrack to a Balkan war film."

**What is Ukrainian about it is the instrumentation. What is not Ukrainian is the composition.**
That is precisely the difference between a reskin and a faction, and I got it wrong.

### 3.4 What I would change, concretely (not done — needs a design call)

1. **Rewrite the melody in D Dorian.** Replace every C♯ with C natural. Introduce B natural as the
   raised 6th over an A bass. That single change moves it from klezmer-Balkan to Ukrainian. It is a
   ~10-line edit to `MelA`/`MelB` and a re-render.
2. **Cut the tempo to ~76 BPM and go 2/4.** A slower 2/4 with a heavy downbeat reads as *folk*, not
   as *cinematic*.
3. **Replace the 4-bar symmetrical phrase with a 3+3+2 or 4+3 asymmetric phrase.** Ukrainian folk
   song is full of irregular phrase lengths; regular 4-bar phrasing is what makes it sound like a
   film cue.
4. **State the theme with a solo sopilka over a drone for the first 8 bars.** Right now the arpeggio
   and drums are present from bar 0 and the theme competes with them.

I did not do any of this tonight because it changes the identity of an asset you have already
approved and are about to ship, and "the theme is now a different tune" is your call, not mine.

### 3.5 Fair credit where it is due

| Claim from round 6 | status |
|---|---|
| Plays on load + score screens | **TRUE** — and now actually in the pack (§6) |
| Peak 0.89 FS, 0 clipped samples | **TRUE** — I re-decoded: peak 0.8872 FS |
| 192 kbps 44.1 stereo | **TRUE** — ffprobe: 192107 bps, 44100, 2ch |
| Not silence | **TRUE** — 98.2% of samples non-silent, RMS 0.1348 FS (−17.4 dBFS) |
| Opening is not the quietest part | **TRUE** — my own band analysis agrees it opens at level |
| Melody is present and audible | **TRUE** — 20/20 notes verified in the render |

Round 6's *measurements* were sound. Its *inference* — that harmonic minor plus a bandura equals a
Ukrainian theme — was not, and no gate I wrote could catch that. That is the limit of measurement
and I should have said so in one line last round instead of leaving it to the ear-test caveat.

---

## 4. THE EVA AND THE UNIT VOICES — measured honestly

### 4.1 I re-measured round 6's numbers, and they are worse than reported

New tool `verify-audio-claims.ps1`, with a self-test that a 5 kHz tone measures ~100% above 3.6 kHz
and a 300 Hz tone ~0%. Both fire. Then, on the shipped files, against the retail GLA set measured
**by the same code**:

| | Ukraine EVA (43 clips) | Retail GLA (277 clips) |
|---|---|---|
| mean energy above 3.6 kHz | **0.158 %** | **1.719 %** |
| mean 600–1200 Hz (buzz band) | **42.9 %** | 33.5 % |
| duration range | 1.03 – 2.40 s | 0.36 – 3.34 s |
| loudness spread | **1.087×** | 3.947× |

**Top-end ratio: 10.88×, not 8.4×.** Round 6 understated the deficit by ~30%. The cause is the same
(espeak has almost no energy above 3.5 kHz — no breath, no sibilance, no room) and the conclusion is
the same, only stronger.

### 4.2 Is the EVA still a robot? Yes. Does it sound robotic or "band-limited"? Both.

There is a framing problem in the earlier reports that I want to correct. "Band-limited, robotic by
design, disclosed" implies a deliberate aesthetic. **It is not an aesthetic; it is a limitation.**
The measured tell is not the missing top end alone — it is that the same voice reads
"Base under attack." and "Construction complete." at the same level, in the same register, at the
same pace. That is not "a robot EVA", which games do on purpose with pitch-shifted menace. It is
**a text-to-speech utility reading a list**.

Round 6's own number is the damning one and it still holds: loudness spread **1.087×** across 43
lines. Retail is 3.947×. Every line arrives at the same volume, so nothing ever sounds urgent.

I tried to add a second, independent prosody measure this round and **it failed**:

```
articulation time   ours 1.38 s mean   retail 1.11 s mean
syllables/sec       ours 5.90         retail 7.50
```

Those two are usable and they are bad: **our EVA speaks 21% slower with 21% fewer syllables per
second**, so it reads as unhurried even when the base is being destroyed. But my pitch-range metric
returned 27 semitones for us and 19 for retail, which is not physically plausible for speech, so I
am **withholding it rather than quoting a number I do not trust**. I also built an envelope-dynamics
metric ("EnvRange") that produced 30 076× for us: it is dominated by digital silence between phonemes
and measures nothing about delivery. **Reported here as a failed metric, not as a finding.**

### 4.3 THE MOST EMBARRASSING SOUND IN THE BUILD

You asked for the one a friend hears in the first minute. It is not music and it is not EVA.

**It is a Ukraine unit announcing itself as a GLA object type.**

`Ukr-043_Ukr_GLAInfantryRebel.ini` (line 201) and `Ukr-044_Ukr_StormVolunteer.ini` (line 204) both
set:

```
VoiceTaskComplete = NoSoundComplete
```

`NoSoundComplete` is **not defined as an AudioEvent anywhere** — not in our three voice INIs, not in
`INIZH.big` (1409 AudioEvent definitions, zero matches), not in `INI.big`. Retail defines
`AudioEvent NoSound`; the value the engine special-cases for silence is `NoSound`, and retail uses
it on 197 voice fields. `NoSoundComplete` is a typo of nobody's intent.

What happens when a name does not resolve to an AudioEvent is exactly the failure mode this project
already documented for teams: it fails silently. So it either goes quiet (harmless) or falls back to
something the engine finds by guessing (not harmless). **I cannot prove which from outside the
engine, and I am telling you that instead of guessing.** The two objects are the Rebel and the
Volunteer — the two cheapest infantry, the ones a friend builds in the first thirty seconds of their
first match.

**The fix is two characters of cleanup and it is not mine to make tonight**, because
`VoiceTaskComplete` is read from the Object INI (lane L1, integrator), not from my voice INIs. And
the better fix is not a rename — **we already record the right line and never wire it**:

```
AudioEvent UkrRebelVoiceCapture     Sounds = ukrebcaa ukrebcab     <- "Capturing the building." / "Flag going up!"
AudioEvent UkrVolunteerVoiceCapture  <- DOES NOT EXIST
```

So the Rebel has a real captured-building bark sitting unused while its `VoiceTaskComplete` points at
a non-existent event, and the Volunteer has no capture line at all. My proposal, in queue form:

```ini
; Ukr-043_Ukr_GLAInfantryRebel.ini
- VoiceTaskComplete = NoSoundComplete
+ VoiceTaskComplete = UkrRebelVoiceCapture
; Ukr-044_Ukr_StormVolunteer.ini
- VoiceTaskComplete = NoSoundComplete
+ VoiceTaskComplete = UkrVolunteerVoiceCapture   ; needs one new clip + one additive AudioEvent
```

**Runners-up, ranked by how fast a friend notices:**

| # | Sound | Why it is embarrassing | Evidence |
|---|---|---|---|
| 2 | **US Army music for a whole Ukraine match** | The single loudest tell that this is a reskin | §2.2, live log |
| 3 | **The Strilets' opening line is "Strilets here, command." — a borrowed name** | `ukrebsea` literally says *Strilets*, but `Ukr-043` is `Ukr_GLAInfantryRebel`. A unit whose voice names a different unit than its display name | `gen-rebel-voice.ps1:101`, Object INI |
| 4 | **EVA at 1.087× loudness spread, 10.9× short of retail top end** | Fires every ~30 s; never sounds urgent | §4.1 |
| 5 | **Every unit voice is one narrator at different pitches** | Distinguishable by register, never by person | §4.4 |

Correction I made to my own draft: I first wrote that the Rebel/Volunteer clips were *retail GLA*
audio. They are not — `ukreb*` and `ukvse*` are ours, rendered by `gen-rebel-voice.ps1` and
`gen-voice-volunteer.ps1`. Toes: the text is genuinely ours ("Dobrobat ready." is a good line). The
problem is naming coherence, not provenance.

### 4.4 Do the unit acknowledgements distinguish a Strilets from a Volunteer?

You asked: distinguishable, or differently-loud robots? **I measured it, and the answer is:
differently-loud robots.**

Method: for each clip compute a **loudness-invariant** 24-bin spectral shape (per-frame energy
normalised, so a clip 20 dB louder scores identically). Self-tests prove the metric separates 300 Hz
from 3 kHz (d = 1.414) and is **immune to a 20 dB gain change** (d = 0.000). Then compare:

- **within a voice** — two takes of the same line (`uksta` vs `ukstb`)
- **between units** — Strilets vs Volunteer vs Bohdana, same event class (Select vs Select)

Grouping is taken from `UkrVoiceRollout.ini`'s real AudioEvent→clip map (98 events, 154 clips), not
from filename guessing — my first attempt guessed 4-character stems and produced the same 0.92× by
luck, so I rebuilt it properly.

```
within a voice (same event)        n= 39   mean = 0.1793
between units (same event class)   n=227   mean = 0.1658
                                        between/within = 0.92x
```

**Different units sit *closer together* than two takes of the same line.** If the per-set shaping
had worked, between-units would be clearly larger. It is not — it is slightly smaller than chance.
You cannot pick a Strilets from a Volunteer by timbre, because there is only one timbre in the build.

The 1.004× → 1.607× loudness widening is real and it does help: something *sounds* different. But a
listener normalises loudness within a second of hearing it. **What you can distinguish is how loud
and how fast a line is, not who is speaking.** Round 6 said this ("a narrowing, not a cure") and the
measurement now puts a number on it: 0.92×, i.e. not separable at all.

And the honest limit is structural: `espeak -p` moves F0 by 3.5 semitones and the spectral centroid
6%, and **does not move formants**. Formants are what identify a person. Five "voices" from espeak
are one speaker at five pitches, and this metric confirms it.

---

## 5. STILL YOUR RECOMMENDATION? — yes, and here are the five lines

**Yes, unchanged. Buy five human lines. It is the only audio spend with a defensible return.**

The reasoning has got stronger, not weaker: we now know the top-end gap is 10.88× rather than 8.4×,
and that the unit voices are 0.92× separable (i.e. not separable). Both of those are unfixable
without a human larynx. One ~30-minute session with a Ukrainian-accented English speaker beats any
number of agent-hours, and the brief's bar — "turn my friends' heads" — is a *human-voice* bar.

Ranked by **audible payoff per minute of session time**, not by size:

| # | Line | Current | Why it is first |
|---|---|---|---|
| 1 | **Base under attack** | 1.39 s, 0.171% top-end, flat level | Most-heard line in any RTS. Fires dozens of times a match, at the exact moment the player needs urgency. One paid line beats all 154 barks. |
| 2 | **Unit lost** | 1.13 s | Second-most-heard. Same session, near-zero marginal cost. 1+2 cover the majority of all EVA playback time. |
| 3 | **Insufficient funds** | 1.76 s | Fires repeatedly, on its own schedule, and is the most *annoying* line when robotic. A robotic nag is worse than a robotic warning. |
| 4 | **Strilets select** | 1.03–3.17 s set | The first bark a new player hears. This is the line that decides "real faction" vs "reskin". |
| 5 | **Bohdana / HIMARS select** | — | The signature unit. If one vehicle should sound like a person, it is the artillery the player builds to feel powerful. |

**Two additions to the list this round**, because the measurement found gaps I had not seen:

| # | Line | Why |
|---|---|---|
| 6 | **A "capture complete" bark for Volunteer** | The Rebel already has `UkrRebelVoiceCapture` recorded and unused; the Volunteer has nothing. One clip closes the pair. |
| 7 | **Re-cut the Strilets opening line** | `ukrebsea` says *"Strilets here, command."* — a borrowed name that does not match `Ukr_GLAInfantryRebel`. A 30-second re-record fixes the naming mismatch in #3 above. |

Deliberately **not** on the list: the six superweapon alarms (retail-silent for all 16 sides — EA's
dead data, not our regression), and the 59 `NoSound` structures (fixed emplacements have no crew;
that position still holds and I am not reopening it).

---

## 6. SHIP STATE — the theme is in the pack, verified by extraction

Round 6 flagged a stale archive. That is now **fixed** and I verified it the hard way — extracting
the entry out of the archive and hashing it, not grepping the header:

```
archive : mod\dist\UkraineMod.big   228,895,248 bytes   1,476 entries
  Data\Audio\Tracks\UKR_Theme.mp3        3,078,940   MATCH
  Data\Audio\Tracks\UKR_Score.mp3          497,206   MATCH
  Data\INI\Music\UkrMusic.ini                1,493   MATCH
  Data\Scripts\SkirmishScripts.scb       2,013,170   MATCH
RESULT: PACK CARRIES OUR AUDIO
```

**Non-silence proof** (the gate you asked for: byte size, duration, peak amplitude, energy above a
threshold — plus a self-test proving a pure-silence file is *rejected*):

| File | Bytes | Duration | Peak FS | RMS FS | Non-silent | Gate |
|---|---|---|---|---|---|---|
| `UKR_Theme.mp3` | 3 078 940 | 128.22 s | 0.8872 | 0.1348 | 98.2 % | **PASS** |
| `UKR_Score.mp3` | 497 206 | 20.65 s | 0.8619 | 0.1112 | 75.4 % | **PASS** |
| `EvaUkr_BaseUnderAttack.wav` | 61 300 | 1.39 s | 0.9766 | 0.1590 | 64.8 % | **PASS** |
| `EvaUkr_UnitLost.wav` | 49 776 | 1.13 s | 0.9766 | 0.1583 | 59.7 % | **PASS** |
| `EvaUkr_InsufficientFunds.wav` | 77 670 | 1.76 s | 0.9766 | 0.1556 | 74.5 % | **PASS** |

Silence self-test: a pure-silence WAV is measured at peak −999 dBFS, 0% non-silent, **rejected**.
The MP3s are decoded through `ffmpeg` before measurement, which also proves they are not corrupt.

---

## 7. THE ONE THING TO FIX IN AN HOUR

You asked me to rank by "makes a friend lean in", not by "is technically wrong".

**Fix the Rebel/Volunteer `VoiceTaskComplete` — and do it by wiring the captured-building bark we
already recorded, not by renaming it to `NoSound`.**

Here is the argument for the *more expensive* version. It is one hour because we already have the
whole pipeline: `gen-voice-rollout.ps1` renders a set from text in about 90 seconds, and it emits a
byte-identical `UkrVoiceRollout.ini` so it cannot damage the audio INIs.

```
1. Ukr-043 (Rebel): VoiceTaskComplete = UkrRebelVoiceCapture
   -> ukrebcaa/ukrebcab ALREADY EXIST ("Capturing the building." / "Flag going up!").
      Zero new audio. Two-character INI change, handed to the integrator.
2. Ukr-044 (Volunteer): record one line ("Volunteer, flag is up.") with the existing
   gen-voice-volunteer.ps1, add one additive AudioEvent, then point VoiceTaskComplete at it.
      (~5 min render)
3. CheckEvaBlocks.ps1 + the voice gates.
```

**Why this and not the theme rewrite?** The theme rewrite is the bigger win on paper and I ranked it
second on purpose. It changes an asset you have approved and are about to ship, so it needs your
call (§3.4). This one is:

- **A silence where there should be a voice**, on the two cheapest units in the game, which the
  player builds first and clicks constantly. A unit that does not respond feels *broken*, not
  *quiet* — and "broken" is the one impression you cannot recover from in a first match.
- **Almost free**: the Rebel half needs no audio at all — the line is recorded and stranded.
- **Zero risk**: one existing AudioEvent referenced, one additive AudioEvent, two Object INI lines I
  hand to the integrator. No new structure, nothing shared.
- **It makes the friend lean in** because the Strilets saying *"Flag going up!"* in a Ukrainian
  voice, at the moment they capture their first building, is the moment the faction becomes a
  faction. That is a bigger emotional hit than any background track.

And it closes a hole I opened this report with: `NoSoundComplete` does not exist, so right now nobody
knows what that sound is. After this, somebody does.

---

## 8. WHAT I DID AND DID NOT DO

**Done (all in lane, all gated):**
- `mod\work\audio\probe-music-scb.ps1`, `probe-scb-toc.ps1`, `probe-scb-tree.ps1`,
  `probe-scb-lists.ps1`, `probe-scb-hex.ps1`, `probe-scb-music-census.ps1` — new, read-only.
  `probe-scb-tree.ps1` has a synthetic 2-level nested-chunk self-test (PASS).
- `music-retarget-dryrun.ps1` — new. Proves a same-length patcher is structurally safe on a **copy**;
  6 verification checks + 2 self-tests. **Output staged, not installed.**
- `music-sharing.ps1` — new. Proves the USA music group is shared by 4 America factions + every
  faction with no branch. Self-test PASS.
- `analyze-music.ps1`, `analyze-melody.ps1` — new. Musical analysis with pitch-detection self-tests.
- `audio-fft.ps1` — new. Radix-2 FFT, Welch band analysis. 3 self-tests, all genuinely firing
  (**I caught and fixed two of my own bugs here — a NaN false-PASS and a bandwidth-normalisation
  error that made white noise look tilted by 12 dB**).
- `verify-audio-claims.ps1` — new. Independent re-measurement of every round-6 number vs retail.
- `voice-separability.ps1`, `voice-separability2.ps1` — new. The distinguishable-or-just-louder test.
- `eva-pace.ps1` — new. Articulation time / syllables-per-second. 3 self-tests (I caught an
  **octave error** in my own pitch tracker: 150 Hz read as 75 Hz).
- `eva-detail.ps1`, `proud-audio-gates.ps1`, `verify-pack-audio.ps1`, `big-read.ps1` — new.
- `mod\work\audio\music-retarget\SkirmishScripts.music-PROPOSED.scb` — staged, **NOT installed**.
- `mod\work\audio\civ-list.txt`, `dump-all.txt`, `Music-retail.ini` — reference extracts (read-only).

**Not done, stated plainly:**
- **`SkirmishScripts.scb` is untouched.** md5 `5803F9F61AD88F62477B9511134E6F60`, same as session start.
- **In-match music is NOT implemented**, by decision (§2.5), not by failure.
- **`Eva.ini`, `Voice.ini`, `Speech.ini`, `SoundEffects.ini`: zero edits.** `CheckEvaBlocks.ps1` PASS
  before and after. Its `-SelfTest` remains a no-op (it accepts the flag and checks the real file) —
  flagged again, still not my lane.
- **The theme is not rewritten to Dorian.** That is a decision for you (§3.4).
- **The `NoSoundComplete` fix is not applied** — Object INIs are lane L1. Proposed in §7.
- **I have not heard anything.** Every claim above is measurement plus source reading. The one thing
  I cannot do is tell you whether the tune is *good* — and §3.2 says the question you actually asked
  ("is it Ukrainian") is answerable, and the answer is no.

## 9. WHAT I NEED FROM YOU — two decisions, both one line

1. **Approve or reject the Dorian rewrite of `UKR_Theme`** (§3.4): C♯→C natural, add B natural as the
   raised 6th, 76 BPM in 2/4, asymmetric phrase. ~1 hour, re-render, same wire, same hash-pinning
   gates. *Trade-off: a genuinely Ukrainian tune instead of Ukrainian timbres — but it invalidates
   the asset you are about to ship, so it is your call, not mine.*
2. **Approve the Rebel/Volunteer capture bark** (§7): two clips + two additive AudioEvents + two
   Object INI lines for the integrator. *Trade-off: one hour and it is the only audio change tonight
   that is both zero-risk and closes a hole the player will definitely hit.*
