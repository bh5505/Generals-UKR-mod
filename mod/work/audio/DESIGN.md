# DESIGN — Ukrainian audio identity, and what we honestly can and cannot deliver

**Date:** 2026-11-27 · **Author:** Audio Lead · Read with `HOW-AUDIO-WORKS.md` and `AUDIT.md`.

---

## 1. The one-sentence position

**We cannot deliver Ukrainian voice acting. What we can deliver, and should, is a Ukrainian-language
EVA announcer generated with our own synthesis, plus a rebuilt EVA channel that currently does not
exist at all — and a large amount of honest silence for unit voices, because a Ukrainian robot voice
is defensible and GLA-flavoured English is not.**

Note the asymmetry, because it is the whole design: synthesis is acceptable for an *announcer*
(short, formulaic, radio-like) and unacceptable for *unit banter* (long, idiomatic, performed every
few seconds). Rationale and the rejected alternatives are below. Nothing here promises an actor we do
not have.

---

## 2. What the problem actually is (measured, not assumed)

From `AUDIT.md`:

| Thing | Reality |
|---|---|
| Unit voices | 254 of 331 live references are GLA voice sets (72%). |
| EVA announcer | **Completely silent.** Not GLA — silent. 49/49 EvaEvents have no block matching our side strings. |
| Drones | Already silent, correctly. |
| Broken names / fields | None. 0 unresolved, 0 mis-scoped. |

So the work splits into two very different jobs:

- **EVA** is a *missing feature*. Cheap to fix, no voice acting needed, big playability win.
- **Unit voices** are a *content problem* that needs a voice. Expensive, and we do not have one.

Treating them as one problem is why this domain sat untouched.

---

## 3. Language: Ukrainian, English, or silence?

The brief asks whether Ukrainian lines with English subtitles are possible.

**Answer: no. The engine has no subtitle channel for EVA or unit voices. This is not a preference, it
is a hard limit — verified.**

- There *is* a subtitle renderer: `InGameUI::militarySubtitle()` (`InGameUI.h:380`,
  `InGameUI.cpp:4455-4526`), typed-on, 4 lines, style in `InGameUI.ini:16-28`.
- It is called **only** from map scripts (`ScriptActions.cpp:2835`, `:3918`) and one debug key
  (`CommandXlat.cpp:4986`). **Nothing calls it from `Eva.cpp`** — `Eva::playMessage` goes straight to
  `TheAudio->addAudioEvent` (`Eva.cpp:530-532`) with no text.
- The CSF even contains 2568 `DIALOGEVENT:*Subtitle` strings
  (e.g. `DIALOGEVENT:EvaChina_UnitLostSubtitle` in `base-csf-dump.tsv:4759`). **No engine code reads
  that namespace.** It is dead data EA authored and never wired up.

So: any Ukrainian audio we ship must stand alone. A player who does not read Ukrainian will not
understand it, and we cannot print the translation.

### Decision: Ukrainian for EVA, and stop there

- **EVA → Ukrainian.** The announcer is short, formulaic, high-frequency, and carries at most 2–4
  content words ("low power", "unit lost", "superweapon detected"). A Ukrainian announcer over
  English UI is exactly what a Ukrainian player expects and what a non-Ukrainian player will learn
  within one match. It is also the single most *audible* identity signal in the game.
- **Unit voices → do not synthesise 254 lines.** Unit barks are long, idiomatic, sarcastic, and
  performance-dependent. Synthesis will sound wrong in a way that grates every 5 seconds of play, and
  a bad voice is worse than no voice. Better to leave the residue in English/silence and be honest.

---

## 4. The three options, evaluated honestly

### Option A — Re-point units to existing base-game voice sets

**What it is.** Change `VoiceSelect`/`VoiceMove`/`VoiceAttack` to USA or China sets. No new assets.

**Honest verdict: partial only.** The available sets are:

| Set family | Language/accent | Fit for Ukraine |
|---|---|---|
| GLA | English, Levantine/Arabic-inflected | **Wrong** — this is the enemy faction |
| USA | English, American | Wrong accent, but same language, plausible military register |
| China | English, Mandarin-inflected | Wrong accent *and* wrong language family |

There is no Slavic, no Ukrainian, no neutral set in the base game. So re-pointing cannot produce a
Ukrainian army — it can only produce *a different wrong army*.

It **is** worth doing where the current mapping is actively offensive or absurd (suicide-bomber lines
on a Ukrainian soldier; a female GLA assassin on our SBU officer; a Scud Storm superweapon voice on a
HIMARS). That is `fragments\UkraineVoice.ini` — 9 sets, not 28.

**Cost:** ~1 hour. **Risk:** none (validated: same line count, 0 invalid refs, object blocks intact).

