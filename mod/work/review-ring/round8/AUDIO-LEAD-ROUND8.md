# AUDIO LEAD — ROUND 8 (read-only static audit)

**Lane L9.** **Branch:** `cursor/org-audit-round8-eb88`  
**Mode:** static measurement only — **no audio INI edits, no game launch.**  
**Baseline:** `mod/work/review-ring/AUDIO-LEAD-ROUND7.md`, queue manifests, `ISSUES-CATALOGUE.md` #12.  
**Ran (Linux `pwsh`, `-Root /agent/repos/generals-ukr-mod`):** `l9-audit.ps1`, `probe-leak.ps1`, `CheckEvaBlocks.ps1 -File …/Eva.ini`, `sfx-audit.ps1`; file census + `SkirmishScripts.scb` strings.

---

## HEADLINE

**Unit voice GLA residue is now 0% (was the #12 “207-field” class); EVA has 43/43 WAVs on disk and 0 dangling refs, with deliberate `NoSound` on retail-dead superweapon-ready events; load/score music is wired to `UkrTheme`/`UkrScore` in the tree but in-match music is still USA via unchanged `SkirmishScripts.scb`; `mod/dist/UkraineMod.big` is absent on this VM so pack parity is unverified here. One open queue item remains (`AUDIO-MUSIC-SCRIPT-L4`, blocked, not L9).**

---

## 1. EVA — silence vs staged assets vs shipped tree

| Layer | Finding | Evidence |
|---|---|---|
| **Shipped tree (`mod/uk`)** | **43** `DialogEvent` rows in `Speech/EvaUkrainian.ini`; **43** matching `EvaUkr_*.wav` under `Data/Audio/Speech/English/`; **0** missing | `l9-audit.ps1` §5; manual basename diff |
| **Eva.ini wiring** | **172** `Sounds = EvaUkr_*` rows; **0** dangling refs to undefined DialogEvents | `l9-audit.ps1` §4 |
| **Ukraine-side EVA map** | **44** distinct sound tokens across four Ukraine templates (43 `EvaUkr_*` + **`NoSound`**) | PowerShell census on `Eva.ini` |
| **Deliberate silence** | Ukraine sides use **`NoSound`** on the same superweapon-*Ready* EvaEvents where retail comments out dead clips (e.g. `ParticleCannonReady`, `NuclearMissileReady`) — not missing files | `Eva.ini` ~2056–2141 (pattern matches all factions) |
| **Staged vs shipped** | **`mod/work/audio/tts/uk/`** holds **37** EVA WAVs; **6** ship-only clips are the `SuperweaponDetected_{Own,Ally}_*` set (present in tree, not in that tts folder) | `comm` on basenames |
| **Pack** | **`mod/dist/UkraineMod.big` not present** on audit VM — cannot confirm archive entries this round (Round 7 last verified extract+hash) | `verify-pack-audio.ps1` / `audio-ship-audit.ps1` throw |
| **Structure gate** | **`CheckEvaBlocks.ps1` → PASS** (no premature `End` terminators) | explicit `-File` path |

**EVA language / accent (Issue #12 context):** shipped EVA is **English with Ukrainian-accent direction (D7)**, espeak-generated, not retail `EvaGLA_*` playback. `EvaGLA_*` rows remain in `Eva.ini` for **GLA sides only** (138 refs); Ukraine blocks point at `EvaUkr_*`, not GLA fallbacks.

**Quality (unchanged from Round 7, not re-measured here):** band-limited TTS; loudness spread ~1.09× across lines; not audibly “urgent” without human re-records.

---

## 2. Voice.ini / Speech / SoundEffects — Ukraine coverage & GLA residue

### 2.1 Lane L9 overlay shape

The mod does **not** ship wholesale `Voice.ini`, `Speech.ini`, or `SoundEffects.ini`. L9 additions are:

| File | Role | Count |
|---|---|---:|
| `Voice/UkrVoiceRollout.ini` | Unit bark `AudioEvent`s | 98 events (`l9-audit` §2) |
| `Voice/UkrVoicePilot.ini` | Strilets pilot set | 9 events |
| `Voice/UkrVoiceVolunteer.ini` | Volunteer naming fork | 2 events (+ shared Rebel clips) |
| `Speech/EvaUkrainian.ini` | EVA `DialogEvent`s | 43 |
| `Eva.ini` | SideSounds remap | 49 `EvaEvent` blocks, structurally PASS |

**Unit clips on disk:** **154** `uk*.wav` under `mod/uk/Data/Audio/` (voice rollout + pilot + worker/HIMARS/EVA paths).

### 2.2 GLA voice residue (Issue #12)

| Metric | Round 6 / catalogue | **Round 8** |
|---|---:|---:|
| Object `Voice*` fields pointing at **retail** GLA `AudioEvent`s | **207** (catalogue) | **0** |
| Pointing at **our** `Ukr*` events (`uk*` clips) | — | **234** |
| Explicit **`NoSound`** (structures / emplacements) | 59+ | **61** |
| Total voice fields on Ukraine objects | 276 / 295 cited | **295** |

**Method:** `mod/work/audio/probe-leak.ps1` — resolve every `Voice*` on `Ukr-*.ini` objects to mod `Voice/*.ini` maps; classify clip stem `uk*` vs retail.

**Slavic-accent delivery (B-08):** implemented as **synthesised English** (`gen-rebel-voice.ps1`, `gen-voice-rollout.ps1`, `uk-en` pipeline) with cloned `UkrRebel*` / rollout events — **not** retail GLA WAV reuse. Pilot doc: `mod/work/audio/SLAVIC-VOICE-PILOT.md`. User ask in #12 is **largely satisfied for wiring**; **timbral quality** still reads as one speaker at five pitches (Round 7 separability ~0.92×).

### 2.3 Speech.ini (EVA only)

All Ukraine EVA hooks are additive `DialogEvent`s in `EvaUkrainian.ini`; base `Speech.ini` untouched (retail load order). **43/43** files resolve.

### 2.4 SoundEffects.ini

**No mod overlay.** `sfx-audit.ps1` reports **116 dangling** mechanical/building refs on faction objects (names like `BuildingDamagedStateLight`, `BombTruckMoveStart`) — expected **retail engine SFX** resolved from base archives, not GLA *speech*. Building **select VO** silenced via `NoSound` on objects where applied (see `AUDIO-RESKIN.md`); not re-audited line-by-line this round.

### 2.5 Integrator queue outcome — Volunteer naming

**`queue/done/AUDIO-VOLUNTEER-L1.txt` — applied** in tree:

- `Ukr_StormVolunteer`: `VoiceSelect = UkrVolunteerVoiceSelect`, `VoiceCreate = UkrVolunteerVoiceCreate`

**Still open (L1, not applied):** Round 7 **capture bark** — `VoiceTaskComplete = NoSound` on Rebel/Volunteer (`Ukr-043`, `Ukr-044`) while `UkrRebelVoiceCapture` clips and `InitiateSound` wiring **exist** but `VoiceTaskComplete` does not point at them. **No queue manifest** on file; audio-lead proposal only (Round 7 §7).

---

## 3. Music — tree, pack, SCB script library

| Asset | Tree (`mod/uk`) | Notes |
|---|---|---|
| `Data/Audio/Tracks/UKR_Theme.mp3` | **3 078 940 B**, md5 `b219aa85…` | Present |
| `Data/Audio/Tracks/UKR_Score.mp3` | **497 206 B**, md5 `0cf945df…` | Present |
| `Data/INI/Music/UkrMusic.ini` | **1 493 B**, declares `UkrTheme` / `UkrScore` | Present |
| `PlayerTemplate` (4 templates) | `LoadScreenMusic = UkrTheme`, `ScoreScreenMusic = UkrScore` | **`AUDIO-MUSIC-L4` merged** (was `Credits` in done manifest) |
| Staging payload | `mod/work/audio/payload/Data/…` mirrors tracks + `UkrMusic.ini` | Reference fragment for pack |

### 3.1 In-match music (SCB)

| Check | Result |
|---|---|
| `SkirmishScripts.scb` md5 | **`5803f9f61ad88f62477b9511134e6f60`** — **unchanged** from Round 7 |
| `Set Ukraine Faction` in binary | **0** occurrences (`strings` + `rg`) |
| Dispatcher | Still **America / China / GLA** branches → `Music - Faction` 0/1/2 only |
| Expected in-match behaviour | **USA music cycle** for local Ukraine player (Round 7 live log + static proof) |

**Blocked work package:** `mod/work/queue/AUDIO-MUSIC-SCRIPT-L4.txt` — **status: blocked**; owner is **script round-trip author**, not L9. Preconditions unchanged: need safe `PlayerScriptsList` writer + design for `Ukraine Music` group / theme cycle. Staged **not installed:** `mod/work/audio/music-retarget/SkirmishScripts.music-PROPOSED.scb` (same-length substitution experiment only; rejected for sharing reasons in Round 7).

**Pack:** cannot assert `Data/Audio/Tracks/UKR_*.mp3` inside `UkraineMod.big` on this host; release lane must re-run `verify-pack-audio.ps1` after pack build.

---

## 4. Open audio work items & lane ownership

| Item | Location | Owner lane | Status |
|---|---|---|---|
| In-match Ukraine music + `Set Ukraine Faction` | `queue/AUDIO-MUSIC-SCRIPT-L4.txt` | **Script author** (SCB); audio-lead proposes | **OPEN / blocked** |
| Load & score music wiring | `queue/done/AUDIO-MUSIC-L4.txt` | L10/L1 integrator applied | **DONE** (verified in `PlayerTemplate`) |
| Volunteer unit-naming voices | `queue/done/AUDIO-VOLUNTEER-L1.txt` | L1 integrator | **DONE** |
| Rebel/Volunteer `VoiceTaskComplete` → capture bark | Round 7 §7 only | **L1 integrator** (+ 1 Volunteer clip in L9 if new event) | **PROPOSED, not queued** |
| Dorian theme rewrite | Round 7 §3.4 / `AUDIO-LEAD-DORIAN.md` | **Product decision** → audio-lead re-render | **Awaiting approval** |
| Human EVA / unit lines (5–7 lines) | Round 7 §5 | External session / B-08 quality | **Backlog** |
| Issue #12 (Slavic accent, no GLA bits) | `ISSUES-CATALOGUE.md` | Audio-lead + integrator L1 | **Wiring: done (0% GLA voice fields). Quality: open** |

---

## 5. Layer ruling summary

| Layer | Ruled out / ruled in | Evidence |
|---|---|---|
| EVA silent for lack of WAVs | **Ruled out** — 43/43 on disk, 0 dangling | `l9-audit.ps1` |
| EVA playing retail GLA clips for Ukraine | **Ruled out** for wired events | `Eva.ini` Ukraine `SideSounds` → `EvaUkr_*` |
| Unit click plays retail GLA actor | **Ruled out** at reference level | `probe-leak.ps1` 0 retail events |
| Load screen plays Ukraine theme | **Ruled in** (INI + files in tree) | `PlayerTemplate` + MP3 + `UkrMusic.ini` |
| Match plays Ukraine theme | **Ruled out** | SCB md5 + no Ukraine music branch |
| Pack carries audio | **Cannot determine** this VM | no `UkraineMod.big` |

---

## 6. What I did not do

- No edits to `Eva.ini`, `Voice*.ini`, `Speech`, or any L9 file.
- No `Generals.exe` (qa-lead / user machine).
- No `SkirmishScripts.scb` write.
- Did not listen — all claims are filesystem + INI resolution + Round 7 carry-forward for psychoacoustics.

---

*Audio Lead, org audit round 8. 2026-11-30.*