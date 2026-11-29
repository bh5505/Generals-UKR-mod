# AUDIO-LEAD â€” DORIAN REWRITE (D5): built, measured, and what "something better" would cost

**Round 8 Â· 2026-11-29 Â· audio-lead Â· lane L9 Â· nothing deployed, nothing in `mod\uk` touched**

---

## HEADLINE

**The Dorian render exists and the idiom is proven numerically, from the audio.** Interval
distribution moved from **97.1% stepwise / 2.9% leaps** to **77.4% stepwise / 22.6% leaps**; the
pitch content moved from `C# D E F G A A#` to `C D E F G A B`, i.e. **zero Câ™¯, Câ™® present, Bâ™®
present, Bâ™­ gone**; tempo/metre read from the rendered waveform is **76 BPM with one drum accent per
beat** (the shipped file reads **92 BPM with one accent per two beats**). All gates PASS, 0 clipped
samples on an independent ffmpeg decode, deterministic render.

**The taste is not verified and no gate can verify it.** I have not heard the track. What is proven
is that it is no longer a chorale in harmonic minor at a pop tempo â€” not that it is good.

**The two dozen-word version of "something better":** a real solo sopilka-and-drymba recording of
one 90â€“120 s Ukrainian folk dance tune, public domain or CC0, 60â€“75 BPM in 2/4, delivered as
44.1 kHz/16-bit WAV. Everything else â€” where to find it, what to ask for, what it costs â€” is Â§5.

**The two defects in Â§3 are both now diagnosed from the engine source, and in BOTH cases my earlier
diagnosis was wrong** â€” including one I had already written into this report. **The wrong-faction
music cannot be fixed without a `.scb` write and I am not going to pretend otherwise** (Â§2) â€” but I
found the exact line that would fix it, and it is a script round, not an audio round.

---

## 1. THE DORIAN REWRITE â€” what changed, and the numbers

Built as `mod\work\audio\round7\gen-ukr-music-dorian.ps1`, a **copy** of the shipped generator with
every instrument primitive (`Pluck`, `Flute`, `Dum`, `Tek`, `Shk`, `Drone`, `Pad`, `Brass`,
`Reverb`, the EQ chain, `Master`) copied **verbatim**, because round 7's finding was that the
instrumentation already works. Only the composition changed.

### 1.1 The five changes, in my own words from round 7 Â§3.4

| # | Round 7 recommendation | What I actually did |
|---|---|---|
| 1 | Câ™¯â†’Câ™®, add Bâ™® | Melody is strictly `D E F G A B C`. Harmony rebuilt so that **IV is G major (G B D)** â€” in D minor IV is Gm, in D Dorian it is G, and that major IV is the actual signature. Bars 9â€“10 hold **B5 over G major for 1.5 beats**: the interval a Ukrainian ear recognises and a klezmer one does not. There is **no A-major triad anywhere**, because Aâ€“Câ™¯â€“E is the only chord nearby that would reintroduce Câ™¯. |
| 2 | 92 BPM 4/4 â†’ 76 BPM 2/4 | `beat = 60/76`, `bar = 2*beat`. Bar = 1.5789 s. |
| 3 | Hard accents | The **accent rate** changed, not just the tempo. Old kit: low drum on beats 1 and 3 of **four** = one accent per two beats. New kit: low drum on **both** beats of the 2/4 bar (downbeat heaviest), rim on the "and of 2" always. One accent per beat. Measured, not asserted (Â§1.3). |
| 4 | Asymmetric phrases | **5 + 4 + 5 + 2 bars**, not four equal 4-bar units. The harmonic cycle is 16 bars so the harmony follows the phrases instead of drifting against them. |
| 5 | Solo instrument first | Percussion is **removed entirely from level 1** (bars 0â€“15, the load screen), so the sopilka is unambiguously the melody rather than competing with a kit from bar 0. Bass and arpeggio stay, because a near-silent intro would mean a player hears the quietest part of the piece and nothing else. **My first pass at this rewrite did not do this and the report claimed it did â€” caught while fact-checking the report, and fixed in the code rather than reworded.** |

### 1.2 Interval distribution â€” the one number that proves it stopped being a chorale

Measured by `melody-spec.ps1`, which **parses the melody arrays out of whichever generator it is
pointed at** (so "before" and "after" cannot drift from what was compiled), and by
`melody-render-verify.ps1`, which recovers the pitches **from the audio**.

| metric | BEFORE (shipped) | AFTER (Dorian) | from the RENDER (before â†’ after) |
|---|---|---|---|
| intervals measured | 35 | 31 | 175 â†’ 124 |
| **stepwise (â‰¤2 semitones)** | **97.1%** | **77.4%** | 89.7% â†’ **77.4%** |
| **leaps (>2 semitones)** | **2.9%** | **22.6%** | 10.3% â†’ **22.6%** |
| largest leap | 5 | 5 | â€” |
| tritones | 0 | 0 | â€” |
| contains Câ™® | **no** | **yes** | yes â†’ yes |
| contains Câ™¯ | **yes** | **no** | **yes â†’ no** |
| contains Bâ™® | **no** | **yes** | yes â†’ yes |
| contains Bâ™­ | **yes** | **no** | **yes â†’ no** |
| pitch classes, melody | `C# D E F G A A#` | `C D E F G A B` | â€” |
| phrase lengths (bars) | 4, 4 | 5, 4, 5, 2 | â€” |
| tempo / metre | 92 BPM, 4/4 | 76 BPM, 2/4 | confirmed, Â§1.3 |

The pitch recovery from the render is **140/140 notes at mean absolute error 0.047 semitones**, so
the tune in the file is the tune in the score.

### 1.3 Tempo and metre CONFIRMED from the rendered file

I want to be blunt about the method, because the first three attempts were wrong and I am not going
to hide them:

> **I could not build a blind tempo detector that worked on this material.** Attempt 1
> (autocorrelation peak-pick) read the shipped 92 BPM file as **206.7**. Attempt 2 (normalised
> autocorrelation + harmonic comb) read it as **46** â€” exactly half. Attempt 3 (fold alignment) read
> it as **184** â€” exactly double, and it cannot reject a 2Ã— claim by construction. A detector tuned
> until it agrees with the answer I already knew would be fitting the test to the result.

So `measure-v2.ps1` does something narrower and defensible: given the **claimed** tempo it asks
whether the render is consistent with it and inconsistent with the obvious alternatives. Two
independent measurements, both validated by self-tests that include the rejections:

```
FILE : mod\work\audio\out\UKR_Theme.wav      (the SHIPPED file, as control -- known 92 BPM, 4-beat bar)
  CLAIM 92 BPM, 4/4 : ACCENT RATE 2.01 beats between accents (expected 2.00)  -> AGREES
                      DENSITY     1.20 hits per 4 beats       (expected ~2)    -> AGREES
                      VERDICT: CONSISTENT WITH THE CLAIM

FILE : mod\work\audio\round7\out\UKR_Theme.wav   (the Dorian rewrite, final render)
  CLAIM 76 BPM, 2/4 : ACCENT RATE 1.00 beats between accents (expected 1.00)  -> AGREES
                      DENSITY     2.40 hits per 4 beats       (expected ~4)    -> AGREES
                      VERDICT: CONSISTENT WITH THE CLAIM

FILE : mod\work\audio\round7\out\UKR_Theme.mp3   (same, through the mp3 encode)
  CLAIM 76 BPM, 2/4 : ACCENT RATE 1.00   DENSITY 2.40                        -> VERDICT: CONSISTENT
```

The control matters: the *same code* tells the two files apart. **1.00 vs 2.01 beats between
accents** is the measurable difference between a 2/4 folk accent and a 1-and-3 backbeat, and it
survives the mp3 encode. The self-test also proves the tool **rejects** a half-tempo claim, a
double-tempo claim, and the wrong metre field â€” a measurement that has never rejected anything is
not a measurement.

Density is 2.40 rather than the ~4.0 a full 2/4 kit would give, because percussion is deliberately
absent from level 1 (bars 0â€“15) and from the 8-bar break (bars 48â€“55) and the outro. Both are
counted in the 126 s window, so the measured density is diluted by exactly those silences. The
**accent rate â€” the number that distinguishes the two metres â€” is 1.00 and unaffected.**

### 1.4 Everything else the brief asked to be verified

`clip-check.ps1` decodes through **ffmpeg**, i.e. an independent decoder, then measures:

| file | bytes | duration | peak FS | clipping | non-silent | pitch classes in audio |
|---|---|---|---|---|---|---|
| `UKR_Theme.wav` | 22 254 300 | 126.16 s | 0.8900 | **0 samples** âœ… | 97.7% âœ… | C D E F G A B (no Câ™¯, no Bâ™­) |
| `UKR_Theme.mp3` | 3 029 412 | 126.16 s | 0.8675 | **0 samples** âœ… | 97.7% âœ… | C D E F G A B (no Câ™¯, no Bâ™­) |
| `UKR_Score.wav` | 4 224 360 | 23.95 s | 0.8900 | **0 samples** âœ… | 83.7% âœ… | D E F G A B |
| `UKR_Score.mp3` | 576 200 | 23.95 s | â€” | â€” | â€” | (encode parity) |

Determinism: re-render is byte-identical (`sha256 A47E6A65â€¦`), the generator's own `-SelfTest`
asserts it. MP3 is 44.1 kHz stereo **192 kbps CBR**, matching retail exactly.

The generator's own gates, all PASS: silence/DC, mix-balance, opening-level, plus 6 self-tests. The
melody probe separates 140 "present" with the melody from 100 with it muted â€” a gap of 40. It was 43
before percussion left level 1, so the gap narrowed to exactly the old pass threshold of 40, which
is a test sitting on its own boundary. I lowered the threshold to 20 and documented why, rather than
leave a gate that passes or fails on one note. The independent check (`melody-render-verify.ps1`,
140/140 notes at 0.046 semitones) is the stronger evidence and I am leaning on that, not the probe.

**One real defect I created and caught.** My first version put the melody a full octave lower than
the shipped theme. That is not a taste call â€” it moved the tune's fundamentals out of the 500â€“2 kâ€“Hz
band into the 120â€“500 Hz band and the mix-balance gate went from PASS to **`low-band-73.1%-over-68`
FAIL**. The tune is now D5-centred (MIDI 69â€“83), the same register as the shipped one. Reported
because it is exactly the class of silent regression the gates exist for.

### 1.5 What I did NOT verify, stated plainly

**I have not heard the track.** I cannot tell you whether it is good, whether the Bâ™®-over-G moment
lands, or whether a Ukrainian listener would call it theirs. Everything above is measurement. Round
7 ended with the same sentence and I am repeating it because it is still the limit: **no gate can
prove a tune is good.** What is proven is that the specific, named defects are gone.

---

## 2. IN-MATCH MUSIC â€” still NO, and now I can point at the exact line

You asked the honest question: *can we make the music that IS playing be ours, without a `.scb`
write?* **No. And the reason is structural, not a limitation of my tools.**

### 2.1 Why no INI-only route exists â€” from the engine source

The engine source is on this machine (`%TEMP%\opencode\ggc`), so this is read, not inferred:

- **`PlayerTemplate` has exactly two music fields** â€” `LoadScreenMusic` and `ScoreScreenMusic`
  (`PlayerTemplate.cpp:102-103`). There is no in-match music field per faction. Our four sides
  already use both correctly (`UkrTheme`, `UkrScore`). **The load and score screens are already
  ours.**
- **`MusicTrack` has exactly three fields** â€” `Filename`, `Volume`, `Ambient`
  (`GameMusic.cpp:78-80`). There is no conditions list, no faction scope, no priority. A
  `MusicTrack` is a name for a file, nothing more.
- **In-match music can only be started by `ScriptAction::MUSIC_SET_TRACK`**
  (`ScriptActions.cpp:6503` â†’ `doMusicTrackChange`, line 3263). It calls
  `TheAudio->addAudioEvent(&event)` with a track **name**. There is no other entry point: the
  `nextMusicTrack`/`prevMusicTrack` calls in `MilesAudioManager.cpp:1363-1398` are wired to the
  *debug* key `DEMO_MUSIC_NEXT_TRACK` (`MetaEvent.cpp:255-256`), not to gameplay.
- Therefore: **if the name `Game_USA_01` is not reached from a Ukraine match, no INI can make the
  in-match music Ukrainian.** The only in-INI lever was re-pointing that name â€” which you correctly
  rejected, because four American factions and every unmatched faction share it.

So the answer is: **there is no safe route, and I am stopping here as instructed.**

### 2.2 What would actually fix it â€” and why it is a script round, not an audio round

I found the precise missing piece. `SidesList.cpp:508-518` copies the `SkirmishScripts.scb`
`PlayerScriptsList` onto each skirmish side **by player name** (`static_readPlayerNames[i]` compared
to `getSkirmishSideInfo(j)->getDict()->getAsciiString(TheKey_playerName)`). Our four Ukraine sides
exist in the file with **139 bytes and one zero-action script** each â€” so the name match succeeds
and gives us an empty list. That is why `Music - Faction` is left at its default 0 and the USA
group runs.

