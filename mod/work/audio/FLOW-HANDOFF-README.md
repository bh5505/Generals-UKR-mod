# Ukraine Mod — Google Flow audio handoff

Drag this whole folder (or the zip) into the other project. Everything below is self-contained.

## What's in here

| Path | What |
|---|---|
| `installed/Speech/English/*.wav` | 22 announcer lines, game-ready names |
| `installed/Sounds/*.wav` | 9 builder + 1 rifle line, game-ready names |
| `raw-mp4/` | Original Flow MP4s (32 clips) if you need to re-trim |
| `specs/GOOGLE-FLOW-AUDIO-REQUEST.md` | Full brief: casts, exact sentences, filenames, music rules |
| `specs/GOOGLE-FLOW-BATCHES.md` | Paste-ready ≤9-clip Flow batches |
| `specs/ENGLISH-EVA-TARGET.md` | Loudness / top-end targets |
| `specs/HOW-AUDIO-WORKS.md` | Engine audio notes |
| `DONE-vs-REMAINING.md` | Checklist: done, still need, prefer re-take |
| `manifest/all-targets.csv` | Machine-readable status of every named file |
| `intake-notes/` | Per-upload NOTES + measure.json |
| `convert/convert-flow-mp4.py` | MP4 → mono 22050 Hz WAV pipeline |

**32 Flow lines installed. ~171 still needed** (21 announcer + unit casts + music). See `DONE-vs-REMAINING.md`.

## Drop-in paths (Generals Zero Hour Ukraine mod)

```
installed/Speech/English/*.wav  →  mod/uk/Data/Audio/Speech/English/
installed/Sounds/*.wav          →  mod/uk/Data/Audio/Sounds/
```

Filenames must match exactly (case-sensitive on Linux). A wrong character plays silence.

## Format every speech file must meet

- Mono PCM WAV, **22050 Hz**, 16-bit
- English with Ukrainian accent (Decision D7)
- Dry studio: **no music, no echo, no radio filter** (engine adds radio)
- One sentence once; trim Flow's ~3 s padding
- Loudness: gated RMS ≈ 0.20 FS; soft knee 30000→32000; **zero samples at full scale**
- Announcer top-end (>3.6 kHz) target ≥ ~1.9 % of spectral energy
- Length: announcer ~0.8–2.0 s; unit ~0.4–1.4 s

```bash
# Quick extract only (then run convert script for trim+level):
ffmpeg -y -i INPUT.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le OUT.wav

python3 convert/convert-flow-mp4.py INPUT.mp4 OUT.wav
```

## How to continue generating

1. Open `specs/GOOGLE-FLOW-BATCHES.md`.
2. Paste the next unfinished batch into Google Flow (≤9 clips, **ask for MP4**, not WAV).
3. Keep the cast description fixed inside a batch (do not mix tanker + pilot).
4. Download MP4s → run `convert/convert-flow-mp4.py` → name exactly as the request table.
5. Builder / radio-named takes from Flow often bake in squelch and crush HF — reject those and re-prompt dry.

Batches 01–ish announcer progress is partial across uploads (not a clean Batch 02 zip). Use `DONE-vs-REMAINING.md` as source of truth for what is still missing, not the batch numbers alone.

## Caveats already known

- Several **builder** lines have radio static in the MP4; installed anyway; prefer dry re-takes (listed in DONE-vs-REMAINING).
- `EvaUkr_SuperweaponLaunched_Ally_ParticleCannon` top-end is thin (~0.5 %).
- Do not byte-grep `.big` packs to audit INI; do not pack with a relative overlay path.

## Upstream

- Repo: `bh5505/Generals-UKR-mod`
- Branch / PR with this intake: `cursor/flow-intake-mixed-clips-d5e9` / PR #4
- Work trees in-repo: `mod/work/audio/flow-20261129-{batch01,mixed,mixed2}/`

Packed 2026-11-29 (America/Chicago).
