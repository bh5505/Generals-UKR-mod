# SLAVIC-VOICE-PILOT.md — accented English unit voice for the Strilets (pilot)

**B-08 (voice engineer), 2026-11-28.** User direction: *"What if we repurpose the GLA sayings but do
so in a Slavic accent so it sounds Ukrainian?"* This is the PILOT: **14 clips, one unit**
(`Ukr_GLAInfantryRebel`, the Strilets), one event set (the Rebel voice set). Nothing deployed, no
retail file touched.

## Lead facts

- **14 clips / 9 events / 1 unit.** All format-verified RIFF/WAVE, PCM, mono, 22050 Hz, 16-bit.
- **Unit:** `Ukr_GLAInfantryRebel` (Strilets) in `mod\uk\Data\INI\Object\UkraineFaction.ini`.
- **The wiring is CLONE EVENTS, not redefinitions — proven safe for GLA's own use of the same
  events by engine source, twice over:**
  1. `AudioManager::newAudioEventInfo` (`GameAudio.cpp:843-853`) returns the **existing** info when
     a name is added twice — a second definition of a retail event is *silently discarded*. The
     "redefine the retail AudioEvent block in our overlay" plan from the original brief cannot work.
  2. The retail `RebelVoice*` events are **shared with the enemy GLA and the EVA layer** (census
     below). Even a working global redefinition would have re-voiced the GLA AI opponent and
     corrupted GLA EVA lines. New names (`UkrRebelVoice*`) are invisible to everyone else: nothing
     else in the data points at them, and nothing retail is redefined or shadowed.
- `AudioManager::init()` loads flat `Data\INI\Voice.ini` and then every `.ini` in the directory
  `Data\INI\Voice\` (`INI::loadFileDirectory`, `INI.cpp:192-217`: tries `<dir>.ini` first, then
  `loadDirectory`). So `mod\uk\Data\INI\Voice\UkrVoicePilot.ini` **adds** 9 new events alongside
  retail's 666 — this is additive, the same shape as the proven EVA `SideSounds` append.

## Shared-event census (why clones were mandatory)

Retail references to the Rebel voice set outside the Strilets (all in `mod\work\inizzh\Data\INI\`):

| Consumer | Uses |
|---|---|
| `Object\GLAInfantry.ini`, `DemoGeneral.ini`, `ChemicalGeneral.ini`, `GC_Chem_GLAUnits.ini`, `GLACINEUnit.ini`, more | all `RebelVoice*` unit barks for GLA itself |
| `Eva.ini` (GLA SideSounds) | `RebelVoiceBaseAttack`, `RebelVoiceBuildingStolen` — GLA's own EVA "base under attack" / "building stolen" clips |
| `Upgrade.ini` | `ResearchSound = RebelVoiceUpgrade*` (4 GLA upgrades) |
| `FXList.ini` | `Name = RebelVoiceDie` |
| `CommandButton.ini` | `UnitSpecificSound = RebelVoiceModeBoobyTrap` |

A global redefinition would have hit every one of these. The clones touch **none** of them.

## Voice: how the accent is actually made

A-18's finding (`ENGLISH-EVA.md`) was that `-v uk` on English text "garbles vowels". Measured this
session with `--ipa`: the truth is more precise — **espeak-ng 1.52.0 falls back to the English
dictionary word-by-word** (`(en)ðɪs...(uk)` markers), so `-v uk`/`-v ru` give almost *no* accent,
while `-v pl` applies Polish *spelling* rules and garbles ("command" → `kˈɔmmant`). Neither
extreme is what the user asked for. The fix is the custom voice file A-18 said a true accent
needs:

`uk-en` (installed idempotently into the portable espeak-ng-data by
`mod\work\audio\gen-rebel-voice.ps1`; provenance copy at `mod\work\audio\tts\uk-en\uk-en-voice.txt`):

```
name ukrainian-accent-english
language en            ; English dictionary = intelligible
tunes s1 c1 q1 e1

speed 80

