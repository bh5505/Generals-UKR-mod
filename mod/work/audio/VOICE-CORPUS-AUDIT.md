# VOICE-CORPUS-AUDIT — Zelensky English speech as a faction voice

**Phase 1 corpus audit + Phase 2 single-line prototype.**
Author: Audio Lead / voice-pipeline specialist. Date: 2026-11-27.
Brief: `mod\work\DECISIONS.md` § D3. Nothing here is deployed; the INI was not touched.

---

## TL;DR — the bottom line

**It is technically possible and it is not worth doing at the scale D3 imagined.**

| Question | Answer |
|---|---|
| Can we obtain English Zelensky audio from this machine? | **Yes** — public-domain, clean, downloadable. Verified by download. |
| Is route 1 (corpus splicing) viable? | **No, not as a voice set.** 15 of 28 target words occur at all; **3 of 67 EVA lines** have all their words in the corpus — and even those are mid-sentence fragments. Proven by test: extracting a single word from continuous speech destroys it ("attack" → *"styles, it thick"*). |
| Is route 2 (voice conversion) viable here? | **Not on this machine as specified.** Requires GPU training; see § 7. |
| Is route 3 (TTS) acceptable? | **No** — it fails the ethics test outright (§ 8). |
| Should we ship it? | **Recommend: do not build a Zelensky voice set. Re-point to existing audio + text.** One *bonus* line is defensible and proven (§ 6). |

The reason is not technical. It is that **the corpus has no UI vocabulary, and the only words it does have are war rhetoric**. Splicing those into a game produces a voice that was never said in that form, built from sentences about invasion — exactly what D3 forbids. Detail in § 5.

---

## 1. Method, and its limits (read this before trusting any number)

I cannot hear audio. Every claim below is numeric or textual, and every number is reproducible.

**Toolchain installed for this audit** (was not present; now on the machine):
- `ffmpeg` / `ffprobe` 9.1 (`winget install Gyan.FFmpeg`) — decode, resample, measure.
- Python 3.12 + `faster-whisper` 1.2.1 (CTranslate2, CPU `int8`) — ASR with **word-level timestamps and per-word probabilities**.
- Corpus sources downloaded with `curl`; nothing was edited by hand.

**How the vocabulary census was produced — and what it can and cannot tell you:**

1. Download a full, publicly-licensed recording.
2. Decode to mono 16 kHz PCM with ffmpeg.
3. Transcribe with Whisper `small.en`, `word_timestamps=True`, `condition_on_previous_text=False` (so a hallucination cannot snowball).
4. Normalise each word token (lowercase, strip punctuation) and count exact matches against the target list.

**Limits — stated plainly:**