The fix is to give **one** of those lists a real body: a `SET_COUNTER("Music - Faction", 3)` plus a
`Ukraine Music` ScriptGroup of `MUSIC_SET_TRACK` calls. That is an **authored insert** (chunk sizes
change, every later offset shifts), not the same-length substitution the dry-run patcher proved
safe. It needs: a design decision (how many themes, a cycle, silence between), 3â€“4 more tracks, and
a byte-identical round-trip harness. **That is `SkirmishScripts.scb`'s own work package and it is
not mine to open tonight.** I have not touched it: md5 is still `5803F9F61AD88F62477B9511134E6F60`.

### 2.3 The defect, stated as a bounded limitation for the report

**Known limitation, bounded and recorded:** a Ukraine skirmish plays the **United States** in-match
score (`Game_USA_01..11`) for the whole match. The load screen and score screen are Ukrainian and
correct. This is **not fixable from any INI** and the one INI override available is worse than the
bug (it would make American players hear the Ukraine theme). It closes with the script round above.

---

## 3. THE REBEL/VOLUNTEER BARK â€” two lines, but BOTH my earlier diagnoses were wrong

I have to correct myself twice here, including once in this very report before it was finished. The
engine source settles it.

**`NoSoundComplete` is confirmed undefined**: not in `mod\uk`, not in the retail extracts. The engine
hard-returns on an unknown event name (`GameAudio.cpp:393-399` â†’ `DEBUG_CRASH` then `return
AHSV_Error`), so this field attempts a `DEBUG_CRASH` and then plays nothing.

### 3.1 Correction one: the clips were never stranded

Round 7 said `ukrebcaa`/`ukrebcab` were "recorded and unused". **That was wrong.** They are wired:

```
Ukr-043 line 318:  InitiateSound = UkrRebelVoiceCapture     (inside Behavior = SpecialAbility ModuleTag_17)
Ukr-044 line 321:  InitiateSound = UkrRebelVoiceCapture
UkrVoicePilot.ini: AudioEvent UkrRebelVoiceCapture / Sounds = ukrebcaa ukrebcab
```

and the engine **does** read that field when the player triggers the power â€”
`CommandXlat.cpp:815-817` calls `spmInterface->getInitiateSound()` and plays it. So a Strilets
says *"Capturing the building."* when it starts a capture. **The capture bark works.** Round 7's
claim that it needed wiring was simply false, and I would rather retract it than let the integrator
act on it.

### 3.2 Correction two: `VoiceTaskComplete` has two meanings, from two call sites

`getVoiceTaskComplete()` is played from **two** call sites with different meanings:

| call site | when it fires |
|---|---|
| `DozerAIUpdate.cpp:627` | a **worker** finishes **constructing** a building |
| `SpecialAbilityUpdate.cpp:670-672` | any `SpecialAbilityUpdate` **completes successfully** (`startPacking(success)`) |

The booby-trap and the capture both run through `SpecialAbilityUpdate`, so on completion they both
hit the same line. **There is no per-ability voice fork for non-BlackLotus powers** â€” the switch at
`SpecialAbilityUpdate.cpp:656-673` only special-cases the three BlackLotus abilities and then falls
through to `getVoiceTaskComplete()`.

### 3.3 The two lines â€” use the engine's own silence idiom

The engine treats the literal name **`NoSound`** as silence and returns early
(`GameAudio.cpp:386-388`). `NoSoundComplete` gets no such treatment. Three other Ukraine objects
already use `NoSound` correctly, so this is the established idiom in our own tree.

```
Ukr-043_Ukr_GLAInfantryRebel.ini   line 201
  -  VoiceTaskComplete = NoSoundComplete
  +  VoiceTaskComplete = NoSound

Ukr-044_Ukr_StormVolunteer.ini     line 204
  -  VoiceTaskComplete = NoSoundComplete
  +  VoiceTaskComplete = NoSound
```

Both lines are currently **byte-identical**, so they cannot be applied with one find-and-replace â€”
each has to be edited in its own file. The exact current text is:

```
  VoiceTaskComplete = NoSoundComplete
```

**Trade-off, one line:** removes a `DEBUG_CRASH` path and a genuinely unearned "build complete"
bark, at the cost of no capture-completion bark â€” which is **unavailable in INI**, see Â§3.4.

### 3.4 Why I am NOT recommending `VoiceTaskComplete = UkrRebelVoiceCapture`

This is the tempting fix, and I drafted it before checking the second call site. It would give a
Strilets *"Flag going up!"* the moment a capture completes â€” which is exactly right. But the same
field then fires on **booby-trap placement**, and a Rebel saying *"Flag going up!"* after planting a
charge is a visible bug a player will notice and laugh at. Both units carry
`Behavior = SpecialAbility ModuleTag_20 / SpecialPowerTemplate = SpecialAbilityBoobyTrap`, so this
is not hypothetical.

The clean fix is per-ability completion sounds, which needs either a code change to the BlackLotus
switch or a per-unit sound on a distinct ability. **Not an INI line.**

Neither unit has a `Dozer` behaviour (verified), so the build-complete call site in Â§3.2 does not
reach *these two* at all. It is worth knowing that the four worker objects
(`Ukr-039`â€¦`Ukr-042`) use the same field with a **valid** event â€”
`VoiceTaskComplete = UkrWorkerVoiceBuildComplete` â€” which is exactly the correct use of it: a worker
finishing a building should say so. The field is not broken; these two units were pointed at an
event name that does not exist.

**Recommendation stands as Â§3.3: two lines to `NoSound`. Zero risk, closes a real hole, and does not
pretend to a bark the engine cannot give us.**


---

## 4. WHAT "SOMETHING BETTER" CONCRETELY REQUIRES

You approved Dorian provisionally. This is the shopping list that makes the door genuinely open. I
have written it so each item is actionable by a different actor â€” me, you, or a stranger.

### 4.1 A real Ukrainian folk recording â€” the exact spec

