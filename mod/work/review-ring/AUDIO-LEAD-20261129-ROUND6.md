# AUDIO-LEAD — review round 6: the music answer

**Audio Lead (lane L9). 2026-11-29.** Static analysis + offline render. **No game launch** (qa-lead owns
the lock). No voice cloning. No deploy.

---

## HEADLINE

**A real Ukraine theme is rendered, wired, and staged in the overlay. One re-pack stands between it and
the player's ears. Nothing about it needs an MP3 encoder we lack, and nothing about it needs licences —
there is an `ffmpeg` on this box that nobody had found, and it is used only for the final encode.**

**Status, precisely:** the track exists, is measured, and the 8-line `PlayerTemplate` edit **was applied
while I was writing this report** (I did not apply it — it is not my lane; it went in at 03:15:46 and my
queue item was then moved to `queue\done\`). So the source tree is correct and will play. **What is not
true is that it ships:** `mod\dist\UkraineMod.big` is still the 00:52 pack, verified by hashing clips out
of it. Until someone re-packs and deploys, nothing changes for the player.

Three facts, in order:

1. **The track exists and is measured** — 128.22 s, 3 078 940 bytes, MP3 44100/2ch/192 kbps (retail's
   exact profile), peak 0.89 FS, 0 clipped samples on independent decode, melody verified present by a
   probe that provably fails when the melody is muted. The opening eight seconds sit at −18.7 dBFS rather
   than the −22.3 dBFS my first render had. Seven gates, six self-tests, all green.
2. **It is wired** — all four templates now read `LoadScreenMusic = UkrTheme` / `ScoreScreenMusic =
   UkrScore`; `UkrMusic.ini` and both MP3s are in the overlay at 03:18. I caught and corrected one real
   defect in that hand-off: the overlay had received my **pre-fix** theme (intro still at −22.3 dBFS).
   Replaced and re-verified by decoding the deployed file (−18.7 dBFS).
3. **In-match music cannot be fixed tonight**, and it is not an INI problem at all — it is a script
   problem. I found the reason and handed it back blocked rather than shipping a silent fix.

**The single most important correction in this report: my own D3 from three hours ago was wrong.**
The six silent `SuperweaponReady_{Ally,Enemy}_*` events are **retail-silent for all 13 sides** — they are
EA's dead data, not a Ukraine regression. Retail `Eva.ini` has 13 rows per event and **zero** non-
`NoSound` values. It is not a defect and it is not in my priority list.

---

## 0. Inventory — what is actually on the box (I checked before assuming)

`espeak-ng`, `ffmpeg`, `sox`, `lame`, `python` are **all absent from PATH**. That is the trap: PATH
absence is not installation absence.

| Tool | PATH | Reality |
|---|---|---|
| `espeak-ng` | **no** | Portable extract at `%TEMP%\opencode\espeak\out\eSpeak NG\espeak-ng.exe`. Full `espeak-ng-data` incl. `uk` language and the project's custom `gmw/uk-en` accent voice. |
| **`ffmpeg`** | **no** | **`C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_...\ffmpeg-9.1-full_build\bin\ffmpeg.exe`** — built with `--enable-libmp3lame`. **This is the finding that changes the night.** |
| `ffprobe` | **no** | Ships beside it. Used for every duration/bitrate figure below. |
| `sox`, `lame`, `python` | no | genuinely absent (the `python` on PATH is the Microsoft Store stub). `sox` is not needed. |
| C# compiler | n/a | `Add-Type` in PS 5.1 — used for the synth, the FFT and the gates. No external DSP at all. |

**Consequence: the "we cannot encode MP3" limitation was false.** Answer to the brief's first question,
concretely:

- **Yes, we can ship a music track.** Synthesis: `mod\work\audio\gen-ukr-music.ps1` (pure PowerShell +
  in-process C#, no deps). Encode: that script calls ffmpeg.
  Command shape:
  ```
  ffmpeg -y -i UKR_Theme.wav -codec:a libmp3lame -b:a 192k -ar 44100 -ac 2 UKR_Theme.mp3
  ```
- **No, we do not need to reuse a retail track.** Retail reuse is *legal and technically trivial* (the
  mechanism exists and I document it below), but it is the wrong answer: every retail faction track is
  signature-tuned, and a friend who played the campaign will name it. Shipping our own removes the
  whole question.

### Retail-reuse mechanism, for the record (documented, deliberately not used)

If we ever do want it: a `MusicTrack` block is the only thing that yields `AT_Music`
(`INIAudioEventInfo.cpp:64`), and its `Filename` is used **verbatim — no extension appended, no language
folder** (`AudioEventRTS.cpp:327-331`, `:762-793`). Path = `Data\Audio\` + `MusicFolder` (`Tracks`) +
`Filename`. So any PlayerTemplate music field can name any existing track, e.g.
`LoadScreenMusic = Track2` → `GLA_09.mp3`. **Legally:** these are files EA shipped in product we own and
run locally; a patch that names them reads nothing new off disk. We are not redistributing the audio.
That is a defensible position. I am still recommending against it, because it is the one option that
makes the mod sound like a reskin at the exact moment the friend forms their first impression.

---

## 1. THE MUSIC DELIVERABLE — measured, not asserted

### 1.1 Files

| File | Bytes | Duration | Format | SHA-256 (first 32) |
|---|---|---|---|---|
| `UKR_Theme.mp3` | **3 078 940** | **128.22 s** | MP3 44100 Hz stereo 192 kbps CBR | `FB0C06AAD157021FB7460B9979E75836` |
| `UKR_Theme.wav` | 22 617 592 | 128.22 s | PCM 16-bit 44100 stereo | `61A0C227DA0CEA937C5EC5A0FDE83EF9` |
| `UKR_Score.mp3` | **497 206** | **20.65 s** | MP3 44100 Hz stereo 192 kbps CBR | `3110C9D59F4B3BE50210D954EDF358AE` |
| `UKR_Score.wav` | 3 643 088 | 20.65 s | PCM 16-bit 44100 stereo | `6D1E2229F6D8F52DA78EC67233F7E8A4` |

Staged for deploy at `mod\work\audio\payload\Data\Audio\Tracks\` + `...\Data\INI\Music\UkrMusic.ini`.
Render is **deterministic**: same seed → byte-identical output (self-tested).

### 1.2 Not silence — the checks, and proof the checks can fail

A zero-length or DC file passes a naive existence check. Five gates, each with a self-test that injects
a broken input:

```
THEME silence/DC     PASS   peak=0.8900 rms=0.1410 crest=6.31 dc=-2.897e-004
SCORE silence/DC     PASS   peak=0.8900 rms=0.1158 crest=7.69 dc=-5.708e-005
THEME mix-balance    PASS   low 20.3%  mid 48.4%  presence 4.4%
SCORE mix-balance    PASS   low  1.7%  mid 72.4%  presence 5.2%
THEME opening-level  PASS   first 8 s is not the quietest part

selftest:
  PASS  silence rejected (peak-too-low)
  PASS  DC file rejected (dc-offset)
  PASS  440 Hz tone accepted           <- no false positive
  PASS  render deterministic
  PASS  mud gate fires on 60 Hz sine   <- the gate can fail
  PASS  melody probe discriminates (with=185 without=107)
```

That last line is the one I nearly reported without. My first melody probe returned "185/185 notes
present, 100 %" — a number that **could not have failed**, because synthetic pure tones leak almost
nothing into the adjacent semitone bins. Per this project's own rule (*a check that has never failed is
not a check*) I built a control render with the melody muted. Probe on the real mix: 185 present.
Probe on the muted mix: 107. The probe discriminates, so "100 %" means something.

Independent decode check (`wav-analyze.ps1`, a different code path from my own analyzer):
`Rate 44100 · RMS 4267 · Peak 28816 · Clipped 0 · Centroid 1050 Hz`. **0 clipped samples.**

### 1.3 What it actually is

D harmonic minor (D E F G A B♭ C♯) — the C♯→D leading-tone resolution and the B♭/A modal alternation
are the folk-idiomatic colour, not a Western major scale.

- **Bandura / kobza** — additive plucked string, 9 partials, two detuned courses (the doubled-string
  shimmer), per-partial decay, slight inharmonicity. Carries the arpeggio; it is the instrument that
  says "this is not GLA".
- **Sopilka (wooden flute)** — 4 partials, delayed vibrato, band-passed breath noise, a short chiff on
  the attack. Carries the melody.
- **Frame drum (bubon)** — `dum` (falling-pitch membrane + body thump) and `tek` (rim). 4/4, accent on
  the backbeat.
- Drone, low brass stabs on chord changes, shaker, string pad, Schroeder reverb, master HP + mud cut +
  presence shelf.

Structure: 48 bars at 92 bpm. Theme stated from **bar 0** (the load screen), build, full, break at bar
32-35 with a brass hit on the dominant, reprise, final chord ringing into the tail.

### 1.4 Why the opening was re-cut

My first render measured **−22.3 dBFS** over the first 8 s against −15.9 dBFS at its loudest — a 6.4 dB
swell. Musically defensible, strategically wrong: a load screen is 4-15 seconds, so the friend would
hear *only the quietest part of the piece*. Fixed at the arrangement level (theme enters at bar 0,
melody gain 0.58→0.88) and gated permanently. Now:

| window | before | after |
|---|---|---|
| first 8 s | −22.3 dBFS | **−18.7 dBFS** |
| 8-16 s | −21.5 | −18.5 |
| 60-68 s (peak) | −15.9 | −16.0 |
| swell (peak − opening) | 6.4 dB | **2.7 dB** |

---

## 2. THE OWNERSHIP QUESTION — applied by someone else, and I audited the hand-off

`Music.ini` is loaded from `Data\INI\Default\Music` and `Data\INI\Music` (`GameAudio.cpp:220-221`) and
`loadDirectory` merges **every** `*.ini` in the directory, sorted by name (`INI.cpp:245-250`). So a new
file with new track names is **purely additive** — retail's 50 tracks stay declared. That is why
`UkrMusic.ini` declares only `UkrTheme` / `UkrScore` and re-declares nothing. Gate check 5 asserts this
mechanically (0 retail names redefined).

`Data\INI\Music\` and `PlayerTemplate\` are not L9, so I staged the payload and wrote the proposal rather
than applying it: `mod\work\queue\AUDIO-MUSIC-L4.txt`.

**That proposal was applied by another agent at 03:15:46, and the queue item was moved to
`queue\done\`.** I verified the result rather than trusting the marker:

| check | result |
|---|---|
| 8 `PlayerTemplate` lines | **applied**, `UkrTheme`/`UkrScore` on all four templates |
| `mod\uk\Data\INI\Music\UkrMusic.ini` | **present**, additive, 0 retail names redefined |
| both MP3s in `mod\uk\Data\Audio\Tracks\` | **present**, 3 078 940 / 497 206 bytes |
| `UKR_Score.mp3` hash vs my output | **MATCH** |
| `UKR_Theme.mp3` hash vs my output | **MISMATCH** — overlay had the **pre-fix** render |

**That last row was a live defect.** The overlay received the first theme, whose opening 8 s sat at
−22.3 dBFS — i.e. the exact fault I had re-cut an hour earlier. Only the theme changed between renders,
which is why Score matched and Theme did not. I replaced it (my own lane) and re-verified by decoding the
**deployed** file: first-8s RMS 3788 = **−18.7 dBFS**. Both MP3s now hash-match my source.

**Do not read `queue\done\` as "delivered."** The delivery bar is ORG §5.2: merged, gated, **screenshot or
it didn't happen**, version tag. The INI is merged; the pack is not; no tag exists; nobody has heard it.

---

## 3. IN-MATCH MUSIC — the honest "not tonight"

The load screen is fixable in INI. **In-match music is not, and no amount of INI work will change
that.** Verified from source:

- `PlayerTemplate` exposes exactly **two** music fields: `LoadScreenMusic`, `ScoreScreenMusic`
  (`PlayerTemplate.cpp:102-103`). There is no in-match music field on a faction.
- `MultiPlayerLoadScreen::init` reads `getLoadScreenMusic()` and fades it when the match starts
  (`LoadScreen.cpp:1311-1321`). The single-player load screen has no music call at all (`:378`).
- In-match music is set by script action `ScriptAction::MUSIC_SET_TRACK` — UI name
  `Multimedia_/Music/Play a music track.`, 3 parameters (`ScriptEngine.cpp:2511-2515`).
- Shipped `SkirmishScripts.scb`: the `Music - Faction` dispatcher has **three** branches — `Set America
  Faction`, `Set China Faction`, `Set GLA Faction`. **Zero** `Set Ukraine Faction`. Each faction has an
  `X Music` group with a `X Set Default Music Track` action plus 9-11 cycle actions.

**Why I stopped instead of attempting it:**

1. **The reader is broken.** `tools\DumpScbScripts.ps1` throws `unknown value type 48 at 3821` on the
   current file. The tool that would have to be extended to insert a script group cannot parse it today.
2. **The risk is asymmetric.** That one 2 013 170-byte file also carries the teams that make the
   **skirmish AI build an army** and the **instant-win fix**. A bad byte there risks two hard-won fixes
   to gain one looping track.
3. **The payoff is small.** One 128 s theme on loop for a 20-minute match is *worse* than retail's
   9-11 track cycles — this is the one case where "some music" reads cheaper than silence.

Recommended sequencing is in `mod\work\queue\AUDIO-MUSIC-SCRIPT-L4.txt`: ship the load screen now,
render 3-4 more themes so a cycle exists, then add the branch — **with a byte-identical round-trip gate
for the `PlayerScriptsList` chunk first**, which does not exist today.

---

## 4. VOICE — is Ukraine audible?

### 4.1 The EVA — measured, and it is still a robot

Shipped set: 43 clips (English, per the user's own direction; the Ukrainian-language espeak set was
rejected earlier as unintelligible). Retail GLA reference: 277 clips, measured in the same run.

| | Ukraine EVA | Retail GLA | verdict |
|---|---|---|---|
| Energy above 3.6 kHz | **0.12 %** | **0.98 %** | **8.4× less top end** — no breath, no sibilance, no room |
| 600-1200 Hz (nasal buzz band) | **65.2 %** | 36.3 % | nearly two-thirds of the energy in the band that reads as "buzzy" |
| Loudness spread across set | **1.09×** | **3.95×** | every line arrives at the same level; **nothing ever sounds urgent** |
| Duration range | 1.03-2.40 s | 0.36-3.34 s | retail has 9× the pace range; ours is uniformly mid-tempo |

**Honest answer to the question asked: it sounds like a text-to-speech robot reading English in a
generic Slavic accent.** Not "could be mistaken for a person". The accent is doing real work — `uk-en`
keeps English phonetics with `D→d`, `T→t`, `w→v`, `V→a` substitutions, which is why it reads as Eastern
European rather than RP — but the *delivery* is formant synthesis and a listener identifies it inside one
mission.

**Is a robotic EVA worse than a borrowed one? Yes, and I said this before:** EVA is the voice the player
hears every thirty seconds, so its artificiality compounds faster than any other asset. That is precisely
why EVA is the only place where spending money beats spending agent-hours (see §6).

### 4.2 Unit voices — distinctness, and what I just fixed

The prior report's headline defect was **byte-identical duplicates: 14 groups / 38 clips**, including six
different vehicles sharing one "Crushing." file. Root cause found in the generator: each clip is rendered
independently from its own text with **one global `-p 42 -s 150 -g 3200`**, so *identical text + identical
prosody = identical bytes*.

**I fixed it at the cause.** `gen-voice-rollout.ps1` now has a per-set voice profile (register, pace,
level) and per-emotion level shaping:

| metric | before | after |
|---|---|---|
| byte-identical groups | **14 groups / 38 clips** | **0 / 0** |
| loudness spread across 98 sets | **1.004×** | **1.607×** |
| timbre spread (ZCR) | 2.36× | 2.29× |
| clips valid / near-silent | 154 / 0 | 154 / 0 |

Armoured crews now sit low, slow and loud (pitch ×0.74-0.90, 132-140 wpm, level ×1.14-1.20); recon sits
high, fast and quieter (×1.16-1.28, 160-170 wpm, ×0.84-0.90); a fear bark is ×1.22 louder than a
select acknowledgement. All 154 clips: codec 1 / mono / 22050 / 16-bit, none near-silent, **154 referenced
= 154 on disk, 0 orphans, 0 missing**, and `UkrVoiceRollout.ini` came out **byte-identical** (0 changed
lines) — the re-render cannot damage the audio INIs.

**Answer to the question asked:** a player can now tell a Shilka crew from a tank crew **by register and
pace**, where previously they were the same bytes. They cannot yet tell them by *person* — there is still
one narrator behind the accent, and per-set pitch does not move formants. I verified that limit earlier
and am not re-litigating it: `espeak -p` 30→52 moves F0 by 3.5 semitones and the spectral centroid 6 %,
and does not move formants. Five "people" would be one speaker at five pitches. **This is a narrowing of
the tell, not a cure, and I am not calling it a cure.**

### 4.3 The five lines that would most improve the feel, in order

Ranked by *audible payoff per unit of work*, not by size.

1. **A human "base under attack"** — the most-heard line in any RTS; it fires dozens of times a match
   and it is currently 1.39 s of flat robot at the exact moment the player needs urgency. One paid line
   buys more felt improvement than all 154 barks. *The single highest-value audio purchase available.*
2. **A human "unit lost"** — second-most-heard (1.13 s now). Same purchase, same session, marginal cost.
   Together, 1 and 2 cover the majority of all EVA playback time.
3. **A human "insufficient funds"** — 1.76 s and the most *annoying* line when robotic, because it fires
   repeatedly and on its own schedule. A robotic nag is worse than a robotic warning.
4. **The Strilets select line** ("Strilets here, command.") — the first bark a new player hears, and the
   one that establishes whether this is a real faction or a reskin. It is the cheapest unit line to
   re-record because it doubles as the Rebel set's identity.
5. **The Bohdana / HIMARS select line** — the signature unit. If one vehicle should sound like a person
   rather than a narrator, it is the artillery crew the player builds to feel powerful.

Note what is **not** on this list: the six superweapon alarms (retail-silent, §HEADLINE), and the 23
silent structures (documented deliberate position — fixed emplacements have no crew; I am still not
proposing to change it).

---

## 5. FREEZE / ABSENCE RISKS — checked before proposing work

### 5.1 The `Eva.ini` block trap

| gate | result |
|---|---|
| `tools\CheckEvaBlocks.ps1` before any edit | **PASS** — 49 `EvaEvent`, 49 col-0 `End`, 0 top-level `SideSounds` |
| after all work | **PASS** — unchanged |
| `-SelfTest` | **PASS — but it is a NO-OP.** |
| `mod\work\audio\l9-audit.ps1` | PASS — 107 events, 0 no-Sounds/Type/Volume, 0 unclosed |
| `tools\IniSanity.ps1` | PASS — 0 problems, 93 files |

**Two findings about the guard itself, both worth fixing:**

- **`CheckEvaBlocks.ps1` has no self-test.** The script is 51 lines and `param()` declares only `-File`.
  `-SelfTest` is accepted, ignored, and the real file is checked — so "SelfTest PASS" is the same
  assertion twice, not a proof the gate can fail. I proved it manually instead: I built a deliberately
  broken file (an unindented `End` before a second `SideSounds`) and the gate correctly reported
  `PREMATURE End at line 7 ... RESULT: FAIL (exit 1)`. **The gate works; its self-test flag is theatre.**
- **`Eva.ini` was never touched tonight.** Zero edits to any of my four files. The only L9 artifact I
  rewrote is `UkrVoiceRollout.ini` — and it came out byte-identical.

### 5.2 Does every referenced sound exist in the archive?

New gate `mod\work\audio\audio-ship-audit.ps1`, run against `mod\dist\UkraineMod.big` (1 463 entries).
It reads the **overlay** (what gets packed), and I gave it a negative self-test — pointed at a track dir
containing a file that is not in the archive — to prove check 3 can fire:

```
1. unit voice clips   referenced=154  missing=0  PASS
2. EVA speech clips   defined=43      missing=0  PASS
3. mod music tracks   declared=2  mod-supplied=2  missing=2  FAIL
4. .bak entries packed                                   0  PASS
5. retail track names redefined                          0  PASS
RESULT: FAIL (1 check)
```

Check 3 fails **correctly**: both music tracks are in the overlay and **neither is in the packed
archive**. That is the honest state, and it is the gate doing its job rather than reporting a tidy story.
Everything currently referenced by the shipped INIs is present — so nothing ships silent *today*.

**And the archive is stale for my voice work too.** `UkraineMod.big` was packed 00:52; the re-rendered
clips are 03:09. Verified by extracting five clips from the archive and hashing them against source:
`ukwsea`, `ukacua`, `ukmsea`, `ukhmaa`, `uktsa` — **all five MATCH=False**. So the duplicate fix, the
loudness fix and the entire music track are **on disk, not on the player's machine**. Re-packing is
`release`/`integrator` work; I do not deploy.

Build-order note for the re-pack: the archive must be verified to contain `Data\INI\Music\UkrMusic.ini`
**and** `Data\Audio\Tracks\UKR_*.mp3` **and** retail track names must still resolve — a `Music.ini` that
replaced rather than merged would silently delete the other three factions' scores. Check 5 is the guard.

---

## 6. DECISION, RESOLVED — not a menu

`FOR REVIEW\DECISIONS-AUDIO.md` is closed out as follows.

**Music — DECIDED: ship our own track, both slots, tonight.**
- Cost: two INI lines per template (8 total), the payload already staged.
- Trade-off: one straight-through 128 s theme at the load and score screens beats a curated 4-track
  cycle, but it is *ours*, it is defensible provenance, and it reads as a faction rather than as the
  credits music. The in-match cycle waits for a script round-trip gate, deliberately.
- **Rejected:** `Silence`/`Game_Silent` (in my last report I recommended this — **I was wrong**. "Honest
  silence" was the safe answer when I believed no track was possible. A friend's first eight seconds are
  too expensive to spend on silence when a track is one line away). Rejected: retail reuse (reskin tell).
  Rejected: reusing GLA/USA in-match tracks (signature-tuned; a campaign veteran names them).

**EVA voice — DECIDED: stop spending agent-hours, buy the top five lines.**
- Cost: one ~30-minute session with a Ukrainian-accented English speaker, 5 lines.
- Trade-off: ~₹ two coffees for the highest-reach 5 assets in the mod versus 8.4× less top end
  permanently. Everything else about the voice stays as-is and disclosed.
- **Rejected:** the 5-profile espeak plan (its own falsification test fails — pitch does not move
  formants). Rejected: full 43-line re-record tonight (scope, and it makes the EVA-vs-unit contrast the
  new tell).

**Unit voices — DECIDED: shipped as a disclosed layered compromise.**
- Cost: already paid tonight (~90 s render, byte-identical INI).
- Trade-off: one narrator with per-set register/pace/level, zero duplicate bytes, versus five human
  actors we do not have. Not a cure; a narrowing. Re-record only the lines in §4.3 if money appears.

---

## 7. WHAT I DID AND DID NOT DO

**Done (all in lane, all gated):**
- `mod\work\audio\gen-ukr-music.ps1` — new. Synthesises both tracks, encodes MP3, runs 7 gates with 6
  self-tests. Deterministic. The only external call is `ffmpeg -codec:a libmp3lame -b:a 192k`.
- `mod\work\audio\out\UKR_Theme.{wav,mp3}`, `UKR_Score.{wav,mp3}` — the deliverables, hash-pinned §1.1.
- `wav-analyze.ps1` cross-check on the decoded MP3 — 0 clipped samples (independent code path).
- `mod\uk\Data\Audio\Tracks\UKR_Theme.mp3` — **replaced** the pre-fix copy that had been staged, and
  re-verified by decoding the deployed file (−18.7 dBFS first 8 s).
- `mod\work\audio\gen-voice-rollout.ps1` — **edited**: per-set voice profile + per-emotion level shaping.
- `mod\uk\Data\Audio\Sounds\*.wav` — 137 clips re-rendered (my lane). 154 total, all valid, 0 silent.
- `mod\uk\Data\INI\Voice\UkrVoiceRollout.ini` — rewritten, **byte-identical** (0 diff lines).
- `mod\work\audio\voice-distinct.ps1` — new. Distinctness/loudness/duplicate measurement.
- `mod\work\audio\eva-quality.ps1` — new. EVA top-end and level-spread vs a 277-clip retail reference.
- `mod\work\audio\audio-ship-audit.ps1` — new. Archive presence audit (the gate that never existed),
  with a negative self-test proving it can fail.
- `mod\work\queue\AUDIO-MUSIC-L4.txt`, `AUDIO-MUSIC-SCRIPT-L4.txt` — proposals.

**Not done, stated plainly:**
- **Nothing is deployed. The archive still predates all of tonight's work. No audio heard by anyone.**
- **In-match music is not implemented** (§3) — blocked on a script round-trip gate that does not exist.
- **I cannot listen.** Every quality claim is spectral/level/salience measurement + source reading.
  Spot-listen `UKR_Theme.mp3` before the verdict is treated as final — a human ear should confirm the
  *composition*, because no gate I wrote can tell you whether the tune is good, only that it is there,
  is not silence, is not distorted, and is not a copy of itself.
- I did **not** fix `CheckEvaBlocks.ps1`'s no-op `-SelfTest` (shared tool, not my lane) — flagged for
  whoever owns `tools\`.
- I did **not** touch `Eva.ini`, `Voice.ini`, `Speech.ini` or `SoundEffects.ini`. Zero edits to all four.

## 8. ONE THING TO APPROVE

**Re-pack and deploy.** Every source artifact is in place and green; the only thing standing between the
user and a Ukraine theme in the first eight seconds is a stale `.big`. That is `release`'s call, not mine,
and it is the last item in this report that is one approval from being audible.

