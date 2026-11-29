# Decisions (Product Owner, 2026-11-27)

Recorded verbatim-ish so future sessions do not re-litigate them.

---

## D1 — Strings: English

> "English words because we don't know Ukrainian."

**Decision:** all shipped player-facing strings are **English**, with correct Ukrainian proper nouns where
the name IS the thing (Tryzub, Kalyna, Bohdana, Shtab, Hrom, Melnyk, Zelenskyy). No machine-translated
Ukrainian in the shipped CSF.

**Rationale:** the owner and their friends cannot read Ukrainian. Authenticity is carried by nouns,
imagery and mechanics, not by putting unreadable text on every tooltip. A future Ukrainian-language CSF
can be shipped *alongside* English at zero risk (the engine resolves `Data\<language>\Generals.csf` from
a registry key) — that is a v2 option, not a v1 dependency.

## D2 — Foreign aid power: random

> "Random foreign aid is awesome I like the joke of it."

**Decision:** the Foreign Aid power delivers a **random** shipment of donated equipment, tier-gated.
The joke is that nobody knows what is in the box. The player does not choose.

Design lock: random is the point. Do not "improve" it into a pick-1-of-3. Variance is acceptable because
the power is cheap relative to expected value and the absurdity is the feature (an ambulance with no
locomotor that lands and cannot move is *correct*, do not fix it).

## D3 — Voice: try Zelensky's own English audio

> "see if you can find enough clips of Zelensky speaking in English that you could pull from. Or perhaps
> there's enough audio of him speaking English out on the internet that you could copy his voice close
> enough to then apply to whatever sayings you're developing for in game sounds."

**Decision:** pursue real **Zelensky English speech** as the voice source for the faction.

### What the research found (important, and it changes the shape of the plan)

- There **is** a substantial corpus of English-language Zelensky audio, but it is overwhelmingly
  **formal addresses**: UK Parliament (Feb 2023), US Congress (Dec 2022), joint press conferences,
  Davos, etc. Transcripts and official audio/video exist (president.gov.ua, parliamentlive.tv,
  C-SPAN, americanrhetoric.com).
- The register is therefore **speech-making**, not **RTS unit acknowledgements**. There are no recorded
  lines of him saying "unit ready", "moving out", "insufficient funds", "construction complete".
- So the audio must be **built from a corpus**, not simply clipped. Three viable routes, to evaluate in
  that order:
  1. **Corpus from real words.** Take real English Zelensky speech, isolate the words we need
     ("ready", "yes", "no", "stop", "go", "attack", "we will win"), and construct lines. Highest
     authenticity, most labour, limited vocabulary.
  2. **Voice conversion.** Build a model from the corpus, synthesise the required lines, then apply
     voice conversion so the output has his timbre. Far broader vocabulary coverage.
  3. **Text-to-speech trained on the corpus.** Most flexible, weakest fidelity.
- **Legal / ethical constraints, non-negotiable:**
  - This is a **real living person**. Do not produce anything he did not plausibly say. Never generate
    statements on political topics, endorsements, or anything that could be mistaken for a real quote.
  - Restrict generated speech to **generic military UI vocabulary** ("unit ready", "orders received",
    "attack", "insufficient funds"). Nothing that could be misquoted.
  - Ship with a clear in-game credit/README note stating the voice is constructed from public speeches
    and is not a recording of the President endorsing anything. This is non-negotiable for distribution.
  - If the corpus word cannot be found and conversion quality is poor, **fall back** to re-pointing to
    least-wrong existing audio + Ukrainian/English text. A bad synthetic voice is worse than silence.

### Outcome — D3 closed: do NOT build a Zelensky voice set

Researched, tested, and **rejected on evidence** (2026-11-27). Recorded so nobody re-opens it.

**Audio was obtainable.** `president.gov.ua`, `hansard.parliament.uk`, `congress.gov` all return 403 to
this machine and the Internet Archive's C-SPAN media returns 401 — but **Wikimedia Commons carries the
full 57-minute US Congress address as public domain**, plus a CC-BY press statement and 2025 Oval Office
video. The agent downloaded and transcribed **78 minutes / 5,633 word tokens** of verified English (and
correctly excluded a Commons file that is described in English but whose speech is Ukrainian).

**The vocabulary census kills it.** Of 28 target UI words, **13 never occur** — and they are precisely the
mechanical ones. Verified independently:

| word | count | word | count |
|---|---|---|---|
| unit | **0** | insufficient | **0** |
| building | **0** | funds | **0** |
| construction | **0** | upgrade | **0** |
| select | **0** | move | **0** |
| confirm | **0** | ready | **0** |
| attack | 4 | win | 8 |