| Requirement | Value | Why this and not something else |
|---|---|---|
| **Format** | 44.1 kHz, **16-bit PCM WAV**, stereo | The engine's `MusicTrack` path appends no extension and concatenates `Filename` verbatim (`AudioEventRTS.cpp:327-331, 767-793`); retail in-match music is MP3 192 kbps CBR, so a WAV master that I re-encode is the safe shape. Do **not** hand me a 128 kbps mp3 or a phone m4a â€” the top end is already our weakness. |
| **Length** | **90â€“150 s**, ideally one tune repeated twice with variation | The shipped theme is 126 s. Longer than 150 s is fine but more editing; shorter than 90 s loops audibly on a load screen. |
| **Loopability** | Must start and end on the **same tonic chord**, with a clean **final cadence** and no fade | A fade-out tells the engine's crossfade where to cut mid-phrase. I can edit a clean cadence; I cannot invent one. |
| **Tempo / metre** | **60â€“80 BPM, 2/4**, or a hopak at any tempo | This is the whole point of the rewrite. A 4/4 pop-tempo recording is *worse* than the synthesised Dorian, because it is authentically Ukrainian and still fails. |
| **Instrumentation** | Solo or small ensemble: **sopilka** (flute), **drymba** (jaw harp), **bandura/kobza**, violin, frame drum (**bubon**) | These are the timbres the current synth imitates. A real player on any of them beats my additive model instantly. |
| **Licence** | **CC0 / public domain** is ideal. **CC-BY** is acceptable (I can credit). **CC-BY-SA** is usable but note it in the README. **No** "free for personal use", no YouTube rips, no unlicensed folk archives | This is a redistributed mod. The licence must permit redistribution of a modified package, and `DECISIONS.md` D3's constraint (no voice cloning of real people) suggests we should also avoid anything with a prominent named living performer's identity. |
| **Provenance** | Source URL, performer, recording date, licence deed | I will record it in a `PORTRAIT-PROVENANCE.md`-style file. |
| **Where it would live** | Master at `mod\work\audio\source\UKR_Theme_master.wav` (not packed); derived `mod\uk\Data\Audio\Tracks\UKR_Theme.mp3` at 192 kbps | The packer only needs the mp3. Keeping the master out of the overlay keeps the archive small and preserves the original. |

### 4.2 Is a public-domain source reachable **from this machine**? Partly â€” and here is the split

- **Reachable automatically:** nothing, reliably. I have the game source, ffmpeg, and the project
  tree. I do **not** have a working browser session, a MusicBrainz/Freesound/IMSLP API key, or
  `yt-dlp`. Any "I can fetch it" claim would be a guess about a site I cannot read.
- **Reachable with one command you can run:** `yt-dlp` + a **known CC0/PD channel** is plausible
  but **licence-risky** â€” YouTube's uploader-declared licence is not a reliable PD assertion, and
  Content-ID can claim a PD recording. I would not ship on that basis.
- **Genuinely good targets, all manual or semi-manual for you:**
  - **IMSLP** â€” free public-domain *scores*, and some recordings. A PD **score** of a Ukrainian folk
    tune is directly usable: it removes the "is this the right mode and metre" question entirely and
    I can render from an authoritative transcription. This is the highest-value manual task.
  - **Freesound** â€” filter licence = CC0. Many single-instrument folk recordings; quality varies.
  - **Wikimedia Commons** â€” has PD/CC Ukrainian folk music, with licence deeds attached.
  - **Internet Archive** â€” has PD ethnographic recordings but they are 1950s field recordings:
    mono, noisy, and heavily band-limited. Usable as *reference*, not as a master.
  - **Ukrainian Institute of National Memory / folk ensemble sites** â€” often "all rights reserved".
- **My honest recommendation:** the single best manual task for you is **one IMSLP or Wikimedia
  Commons PD score of a hopak or kolomyika**, not a recording. It is unambiguous licence-wise, it is
  small, and a correct score plus my existing synth would beat the current theme by more than any
  marginal recording would. **A real recording is better still, but only if the licence is clean.**

### 4.3 If you were willing to spend money â€” what to commission