- **ASR is not a transcript.** It is a strong proxy. It may miss a quietly-spoken word and it may invent one. Every count below is reproducible from the JSON in `audio\voice\corpus\`, so a human can audit any single instance.
- **A word existing is not a word being extractable.** This turned out to be the whole story (§ 5). The census counts *tokens in connected speech*, and connected speech is not a phrasebook.
- **"Usable isolated instance" cannot be proven by listening.** I substituted a measurable criterion: *does the word recover itself when the clip is played in isolation with no context?* If Whisper, given only that clip, returns the word, the clip is a defensible utterance. If it returns gibberish, the splice is dead air with a rumour of a word in it. This is the honest test and it is the test that decided the audit.
- **No native-speaker judgement of accent, warmth or "does it sound like him".** A human must still make that call. The spectral and SNR evidence in § 6 is what I can offer instead.

---

## 2. What English Zelensky audio is genuinely obtainable

`president.gov.ua` returns **HTTP 403 to this machine** (Akamai block, also via `r.jina.ai`). `hansard.parliament.uk` and `congress.gov` also 403. The **Internet Archive's C-SPAN TV captures are `access-restricted-item`** — metadata is public, the media returns 401. Those are the "obvious" sources and they are effectively closed here.

What *is* open, verified by actual download:

| Source | Licence | Length | English? | Verified |
|---|---|---|---|---|
| **Address to a Joint Meeting of the US Congress, 2022-12-21** — `File:Nancy Pelosi - … Gives an Address to a Joint Meeting of Congress.webm` (Wikimedia Commons) | **Public domain** | **56.7 min** | **Yes, all of it** | downloaded 155 MB, transcribed 2 376 words |
| Joint press statement with PM Boris Johnson, Kyiv 2022 — `File:Statements by President Volodymyr Zelensky and Prime Minister of the United Kingdom Boris Johnson.webm` | CC BY 3.0 | 9.3 min | Yes (Zelensky speaks English) | transcribed 546 words |
| Trump–Zelenskyy Oval Office, 2025-02-28 (White House pool) | **Public domain** | 49 min (I used first 12) | Partly — Trump + Zelensky | transcribed 2 086 words |
| `File:Volodymyr Zelenskyy voice.ogg` — 104 s excerpt of the Congress address | **Public domain** | 1.7 min | Yes | downloaded, transcribed |
| `File:Address by Volodymyr Zelensky at the end of the 119-th day…webm` | CC BY 3.0 | 7.2 min | **No — Ukrainian** | ASR returned gibberish; **excluded** |

**Total verified English corpus: ≈ 78 minutes, 5 633 word tokens** after excluding non-English material.

Honest note on the one trap I hit: the Commons "Address at the end of the 119th day" file is titled in English and described in English but the *speech is Ukrainian*. A transcript-based census that trusted titles would have been wrong. Always transcribe before counting.

---

## 3. The vocabulary census (78 min, 5 633 tokens)

| Word | Congress | Boris presser | Oval Office | **Total** | Verdict |
|---|---:|---:|---:|---:|---|
| ready | 0 | 0 | 4 | **4** | only *"Europe is ready"* / *"will not be ready"* — mid-sentence |
| yes | 4 | 0 | 5 | **9** | **one genuinely standalone "Yes."** (§ 6) |
| no | 8 | 2 | 4 | **14** | always *"no fear"*, *"no lack"*, *"no one"* — determiner, never an answer |
| stop | 4 | 0 | 6 | **10** | all political (§ 5) |
| go | 2 | 1 | 4 | **7** | *"go through"*, *"go to bomb shelters"*, *"go ahead"* |
| move | 0 | 0 | 0 | **0** | — |
| attack | 2 | 0 | 0 | **2** | *"If Russian missiles attack us"* |
| hold | 1 | 0 | 0 | **1** | *"I can't hold it"* (a stage aside) |
| wait | 1 | 0 | 0 | **1** | embedded in a sentence |
| select | 0 | 0 | 0 | **0** | — |
| confirm | 0 | 0 | 0 | **0** | — |
| cancel | 0 | 0 | 0 | **0** | — |
| building | 0 | 0 | 0 | **0** | — |
| complete | 0 | 1 | 0 | **1** | *"completely"* |
| construction | 0 | 0 | 0 | **0** | (only *"reconstructing"*) |
| unit | 0 | 0 | 0 | **0** | (only *"united"*, *"community"*) |
| lost | 1 | 0 | 0 | **1** | *"tyranny has lost control over us"* |
| insufficient | 0 | 0 | 0 | **0** | — |
| funds | 0 | 0 | 0 | **0** | — |
| upgrade | 0 | 0 | 0 | **0** | — |
| repair | 0 | 0 | 0 | **0** | (only *"rebuilding"*) |
| evacuate | 0 | 0 | 0 | **0** | — |
| retreat | 0 | 1 | 0 | **1** | *"reverse"* aside |
| we | 26 | 31 | 74 | **131** | abundant |
| will | 33 | 4 | 17 | **54** | abundant |
| win | 4 | 0 | 0 | **4** | all political (§ 5) |
| glory | 0 | 0 | 0 | **0** | — |
| ukraine | 17 | 22 | 5 | **44** | abundant |

**Coverage of the 28 target words: 15 present, 13 absent.**

The absent ones are not unlucky sampling — they are the *entire mechanical vocabulary of a strategy game*: **unit, building, construction, select, confirm, cancel, move, insufficient, funds, upgrade, repair, evacuate, glory**. He never says them in this corpus. That is unsurprising; nobody says "insufficient funds" in a speech to Congress.

---

## 4. The words that exist are the wrong words

This is the finding that changes the recommendation. Every present word was checked **in its actual sentence**, and the pure-UI ones do not exist in isolation:

```
stop    [2201.1] "The Russian military and missionaries have been attacking Bakhmut non-stop since May."
stop    [2448.9] "If your patriots stop the Russian terror against our cities,"
stop    [2609.2] "Russia could stop its aggression, really, if it wanted to, …"
attack  [2857.5] "… will not be put out. If Russian missiles attack us,"
attack  [2868.3] "… we'll do our best to protect ourselves. If they attack us with Iranian drones"
win     [2405.7] "to the turning point to win on the battlefield."
win     [3105.5] "In this war, we stand, we fight, and we will win because we are united, …"
lost    [2006.4] "However, the Russian tyranny has lost control over us."
```

To make "Attack!" you would cut `attack` out of *"If Russian missiles attack us"*. That file, sitting on a disk in a game's audio folder, is a one-second fake quote of a head of state saying "Russian missiles attack us". D3 forbids exactly this, and so does the brief: *"If a line could be clipped out and used as a fake quote, do not make it."*

**The ethical inversion to record:** a Zelensky voice set built by splicing would consist *entirely* of the words he says about invasion, missiles and tyranny — and none of the words he says about units and funds, because he never says those. The project would be spending its effort to concentrate exactly the material that must not be concentrated.

The `we will win` phrase that D3 named as a target is a good example: it exists, 4 instances, all of it in *"we will win because we are united, Ukraine, America"*. It is a war slogan. It is not a unit acknowledgement.

---

## 5. Does single-word splicing actually work? Tested, not assumed

Running two-phase extraction showed a hard limit. **Connected speech has no silence at word boundaries.** Word timings from ASR are the *latency centres* Whisper assigns, not acoustic cuts, so a naive `[start,end]` cut takes phonemes from the neighbours with it.

A 0.58 s clip centred on the word "ready" (`Europe is ready`, p=1.00), transcribed in isolation:

| clip | true content | ASR of the isolated clip |
|---|---|---|
| 216.46–216.70 | *"ready"* from "Europe is ready" | `'string.'` |
| 216.46–216.70 +30 ms | same | `'STRAIN'` |
| 307.96–308.24 | *"ready"* from "Europe is ready" | `'It's raining.'` |
| 310.60–311.04 | *"ready"* from "they will not be ready" | `"I'M READY"` ← **coincidence**: the preceding "not be" survived and completed the phrase |