Of the 67 EVA lines the game needs, **3** have all their words present, and those are mid-sentence
fragments. So corpus splicing yields **3 defensible lines against 67 required** — and mixing 3 real
words into 37 robotic lines sounds like a defect, not a voice.

**Worse: the words that exist are war rhetoric.** Every instance of `attack` is inside "If Russian
missiles attack us"; every `win` inside "we will win because we are united". Extracting them produces a
one-second fake quote of a head of state. A spliced voice set would consist *entirely* of the words he
says **about invasion**, because he never says the words he'd need about units.

**Splicing was tested, not assumed.** Connected speech has no silence at word boundaries — an ASR-aligned
cut of `ready` returned `'string.'`, `'STRAIN'`, `'It's raining.'`; `attack` returned `'styles, it thick.'`

**One thing was salvageable and is kept as proof.** A real standalone **"Yes."** cut from the Congress
address (2071.58–2072.28 s, public domain, no synthesis): 22 050 Hz mono 16-bit, 0.700 s, peak −1.0 dBFS,
**27.0 dB SNR** (stock GLA EVA measures 10.4–27.1 dB), and independent ASR of the shipped file returns
"Yes". Kept at `mod\work\audio\voice\prototype\EvaCAND_Ukr_Yes.wav` as evidence the method works — the
corpus is simply too small.

### Consequence — what we shipped instead

