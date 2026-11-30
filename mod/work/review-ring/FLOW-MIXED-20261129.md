# Flow mixed intake — 2026-11-29 evening

Seven MP4s uploaded from the user's machine (partial batches).

## Mapping (watched)

| Source MP4 | Words | Installed as |
|---|---|---|
| `Female_announcer_says_HIMARS_ready_…` | HIMARS ready. | `EvaUkr_SuperweaponReady_Own_ScudStorm.wav` |
| `Female_announcer_speaks_nuclear_…` | Our nuclear missile detected. | `EvaUkr_SuperweaponDetected_Own_Nuke.wav` |
| `Announcer_reports_compromised_sn_…` | Our sniper is compromised. | `EvaUkr_OwnJarmenKellDetected.wav` |
| `Announcer_reports_particle_canno_…` | Ally particle cannon detected. | `EvaUkr_SuperweaponDetected_Ally_ParticleCannon.wav` |
| `Construction_foreman_speaking_on_…` | Builder here. | `ukwsea.wav` |
| `Construction_foreman_acknowledgi_…` | Going to site. | `ukwmoa.wav` |
| `Construction_foreman_acknowledge_…` | Moving. | `ukwmob.wav` |

## Processing

Mono PCM 22050 Hz 16-bit; silence trim; gated RMS ≈ 0.20 FS soft knee. Pre-edit backups in `pre-backup/`.

## Caveats

- **Builder clips include radio squelch/static** before/after the line. The brief said no radio effects (the engine adds its own). Top-end on builders is near zero (0.02–0.5 %) — the radio chain crushed HF. Prefer a re-take without radio for remaining BUILD lines.
- Announcer set top-end is healthier (1.5–13.8 %). Ally particle cannon is 1.47 % (slightly under the 1.9 % EVA target).
- This is a partial delivery, not a full batch. Many Batch 02–10 lines are still missing.