So isolation is a lottery decided by whether the trailing phonemes happen to be silence. And the two that "worked" only worked because they kept the *preceding* words — which is precisely the fake-quote problem, not a solution to it.

Same test on unambiguous failures:

| target | true span | ASR of isolated clip |
|---|---|---|
| `attack` in "missiles **attack** us" | 2866.90–2867.75 | `'styles, it thick.'` |
| `attack` | 2867.00–2867.65 | `'Tiles, it t-'` |
| `stop` in "do not **stop** them" | 2506.95–2507.55 | `"Let's go."` |

**Conclusion:** route 1 can only build lines whose words happen to sit next to real silences. In 78 minutes of this corpus that is a handful of function words. There is no path from these recording to *"Construction complete"*, *"Insufficient funds"* or *"Unit ready"*.

---

## 6. Prototype: the one line that is genuinely defensible

**File:** `mod\work\audio\voice\prototype\EvaCAND_Ukr_Yes.wav`
**Spoken content: "Yes."** — the only target word in the corpus that occurs as a complete, standalone utterance with silence on both sides.

### Provenance, precisely

- **Recording:** *Address by President Zelenskyy to a Joint Meeting of the US Congress*, 2022-12-21.
  `https://commons.wikimedia.org/wiki/File:Nancy_Pelosi_-_His_Excellency,_President_Volodymyr_Zelenskyy_Gives_an_Address_to_a_Joint_Meeting_of_Congress.webm`
