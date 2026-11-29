# AUDIO-LEAD — Grok EVA: normalised, installed, and measured

**2026-11-29. Audio Lead. Lane L9.** Re: `mod\work\review-ring\GROK-DELIVERY-20261129.md` Job B.

---

## HEADLINE

| | |
|---|---|
| **Post-gain peak** | **94.81 % – 97.41 % FS** (max 97.41 %) |
| **Full-scale samples** | **0 across all five** (counted on 16-bit integer samples, `\u2265 32767`) |
| **Top-end above 3.6 kHz** | **1.964 % mean**, up from **0.182 %** on the espeak lines they replace — **10.8×** |
| **Retail GLA reference** | 1.719 % — **the Grok set is now 0.88× retail, i.e. +1.2 dB ABOVE it** |
| **Honest verdict** | **Ship the five. They pass every test I can run without ears.** But the EVA is **not** fixed — 38 robotic clips remain, and these five currently **speak the wrong language**. |

**Two of the brief's premises were wrong, and both mattered.** Details in §2 and §3.

---

## 1. What is installed, and that it is reversible

Installed to `mod\uk\Data\Audio\Speech\English\`, byte-identical to the built copies:

| clip | gain applied | peak % FS | at FS | mean \|x\| | top >3.6 kHz |
|---|---|---|---|---|---|
| `EvaUkr_BaseUnderAttack` | +10.27 dB | 95.90 | 0 | 3,520 | 1.317 % |
| `EvaUkr_BuildingLost` | +12.01 dB | 97.41 | 0 | 3,882 | 1.604 % |
| `EvaUkr_GeneralLevelUp` | +11.63 dB | 96.39 | 0 | 4,418 | 1.842 % |
| `EvaUkr_InsufficientFunds` | +10.59 dB | 94.81 | 0 | 3,476 | 3.428 % |
| `EvaUkr_UnitLost` | +11.90 dB | 97.19 | 0 | 3,811 | 1.627 % |

Format preserved on all five: **RIFF/WAVE, PCM 0x0001, mono, 22050 Hz, 16-bit**, durations unchanged
(1.173 / 1.039 / 1.694 / 1.202 / 1.162 s). File count in the directory is still **43**.

**Reversible.** The espeak originals are in `mod\work\audio\pre-grok-eva\`, hash-verified identical to
what they replaced before the swap. Restoring is a copy-back of five files — **no INI involvement**.

**No INI change was needed, and I verified that rather than trusting it.** In live
`mod\uk\Data\INI\Speech\EvaUkrainian.ini`: all five `DialogEvent` blocks present
(lines 31, 26, 46, 16, 21), each with a matching `Filename =`, **43 blocks / 43 `Filename` / 43
`Volume= 90` / 43 column-0 `End`**, no duplicate `DialogEvent` names, and **0 of 43 referenced
filenames missing from disk**.

---

## 2. The brief's "+6.5 dB, 2 dB of headroom" was wrong in both numbers

I want to be precise, because I built the whole gain decision on measurements that contradicted the
brief, and a reader should be able to re-run them.

**The 6.5 dB was the wrong metric.** mean\|x\| over a whole file is diluted by silence; a 1.7 s clip with
lead-in reads quieter than a 1.0 s clip saying the same syllable at the same level. On **gated RMS**
(active-speech frames only) the real gap is **11.05 dB**, not 6.5.

**The "80.1 % peak / 2 dB headroom" was not in the files.** I measured the peaks three independent ways
(my tool, a hand-written byte walker, and a percentile probe). They agree:

> delivered peaks are **35.74 % – 42.06 % FS**, i.e. about **−8 dBFS, not −3 dBFS**
> (max sample +11,726 to +13,782 of 32,767).

So there was never 2 dB of headroom — there was ~7.5 dB. **The brief's own mean\|x\| figures (1,098 vs
my 1,088) were right; only the peak column was wrong.**

**And +6.5 dB is physically not enough**, because of crest factor:

| | crest | peak | gated RMS |
|---|---|---|---|
| retail GLA unit voice (n=277) | **6.13** | 98.8 % | 0.161 |
| espeak set being replaced (n=38) | **6.10** | 97.66 % | 0.160 |
| Grok as delivered | **6.45 – 8.32** | 36–42 % | 0.056 |

At a fixed peak, a higher-crest signal is *necessarily* quieter. Grok's natural speech is more dynamic
than espeak's squashed output, so **matching espeak's loudness by gain alone requires +11 dB, which
clips every clip by 18–62 %.** Gain cannot do it; the extra crest has to be reduced somewhere.

**What I did instead** — and I measured the alternatives rather than picking one:

- Sibling equalisation first (the brief's instruction), then
- each clip's gain **solved by bisection** so its *post-processing* gated RMS lands exactly on target.

That last step matters: a single global pass left a **1.136×** (1.13 dB) residual spread, which is
exactly the "per-clip difference baked in" the brief warned about. Per-clip solving gives
**spread 1.0000× (0.000 dB)** and set gated RMS **0.20098 = target, error +0.000 %**.

**Peak control: a soft knee at 60 % → 97.66 % FS.** I compared it against a lookahead limiter I wrote,
and the per-sample knee was measurably cleaner here (**−22.8 dB mean residual vs −17.7 dB**), touching
only **1.9 – 2.7 %** of samples with a maximum **4.71 dB** reduction. On 1-second announcer lines with
isolated plosive peaks, that is peak control, not crushing.

**It did not cost the top end** — it *raised* it (+0.22 dB). That was the risk, since sibilants are often
the peaks; it did not materialise.

**One honest cost:** at 97.41 % peak the loudest clip still sits a little under retail's 98.8 %, and I
could not go higher without either clipping or more shaping. The set is **+3.9 dB louder than the 38
espeak clips it sits beside** and **+0.5 dB versus retail GLA**. That is the correct direction, but it
means **the five Grok lines will now be noticeably louder than the other 38** — the reverse of the
problem the brief was worried about, and a new inconsistency I am flagging rather than hiding.

---

## 3. ⚠ THE PROBLEM I FOUND, WHICH IS BIGGER THAN LOUDNESS

**The Grok clips are Ukrainian. The system they replace is English. I installed them anyway, because
that is what the brief asked for — but this needs an owner's decision, not my silent acceptance.**

Evidence, because I cannot listen and therefore had to work from documentation:

1. `NOTES.md` (read as raw bytes, not through the console) says, for every clip, **"notes: Ukrainian"**
   — with the phrase itself destroyed to `?` by an encoding bug at write time.
2. The **word-length signature survived** that corruption, and reconstructs to the natural Ukrainian
   phrase in **five of five** cases:

| clip | surviving lengths | Ukrainian phrase | lengths |
|---|---|---|---|
| BaseUnderAttack | 4-3-6 | База під атакою | 4-3-6 ✅ |
| UnitLost | 8-9 | Втрачено підрозділ | 8-9 ✅ |
| InsufficientFunds | 11-6 | Недостатньо коштів | 11-6 ✅ |
| BuildingLost | 8-7 | Втрачено будівлю | 8-7 ✅ |
| GeneralLevelUp | 9-6-8 | Підвищено рівень генерала | 9-6-8 ✅ |

3. The shipped set is English, and that was a **user directive**, recorded in
   `mod\work\audio\ENGLISH-EVA.md`: *"the user said the shipped espeak-ng Ukrainian EVA clips sound
   like a robot and asked for 'something in English with a Ukrainian accent so you can understand what
   is being said.'"*

So these five clips **violate that directive**. Two plausible readings, and they need different actions:

- **If the "English with a Ukrainian accent" directive still stands** → these must **not** ship as the
  final EVA. They are a tone/loudness proof, not a deliverable, and the brief to Grok asked for the
  wrong language.
- **If the directive has since changed back to Ukrainian** → they are correct as to language, and only
  an accent-check by a Ukrainian speaker remains.

**I cannot resolve this without you, and I am not going to pretend the file check settled it.** My
recommendation: **keep them installed for now** (a real voice speaking Ukrainian is closer to the
faction's identity than a robot speaking English, and the 38 English clips are already inconsistent
with the faction), but **do not call the announcer "fixed" until either the language is confirmed or
all 43 clips are re-cut in one language.** `DECISIONS.md` says "Ukrainian EVA set" while
`ENGLISH-EVA.md` says English — the two documents disagree and that is why this happened.

**Also unverified, and not verifiable by me:** the Ukrainian *pronunciation*. Word lengths prove the
right words were requested; they do not prove the orion voice stresses them correctly. A native
speaker needs to hear five clips. That is a two-minute job and I have now asked for it twice.

---

## 4. Is the top end real sibilance, or hiss dressed up as "energy above 3.6 kHz"?

This matters because 10.88× was the number that justified the purchase, and it is the easiest metric to
fake. I ran four tests, each with a self-test that proves it can fail.

**1. Test that had to be withdrawn.** My first floor test gated on the quietest 5 % of frames and read
HF energy at **−1.8 dBFS** on two clips. That admits two opposite explanations — a loud hiss floor, or
no pauses at all because ffmpeg trimmed the silence. It cannot decide, so **I discarded it.**
`grok-eva-floor-slope.ps1` is kept with that caveat written at the top.

**2. Burst concentration — the honest measurement did arrive.** Share of top-end energy carried by the
loudest 10 % of top-end-active frames. Even hiss, by definition, gives ~10 %; real sibilants
concentrate.

| | burst % | calibration |
|---|---|---|
| **Grok** | **89.8 – 94.5 %** (mean 92.5 %) | — |
| espeak replaced | 53.5 – 60.6 % | — |
| synthetic bursty HF | 90.4 % | reference |
| steady hiss | 12.0 % | reference |

**The Grok top end behaves like short, concentrated sibilants, not like a noise floor.**

**3. Spectral flatness (SFM) in 3.6–10 kHz, on HF-active frames — a test that needs no silence.**
Calibrated against theory: white noise should give exp(−γ) = 0.562, and my code returns **0.572**.
Grok measures **0.224–0.317**; espeak 0.049–0.093. Grok is **substantially more noise-like than espeak
but well below white noise** — which is what real sibilance and breath look like, and is precisely the
texture espeak lacked. Grok's minimum frame level is **−46 to −60 dBFS**, i.e. a noise floor low enough
to be inaudible under the game mix.

**Conclusion on question 1:** the top-end improvement is **real, not an artefact**. The clips genuinely
have ~11 dB more top-end content than the espeak lines, concentrated in bursts, with a low noise floor.
**The spectral gap that motivated the purchase is closed.**

---

## 5. Honest verdict — you asked me directly, and I have argued the other side

**My previous position was: synthesis cannot beat a human take, buy five lines from a Ukrainian-accented
speaker, stop synthesising.** I was asked whether Grok changes that.

**Partly, yes — and I want to be exact about which part, because the frame I used before was too coarse.**

Where I was **wrong**: I treated "synthetic" as one property. It is at least two. espeak is *formant*
synthesis — a source-filter model with no recorded speech in it, which is why the top end is absent and
why two-thirds of its energy sat in the 600–1200 Hz buzz band. Grok's output is a *neural* voice model
trained on real speech, and the measurements show it carries the thing formant synthesis structurally
cannot: concentrated top end at retail level (1.96 % vs retail 1.72 %), crest in retail's range
(6.45–8.32 vs 6.13), and a low noise floor. **On the measurements I actually specified, it beats the
human-criterion by a distance and beats espeak on every axis.**

Where I was **right**: a neural TTS is still not a performance. I cannot hear these five, so I cannot
tell you whether the *urgency* reads on `BaseUnderAttack` — the single most-heard line in any RTS, which
fires dozens of times a match at the exact moment the player needs to feel alarm. Grok's notes claim
"calm urgent"; a synthesised "calm urgent" is a register choice made by a model, not a person reacting.
**A human take with real urgency would still be better on that one line**, and it remains the highest-value
single asset in the audio lane.

**So: my view has changed on the mechanism, not on the ceiling.** Neural TTS **is** good enough to
replace espeak and to close the spectral gap — that is a real, measured 10.8× improvement and I was
wrong to imply all synthesis was equivalent. But it is **not** good enough that I will describe the
announcer as *done*, because:

- **38 of 43 clips are still espeak.** These five are the most-heard, not the set.
- **The language is unresolved** (§3), and that is a user-facing defect, not a polish item.
- **I have not heard them.** Every claim above is numerical. Nobody has listened.

**Verdict: these five ship as a genuine improvement to the most-heard audio in the game. Do not call the
EVA fixed.**

---

## 6. Gate status, and a tool defect in the gate the brief told me to run

`CheckEvaBlocks.ps1` → **`RESULT: PASS (no premature EvaEvent terminators)`**, exit 0.

**But `-SelfTest` does not exist on that script, and passing it is silently ignored.** It has one
`param()` entry (`-File`) and no switch. So:

```
PS> CheckEvaBlocks.ps1          -> RESULT: PASS   (real)
PS> CheckEvaBlocks.ps1 -SelfTest -> RESULT: PASS   (the same check, re-run; the flag is discarded)
```

Any agent that "ran the self-test" has proven nothing beyond the plain run. This is the
**"a check that has never failed is not a check"** failure mode, inside the gate that exists because of
the worst bug in this project's history.

**So I proved the gate by injection instead.** I fed it the authentic defect shape (column-0 `End`
closing the `EvaEvent`, `SideSounds` left at top level — the exact 2026-11-27 bug) and it correctly
returned:

```
  PREMATURE End at line 10: EvaEvent closed before SideSounds at line 11
