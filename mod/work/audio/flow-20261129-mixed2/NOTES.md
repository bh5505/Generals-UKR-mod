# Flow mixed intake 2 — 2026-11-29 evening

Twenty more MP4s uploaded (announcer + builder + one rifle attack).

## Mapping (Whisper base + filename cross-check)

| Source MP4 | Words | Installed as |
|---|---|---|
| `Military_announcer_reports_compr_…` | Our commando is compromised. | `EvaUkr_OwnColonelBurtonDetected.wav` |
| `Military_announcer_reports_scud_…` | Ally scud storm detected. | `EvaUkr_SuperweaponDetected_Ally_ScudStorm.wav` |
| `Military_announcer_speaking_in_s_…` | Our particle cannon detected. | `EvaUkr_SuperweaponDetected_Own_ParticleCannon.wav` |
| `Military_announcer_speaks_nuclea_…` | Nuclear missile ready. | `EvaUkr_SuperweaponReady_Own_Nuke.wav` |
| `Military_announcer_confirms_cann_…` | Our particle cannon has fired. | `EvaUkr_SuperweaponLaunched_Own_ParticleCannon.wav` |
| `Military_announcer_confirms_HIMA_…5fae431a` | Our HIMARS is online. | `EvaUkr_SuperweaponDetected_Own_ScudStorm.wav` |
| `Military_announcer_confirms_HIMA_…8ab2ecd8` | Our HIMARS is away. | `EvaUkr_SuperweaponLaunched_Own_ScudStorm.wav` |
| `Military_announcer_confirms_nucl_…` | Our nuclear missile is away. | `EvaUkr_SuperweaponLaunched_Own_Nuke.wav` |
| `Military_announcer_delivers_bad_…` | Our agent is compromised. | `EvaUkr_OwnBlackLotusDetected.wav` |
| `Military_announcer_issues_warning_…` | Enemy sniper detected. | `EvaUkr_EnemyJarmenKellDetected.wav` |
| `Military_announcer_reporting_can_…` | Ally particle cannon fired. | `EvaUkr_SuperweaponLaunched_Ally_ParticleCannon.wav` |
| `Military_announcer_reporting_mis_…2b8cfd89` | Ally nuclear missile detected. | `EvaUkr_SuperweaponDetected_Ally_Nuke.wav` |
| `Military_announcer_reporting_mis_…2f31519e` | Ally launched nuclear missile. | `EvaUkr_SuperweaponLaunched_Ally_Nuke.wav` |
| `Foreman_announcing_building_comp_…` | Building complete. | `ukwbca.wav` |
| `Foreman_refuses_building_on_radio_…` | Cannot build there. | `ukwbna.wav` |
| `Foreman_speaking_on_radio_…134f9239` | Quick march! | `ukwmua.wav` |
| `Foreman_speaks_on_radio_…eb79e477` | Ready to work. | `ukwseb.wav` |
| `Foreman_warns_on_radio_…` | We must run! | `ukwfea.wav` |
| `Man_speaking_on_radio_…` | Clearing mines. | `ukwcma.wav` |
| `Man_saying_attacking_target_…` | Attacking target. | `ukrebatb.wav` |

## Processing

Mono PCM 22050 Hz 16-bit; energy-window trim (Flow ~3 s pad); gated RMS ≈ 0.20 FS soft knee 30000→32000. Pre-edit backups in `pre-backup/`. Measures in `measure.json`.

## Caveats

- **Builder + clearing-mines clips keep radio squelch** in the source (filenames say "on_radio"). Top-end on those is near zero (0.05–0.43 %). Prefer dry re-takes.
- `EvaUkr_SuperweaponLaunched_Ally_ParticleCannon` top-end 0.51 % (under the 1.9 % EVA target). Usable but thin.
- `ukrebatb` (RIFLE attack) is the first non-builder unit line in this upload stream.
- Whisper misheard HIMARS as "High Mars" and Ally as "Ellie"/"L.I." on some takes; mappings follow the request table and filename labels.

## Still open

Many Batch 02–11 lines remain. BUILD leftovers still need dry (no-radio) takes.
