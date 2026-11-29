# Google Flow — batch map (max 10 per request)

Flow returns **video**. Cap for this project: **10 generations per request** (Batch 02 at 19 failed). Flow does not write `.wav` / `.mp3` / `delivery/` / `NOTES.md`.

**Batch 01 is DONE** (5 announcer lines installed). Everything from Batch 02 onward is ≤10.

Full line text and casting rules: `GOOGLE-FLOW-AUDIO-REQUEST.md`.

---

## Batch map (do in order)

| Batch | Count | Contents |
|---|---|---|
| **01** | **5** | **DONE.** Announcer FIRST five. `mod/work/audio/flow-20261129-batch01/` |
| **02** | **10** | Announcer: LowPower → Enemy Nuke detected — **paste below** |
| 03 | 10 | Announcer: Enemy Particle detected → Own HIMARS ready |
| 04 | 10 | Announcer: Own Nuke launched → Ally Nuke detected |
| 05 | 8 | Announcer: Ally Particle detected → Own ColonelBurton (finishes EVA) |
| 06 | 10 | Unit RIFLE part A |
| 07 | 4 | Unit RIFLE part B |
| 08 | 10 | VOL (3) + BUILD part A (7) |
| 09 | 8 | BUILD part B |
| 10 | 9 | MOB (6) + VSN (3) |
| 11 | 8 | SAB |
| 12 | 10 | TRP |
| 13 | 9 | T72 (+ upgrade `ukura`) |
| 14 | 8 | ABR |
| 15 | 9 | MAR (8) + STG (1) |
| 16 | 10 | SHK part A |
| 17 | 1+10 | SHK leftover (1) + HIM (10); if Flow rejects 11, split HIM into 17a/17b of 6+5 |
| 18 | 1 | HIM upgrade `ukurb` (or fold into 17 if under 10) |
| 19 | 8 | BOM |
| 20 | 10 | PIK |
| 21 | 9 | RPG |
| 22 | 9 | MIG |
| 23 | 10 | F16 part A |
| 24 | 1 | F16 eject `ukpeja` |
| 25 | 2 | Music: `UKR_Theme.mp3` + `UKR_Score.mp3` |
| 26 | 4 | In-match: `UKR_Game_01` … `UKR_Game_04` |

**Practical note on 17:** SHK is 11 lines. Prefer Batch 16 = 10 SHK, Batch 17 = last SHK + 9 HIM, Batch 18 = last HIM + `ukurb`. Keep each ≤10.

Keep one cast description fixed inside a unit batch. Do not mix tanker and pilot in one request.

---

## After Flow (any speech batch)

```
ffmpeg -y -i INPUT.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le OUT.wav
```

Trim silence under ~30 ms. Ship speech to `mod/uk/Data/Audio/Speech/English/` (announcer) or `mod/uk/Data/Audio/Sounds/` (unit short names). Send the zip here and this end can process it.

---

## What to paste into Flow for Batch 02 (10 lines)

Same announcer woman as Batch 01. Copy everything inside the box.

```
BATCH 02 — Ukraine Mod announcer (10 lines)

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as Batch 01: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep each clip short (aim under 2 seconds of speech).

Generate ten separate clips. Keep the SAME woman for all ten.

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
```

When the zip lands, send it the same way as Batch 01. Ask for Batch 03 next.