replace 00 D d     ; "this" -> "dis"
replace 00 T t     ; "think" -> "tink"
replace 00 w v     ; "we" -> "vi", "work" -> "vork"
replace 00 V a     ; "up" -> "ap"
replace 00 3: o    ; "work/first" -> "vork/forst"
replace 00 @2 a    ; function-word schwa: "the" -> "da"
```

Verified against retail `en-029`'s own `replace 00 D d / 00 T t[` usage. Remaining schwas are left
English **on purpose** (that is where A-18's "garbled" came from; consonant substitutions carry the
accent). Proof on "This is Strilets. The building is taken. We work here.":

| voice | espeak output |
|---|---|
| `uk` (bare) | `ðɪs ɪz stɹˈɪlɪts / ðə bˈɪldɪŋ ɪz tˈeɪkən / wiː wˈɜːk hˈiə` — no accent |
| `uk-en` (ours) | `dɪs ɪz stɹˈɪlɪts / da bˈɪldɪŋ ɪz tˈeɪkən / viː vˈok hˈiə` — Slavic |

Settings: **speed 145** (slightly under A-18's 150 so substitutions land), **pitch 42, amplitude
175** (same duty-officer register as the EVA set), then A-18's full radio chain: 300 Hz HP ×2 +
3400 Hz LP ×2 (cascaded RBJ biquads, 22050 Hz), soft knee 30000, ceiling 32000, RMS target
**3200** (measured retail `irebsea.wav` = 3237; achieved 3199–3200, peaks ≤ 30800, no hard
clipping — retail clips hard-clip at 32767).

## espeak-ng crash class (resolved — the binary was never broken)

The Windows app-errors A-18 saw were reproducible as three distinct, boring causes, all engineered
around in `gen-rebel-voice.ps1`:

1. `Set-Content -Encoding utf8NoBOM` **fails on Windows PowerShell 5.1** → the input file never
   exists → espeak prints `Failed to stat() file ...`. Fix: write text with
   `[System.IO.File]::WriteAllText` + `UTF8Encoding($false)` (A-18's own method, kept).
2. espeak **folds non-ASCII IPA to `?`** whenever stdout/phonout is redirected (locale "C"). Not a
   crash — but it mojibakes provenance files. The `uk-lines.tsv` IPA column therefore shows `?`
   where a non-ASCII IPA glyph would be; the accent evidence table above is from unredirected
   output.
3. Missing output directories throw `DirectoryNotFoundException` from `WriteAllText`/`Copy-Item`
   (looks like an "application error" in the log). The script now creates both.

## The 14 lines (our own text — NOT the retail actor's words)

Retail WAV names (`irebsea`, `irebmoa`, ...) encode only event + letter; there is no recoverable
line text in the archives, and deliberately none was transcribed — no impersonation. These are new
plain-English radio-register lines a Ukrainian squad leader would say, in vocabulary the
substitutions render well (no Russian phrasing; "Strilets" is read natively by espeak):

| Event (clone) | Sound | Line |
|---|---|---|
| UkrRebelVoiceSelect | ukrebsea | Strilets here, command. |
| UkrRebelVoiceSelect | ukrebseb | Yes, command? |
| UkrRebelVoiceMove | ukrebmoa | Moving out now. |
| UkrRebelVoiceMove | ukrebmob | On the move. |
| UkrRebelVoiceMove | ukrebmoc | Going to position. |
| UkrRebelVoiceAttack | ukrebata | Opening fire! |
| UkrRebelVoiceAttack | ukrebatb | Attacking target. |
| UkrRebelVoiceCreate | ukrebseh | Strilets ready for duty. |
| UkrRebelVoiceSubdue | ukrebsba | We take them alive. |
| UkrRebelVoiceGarrison | ukrebgaa | Taking the building. |
| UkrRebelVoiceFear | ukrebfea | We must fall back! |
| UkrRebelVoiceCapture | ukrebcaa | Capturing the building. |
| UkrRebelVoiceCapture | ukrebcab | Flag going up! |
| UkrRebelVoiceBoobyTrapInstall | ukreba2a | Trap is set. |

Per-clip text + ASCII-folded IPA kept at `mod\work\audio\tts\uk-en\uk-lines.tsv`.

## Re-pointed events (13 field edits, one object)

`mod\uk\Data\INI\Object\UkraineFaction.ini`, `Object Ukr_GLAInfantryRebel` block only:

- `VoiceSelect` → `UkrRebelVoiceSelect`
- `VoiceMove`, `VoiceGuard`, `VoiceEnter`, `VoiceEnterHostile`, `VoiceGetHealed` → `UkrRebelVoiceMove`
- `VoiceAttack` → `UkrRebelVoiceAttack`
- `VoiceFear` → `UkrRebelVoiceFear`
- `VoiceCreate` → `UkrRebelVoiceCreate` (inside `UnitSpecificSounds`)
- `VoiceSubdue` → `UkrRebelVoiceSubdue` (inside `UnitSpecificSounds`)
- `VoiceGarrison` → `UkrRebelVoiceGarrison` (inside `UnitSpecificSounds`)
- `InitiateSound` in the capture `SpecialAbility` (ModuleTag_17) → `UkrRebelVoiceCapture`
- `InitiateSound` in the booby-trap `SpecialAbility` (ModuleTag_20) → `UkrRebelVoiceBoobyTrapInstall`

`Ukr_StormVolunteer` (same file, line 16514+) still uses the retail `RebelVoice*` events — left
alone on purpose (pilot scope). It can be flipped with the same 13 mechanical edits once the user
approves the voice; the clone events already exist, zero new audio needed.

## Gates

| Gate | Result |
|---|---|
| `tools\IniSanity.ps1` | **PASS** — 0 problems across 17 INI files |
| `tools\CheckShipHygiene.ps1` | **PASS** — 1211 files in ship tree, 0 failures |
| WAV format, all 14 | **PASS** — PCM 0x0001, mono, 22050 Hz, 16-bit |
| RMS vs retail `irebsea.wav` (3237) | 3199–3200 (target 3200) |
| Deploy | **NOT DONE** (orchestrator runs `DeployMod.ps1`; expected CheckDeployParity FAIL until then) |

## Rollback

Nothing in retail is modified, so there is nothing to restore:

1. Delete `mod\uk\Data\INI\Voice\UkrVoicePilot.ini` (adds 9 new events only — no redefinition).
2. Delete `mod\uk\Data\Audio\Sounds\ukreb*.wav` (14 files, our own names, referenced by nothing
   else).
3. Revert the 13 field edits in `mod\uk\Data\INI\Object\UkraineFaction.ini` lines 16150–16290 back
   to `RebelVoice*` (git-less project: the exact before-state is in the list above).

Then redeploy. GLA, the EVA layer, upgrades, FX and command buttons never referenced any of it.

## Honest limits (I cannot listen)

- **Synthetic accent, not human.** This is espeak-ng with six phoneme substitutions — a
  text-to-speech engine doing "dis", "da", "vi" — not a Ukrainian voice actor. It should read
  as radio-net Slavic-learner English; it will not sound like a person.
- **Accent strength is a dial, not a guarantee.** Six substitutions were chosen to keep core
  intelligibility (A-18's complaint). If the user wants it thicker, add e.g. `replace 00 eI aI`
  or schwa flattening — one line in `uk-en-voice.txt`, regenerate.
- **Prosody is flat** (known espeak limit, DESIGN.md §7). "We must fall back!" has the same
  affect as "Trap is set."
- **Clips run 1.5–2.9 s** vs retail's 0.8–1.5 s for the same events — espeak spells short lines
  long. In-game random pick and `Limit` behaviour are unchanged, but rapid clicking will sound
  more repetitive than retail (2–3 variants vs retail's 5–7).
- **A human must listen to**, in order: `ukrebsea` (select — the most-heard clip),
  `ukrebmoa` (move), `ukrebcaa` (capture — longest), `ukrebfea` (fear), checking (a) every word
  is intelligible through the radio band-limit, (b) the accent is present but not comic,
  (c) volume in-game matches other units (RMS-matched to retail, so it should), (d) the
  "Strilets" name itself reads correctly.
