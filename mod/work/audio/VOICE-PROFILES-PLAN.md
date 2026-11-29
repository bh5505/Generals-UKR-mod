# VOICE-PROFILES-PLAN.md - Step 2: give the Ukrainian voice set per-archetype speaker profiles

**Audio Lead (L9), 2026-11-28.** Written after Step 1 (the EVA remap) landed. This is a plan, not a
shipped change. Nothing here has been applied.

---

## 0. The problem this fixes

All **137 unit-voice clips** and all **43 EVA clips** are rendered by **one espeak-ng speaker at one
fixed setting**. Verified in `mod\work\audio\gen-voice-rollout.ps1:11-38`:

```
-Voice 'gmw/uk-en'   -Speed 150   -Pitch 42   -Amplitude 175     (every clip, no per-unit override)
```

Consequence: a T-72 crew, a MiG pilot, a saboteur, an angry mob and a HIMARS battery are the **same
voice at the same pitch**. Retail gave each archetype its own timbre, and that timbre difference is
the single loudest faction-identity signal a C&C faction has.

Measured support (Hann-windowed FFT, Step-1 audit): spectral centroid across select clips is
**694-1095 Hz** - and that spread is caused entirely by *which words were spoken*, not by a different
speaker. A real crew-vs-pilot contrast would be far wider and, crucially, consistent across all of a
unit's clips.

Second, smaller defect: **137 clips collapse to 113 distinct audios** (14 groups byte-identical, e.g.
six clips all rendering "Crushing."). Repeated clicks therefore repeat the exact same waveform.

---

## 1. What "profile" means - and what it cannot mean

A profile is a per-archetype triple of espeak settings **plus** a per-profile front-end trim. That is
all espeak-ng gives us. It changes perceived **register, pace, size and distance** - it does **not**
create a new human identity. Five profiles still sound like five *renderings of the same synthetic
speaker*, not five people. Say so to the user before this ships; overclaiming here is the project's
worst reporting habit.

What it does buy, which is real: a friend stops hearing "one narrator" and starts hearing "a tank
crew / a pilot / a crowd". That is the head-turn.

---

## 2. Proposed profiles (exact flags)

Base chain stays exactly as shipped (do not change it - it is proven byte-identical to the shipped
clips, see `gen-eva-detect.ps1` self-test):

```
synthesis : espeak-ng -v gmw/uk-en -s <Speed> -p <Pitch> -a <Amplitude> -f <txt> -w <wav>
band-limit: 300 Hz HP x2, 3400 Hz LP x2   (RBJ biquads, Butterworth Q, 22050 Hz)
level     : RMS match, soft knee above 30000, ceiling 32000
format    : PCM mono 22050 Hz 16 bit, no BOM
```

Per-profile deltas:

| Profile | Archetypes | `-p` | `-s` | `-a` | Front-end trim | Why |
|---|---|---|---|---|---|---|
| **P1 CREW** | tanks, HIMARS, Shilka, light tank, decoys | 30 | 140 | 185 | HP 250 Hz, LP 3000 | Low, slow, close-miked inside a hull; narrower band reads as "headset in a turret" |
| **P2 PILOT** | MiG, F-16, eject | 52 | 165 | 170 | HP 400 Hz, LP 3600 | Higher, faster, thin - radio from a cockpit; least low end of any profile |
| **P3 GRUNT** | workers, RPG, rebel/storm, angry mob | 44 | 150 | 175 | HP 300 Hz, LP 3400 (unchanged) | The current sound; line infantry baseline |
| **P4 SNEAK** | saboteur/Sokol, hijacker/trophy, Vesna | 38 | 128 | 150 | HP 320 Hz, LP 2800, +2 dB at 900 Hz | Quiet, slow, close whisper-close; narrow band = "whispered into a mic" |
| **P5 COMMAND** | EVA (all 43 clips) | 42 | 150 | 175 | unchanged | **Do not change EVA** - already user-approved by ear |

Notes:
- `-p 30` is the practical floor; espeak-ng below ~28 becomes buzzy and unintelligible.
- `-s 128` on P4 plus short lines risks over-long clips; watch the 3.0 s ceiling.
- P5 is a no-op on purpose. The user has already accepted EVA by ear; changing it silently would
  discard that approval. Only P1-P4 are in scope.

---

## 3. Which of the 24 voiced units maps to which profile

24 objects carry `Ukr*` voice fields (238 fields total). Mapping by archetype, not by object count:

| Profile | Objects (object INI name) | Events |
|---|---|---|
| **P1 CREW** | `Ukr_GATankScorpion`, `Ukr_GALightTank`, `Ukr_GAVehicleInflatableT72` | UkrScorpionTank* (6) |
| | `Ukr_GATankMarauder` | UkrMarauderTank* (8) |
| | `Ukr_AmericaTankAbrams` | UkrCrusaderTank* (8) |
| | `Ukr_GAVehicleQuadCannon` (Shilka) | UkrQuadCannon* (9) |
| | `Ukr_GAVehicleHimarsTruck`, `Ukr_GAVehicleInflatableHimars` | UkrScudLauncher* (9) |
| | `Ukr_GAVehicleBombTruck` | UkrBombTruck* (6) |
| | `Ukr_GAVehicleTechnical` | UkrTechnical* (9) |
| **P2 PILOT** | `Ukr_ChinaJetMIG` | UkrMig* (7) |
| | `Ukr_AmericaJetF16` | UkrRaptor* (9) + `UkrPilotVoiceEject` |
| **P3 GRUNT** | `Ukr_GLAInfantryWorker`, `Ukr_Zel_/Hrom_/Melnik_GLAInfantryWorker` (4 objects, one set) | UkrWorker* (17) |
| | `Ukr_GLAInfantryRebel`, `Ukr_StormVolunteer` | UkrRebel* (11) |
| | `Ukr_GLAInfantryRPGTrooper` | UkrRPGTrooper* (10) |
| | `Ukr_GLAInfantryAngryMob` | UkrAngryMob* (5) |
| **P4 SNEAK** | `Ukr_GLAInfantrySaboteur`, `Ukr_Sokol` | UkrSaboteur* (11) |
| | `Ukr_GLAInfantryHijacker` | UkrHijacker* (10) |
| | `Ukr_Vesna` (3 hack barks only; select/move are `NoSound` by design) | UkrBlackLotusVoiceHack* |
| **unchanged** | `Ukr_GLAStingerSite` (1 clip) | UkrStingerSiteSelect - a building, no crew |
| **silent by design** | `Ukr_GLAInfantryTerrorist`, `Ukr_Shtab` | `NoSound` - leave alone |

Total re-render scope: **P1 55 clips, P2 17, P3 43, P4 24 = ~139 slots over 113 distinct texts.**

> The shared-set facts are **retail-faithful and must be preserved**: the 4 worker objects share one
> set, Saboteur and Sokol share one set, the T-72 set covers the light tank and the inflatable decoy.
> A profile is applied **per event set**, not per object, so this stays true. If someone re-renders
> per object instead, the decoy stops sounding like the real tank and the deception breaks.

---

## 4. How to implement without breaking Step 1

1. **Do not edit the generators in place.** `gen-voice-rollout.ps1` is the single source of truth for
   lines + clone-INI emission. Add a `-ProfileMap` parameter and a profile table; leave the defaults
   byte-identical so a no-arg run reproduces today's output exactly (prove it with a hash spot-check,
   the same self-test trick that validated `gen-eva-detect.ps1`).
2. **Only WAV bytes change.** Event names, `Sounds` lists, clone AudioEvents and every `Voice*` field
   stay as they are. Step 1's EVA work is untouched (EVA is P5 = no-op).
3. **The 14 byte-identical groups close naturally** once profiles split by unit: the six "Crushing."
   clips become e.g. P1 x4 / P2 none / P3 none - but clips *within* one profile still collapse. To
   break those, vary the trim slightly per variant index (e.g. `-s` +-3 wpm) or accept the repeat.
4. **Gates after any run:** `CheckEvaBlocks.ps1` (EVA untouched but cheap), `IniSanity.ps1`,
   `CheckShipHygiene.ps1`, plus the 188-file WAV audit (format/RMS/duration/clipping) and a
   duplicate-hash recount to confirm the intended split.
5. **Snapshot first** (`Version.ps1 -Tag audio-profiles-v1`), as always.

---

## 5. Honest caveats

- **I cannot audition any of this.** Every number in this plan is derived from spectrum, RMS,
  duration, duplicate hashing and espeak parameter semantics. I have never heard a clip. The pitch
  and speed values above are engineering judgement from espeak's 0-99 range, **not** from listening.
  Expect at least one profile to land wrong and need a second pass.
- **Prosody stays flat.** espeak-ng gives no stress control. "Fox two!" and "Ejecting!" will still not
  sound urgent, in any profile. No flag fixes this; it needs a different engine or a human.
- **Profiles are not people.** Five settings is a real improvement in distinctness but it is not
  five soldiers. Do not describe it to the user as new voice acting.
- **Verify ranges empirically without listening:** after a run, re-measure spectral centroid and
  duration per profile. P1 centroid should sit clearly below P3's and P2 clearly above it, and P4
  should show the narrowest band. If they do not separate numerically, the parameters are wrong even
  before anyone hears them - that is a real check that can fail.
- **Scope note:** this plan covers unit voices only. In-match music (still shared vanilla score) and
  battle SFX (no Ukrainian weapon/explosion/engine sounds) are untouched and remain the larger
  soundscape gaps flagged in the Step-1 audit.

---

## 6. Effort

Small: one parameter table plus a front-end-trim hook in an existing, working generator, then one
re-render of 137 clips (~2 min of compute) and the standard gate run. The lines are already written;
no new text, no recording, no human involved.