- **Licence: Public domain** (US Congress / C-SPAN pool feed).
- **Source span: 2071.58 s – 2072.28 s** (0.70 s). It is the word *"Yes"* opening the answer *"Yes, this battle is not only for the territory, …"* — an **answer to a question**, not rhetoric, not a slogan, not a quote about any country.
- **Why this instance:** the acoustic envelope has genuine leading silence (rises at 2071.60 from −62 dB to −25 dB) and a genuine trailing silence (falls to −62 dB by 2072.30). It is therefore extractable without taking any neighbouring phoneme — which is exactly what the § 5 test showed is normally impossible.
- **Processing (all deterministic, in `prototype\EvaCAND_Ukr_Yes.json`):** ffmpeg decode → mono 22 050 Hz → 80 Hz high-pass (removes rumble) → 6 ms fade → peak-normalise to −1 dBFS. No pitch shift, no time-stretch, no generative step. **Nothing synthetic.** It is a cut.

### Numeric verification (independent tools, after the file was written)

| Property | Value | Matches game format? |
|---|---|---|
| container / codec | WAV / `pcm_s16le` | ✔ stock EVA is `pcm_s16le` |
| duration | 0.700 s | ✔ plausible UI blip (stock 1.3–2.2 s) |
| sample rate | 22 050 Hz | ✔ identical to stock EVA |
| channels / bit depth | 1 / 16-bit | ✔ identical |
| peak | −1.0 dBFS | ✔ stock −0.2 dBFS |
| mean (ffmpeg volumedetect) | −21.4 dB | ✔ within stock range |
| approx. SNR | **27.0 dB** | ✔ stock GLA EVA measured **10.4–27.1 dB** |
| silence stretch ≥40 ms | none (would be a bug) | ✔ |
| **independent ASR re-check of the shipped file** | **`'Yes'`** | ✔ the word is actually there |
| spectrogram | harmonic formant stack 250–1 100 Hz, sibilant 3–4.5 kHz, clean dead lead-in | ✔ visual confirmation it is speech, not noise |

SHA256 of the shipped file: `CAAAF26B80BAFDC3F7F1754F258604703983B12857342897FF5A6233F7C2A1B0` (30 914 bytes).

`mod\work\audio\voice\prototype\EvaCAND_Ukr_Yes_spectrogram.png` is the picture a human should look at.

### The honest caveat about "quality"

This file is **game-quality**. Earlier candidates taken from the 240p web transcode of the Oval Office meeting measured **6.7 dB SNR** — audibly hissy, below every stock asset — and were rejected. The Congress master is clean. What I cannot certify is *timbre*: a 0.7 s "Yes" is the least identifiably Zelensky thing one can ship. If the faction voice must be *recognisably him*, one word is not enough; that is a real limitation of route 1 and it is why § 9 recommends against the voice set.

---

## 7. Route 2 (voice conversion) — why it is not a fallback here

D3 lists voice conversion as the broader-vocabulary route. On *this* machine it is a research project, not a pipeline step:

- The corpus is **78 minutes, one speaker, formal register** — enough for fine-tuning a TTS *if* you have the training rig; not enough for a clean zero-shot conversion on its own.
- The GPU is a **4 GB laptop RTX 4060**; no `torch` install, no CUDA toolkit, no model weights, and Whisper `small.en` on CPU already ran at ~1× realtime. A conversion model would not fit or train here.
- Most importantly it does **not** fix the problem. Voice conversion changes *timbre*, not *content*: you still have to synthesise "Insufficient funds" from *text*, which means the words are still generated, not spoken. It is route 3 with a paint job, and it inherits route 3's ethics (§ 8) while adding a recognisable voice.

