# Flow Batch 01 intake — 2026-11-29

Source zip: `generals-ukr.zip` (uploaded as `generals-ukr_3896.zip`), 5 MP4s from Google Flow.

## Mapping

| Flow video | Target |
|---|---|
| `Woman_announces_base_under_attack_3e4807d7.mp4` | `EvaUkr_BaseUnderAttack.wav` |
| `Woman_announcing_unit_lost_0166a1fa.mp4` | `EvaUkr_UnitLost.wav` |
| `Woman_announcing_insufficient_funds_b017cf63.mp4` | `EvaUkr_InsufficientFunds.wav` |
| `Woman_announces_building_lost_b48fefeb.mp4` | `EvaUkr_BuildingLost.wav` |
| `Woman_speaking_English_sentence_047f3fe9.mp4` | `EvaUkr_GeneralLevelUp.wav` |

## Content check (watched)

All five: English, Ukrainian/Eastern European accent, said once, no music/reverb/radio, correct sentence. PASS.

## Processing

1. Extract audio → mono PCM 22050 Hz 16-bit.
2. Trim by silencedetect (−35 dB) + 25 ms pad each side (Flow pads every clip to ~3.0 s).
3. Gain solved to gated RMS ≈ 0.20 FS with soft knee 30000→32000. Zero full-scale samples.

## Measure (post-process)

| clip | dur s | peak % FS | at FS | top >3.6 kHz % | burst % |
|---|---|---|---|---|---|
| BaseUnderAttack | 1.160 | 82.5 | 0 | 3.93 | 78.7 |
| BuildingLost | 0.941 | 82.4 | 0 | 2.50 | 63.9 |
| GeneralLevelUp | 1.262 | 79.2 | 0 | 4.76 | 92.7 |
| InsufficientFunds | 1.125 | 71.3 | 0 | 12.41 | 56.9 |
| UnitLost | 0.844 | 74.3 | 0 | 5.48 | 65.9 |
| **set mean top** | | | | **5.82** | |

Target from `ENGLISH-EVA-TARGET.md`: top ≥ 1.9 %, at FS = 0. **Set mean top passes (5.82 %).** Peak sits under the 94–98 % band (71–83 %); still usable and louder than the quiet Flow source (−8 to −14 dBFS).

## Installed

Copied to `mod/uk/Data/Audio/Speech/English/` under the five names above. Pre-Flow bytes kept in `pre-flow-backup/`.

## Still open

- A human should hear all five in a match (or at least against the old espeak set).
- Batches 02–13 not started.
- 38 announcer lines remain robotic.