### Option B — Synthesise / modify audio

**What it is.** Generate our own lines, or filter existing ones.

**Honest verdict: yes for EVA, no for units.** Evidence I actually gathered, not assumed:

I proved the pipeline works end-to-end on this machine:

1. **Format matches perfectly.** Game audio is mono / 22050 Hz / 16-bit PCM
   (verified by byte-inspection of `egunitl.wav`, `euunitl.wav`, `irebsea.wav` — all codec `0x0001`,
   ch 1, 22050, 16). Both synthesisers I tested emit exactly that.
2. **espeak-ng 1.52 has a Ukrainian voice** (`uk`, formant synthesis). Test output
   `uk_probe.wav` = mono/22050/16 PCM. Works, but sounds like a 1980s speech chip.
3. **Piper neural TTS works too.** `uk_UA-oleksa-high` produced
   `piper3.wav` = mono/22050/16 PCM, 3.6 s, genuinely natural-sounding Ukrainian.

**But there is a licensing/ethics wall, and it lands exactly on our own rule.**

The Piper Ukrainian voices are cloned from named real people. I checked the dataset provenance:

| Piper voice | Provenance |
|---|---|
| `oleksa` | *"The voice of: twitter.com/CHOBUDA"* — **a real identifiable person** |
| `mykyta`, `tetiana`, `lada` | Apache-2.0 dataset, but still single-speaker recordings of real volunteers |

The brief says: *"any synthetic voice must be clearly our own generation, not a clone of a real
person."* A Piper voice **is** a clone of a real person. Using `oleksa` is out.

That leaves **espeak-ng `uk`**, which is a *formant synthesiser* — no human recording, no donor, no
consent question. It is unmistakably machine-generated, which satisfies "clearly our own generation"
by construction.

**So Option B resolves to:** espeak-ng Ukrainian for EVA only. Quality is robotic but intelligible,
and as an announcer dry robotic Ukrainian is *more* acceptable than robotic unit banter, because
real military radio traffic already sounds clipped and synthetic.

### Option C — Ship nothing, document the limitation

**Honest verdict: correct for unit voices, wrong for EVA.**

For units this is genuinely the right answer for the residue we cannot fix. A mute-by-design unit is a
shipped decision (our drones already do it). A GLA-accented Ukrainian soldier is a bug the player will
report.

For EVA, shipping nothing means the player has **no** "base under attack", "low power", "unit lost",
"insufficient funds". That is a competitive information channel the AI still has. Not shipping it is
not neutral, it is a handicap. **So EVA must be fixed even if the voice is robotic.**

---

## 5. Recommendation

### Ship this, in this order

**Step 1 — Decide the EVA source. Two variants, both generated and validated:**

| Variant | File | Uses | Choose when |
|---|---|---|---|
| EVA-A | `fragments\Eva.ini` | Existing English EVA clips already on disk | You want the smallest, zero-asset change |
| EVA-B | `fragments\Eva.ini` + `fragments\Eva-uk.ini` + `tts\uk\*.wav` | Our own Ukrainian espeak clips | You want the actual Ukrainian identity (**recommended**) |

Both replace `Data\INI\Eva.ini` (a full file — see the note below on why a patch is impossible) and
both add the same 172 `SideSounds` blocks, one per event per side. EVA-A changes nothing else
(verified: 3439 base lines preserved in order, exactly 860 lines added, 0 duplicate events, 0
unresolved sound names). EVA-B additionally points 148 of those references at the `EvaUkr_*` clips.