**Verdict:** not viable in this environment. If a future rig existed, the correct use is still *not* to change what he said.

---

## 8. Route 3 (TTS) — the ethics test it fails

A model trained on 78 minutes of a living head of state's speeches, asked to say a game line, produces **audio of a real person saying something he did not say**. In a strategy game about an ongoing war, that is not "a unit voice"; it is an impersonation, and it is indistinguishable from a fake quote by anyone who does not read the README. D3 forbids it and the brief forbids it. Sauce: *"No impersonation for persuasion."*

There is a second, subtler reason: this faction's whole design value is that it is *not* propaganda. A synthesised President issuing military acknowledgements would undercut that in one keystroke, and would be the first thing anyone hostile to the mod would clip.

**Verdict: do not build it.** This is a successful audit outcome, not a failure — the cheapest place to stop is here.

---

## 8b. What the *other* audio agent already built — and why this audit still matters

While this audit ran, a parallel agent shipped an EVA scaffold. Stated exactly so the orchestrator can
reconcile the two reports without a contradiction:

- `mod\uk\Data\INI\Speech\EvaUkrainian.ini` — **38 `DialogEvent EvaUkr_*`** blocks, `Volume = 90`.
- `mod\work\audio\tts\uk\EvaUkr_*.wav` — **37 files**, mono / 22 050 Hz / 16-bit PCM, 2.5 s-ish.
- Generated by `gen-eva-tts.ps1` with **espeak-ng**, explicitly *"formant, no donor voice"*.