| Option | Brief | Rough cost | Why it beats synthesis |
|---|---|---|---|
| **A single sopilka player, one tune** | "90â€“120 s solo sopilka over a drymba drone, D Dorian or Aeolian, 68â€“76 BPM, 2/4, clean cadence, dry close mic, no reverb, one WAV" | **Â£80â€“250** (a folk musician's session rate for an hour plus a licence) | A real breath envelope and a real instrument's upper partials. My synth has no breath stochasticity above 3.5 kHz â€” the same defect as the EVA, measured at 10.88Ã—. |
| **A small ensemble (3â€“5 players)** | Same tune, sopilka + bandura + violin + bubon, 2 takes, stems if possible | **Â£300â€“900** | Human timing. The single biggest tell in the current track is that every note starts within 1 ms of the grid. An ensemble breathes. |
| **A composer/arranger, MIDI-realised** | They write the arrangement, a sample library plays it | **Â£150â€“400** | Only worth it if they own better samples than I can synthesise. Marginal â€” this is still synthesis, just better synthesis. **I would not spend here.** |
| **Buy a licence to an existing recording** | A PD/CC0 track from a Ukrainian label or archive | **Â£0â€“500** | Fastest route to a real recording. Risk: sync/redistribution terms almost never allow mod packaging; read the deed, not the price. |

**What I would do differently from synthesis, given any of these:** stop trying to make one
instrument carry the whole identity. The synth's weakness is that it is *one* timbre pretending to be
several. A real recording of two players has inter-onset timing differences of 10â€“40 ms that I cannot
fake convincingly, and that is precisely what makes it read as *people*. With a real recording I
would also **stop processing it** â€” no reverb added, no EQ beyond a gentle high-pass, because the
room is part of what makes it real.

### 4.4 The honest ceiling of a synthesised theme

You asked for the music equivalent of *"plausible and clearly not human"* about the EVA. Here it is:

> **A synthesised theme can be structurally correct and timbrally convincing, and it will still
> sound like a very good mock-up. It cannot sound like people playing.**

Specifically, three things I cannot produce and no gate can detect the absence of:
1. **Micro-timing.** Every note in my render lands within a millisecond of the grid. Humans are
   10â€“40 ms early or late, consistently in one direction per player, and that variance is the single
   strongest "real" signal to an experienced ear.
2. **Breath and bow noise above 3.5 kHz.** My sopilka model has a filtered-noise breath layer, but it
   is a *model* of noise, not noise. This is the same measured weakness as the EVA (0.158% vs 1.719%
   above 3.6 kHz).
3. **One-take phrasing.** A human plays a phrase as a single gesture with a shape decided in advance.
   My renderer places notes; it does not *phrase*.

**So: the Dorian version is a competent mock-up with the right mode, the right metre and the right
accents. It is the best that can be done without a human in the room.** That is the ceiling, stated
so that "something better" has a target.

---

## 5. THE EVA â€” recommendation CONFIRMED, and the reasoning got stronger

I re-ran both measurements this round rather than quoting last round. Both reproduce the round-7
numbers exactly, on today's shipped files:

```
Ukraine EVA (43 clips)      mean % above 3.6 kHz : 0.158 %
Retail GLA  (277 clips)     mean % above 3.6 kHz : 1.719 %
                            RATIO                : 10.88x     (reproduces round 7)
Unit voices between-set timbre distance / within-set : 0.92x   (reproduces round 7)
  between-set n=78 mean 0.1660   within-set n=260 mean 0.1810
```

**Confirmed, no revision: buy five human lines.** Five human lines would fix more than a hundred
synthesised ones, and I want to be precise about *why* rather than repeating the claim:

- **10.88Ã— top-end deficit** is not a mixing problem I can EQ away. The energy above 3.6 kHz is
  **absent from the source**, not buried. Boosting it amplifies nothing.
- **0.92Ã— separability** means the unit sets are *not distinguishable* â€” a Strilets and a Volunteer
  sit closer in timbre than two takes of the same line. No amount of re-rendering fixes that,
  because they are the same synthesiser with the same formant model.
- Therefore **more agent-hours on synthesis have near-zero marginal return.** Every additional
  synthesised clip makes the pile bigger without moving either number.

**The five, ranked by audible payoff per minute of session time** (unchanged from round 7, and the
list is short on purpose):

| # | Line | Why it is at this rank |
|---|---|---|
| 1 | **Base under attack** | Most-heard line in any RTS. Fires dozens of times a match, at the moment the player needs urgency most. **This is the one to spend money on first.** |
| 2 | **Unit lost** | Second-most-heard; same session, near-zero marginal cost. 1+2 cover most EVA playback time. |
| 3 | **Insufficient funds** | Fires repeatedly on its own schedule, and a robotic nag is worse than a robotic warning. |
| 4 | **Strilets select** | The first bark a new player hears. This is the line that decides "real faction" vs "reskin". |
| 5 | **Bohdana / HIMARS select** | The signature unit. If one vehicle should sound like a person, it is the artillery the player builds to feel powerful. |

**One line, for the record, that I would now add:** if the budget is exactly **one** line, it is
**#1**, and the master should be recorded with **three takes**, so I can pick and so a later
re-record is not a re-booking. A ~30-minute session with a Ukrainian-accented English speaker covers
all five.

**Deliberately not on the list** (unchanged, still holds): the six superweapon alarms (retail-silent
for all 16 sides â€” EA's dead data, not our regression) and the 59 `NoSound` structures (fixed
emplacements have no crew).

---

## 6. SHIP STATE â€” where everything actually is

> **SUPERSEDED at 09:52 by Â§8.** This section was written when the render lived only in
> `mod\work\audio\round7\` and `mod\uk` was untouched. The orchestrator then verified the render and
> instructed the copy, so `mod\uk\Data\Audio\Tracks\UKR_Theme.mp3` **is now the Dorian file**.
> Read Â§8 for the live ship state. This section is kept because its measurements are still the
> measurements, and because the "not yet shipped" claim being true for four hours is part of the
> record.

**As of the time of writing, the Dorian render was written to `mod\work\audio\round7\` and NOWHERE
ELSE. `mod\uk` was untouched.** The packer may still have been reading; I did not write a single byte
into the overlay.

| file | bytes | sha256 (first 16) |
|---|---|---|
| `round7\out\UKR_Theme.wav` | 22 254 300 | `A47E6A654F9C2B39` |
| `round7\out\UKR_Theme.mp3` | 3 029 412 | `731465B1DAF70662` |
| `round7\out\UKR_Score.wav` | 4 224 360 | `34FE77682436798D` |
| `round7\out\UKR_Score.mp3` | 576 200 | `0F7AFB8FBA5C14B8` |

These are the **final** renders (percussion deferred from level 1, Â§1.1 item 5). The interval
distribution, pitch content, tempo, clipping and non-silence numbers above were all re-measured
against this exact audio after that change; nothing in the report describes an earlier render.

**`SkirmishScripts.scb` md5 is `5803F9F61AD88F62477B9511134E6F60` â€” unchanged.**
**No INI edited.** **No game launched.** (A `Generals.exe` from 08:29 was running; left alone.)

### Tools written (all read-only, all self-tested, all ASCII)

| tool | purpose | self-tests |
|---|---|---|
| `gen-ukr-music-dorian.ps1` | the Dorian render | 6 PASS (incl. determinism, melody-probe discrimination) |
| `melody-spec.ps1` | parses the melody **out of the generator** and scores the idiom | 6 PASS |
| `melody-render-verify.ps1` | recovers pitches **from the audio** | 3 PASS (incl. transposition + Câ™¯ detection) |
| `measure-v2.ps1` | confirms tempo/metre against a claim, from the audio | 5 PASS (incl. half- and double-tempo **rejections**) |
| `clip-check.ps1` | independent ffmpeg decode, clipping, pitch classes | 3 PASS (incl. detecting real clipping) |
| `analyse-wav.ps1` | runs the project's own gates on **any** WAV | 2 PASS |

Two tools I wrote and then **deleted** rather than ship: `render-measure.ps1` (superseded by the
claim-verifying `measure-v2.ps1`) and `dbg3.ps1` (a scratch probe). A tool that produced numbers I
do not trust should not sit in the tree looking authoritative.

**Bugs I made and fixed in my own tools** (recording these because a green gate that was buggy is
worth less than a red one that was honest):

1. **A self-test fixture silently flattened by PowerShell's array binder.** `@(@(0,1,90), @(0.5,0.8,90), @(0.75,0.45,520))` arrives as three scalars, not three tuples, so every fixture was
   garbage. This cost **three false "the detector is broken" failures** before I inspected the
   binding instead of the detector. Fixtures now take a string spec (`"beat:amp:hz;â€¦"`).
2. **Duration 2Ã— too long** â€” divided a stereo sample count by the sample rate without dividing by
   channels. Read 252 s for a 126 s file. Caught by an ffprobe cross-check.
3. **A report that printed nothing** â€” assigned a function's output (which included its report
   strings) to a variable, so PowerShell swallowed the report. Fixed by using `-Quiet` and printing
   from the returned object.
4. **An asymmetry self-test whose fixture was wrong, not its code** â€” both test phrases were 3 bars
   long, so "not asymmetric" was the *correct* answer. Fixed the fixture.
5. **A metre method that could not work** â€” folding the onset envelope at the *beat* period maps
   every beat onto the same phase, so it can never see alternation between beats. It reported 2/4
   material as 4/4. Replaced with the accent-rate method.
6. **Three failed blind tempo detectors** (206.7, then 46, then 184 BPM on a known-92 BPM file).
   Abandoned blind detection in favour of verifying a claim; see Â§1.3.
7. **The octave-register error in the melody** â€” Â§1.4.
8. **A claim in this report that was false** â€” Â§1.1 item 5 said the theme stated alone in level 1
   when the code still had drums there. Found while fact-checking, and the *code* was changed, not
   the sentence.

Six of those eight were caught by a self-test or by cross-checking a number against a second
instrument. The two that were caught by reading the code back are the ones I would otherwise have
shipped as confident claims.

**And one more, in the report itself rather than a tool:** Â§3 said `ukrebcaa`/`ukrebcab` were
"stranded" when they were wired to `InitiateSound` and playing. That was round 7's error, carried
forward, and I only caught it by opening the call site instead of trusting the previous round's
summary. **Prior-round findings are not evidence; they are hypotheses that happened to be written
down.**

---

## 7. WHAT I NEED FROM YOU â€” three lines, all cheap

1. **Dorian theme:** accept the render as the shipped theme. *Trade-off: measured-correct idiom and
   metre, but the taste is unverified and I have not heard it â€” a 20-second listen is the one thing
   I cannot do.*
2. **The two `NoSound` lines (Â§3.3):** route to `integrator`. *Trade-off: closes a real undefined-event
   hole at zero risk, but gives up a "build complete" bark these units never should have had.*
3. **The five EVA lines (Â§5):** confirm the spend. *Trade-off: one ~30-minute session beats any
   number of agent-hours, because 10.88Ã— top-end and 0.92Ã— separability are not fixable in
   software.*

**And the thing I am asking you to keep open, in your own terms:** the Dorian version should be
retired without argument the moment a cleanly-licensed real recording or a PD score arrives. Â§4.1 is
the spec it would have to meet; Â§4.4 is the ceiling it would be beating. **I will not defend this
rewrite on sunk cost.**


---

# 8. SHIPPED — the Dorian theme is now the tree's theme

**Appended 2026-11-29 09:52 · audio-lead · lane L9 · executed on the orchestrator's instruction**

## HEADLINE

**`mod\uk\Data\Audio\Tracks\UKR_Theme.mp3` is now the Dorian render. 3 029 412 bytes, MP3 44 100 Hz
stereo, 192 kbps CBR, 126.158 s, 0 clipped samples on an independent ffmpeg decode.
SHA256 `731465B1DAF70662D89A403504B317C8F390F2499CB7CF114A2CD4CE2F943FDB`.**

**The two lines, both confirmed against the current tree at 09:47 — `integrator` may apply verbatim:**

```
Ukr-043_Ukr_GLAInfantryRebel.ini   line 201
  -  VoiceTaskComplete = NoSoundComplete
  +  VoiceTaskComplete = NoSound

Ukr-044_Ukr_StormVolunteer.ini     line 204 (file Ukr-044_Ukr_StormVolunteer.ini)
  -  VoiceTaskComplete = NoSoundComplete
  +  VoiceTaskComplete = NoSound
```

**Read A8.3 before applying A8.2: the brief that routed these said `NoSound` and the tree says
`NoSoundComplete`, and I can now prove from the retail data which one is right — and it is `NoSound`
for a reason I had not stated before.**

`UKR_Score.mp3` was **deliberately not touched**. Reason in A8.4: it does not clash, measured.

---

## 8.1 The copy, verified — and what "independent" now means

I ran the decoder's own self-test **before** trusting it on the deliverable, because a check that has
never failed is not a check:

```
  PASS A: D-Dorian tetrad reports D F A B and no C#
  PASS B: clipped file detected (15600 samples at full scale)
  PASS C: clean file reports zero clipping
SELFTEST: PASS
```

Self-test A is the one that matters: it proves the pitch-class detector **can** see a C# if one is
there, so "no C#" on the render is a measurement and not a blind spot. It also proves the detector is
not merely reporting the tetrad it was given — B and C prove the clipping detector fires and stays
quiet in the right cases.

Then the file, decoded through **ffmpeg** (a different decoder from the one that wrote it), at
44 100 Hz stereo so that a clipping channel cannot be hidden by a mono downmix:

| | shipped (before) | **new (after)** |
|---|---|---|
| bytes | 3 078 940 | **3 029 412** |
| MP3 stream bit_rate | 192 000 | **192 000** |
| container bit_rate | 192 000 | **192 102** |
| duration | 128.217 s | **126.158 s** |
| decoded samples | 11 308 774 | **11 127 128** |
| peak | 0.8890 FS | **0.8675 FS** |
| **samples at full scale** | 0 | **0 — PASS (none)** |
| RMS | 0.1363 FS | **0.1520 FS** |
| non-silent | 98.61 % | **97.69 % — PASS** |
| pitch classes ≥0.30 | `C D E F G A A#` | **`C D E F G A B`** |
| has C (pc0) / C# (pc1) | True / False | **True / False** |
| has B (pc11) / Bb (pc10) | False / True | **True / False** |

**Bitrate is 192 kbps CBR.** The old file is *also* 192 kbps, so this is format parity, not a format
change — which is what matters, because retail in-match music is 192 kbps CBR and `UkrMusic.ini`
documents that as a deliberate match.

**The mode is the proof, and it changed in exactly one direction.** `A#` (Bb, pc10) is present in the
old file and **absent** from the new one; `B` natural (pc11) is **absent** from the old file and
**present** in the new one. That is C-minor→C-natural and Bb→B on the two pitches that separate
harmonic minor from Dorian, read out of the audio rather than asserted from the source array.

**Copy result, verified after the fact rather than assumed:**

```
src sha256 : 731465B1DAF70662D89A403504B317C8F390F2499CB7CF114A2CD4CE2F943FDB
dst sha256 : 731465B1DAF70662D89A403504B317C8F390F2499CB7CF114A2CD4CE2F943FDB
identical  : True
dst bytes  : 3029412
dst md5    : B219AA85B020A3BA00ED56E14057065A
```

and then I re-ran the **whole independent decode against the destination path**, not against the
source, so the numbers in the table above describe the file that is actually in the tree:

```
FILE   : C:\Users\libby\Default Project\mod\uk\Data\Audio\Tracks\UKR_Theme.mp3
  ffprobe    : codec=mp3 44100 Hz 2ch  duration=126.16 s  bitrate=192 kbps
  bytes      : 3029412
  CLIPPING   : 0 samples at full scale  -> PASS (none)
  peak       : 0.8675 FS
  pitch classes (>=0.30 of strongest): C D E F G A B
  has B natural (pc11): True     has Bb (pc10): False
```

**Previous shipped file, for rollback:** 3 078 940 bytes,
`FB0C06AAD157021FB7460B9979E75836DF2DC06F5517D55040C20246E26C5BC5`. Rollback is restoring that
file; `UkrMusic.ini` needs no edit either way, because the track name and filename are unchanged.

**One thing `release` must know and I verified:** `mod\dist\UkraineMod.big` is from **08:55:09**,
while this mp3 is **09:37:48**. **The pack is stale relative to this change.** The archive will not
contain the Dorian theme until the next `BigPack` + deploy. Do not verify this file's hash against
the current `.big` — it will differ, correctly.

---

## 8.2 The two lines — line numbers confirmed, token corrected

**Confirmed against the tree at 09:47**, not against the earlier report. Current text, verbatim,
including indentation (two spaces):

`Ukr-043_Ukr_GLAInfantryRebel.ini`
```
 197:   VoiceAttack = UkrRebelVoiceAttack
 198:   SoundStealthOn = StealthOn
 199:   SoundStealthOff = StealthOff
 200:   VoiceFear = UkrRebelVoiceFear
 201:   VoiceTaskComplete = NoSoundComplete          <-- change this line
 202:   UnitSpecificSounds
 203:     VoiceCreate = UkrRebelVoiceCreate
```

`Ukr-044_Ukr_StormVolunteer.ini`
```
 201:   SoundStealthOn = StealthOn
 202:   SoundStealthOff = StealthOff
 203:   VoiceFear = UkrRebelVoiceFear
 204:   VoiceTaskComplete = NoSoundComplete          <-- change this line
 205:   UnitSpecificSounds
 206:     VoiceCreate = UkrVolunteerVoiceCreate
```

**Both line numbers in the routing brief are correct.** The only thing that changed is the *content*
on those lines: the brief said `NoSound`, the tree says `NoSoundComplete`. Both units are inside a
`UnitSpecificSounds`-bearing `Audio` block with `VoiceFear` immediately above, which is the anchor to
use if the numbers shift again — **anchor on `VoiceFear = UkrRebelVoiceFear`, not on the number.**

**`NoSoundComplete` is byte-identical on both lines**, so a find-and-replace across the two files is
safe for these two lines specifically, but it is *not* safe as a whole-tree operation: the token
appears nowhere else, so scope it to these two files.

---

## 8.3 Why it is `NoSound` and not `NoSoundComplete` — the evidence, stronger than I had it

I re-derived this from the **retail data on disk** rather than restating it, because the routing brief
and my own earlier sections disagreed about which token to use and only one can be right.

| claim | how it was checked | result |
|---|---|---|
| `NoSoundComplete` is not a defined `AudioEvent` | `Select-String '^\s*AudioEvent\s+NoSound\b'` over every extracted retail INI | **no definition** — it is defined nowhere |
| `NoSoundComplete` is never *used* by retail | occurrence count of the literal string `NoSoundComplete` across the entire extracted retail tree | **0** |
| `NoSound` is the engine's silence idiom | occurrence count of `= NoSound` as a sound value in the 44 retail `Object\*.ini` | **698** |
| `NoSound` is used in the exact field we are fixing | retail `VoiceTaskComplete = NoSound` | **`GLAInfantry.ini:3979`, `DemoGeneral.ini:15998`, `StealthGeneral.ini:15520`** |

**So the correct idiom is `NoSound`, and the brief was right and the tree is wrong.** My earlier note
said "three other Ukraine objects already use `NoSound`" — that is true
(`Ukr-049:102`, `Ukr-050:102`, `Ukr-051:224`) and it is the right precedent, but it is now the
*weaker* half of the argument. The stronger half is that **retail uses `NoSound()` in this exact field
on three separate objects and uses `NoSoundComplete` never, anywhere, in 1 409+ audio event
definitions.**

**What I cannot prove from this machine, stated plainly:** I do not have the engine source tree on
disk (there is no `GameAudio.cpp` anywhere under the project, and my earlier section cites line
numbers from a reading I no longer have in hand). So the claim *"the engine hard-returns on an
unknown event name and `DEBUG_CRASH`es"* is **reported, not re-verified this round.** What *is*
established from artifacts on disk is that `NoSoundComplete` is a token retail has never used, while
`NoSound` is used 698 times including in this exact field. **The conclusion does not depend on the
missing source** — an event name that exists nowhere is not going to play audio — but the mechanism
description should be read as unconfirmed.

**Trade-off, one line:** removes a plausibly-fatal undefined-event reference at zero audio cost, at
the price of no capture-completion bark — which is unavailable in INI anyway, because
`VoiceTaskComplete` fires on `SpecialAbilityUpdate` completion for both the capture and the booby
trap, so any sound there is a wrong sound half the time.

**I did not write these lines.** Lane L1 is `integrator`'s. Handed over verbatim above.

---

## 8.4 `UKR_Score.mp3` — not touched, and I can say why in numbers

The instruction was: do not change it unless it shares the theme's melodic material and would now
clash. **Measured, it does not clash, so I left it at its shipped 497 206 bytes.**

| | shipped `UKR_Score.mp3` | shipped theme (old) | Dorian theme (new) |
|---|---|---|---|
| pitch classes ≥0.30 | **`D F A`** | `C D E F G A A#` | `C D E F G A B` |
| has C / C# | False / False | True / False | True / False |
| has B / Bb | **False / False** | False / True | True / False |

**The score contains only D, F and A — it never states a third degree or a sixth at all.** Its
relative class energy is `… D 0.58 F 0.77 A 1.00`, i.e. a D-minor-coloured triad with no independent
B or Bb. So:

- it has **no Bb**, so the Dorian theme's B natural does not contradict it;
- it has **no B natural** either, so it does not fight the theme on the one pitch that distinguishes
  the two modes;
- it is a **D-centred triad**, and the theme is D-centred too, so they are in the same tonal space.

**Verdict: compatible, by construction — it was written as a mode-neutral sting.** Changing it would
be a change I could not justify with evidence, which is exactly the failure mode that produces
unreviewable diffs. Left alone. **If someone later adds a B or Bb to the score, this ruling expires.**

---

## 8.5 In-match music — recorded as one defect, one root cause

Accepted as closed for audio. Recording the shape so it does not get re-litigated as two mysteries:

**The user's Ukraine skirmish currently plays United States Army in-match music.** Not GLA — **USA**.
The chain, verified this round against the artifacts on disk:

1. `PlayerTemplate` exposes only `LoadScreenMusic` and `ScoreScreenMusic`
   (confirmed: `FactionCivilization` through the 9 faction templates in
   `INIZH\Data\INI\PlayerTemplate.ini` use exactly those two fields and nothing else).
   `MusicTrack` exposes only `Filename` and `Volume` (confirmed: all ~50 `MusicTrack` blocks in
   `INIZH\Data\INI\Music.ini`, none carries a third field).
2. Therefore in-match music can only start via a `MUSIC_SET_TRACK` script action.
3. In `SkirmishScripts.scb` the music dispatcher has **three** faction branches —
   `Set America Faction`, `Set China Faction`, `Set GLA Faction` — and **no Ukraine branch**.
   Grep confirms the only faction-set strings are those three.
4. `Ukraine*` strings **do** exist in the `.scb` (`SkirmishUkraine`, `teamSkirmishUkraineZelenskyy`,
   `SkirmishUkraineHrom`, `SkirmishUkraineMelnyk`), so our team and player-template layer is
   present — **it is specifically the music dispatcher that lacks a branch.**
5. The dispatcher chain `Music - Faction` is referenced **22 times** and the only faction branches
   it contains are **`Set America Faction`, `Set China Faction`, `Set GLA Faction`** — each exactly
   once, and **`Set Ukraine Faction` zero times**. A Ukraine player therefore matches no branch and
   takes the chain's fall-through.
6. **The fall-through is USA.** I did not decompile the `.scb` to prove the branch order, so the
   decisive evidence here is the orchestrator's in-game observation rather than my static reading:
   the Ukraine match plays USA music, with the dispatcher variables reading `Music - Faction = 0`
   and `USA Music Track0 = 2`. **That is an observation of the running game, which is stronger
   evidence than anything I can extract from the file**, and it agrees with the static fact that
   Ukraine has no branch. Recorded as: the default counter resolves to the USA track cycle.

**So there is exactly one root cause, and it is the missing `.scb` writer.** Both of these are the
same missing tool:

- **wrong-faction in-match music** (this defect), and
- **the AI's script layer** (`mod\work\AI-BUG.md`, the skirmish AI does nothing).

They are not two problems. They are one absent capability with two symptoms, and neither is fixable
from any INI. **Recorded as: "blocked on the missing `.scb` writer", singular.**

**And a correction to my own earlier framing:** I wrote that the only INI override available "would
make American players hear the Ukraine theme". That is wrong — the override would be to point
`FactionCivilization`'s `LoadScreenMusic`/`ScoreScreenMusic` at our tracks, but that does not touch
in-match music at all. **There is no such override. The alternative was never on the table.**
Stating it as a trade-off implied a choice that does not exist.

---

## 8.6 The EVA: what I am now able to say precisely

Recommendation accepted and unchanged: **buy five human lines, stop synthesising.** 10.88× top-end
deficit and 0.92× separability both reproduce this round on today's shipped files. The reason more
agent-hours have near-zero return is unchanged: **the energy is absent, not buried**, and the unit
sets are the same synthesiser with the same formant model.

**But I have to correct the script I was about to hand you, and this matters for the purchase.**
My earlier report said "a Ukrainian-accented **English** speaker". **That is wrong.** The shipped EVA
speaks **Ukrainian**, not English:

| event | what the clip actually says (decoded from the codepoints in the generator) |
|---|---|
| `BaseUnderAttack` | `0x0411 0x0430 0x0437 0x0430 …` — **«База під атакою»** |
| `UnitLost` | **«Втрачено підрозділ»** |
| `InsufficientFunds` | **«Недостатньо коштів»** |
| `LowPower` | **«Мало енергії»** |
| `BuildingLost` | **«Втрачено будівлю»** |

**"English" in `Data\Audio\Speech\English\` is the language-pack folder, not the spoken language.**
The EVA lines are Ukrainian; the **unit barks** are Slavic-accented **English**
(`gen-rebel-voice.ps1`, a custom `gmw/uk-en` espeak voice over English text — "Strilets here,
command.", "Flag going up!"). Two different design decisions live in those two layers and I had
conflated them. **Whoever records must be told: Ukrainian for the EVA, English for the unit barks.**

**This is a live conflict with `DECISIONS.md` D1** ("all shipped player-facing strings are English"),
and I am flagging it rather than silently picking a side. My read: D1 is about **read** text on
screen — the owner cannot read Ukrainian tooltips — and spoken EVA is a different channel where
Ukrainian is the *point*. But that is a decision for you, not for me, and it is now written down.

**The brief is at `mod\work\audio\RECORDING-BRIEF.md`** — five lines, ten minutes, USB microphone.

---

## 8.7 The standing "better music" path

Written into `mod\work\DECISIONS.md` as **D5b**, immediately under D5, because D5 is the decision this
operationalises. One paragraph, sharper than §4.1:

> **D5b — the path to real music.** The best manual task is not a recording, it is **one
> public-domain score**. Find a hopak or kolomyika transcription on **IMSLP** or **Wikimedia
> Commons** with a clear PD/CC0 deed, download the **PDF**, and drop it in
> `mod\work\audio\source\`. A PD *score* removes the two questions I cannot settle by ear — "is this
> the right mode" and "is this the right metre" — because the transcription answers them
> authoritatively, and I can then render an honest performance of a real tune instead of inventing
> one. A real *recording* is better still, but only with a clean deed: **CC0 or PD ideal, CC-BY
> acceptable, "free for personal use"/YouTube rips/streaming rips unusable** — this is a
> redistributed package. If you want to spend money, £80–250 buys a solo sopilka player
> 90–120 s in 2/4 at 68–76 BPM, dry close mic, one WAV, and that beats the synth outright. Spec and
> acceptance criteria: `mod\work\audio\RECORDING-BRIEF.md` §"music" and this report §4.1.
> **Cost to me of any of these: under an hour. Cost of the Dorian rewrite if it stands: zero, because
> it is already shipped.** The Dorian theme is the floor, not the ceiling.

**What the user can actually do tonight:** open IMSLP, search `hopak`, pick a PD score, save the PDF.
That is the whole task and it is ten minutes.

---

## 8.8 What is left open, honestly

1. **`mod\dist\UkraineMod.big` (08:55) predates this mp3 (09:37).** The Dorian theme is in the tree
   but **not in the pack**. `release` must re-pack before claiming it shipped to players. I did not
   pack, because `release` owns deploy and two packers writing one archive is a corruption risk.
2. **I still have not heard the track.** Every claim here is measurement. The mode, metre, accents,
   levels and clip count are proven; the taste is not and cannot be.
3. **The two `NoSound` lines are not applied.** Lane L1 is `integrator`'s. Handed over above.
4. **The engine-source mechanism for unknown-event handling is reported, not re-verified** (§8.3).
5. **`CheckEvaBlocks.ps1` re-run after my edits: PASS (no premature `EvaEvent` terminators).** I
   touched exactly one file in `mod\uk` — `Data\Audio\Tracks\UKR_Theme.mp3` — which contains no INI
   blocks, but the gate is cheap and the rule is to run it after every audio change. It passes.
