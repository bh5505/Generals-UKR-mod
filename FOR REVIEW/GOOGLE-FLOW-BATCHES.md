# Google Flow — batch map and Batch 01 (paste this first)

Flow will not take all 203 at once. Cap is **24 generations per request**. Flow returns **video**. You (or this repo's tools later) pull the audio with ffmpeg. Flow does not write `.wav`, `.mp3`, `delivery/`, or `NOTES.md`.

**Start here: Batch 01 — five announcer lines.** That is the most-heard audio in the game. After those land and sound right, do Batch 02.

Full line text and casting rules stay in `GOOGLE-FLOW-AUDIO-REQUEST.md`. This file is only the cut into Flow-sized pieces.

---

## What to paste into Flow for Batch 01

Copy everything inside the box. One generation per line (5 total). Same voice on all five.

```
BATCH 01 — Ukraine Mod announcer (5 lines)

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- One woman, about forty, calm military announcer. Medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep each clip short (aim under 2 seconds of speech).

Generate five separate clips. Keep the SAME woman for all five.

1) filename target: EvaUkr_BaseUnderAttack.wav
   Sentence: "Base under attack."
   Delivery: urgent but controlled. Slight downward push on "attack". Do not shout.

2) filename target: EvaUkr_UnitLost.wav
   Sentence: "Unit lost."
   Delivery: flat, matter-of-fact, slightly regretful. Must not sound nagging.

3) filename target: EvaUkr_InsufficientFunds.wav
   Sentence: "Insufficient funds."
   Delivery: neutral, almost bored. This line fires repeatedly.

4) filename target: EvaUkr_BuildingLost.wav
   Sentence: "Building lost."
   Delivery: same register as "Unit lost", but heavier.

5) filename target: EvaUkr_GeneralLevelUp.wav
   Sentence: "New rank achieved."
   Delivery: confident, a small lift. This is a reward sound.
```

When the five videos come back, name the downloads after the targets (any video container is fine), then run the extract step below.

---

## After Flow: turn each video into a game WAV (on your machine)

From the folder that holds the five downloads:

```
ffmpeg -y -i EvaUkr_BaseUnderAttack.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le EvaUkr_BaseUnderAttack.wav
ffmpeg -y -i EvaUkr_UnitLost.mp4        -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le EvaUkr_UnitLost.wav
ffmpeg -y -i EvaUkr_InsufficientFunds.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le EvaUkr_InsufficientFunds.wav
ffmpeg -y -i EvaUkr_BuildingLost.mp4    -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le EvaUkr_BuildingLost.wav
ffmpeg -y -i EvaUkr_GeneralLevelUp.mp4  -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le EvaUkr_GeneralLevelUp.wav
```

If Flow gave you `.webm` or `.mov`, change the input extension. Then trim leading/trailing silence so padding is under ~30 ms, or the line will lag every time it fires.

Drop the five WAVs into:

`delivery/eva/`

and add five rows to `delivery/NOTES.md` (filename, "ANN", the sentence, "Google Flow", length, said once?).

Ship path after review: `mod/uk/Data/Audio/Speech/English/` under those same five names. Loudness can be normalised on this end the way the Grok set was.

---

## Batch map (do these in order)

| Batch | Count | Contents |
|---|---|---|
| **01** | **5** | **DONE 2026-11-29.** Announcer FIRST five — installed to `Speech/English/`. Intake: `mod/work/audio/flow-20261129-batch01/` |
| 02 | 19 | Rest of announcer, part A (LowPower through Own ScudStorm ready/launched/detected) |
| 03 | 19 | Rest of announcer, part B (ally + enemy hero lines + remaining) |
| 04 | 14 | Unit cast RIFLE (all Strilets / shared infantry lines) |
| 05 | 18 | VOL (3) + BUILD (15) |
| 06 | 17 | MOB (6) + VSN (3) + SAB (8) |
| 07 | 18 | TRP (10) + T72 (8 of 9; leave upgrade for 08) |
| 08 | 20 | T72 upgrade (1) + ABR (8) + MAR (8) + STG (1) + spare |
| 09 | 21 | SHK (11) + HIM (10) — omit upgrade line if at the cap; put `ukurb` in 10 |
| 10 | 24 | HIM leftover if any + BOM (8) + PIK (10) + RPG (9) — split if over 24 |
| 11 | 21 | MIG (9) + F16 (11) + any leftover |
| 12 | 2 | Music: `UKR_Theme.mp3` + `UKR_Score.mp3` |
| 13 | 4 | In-match: `UKR_Game_01` … `UKR_Game_04` |

Exact line lists for batches 02+ are in `GOOGLE-FLOW-AUDIO-REQUEST.md`. Keep one cast description fixed for an entire batch of unit lines. Do not mix a tanker and a pilot in the same Flow request if you care about them sounding different.

Music batches use the music prompts in the main request file, not the announcer paste block.

---

## Recommendation

Batch 01 is installed. Paste **Batch 02** next (same woman). Then Batch 03 finishes the announcer.

---

## What to paste into Flow for Batch 02 (19 lines)

Same announcer as Batch 01. Copy everything inside the box.

```
BATCH 02 — Ukraine Mod announcer (19 lines)

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as Batch 01: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep each clip short (aim under 2 seconds of speech).
- Pronounce HIMARS as HIGH-marz when it appears. Do not say "Scud" unless the sentence below literally contains those letters.

Generate nineteen separate clips. Keep the SAME woman for all nineteen.

1) filename target: EvaUkr_LowPower.wav
   Sentence: "Low power."
   Delivery: flat report.

2) filename target: EvaUkr_AllyUnderAttack.wav
   Sentence: "Ally under attack."
   Delivery: urgent, one step calmer than "Base under attack."

3) filename target: EvaUkr_BeaconDetected.wav
   Sentence: "Beacon detected."
   Delivery: neutral.

4) filename target: EvaUkr_UpgradeComplete.wav
   Sentence: "Upgrade complete."
   Delivery: short, satisfied.

5) filename target: EvaUkr_CashStolen.wav
   Sentence: "Funds stolen."
   Delivery: sharp report. Not angry.

6) filename target: EvaUkr_VehicleStolen.wav
   Sentence: "Vehicle stolen."
   Delivery: sharp report.

7) filename target: EvaUkr_BuildingStolen.wav
   Sentence: "Building captured."
   Delivery: heavier than a unit loss.

8) filename target: EvaUkr_BuildingBeingStolen.wav
   Sentence: "Building being captured."
   Delivery: a warning, still controlled.

9) filename target: EvaUkr_BuildingSabotaged.wav
   Sentence: "Building sabotaged."
   Delivery: a warning.

10) filename target: EvaUkr_SuperweaponDetected_Enemy_Nuke.wav
    Sentence: "Enemy nuclear missile detected."
    Delivery: controlled alarm.

11) filename target: EvaUkr_SuperweaponDetected_Enemy_ParticleCannon.wav
    Sentence: "Enemy particle cannon detected."
    Delivery: controlled alarm.

12) filename target: EvaUkr_SuperweaponDetected_Enemy_ScudStorm.wav
    Sentence: "Enemy superweapon detected."
    Delivery: controlled alarm. Do NOT say "Scud".

13) filename target: EvaUkr_SuperweaponLaunched_Enemy_Nuke.wav
    Sentence: "Enemy nuclear missile in the air."
    Delivery: alarm, still not a shout.

14) filename target: EvaUkr_SuperweaponLaunched_Enemy_ParticleCannon.wav
    Sentence: "Enemy particle cannon firing."
    Delivery: alarm.

15) filename target: EvaUkr_SuperweaponLaunched_Enemy_ScudStorm.wav
    Sentence: "Enemy superweapon launched."
    Delivery: alarm. Do NOT say "Scud".

16) filename target: EvaUkr_SuperweaponLaunched_Enemy_Sneak_Attack.wav
    Sentence: "Enemy attack from behind."
    Delivery: urgent.

17) filename target: EvaUkr_SuperweaponLaunched_Enemy_GPS_Scrambler.wav
    Sentence: "Enemy jamming our radar."
    Delivery: warning, technical.

18) filename target: EvaUkr_SuperweaponReady_Own_Nuke.wav
    Sentence: "Nuclear missile ready."
    Delivery: reward. A small lift.

19) filename target: EvaUkr_SuperweaponReady_Own_ParticleCannon.wav
    Sentence: "Particle cannon ready."
    Delivery: reward.
```

When the zip lands, send it the same way as Batch 01.

---

## What to paste into Flow for Batch 03 (19 lines)

Last announcer batch. Same woman. Copy everything inside the box.

```
BATCH 03 — Ukraine Mod announcer (19 lines)

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as Batch 01 and Batch 02: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep each clip short (aim under 2 seconds of speech).
- Pronounce HIMARS as HIGH-marz. Do not say "Scud" unless the sentence below literally contains those letters.

Generate nineteen separate clips. Keep the SAME woman for all nineteen.

1) filename target: EvaUkr_SuperweaponReady_Own_ScudStorm.wav
   Sentence: "HIMARS ready."
   Delivery: reward. A small lift. HIGH-marz.

2) filename target: EvaUkr_SuperweaponLaunched_Own_Nuke.wav
   Sentence: "Our nuclear missile is away."
   Delivery: confirmation, confident.

3) filename target: EvaUkr_SuperweaponLaunched_Own_ParticleCannon.wav
   Sentence: "Our particle cannon has fired."
   Delivery: confirmation.

4) filename target: EvaUkr_SuperweaponLaunched_Own_ScudStorm.wav
   Sentence: "Our HIMARS is away."
   Delivery: confirmation. HIGH-marz.

5) filename target: EvaUkr_SuperweaponDetected_Own_Nuke.wav
   Sentence: "Our nuclear missile detected."
   Delivery: confirmation.

6) filename target: EvaUkr_SuperweaponDetected_Own_ParticleCannon.wav
   Sentence: "Our particle cannon detected."
   Delivery: confirmation.

7) filename target: EvaUkr_SuperweaponDetected_Own_ScudStorm.wav
   Sentence: "Our HIMARS is online."
   Delivery: confirmation. HIGH-marz.

8) filename target: EvaUkr_SuperweaponLaunched_Ally_Nuke.wav
   Sentence: "Ally launched nuclear missile."
   Delivery: report, not an alarm.

9) filename target: EvaUkr_SuperweaponLaunched_Ally_ParticleCannon.wav
   Sentence: "Ally particle cannon fired."
   Delivery: report.

10) filename target: EvaUkr_SuperweaponLaunched_Ally_ScudStorm.wav
    Sentence: "Ally superweapon launched."
    Delivery: report. Do NOT say "Scud". An ally may not be Ukraine.

11) filename target: EvaUkr_SuperweaponDetected_Ally_Nuke.wav
    Sentence: "Ally nuclear missile detected."
    Delivery: report.

12) filename target: EvaUkr_SuperweaponDetected_Ally_ParticleCannon.wav
    Sentence: "Ally particle cannon detected."
    Delivery: report.

13) filename target: EvaUkr_SuperweaponDetected_Ally_ScudStorm.wav
    Sentence: "Ally scud storm detected."
    Delivery: report. This one DOES say "scud storm" — the ally may be GLA.

14) filename target: EvaUkr_EnemyBlackLotusDetected.wav
    Sentence: "Enemy infiltrator detected."
    Delivery: warning.

15) filename target: EvaUkr_EnemyJarmenKellDetected.wav
    Sentence: "Enemy sniper detected."
    Delivery: warning.

16) filename target: EvaUkr_EnemyColonelBurtonDetected.wav
    Sentence: "Enemy commando detected."
    Delivery: warning.

17) filename target: EvaUkr_OwnBlackLotusDetected.wav
    Sentence: "Our agent is compromised."
    Delivery: bad news, flat.

18) filename target: EvaUkr_OwnJarmenKellDetected.wav
    Sentence: "Our sniper is compromised."
    Delivery: flat.

19) filename target: EvaUkr_OwnColonelBurtonDetected.wav
    Sentence: "Our commando is compromised."
    Delivery: flat.
```

When the zip lands, send it the same way as Batch 01. After this, the announcer set is complete; Batch 04 starts unit voices (RIFLE).