**Why a full file and not a small patch** (this cost me an hour; do not repeat it):
`Eva::newEvaCheckInfo()` returns NULL when an EvaEvent name already exists (`Eva.cpp:167-172`) and the
parser then returns early, so a second `EvaEvent UnitLost` block is *silently discarded*. And a file in
`Data\INI\Eva\` loads *after* the bare `Data\INI\Eva.ini` (`INI.cpp:206-220`) — it cannot extend it.
Replacing the whole file is the only route. The `UkraineEva-side.ini` alternative exists but regresses
the lobby label; see that file.

**Step 2 — Apply `fragments\UkraineVoice.ini`.** 9 sets re-pointed, plus the mute Technical fixed.
Validated safe (same line count, identical object blocks, 0 invalid refs).

**Step 3 — Deploy the Ukrainian clips (only if you chose EVA-B).**
`gen-eva-tts.ps1` synthesises 37 clips with espeak-ng (`uk`), verified
mono/22050/16 PCM, 37/37 unique, RMS 4375–5700 (base EVA clips measure 5384–5686,
so the mix level matches). `gen-eva.ps1 -Ukrainian` produced `fragments\Eva-uk.ini`:
37 referenced, 37 existing, 0 dangling.

Deployment detail that matters: our SKU reports language "English", so the clips
must go to `Data\Audio\Speech\English\EvaUkr_*.wav`. `adjustForLocalization()`
tries the language subfolder first and falls back (`AudioEventRTS.cpp:793-806`),
so the plain English path is what will be found. The `DialogEvent` declarations
go in a **new** file `Data\INI\Speech\EvaUkrainian.ini` — new names, so no
redefinition conflict.

**Step 3 — Ship Ukrainian EVA audio (recommended, done and validated).**
`gen-eva-tts.ps1` synthesises 37 clips with espeak-ng (`uk`), verified
mono/22050/16 PCM, 37/37 unique, RMS 4375–5700 (base EVA clips measure 5384–5686,
so the mix level matches). Then `gen-eva.ps1 -Ukrainian` produces
`fragments\Eva-uk.ini` which points all four of our sides at those clips:
37 referenced, 37 existing, 0 dangling.

Deployment detail that matters: our SKU reports language "English", so the clips
must go to `Data\Audio\Speech\English\EvaUkr_*.wav`. `adjustForLocalization()`
tries the language subfolder first and falls back (`AudioEventRTS.cpp:793-806`),
so the plain English path is what will be found. The `DialogEvent` declarations
go in a **new** file `Data\INI\Speech\EvaUkrainian.ini` — new names, so no
redefinition conflict.

**Step 4 — Document the residue.** The known-limitation list in §7 goes into the README so nobody
promises voice acting later.

### Do **not** do this

- **Do not** re-point all 254 references to USA/China sets. It produces three armies' accents in one
  faction and violates Design Law L1/L3 in a worse way than the current state.
- **Do not** use Piper models. They clone named real people, which the brief forbids and which is
  ethically wrong regardless.
- **Do not** ship espeak unit voices. Robotic Ukrainian shouting "Завдання виконано" every 4 seconds
  is worse than English GLA-ish barking, and will read as broken rather than unfinished.
- **Do not** claim we will have voices later. We have no actors, no budget line, and no recordable
  session. Say so.

---

## 6. What Ukrainian units *should* sound like (the brief for whenever we do get voices)

Recorded so an artist can execute this without re-litigating it.

**Register.** Not Hollywood. Ukrainian soldiers in this war are tired, dry, competent, and
unsentimental. Volume is conversational, not shouted. Humour is black and understated.

**Language.** Ukrainian, with Russian only where a character is explicitly from a Russophone unit —
and even then the *service* language is Ukrainian. Never Russian-accented English.

**Vocabulary to use** (real, current, checkable against Ukrainian military usage):
`готовий` (ready), `зрозумів` (understood), `висуваюсь` (moving out), `на позиції` (in position),
`ціль уражено` (target hit), `працюю` (working/engaging), `прикриваю` (covering),
`поранений` (wounded), `відходимо` (falling back), `тримаємо` (holding).

**Vocabulary to avoid.** Soviet-era film clichés (`так точно`, `служу Советскому Союзу`), anything
from the GLA set (`infidel`, `the glorious GLA`), and any Russian "Great Patriotic War" register —
Design Law L2/L3 apply to sound exactly as they do to gold onion domes.

**Per-role casting** (so a future session is scoped):

| Role | Voice |
|---|---|
| Worker / engineer | middle-aged male, calm, clipped |
| Territorial militia / Volunteer | young male, slightly unsure, then steady |
| Regular infantry | adult male, flat professional |
| Drone operator | young, quiet, radio-thin (FPV crews are often very young) |
| Tank crew | adult male, terse, intercom-filtered |
| Artillery | adult male, singsong fire commands |
| Sokol / Vesna (heroes) | one distinct voice each, not the generic set |
| EVA | female, 30s, level, no drama — a duty officer, not a movie trailer |

**Processing.** All of it should sound like it came through a Ukrainian radio net: band-limited
(300–3400 Hz), light compression, no reverb. This is also the trick that makes espeak-ng acceptable —
run it through the same chain and it reads as "radio", not "robot".

**EVA specifically.** Ukrainian, female, dry. `Мало енергії`, `Недостатньо коштів`,
`Втрачено підрозділ`, `База під атакою`, `Виявлено надпотужну зброю`, `Ворожа ракета в повітрі`.

---

## 7. What we CANNOT fix without real voice actors — state this plainly

These are permanent limitations of the current approach. Put them in the README.

1. **Unit barks will not be Ukrainian.** ~245 GLA/US/China references remain after our fragment. Even
   in the best case they stay English with a foreign accent. This is the largest visible gap and only
   recording fixes it.
2. **No emotional performance.** Even the espeak EVA has one flat affect. Real EVA lines have urgency
   ("BASE UNDER ATTACK") vs calm ("upgrade complete"). Synthesis cannot do that modulation
   convincingly.
3. **No subtitles.** Verified: no engine hook exists (see §3). A Ukrainian-language line is
   untranslated on screen, permanently. There is no INI workaround; it would need an engine patch.
4. **No faction-specific battle chatter.** Generals units talk to each other during combat; those
   lines are baked into the voice sets. We cannot author new ones without actors.
5. **EVA lines are reused, not rewritten** in Step 1. They *say* GLA things — `EvaGLA_UnitLost` is a
   GLA-accented English performance. Step 1 makes EVA *present*; Step 3 makes it *Ukrainian*; only
   Step 1 is guaranteed.
6. **Music is still GLA.** `UkrainePlayerTemplate.ini:26-27` uses `Load_GLA` / `Score_GLA`. Out of
   scope for this audit, flagged so it is not forgotten — it is arguably more noticeable than the
   unit barks.
7. **6 of the 49 EVA events stay silent by design.** `SuperweaponDetected_Own_*` and
   `SuperweaponDetected_Ally_*` (6 events) have their entire bodies commented out in base `Eva.ini`,
   with the note *"Currently we play detected only for enemies"*. No faction hears them, including
   GLA, so we match the base behaviour rather than invent a channel. Verified: the generator emits
   nothing for those and reports them individually.
8. **Announcer only — no battle chatter.** Generals units converse during combat and those lines are
   baked into the voice sets. Nothing we do here can produce faction-specific combat dialogue.

---

## 8. Files in this folder

| File | Purpose |
|---|---|
| `HOW-AUDIO-WORKS.md` | Verified mechanics, every claim cited to `file:line`. |
| `AUDIT.md` | What is GLA today, with counts and per-object tables. |
| `DESIGN.md` | This document. |
| `fragments\Eva.ini` | **Generated, complete replacement** for `Data\INI\Eva.ini` with our 4 sides added, reusing existing English clips. 172 blocks, validated. **Zero new audio assets.** |
| `fragments\Eva-uk.ini` | Same, but pointing at our own synthesised Ukrainian clips. 37 of 43 events coverage; the other 6 have no live GLA mapping and stay silent. |
| `fragments\UkraineVoice.ini` | Re-point 9 voice sets + fix the mute Technical. Line-numbered, validated. |
| `fragments\UkraineEva-side.ini` | Alternative to replacing Eva.ini (renames our `Side`). Documented, **not** recommended - it regresses the lobby label. |
| `gen-eva.ps1` | Regenerates `fragments\Eva.ini` from pristine base. `-Ukrainian` emits `Eva-uk.ini`. Re-runnable after any base patch. |
| `gen-eva-tts.ps1` | Synthesises Ukrainian EVA clips with espeak-ng + writes their `DialogEvent` INI. |
| `tts\uk\*.wav` | 37 synthesised Ukrainian EVA clips, ~3.9 MB total. |
| `tts\EvaUkrainian.ini` | `DialogEvent` declarations for those clips. |
| `eva-events.csv` | The 49 EvaEvents and their GLA mappings, for review. |
| `idx\*` | Archive listings for all 8 audio/speech `.big` files. |
| `tts-test\` | Synthesis feasibility probes (Piper + espeak), format-verified. |

## 9. Verification log

| Check | Result |
|---|---|
| Generated `Eva.ini` block balance | 0 depth error |
| Base lines preserved in order | 3439 / 3439 |
| Lines added | 860 (= 43 events × 4 sides × 5 lines), exactly as designed |
| `EvaEvent` count before/after | 49 / 49 |
| Emitted sound names unresolved | 0 of 106 |
| Voice fragment: line count before/after | 21405 / 21405 |
| Voice fragment: object blocks identical | yes |
| Voice fragment: invalid event refs | 0 of 22 changed values |
| Audio format target vs synthesis output | identical: mono/22050/16 PCM |
| Ukrainian clips produced | 37, all unique audio, 0 format mismatches |
| Ukrainian clip RMS vs base EVA RMS | 4375–5700 vs 5384–5686 (matched) |
| `Eva-uk.ini` referenced vs existing clips | 37 / 37, 0 dangling |
| Peak clipping in synthesised clips | 0.01% of samples |

## 10. Reproduce any of this

```powershell
# regenerate the English-clip EVA fix (no new assets)
powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-eva.ps1

# synthesise Ukrainian EVA clips, then wire them up
powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-eva-tts.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-eva.ps1 `
    -Out "mod\work\audio\fragments\Eva-uk.ini" -Ukrainian
```

espeak-ng comes from `espeak-ng.msi` (1.52.0), extracted with
`msiexec /a ... TARGETDIR=...` so no admin rights are needed. The generator
takes `-EspeakDir` if the path differs.
