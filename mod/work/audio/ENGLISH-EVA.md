# ENGLISH-EVA.md — EVA voice replaced with intelligible English clips

**A-18, 2026-11-27.** The user said the shipped espeak-ng Ukrainian EVA clips sound like a robot
and asked for *"something in English with a Ukrainian accent so you can understand what is being
said."* All 37 clips were regenerated in English with a radio-net treatment, in place, same
filenames. **`Eva.ini`, `EvaUkrainian.ini`, and every DialogEvent name are untouched** — the INI
wiring is identical; only WAV bytes changed.

## Pipeline

`mod\work\audio\gen-eva-english.ps1` (new, kept for regeneration):

1. **Synthesis** — espeak-ng (same portable binary as B-07:
   `%TEMP%\opencode\espeak\out\eSpeak NG`), voice **`en`** (RP), **speed 150 wpm, pitch 42,
   amplitude 175** — the same clipped-radio parameters B-07 used, so cadence carries over.
   Text passed via UTF-8 file (`-f`) as B-07 established.
2. **Band-limiting (NEW — B-07 shipped raw espeak output)** — verified first: the shipped WAVs
   were byte-identical to `mod\work\audio\tts\uk\` raw synthesis, i.e. **no filter was ever
   applied** despite DESIGN.md §6. This build applies a real chain:
   300 Hz high-pass ×2 + 3400 Hz low-pass ×2 (cascaded RBJ biquads, Butterworth Q, 22050 Hz),
   which also removes the DC offset espeak leaves (was up to +48). Proof, measured on
   "Unit lost." same voice settings: energy above 4.4 kHz = **1.8 % raw → 0.57 % filtered**
   (base retail clip `egunitl.wav` measures 2.43 %).
3. **Soft knee** above 30000, ceiling 32000 (no hard digital clipping).
4. **RMS match** to the retail base clip `egunitl.wav` (extracted from the vanilla
   `SpeechEnglish.big`): base RMS 5343 → target 5300. Achieved 5103–5280 across the set
   (old Ukrainian clips measured 4375–5698).
5. **Format verified per clip**: RIFF/WAVE, PCM 0x0001, mono, 22050 Hz, 16-bit — all 37 PASS.

## The 37 lines (plain English, radio register — not retail American EVA text)

| Event | Line | | Event | Line |
|---|---|---|---|---|
| LowPower | Low power. | | SuperweaponLaunched_Own_Nuke | Our nuclear missile is away. |
| InsufficientFunds | Insufficient funds. | | SuperweaponLaunched_Own_ParticleCannon | Our particle cannon has fired. |
| UnitLost | Unit lost. | | SuperweaponLaunched_Own_ScudStorm | Our scud storm is away. |
| BuildingLost | Building lost. | | SuperweaponLaunched_Ally_Nuke | Ally launched nuclear missile. |
| BaseUnderAttack | Base under attack. | | SuperweaponLaunched_Ally_ParticleCannon | Ally particle cannon fired. |
| AllyUnderAttack | Ally under attack. | | SuperweaponLaunched_Ally_ScudStorm | Ally scud storm launched. |
| BeaconDetected | Beacon detected. | | SuperweaponLaunched_Enemy_Nuke | Enemy nuclear missile in the air. |
| GeneralLevelUp | New rank achieved. | | SuperweaponLaunched_Enemy_ParticleCannon | Enemy particle cannon firing. |
| UpgradeComplete | Upgrade complete. | | SuperweaponLaunched_Enemy_ScudStorm | Enemy scud storm launched. |
| CashStolen | Funds stolen. | | SuperweaponReady_Own_Nuke | Nuclear missile ready. |
| VehicleStolen | Vehicle stolen. | | SuperweaponReady_Own_ParticleCannon | Particle cannon ready. |
| BuildingStolen | Building captured. | | SuperweaponReady_Own_ScudStorm | Scud storm ready. |
| BuildingBeingStolen | Building being captured. | | EnemyBlackLotusDetected | Enemy infiltrator detected. |
| BuildingSabotaged | Building sabotaged. | | EnemyJarmenKellDetected | Enemy sniper detected. |
| SuperweaponDetected_Enemy_Nuke | Enemy nuclear missile detected. | | EnemyColonelBurtonDetected | Enemy commando detected. |
| SuperweaponDetected_Enemy_ParticleCannon | Enemy particle cannon detected. | | OwnBlackLotusDetected | Our agent is compromised. |
| SuperweaponDetected_Enemy_ScudStorm | Enemy scud storm detected. | | OwnJarmenKellDetected | Our sniper is compromised. |
| SuperweaponLaunched_Enemy_Sneak_Attack | Enemy attack from behind. | | OwnColonelBurtonDetected | Our commando is compromised. |
| SuperweaponLaunched_Enemy_GPS_Scrambler | Enemy jamming our radar. | | | |

Text also kept at `mod\work\audio\tts\en-lines.txt`; per-clip processed copies at
`mod\work\audio\tts\en\`. Pre-replacement Ukrainian clips backed up to
`mod\work\audio\tts\uk\shipped-uk-backup-20261127\`.

## Gates

| Gate | Result |
|---|---|
| `CheckEvaBlocks.ps1` | **PASS** — no premature EvaEvent terminators |
| `SimEvaParse.ps1` (Eva.ini) | **PASS** — 49 blocks parse, structurally clean |
| `CheckShipHygiene.ps1` | **PASS** — 1180 files, 0 failures |
| `CheckDeployParity.ps1` | **FAIL — expected, needs redeploy** (below) |

**DeployParity note:** the deployed `UkraineMod.big` predates this work, so dist ≠ fresh pack.
Fresh-pack diff vs dist = exactly **38 entries**: my 37 EVA WAVs **plus**
`data\ini\playertemplate\ukraineplayertemplate.ini`, which I did **not** touch — it was modified
at 2:03 PM, *after* the 1:47 PM deploy, i.e. a parallel agent's in-tree change that is also
waiting for redeploy. **Fix: orchestrator runs `DeployMod.ps1`** (I was ordered not to). After
redeploy all four gates should go green.

## Honest quality assessment (I cannot listen)

- **Intelligibility: high confidence.** Plain espeak `en` English at 150 wpm is clearly
  understandable; the band-limit does not touch the speech band (300–3400 Hz is the
  telephone-voice band — that is the point of the radio trick).
- **"Ukrainian accent": not really achieved.** espeak-ng ships no Ukrainian-accented-English
  voice; `-v uk` on English text garbles vowels (worse, not better). What we have is neutral
  espeak English, lower-pitched, slowed, radio-filtered — intelligible, but it will sound like a
  synthesiser, not like a Ukrainian officer. A true accent needs a custom espeak voice file
  (phoneme substitution rules) or a real recording.
- **Emotional register:** flat. "Base under attack" and "upgrade complete" have the same affect
  (known espeak limitation, already documented in DESIGN.md §7).
- **Line length:** English clips run 1.1–1.9 s (the Ukrainian set was 1.7–3.1 s). Shorter is
  correct for EVA; nothing exceeds the game's stream window.
- **A human must listen to** at least: `BaseUnderAttack`, `InsufficientFunds`,
  `SuperweaponLaunched_Enemy_Nuke`, `SuperweaponLaunched_Enemy_GPS_Scrambler` ("Enemy jamming our
  radar" — the longest, most complex sentence), and one `_Ready_` clip, checking (a) every word
  is intelligible through the radio filter, (b) volume in-game matches other factions' EVA
  (in-game volume is `Volume= 90` in EvaUkrainian.ini, unchanged), (c) no audible clipping on the
  soft-knee sections.