RESULT: FAIL (Eva.ini prematurely terminates EvaEvents)   exit=1
```

**The gate is sound. Its documented interface is not.** Adding a real `-SelfTest` to
`tools\CheckEvaBlocks.ps1` is a 15-line change I recommend the integrator make; I did not do it myself
because `tools\` is not my lane and an unannounced edit to the boot gate is not something to do quietly.

**Separately:** my first injection fixture *passed* — I had indented the inner `End`s, so it was not the
real defect shape and the gate was right to accept it. Worth recording, because a self-test written that
way would have "proven" the gate and proven nothing.

---

## 7. Tools I wrote, with self-tests

All in `mod\work\audio\`. Every one reuses the **canonical** `WavM`/`BandShare` from
`verify-audio-claims.ps1` by extracting it from that file, so top-end numbers stay comparable to the
published 10.88× and cannot drift.

| tool | does | self-test |
|---|---|---|
| `grok-eva-measure.ps1` | peak, at-FS count, gated RMS, ZCR, top-end, nasal band | **5/5 PASS** — incl. proving the full-scale counter both stays quiet at 16384 **and fires** at 32767 |
| `grok-eva-normalise.ps1` | reference levels, sibling eq, global gain, clip prediction | — (superseded by `-final`) |
| `grok-eva-level-experiment.ps1` | candidates A / B1 / B2 / C with predictions | — |
| `grok-eva-limiter-compare.ps1` | shaped knee vs lookahead limiter, by measured residual | — |
| `grok-eva-topend-proof.ps1` | HF-VAD ratio + burst concentration | **PASS** (bursty 90.4 % vs hiss 12.0 %) |
| `grok-eva-floor-slope.ps1` | floor + slope — **withdrawn, see §4** | PASS, but precondition violated on trimmed audio |
| `grok-eva-flatness.ps1` | min frame level + SFM on HF-active frames | **PASS** (noise 0.572 ≈ exp(−γ); tone 0.000) |
| `grok-eva-build.ps1` | one-pass build, reports top-end before/after | — |
| **`grok-eva-final.ps1`** | **the shipped build** — per-clip bisection solve | verified: spread 1.0000×, err +0.000 % |

I fixed three of my own bugs on the way and each is documented at the point of fix: a white-noise SFM
threshold set at 0.6 when theory says 0.562 (I had the threshold wrong, not the code); a burst test whose
FFT window (93 ms) was longer than a sibilant; and a 22 % burst reading that was the **mathematical
ceiling** for a 48 %-duty test signal, not a code fault.

---

## 8. What I did not do, and what is still open

- **Did not launch the game.** qa-lead holds the lease. **No claim here is an in-game observation** — all
  of it is file analysis. Someone must hear these five in a match, at EVA volume 90, against gunfire.
- **Did not touch `SkirmishScripts.scb`.** md5 still `5803F9F6…` (verified on `mod\uk\Data\Scripts\`).
- **Did not mark the audio lane complete.** Explicitly not complete:
  - **38 of 43 EVA clips remain espeak** (10.88× top-end deficit, on the same measurement).
  - **Music is still the placeholder `Credits` track** — the D5b public-domain-score route is now live,
    as you said.
  - **Unit voices remain 0.92× separable**, the worst audio in the game.
- **Did not resize the espeak set to match the new five.** The other 38 are now ~3.9 dB quieter than
  Grok; once the EVA language is settled and the rest is re-cut, they should be normalised together.
- **Not mine to decide:** whether Ukrainian or English is the EVA language (§3). That is the blocking
  question, and it is one line of direction from you, not a work package.

**One line on the novos tooling:** a `suno` toolset (music generation, with an `audio-analysis` call)
appeared in my tool catalog during this task. I have not used it — it is not this lane and music is D5b's
decision — but it is directly relevant to the music gap and someone should evaluate it before any further
hand-rendering.