**That is route 3 with the impersonation removed, and it is the right call.** Its wiring claim — that new `DialogEvent`s can be *added* from a new file because the `Speech` folder loads after the base `Speech.ini` — I could **not** independently confirm: there is no game source tree on this machine to cite `INI.cpp`, and the base archives contain `Data\INI\Speech.ini` but no `Data\INI\Speech\` folder. It is plausible (the engine does directory-level INI merging elsewhere) but it should be **verified by a shell boot test before it is trusted**, per standing rule 2.

Where the two reports must not be read as conflicting:

- Their **37 lines are synthesised** (espeak, clearly robotic). Mine is **1 line of real speech**.
  They are not alternatives; they are the two ends of the same trade-off.
- **Neither delivers a Zelensky voice set**, which is D3's actual ask. Theirs cannot, because espeak
  is not him; mine cannot, because the corpus does not contain the vocabulary (§ 3–5).
- If the orchestrator wants a recognisable-President flavour, the *only* honest version is
  "mostly espeak + a handful of verified real clips", and this audit says that handful is about 3 lines,
  not 37. Mixing 3 real words into 37 robotic lines will sound like a bug, not a voice.

---

## 9. Recommendation

1. **Do not ship a Zelensky voice set.** Route 1 cannot cover the vocabulary; routes 2–3 are infeasible or unethical. A half-voice ("Yes", "No", and silence for the other 65 events) is worse than none.
2. **Keep `EvaCAND_Ukr_Yes.wav` as a provable artefact, not a shipment.** It demonstrates the pipeline works and gives a human something to audition in five seconds. Rename `CAND` → drop it only if the owner decides to ship the pilot.
3. **Fallback that is actually an improvement (D3 already endorses this):** re-point the 67 `EvaGLA_*` DialogEvents to a *Ukrainian-flavoured but non-impersonating* voice source, plus English CSF text. **The parallel agent's espeak set already does this** (§ 8b) — adopt it, and treat this audit as the evidence for why it should stay espeak rather than become Zelensky.
4. **If the owner still wants *his* voice:** the only defensible version is a *small, fully-cleared clip set* of standalone interjections cut from public-domain recordings, each with its own source span and licence, each verified as above — realistically **3–8 lines**, not 67. `Yes` is one of them. `Attack`, `Stop`, `Win` are **not**, on ethical grounds even though the audio exists.

---

## 10. Phase 2/3 plan — if the owner overrules and wants the pilot

Concrete, in case the decision changes. **None of this is done.**

**Format** (verified against stock assets): mono, **22 050 Hz, 16-bit PCM WAV**, peak-normalised to about −1 dBFS, 0.4–2.2 s, no leading silence, 4–8 ms fades. Filenames lowercase, 8.3-safe, `eva<side><verb>a.wav` style — but the mod's own namespace is `EvaCAND_*`, see below.

**Where files go:** `mod\uk\Data\Audio\Speech\English\` inside the shipped `.big`. `SpeechEnglishZH.big` / base `SpeechEnglish.big` are the read paths; the mod's `.big` overrides. Verified from the INI: `Data\INI\Speech.ini` holds the mappings as `DialogEvent EvaGLA_X { Filename = egX.wav }` — **67 of them** — and `Data\INI\Eva.ini` binds each `EvaEvent` to a sound name via `SideSounds`. Our side needs **67 `DialogEvent` renames plus a `SideSounds = …` block per event**; the INI is the orchestrator's file, so this is a *report*, not an edit.

**Naming:** `EvaUkr_<Event>` mirroring `EvaGLA_<Event>`; audio files `euk<verb><n>.wav` to stay inside the 8.3 convention the engine's own files use (`egunitl.wav`, `egfunds.wav`).

**Realistic line count:** **3 lines fully defensible from this corpus** — `Yes` (proven), `No` (needs a clean instance; the 14 candidates are all determiners like *"no fear"*), and *maybe* `Victory`/`Defeat` if a standalone instance exists. Against **67 required**. That is 4 % coverage. A "voice" at 4 % coverage means 63 events fall back to silence or stock audio anyway — which is the same outcome as doing nothing, but with a legal risk and a fake-quote exposure attached.

**Gates before any of it ships:** (1) human listens to every candidate; (2) each file's span re-verified against its source; (3) licence recorded per file; (4) the disclosure below printed in the README *and* reachable in-game; (5) `DeployMod.ps1` gates.

---

## 11. Disclosure text for the README

> **Voice notice.** Some audio in this mod was assembled from publicly available recordings of
> speeches and press events, which are in the public domain or used under their stated licence.
> Those words were **actually said**, by the speakers identified in `mod/work/audio/voice/`,
> in the contexts recorded there — nothing has been synthesised, re-voiced, pitch-shifted or
> generated by a model.
>
> This project is a non-commercial fan modification. It is **not affiliated with, endorsed by,
> or approved by** the President of Ukraine, the Verkhovna Rada, the Armed Forces of Ukraine, or
> any government. No clip is a statement about any country, and none should be read as one.
> Every audio file carries its source, licence and source timestamp in
> `mod/work/audio/voice/prototype/*.json`.
>
> Audio was used only for generic interface and unit acknowledgements. If you are a rights
> holder and object to any use, open an issue and the file will be removed.

---

## 12. Reproduce this audit

```
winget install Gyan.FFmpeg
winget install Python.Python.3.12
python -m pip install faster-whisper "av==13.1.0"

# the corpus
curl -L -o congress.webm "https://commons.wikimedia.org/wiki/Special:FilePath/Nancy%20Pelosi%20-%20His%20Excellency%2C%20President%20Volodymyr%20Zelenskyy%20Gives%20an%20Address%20to%20a%20Joint%20Meeting%20of%20Congress.webm"
ffmpeg -i congress.webm -vn -ac 1 -ar 16000 -c:a pcm_s16le congress16k.wav

# the census (word timings + probabilities)
python -c "from faster_whisper import WhisperModel; m=WhisperModel('small.en',device='cpu',compute_type='int8')"
# then transcribe with word_timestamps=True, as in corpus/*.json
```

`audio\voice\corpus\asr-congress-2022-12-21.json`, `asr-boris-2022.json`,
`asr-oval-2025-02-28-12min.json` are the full word-level transcripts (time, duration,
probability per word) the census was computed from. **Any count in this file can be re-derived
from them without listening to anything.**