The **espeak-ng Ukrainian EVA set** (37 clips, `Data\Audio\Speech\English\` +
`Data\INI\Speech\EvaUkrainian.ini`) is the shipped solution. Formant synthesis, no donor voice, no
consent question, unmistakably machine-generated by construction. It is route 3 with the impersonation
removed.

**Decision: adopt the espeak set, drop D3's voice-cloning ambition.** D3's *goal* — a faction that
sounds Ukrainian rather than GLA — is met. Its *method* — cloning a real head of state — is not, and the
evidence says it never could be from this corpus.

**Remaining honest gap:** unit barks are still English voice sets and loading music is still `Load_GLA`.
Both are separate, tractable problems that do not require impersonating anyone.

---

## D4 - General portraits: real photograph for Zelenskyy, archetypes for Hrom and Melnyk

**Recorded 2026-11-29 because it was missing and got re-litigated twice.** ed-team correctly
pointed out that WAR-ART-DIRECTION.md §5 asserted this as a decision with no author, and that
DECISIONS.md - the file this project uses for user directives - had no portrait entry. It was
therefore indistinguishable from an agent's preference.

**This IS a user requirement.** It is recorded in the session's own objectives as
"Real photograph for Zelensky; no voice-cloning of real people".

**The rule, in one line:** a real published photograph for a **living, named, recognisable head of
state**; an invented modern **archetype** for the eighty-year-dead historical figures.

- **Zelenskyy** - ZelenskyPortrait.tga / _48 / _192, built from
  mod\artwork\portraits\zelensky_source.jpg via 	ools\MakePortrait.ps1. **Crop and grade only.
  Do not stylise the face, do not repaint it, do not generate a likeness.** The reason is not
  licensing: an invented face of a living person is a *fabrication* of them, whereas a real
  photograph is an actual image of them used for commentary. The generated likeness was rejected
  for that reason and the rejection stands.
- **Hrom (Mykola Tverdokhlib) and Melnyk** - rendered archetypes, deliberately **not** likenesses.
  Their archival photographs are unusable (grainy, low-contrast newsprint), an invented face is
  better art, and being eighty years dead with no living public identity they carry far lower risk.
- **Treatment must be consistent.** The known failure in practice was that the photograph was
  "twice as colour-saturated as the set" - a press photo dropped into a render set. Fix by
  background desaturation and vignette behind an explicit skin guard, **never** by touching the
  face. Measured after the fix: corner luminance 12.8 / 17ish against Hrom 15.8 and Melnyk 15.3,
  background saturation 0.216 against 0.189/0.189, face-region centre unchanged at ~104.

**Note on proposal\art\portrait-zelenskyy.svg:** that stylised vector *is* the user's stated
reference for the icon set, and it remains the reference for style and palette. It is not a
directive to draw his face - the SVG is a low-detail icon, and using it at 192x192 would ship the
"stick figure" the user rejected.
---

## D5 - Music: Dorian rewrite APPROVED now; keep looking for something better

**Recorded 2026-11-29 08:29.** User's words: *"Approve Dorian rewrite for now but open to something better down the road if it exists."*

**Decision:** rewrite UKR_Theme from D harmonic minor into the Ukrainian Dorian idiom. This is approved
and should proceed. **It is explicitly a provisional choice** - if a genuinely better approach turns up,
it supersedes this and the Dorian version does not get defended out of sunk cost.

**Why the current theme fails** (measured by audio-lead, not opinion):
- D harmonic minor, **zero C naturals, zero B naturals** - that is klezmer/Balkan colour.
- **97% stepwise motion, one leap in 35 intervals** - it is a chorale, not a folk melody.
- **92 BPM 4/4 with a 1-and-3 backbeat.** Hopak and kolomyika are **2/4 with hard accents**.

Only the instrumentation is Ukrainian; the composition is not. A friend hears "nice background music";
a Ukrainian hears a Balkan war film.

**The target:** C# -> C, add B natural, **76 BPM, 2/4**, asymmetric phrase lengths. That is the Dorian
idiom with the accent pattern the dance forms actually use. Cost roughly one hour.

**Standing constraint from D3, which still applies:** no voice cloning of real people. Instrumental only.

**What would make me prefer something better:** a real recording under a licence that permits
redistribution; a public-domain folk performance; or a commissioned piece. **All three are worth taking
over a synthesised rewrite if they can be had**, because the honest ceiling of synthesis here is "plausible
and clearly not human". Do not let the Dorian version block a real one later.

**Status 2026-11-29 09:52: the Dorian render is SHIPPED.** `mod\uk\Data\Audio\Tracks\UKR_Theme.mp3`
is now the Dorian file — 3 029 412 B, 192 kbps CBR, 126.158 s, 0 clipped samples, sha256
`731465B1DAF70662D89A403504B317C8F390F2499CB7CF114A2CD4CE2F943FDB`. Measured change: pitch content
`C D E F G A A#` -> `C D E F G A B` (C and B natural in, Bb out), intervals 97.1% stepwise / 2.9%
leaps -> 77.4% / 22.6%, 92 BPM one-accent-per-two-beats -> 76 BPM one accent per beat. Previous file
kept for rollback: 3 078 940 B, sha256
`FB0C06AAD157021FB7460B9979E75836DF2DC06F5517D55040C20246E26C5BC5`.

### D5b - The path to real music: ONE PUBLIC-DOMAIN SCORE

**Recorded 2026-11-29. This is the standing "something better down the road" answer, and it is one
manual task, not a research project.**

> **Do this.** Open **IMSLP** (imslp.org) or **Wikimedia Commons**, search **`hopak`** or
> **`kolomyika`**, pick a transcription with a clear **public domain / CC0** deed, download the
> **PDF**, and save it to `mod\work\audio\source\`. That is the entire task - roughly ten minutes.
>
> **Why a score and not a recording:** a PD *score* removes the two questions that cannot be settled
> by ear - *is this the right mode* and *is this the right metre* - because a published transcription
> answers both authoritatively. I can then render an honest performance of a real tune instead of
> inventing one. It is also unambiguous licence-wise, unlike any recording.
>
> **If a real recording is available instead,** the spec is: 44.1 kHz/16-bit WAV, 90-150 s, 60-80 BPM
> in 2/4, sopilka / drymba / bandura / violin / bubon, clean final cadence with no fade-out, no
> reverb, no EQ, no normalising. **Licence: CC0 or public domain ideal; CC-BY acceptable** (credited);
> **unusable** - "free for personal use", YouTube rips, streaming rips, phone memos. This is a
> redistributed package and the deed must permit redistribution.
>
> **If you would rather pay:** **£80-250** buys a solo sopilka player 90-120 s in 2/4 at 68-76 BPM,
> dry close mic, one WAV. That beats the synthesiser outright and is the best money on the audio
> list. A 3-5 player ensemble is £300-900 and is the only option that beats it further, because the
> strongest "real" signal is human micro-timing (10-40 ms) that no synthesiser reproduces.

**Cost to the project of any of these: under an hour of my time.** Cost of the Dorian rewrite
standing: zero, because it is already shipped and already acceptable. **The Dorian theme is the floor,
not the ceiling** - it gets retired without argument the moment a clean score or recording arrives,
and it will not be defended on sunk cost. Full reasoning and the honest ceiling of synthesis:
`review-ring\AUDIO-LEAD-DORIAN.md` §4.

**Acceptance test for whatever arrives:** the replacement must be measurably *not* the current theme
on the two numbers that moved it (pitch content and interval distribution), and it must still decode
at 192 kbps CBR with zero clipped samples after re-encode. Taste remains a human call.
---

## D6 - Sidebar palette: move from GLA olive to the Ukrainian blue family APPROVED

**Recorded 2026-11-29 09:05.** User's words: *"Olive sidebar approved"* - approving the palette migration
that art-director proposed and then correctly refused to take unilaterally.

**The measurement that forced it.** Shipped sidebar, weighted by how often each row is on screen:

| | share of opaque pixels |
|---|---|
| **Blue** (Ukrainian flag) | **0.18 %** |
| **Gold** (Ukrainian flag) | **0.13 %** |
| **Sand/olive** (GLA desert palette) | **29.45 %** |

The faction's own flag is **0.31 %** of its own interface; the palette DESIGN-LAW L1/L3 forbids is
**95x more present**. That is the single most persistent reskin tell left, and it is why the icons read as
GLA even when every individual drawing is Ukrainian.

**Root cause, found:** 	ools\StencilLib.ps1:20-37 is a centralised palette table, and four of its five
body tones are yellow-green olive (#59614d #5d6b4e #6b7a5a #4a5240 #3d4338 #39422f).
**#0057B7 appears nowhere in the library.** The cameo system was commissioned in an olive palette with
gold as its only accent, so every icon inherits it.

**What changes.** Shift the body tones into a **cool blue-grey steel** family, and make the faction accents
actually register. Concretely:

- body tones: hue-rotate the olive family toward blue-grey. **Desaturated steel, not flag blue** - a
  saturated blue body would turn every icon into a blue blob and read as cartoonish at 60x48.
- g / plate: keep dark, shift cooler (currently #14160f, near-black olive).
- rame / cross: follow the body family.
- **accents stay**: #FFD500 yellow, #c9a227 gold, and add #0057B7 so the flag colour is present by
  design rather than by accident.
- ink, ed, steel unchanged.

**Target:** blue+gold share of the sidebar from **0.31 %** to a majority, with olive under 5 %.

**Scope and risk, stated honestly:** this is a **palette edit plus an atlas re-bake that changes 47
approved icons at once**. It reverses the art language approved in round 6. That is why it needed the user
and why it is not reversible per-icon without a full re-bake from the pre-change sheet.

**Sequencing constraint:** the Soviet-star replacement (ukr_cb_logo.tga, ukr_ui_factionpage.tga)
**ships first**. The star is the wrong national symbol on screen every second; the palette is a quality
tell. Do not let the palette re-bake delay the star fix.

**Verify before shipping:** re-measure the same way (share of opaque pixels per colour family, weighted
by on-screen exposure) and report before/after numbers. Do **not** accept "it looks bluer".
---

## D7 - EVA language: ENGLISH with a Ukrainian accent (settled)

**Recorded 2026-11-29, user's words: "i agree that it should be english with a ukrainian accent".**

This closes a conflict between two project documents that had disagreed for days:

- `mod\work\ENGLISH-EVA.md` (2026-11-27) records the user asking, of the robotic Ukrainian espeak EVA:
  *"something in English with a Ukrainian accent so you can understand what is being said."*
- `DECISIONS.md` D1 says all player-facing strings are English because the owner and their friends cannot
  read Ukrainian.
- But a review-round-7 audio spec (written by the orchestrator) instructed **Ukrainian** for the announcer.
  That was an unrecorded assertion, it contradicted both documents above, and the Grok delivery followed it.

**The rule, now unambiguous:**

- **EVA / announcer = English, spoken with a Ukrainian accent.** It is the voice that says "base under
  attack" dozens of times a match; it must be understood in a firefight.
- **Unit barks = English with a Ukrainian accent.** Same register rule as above.
- **Ukrainian proper nouns stay Ukrainian** (Tryzub, Bohdana, Hrom, Shtan, Strilets) - per D1, authenticity
  is carried by the nouns, not by unreadable sentences.
- **Authenticity is carried by names, imagery and mechanics**, not by making the announcer unintelligible.

**Why the accent and not neutral English:** the accent is the faction's voice identity without costing
comprehension. A neutral American announcer would be a reskin tell; an unintelligible Ukrainian one is worse.

**Consequence for the delivery already in the tree:** the five Grok clips are Ukrainian and technically
excellent (1.964% energy above 3.6 kHz, 10.8x the espeak set, 0.88x retail). **They are the wrong language
and must not ship as the announcer.** Re-deliver the same five lines in English with a Ukrainian accent, and
the quality work carries over - only the words change.