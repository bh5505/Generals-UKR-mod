# VOICE-ROLLOUT.md — full unit-voice rollout (Strilets pilot scaled to every voiced unit)

**B-08 (voice engineer), 2026-11-28.** User's driver: *"the audio for the Shilka still says quad
cannon when you click on it... make sure EVERYTHING is getting updated."* The Strilets pilot
(`SLAVIC-VOICE-PILOT.md`, shipped v2.13) is scaled to **every voiced Ukrainian unit**. Nothing
deployed, no game launch, no retail file modified.

## Lead numbers

- **137 new clips** this pass (151 total with the pilot's 14), all RIFF/WAVE PCM mono 22050 Hz
  16-bit, format-verified individually.
- **107 clone AudioEvents defined** (98 in `UkrVoiceRollout.ini` + 9 pilot in
  `UkrVoicePilot.ini`), every one copied from its retail block with ONLY the name prefixed
  (`Ukr`) and the `Sounds` list swapped.
- **227 fields re-pointed** (225 `Voice*`/`InitiateSound` fields in
  `Object\UkraineFaction.ini` + 2 `ResearchSound`s in `Upgrade\UkraineUpgrade.ini`), each edit
  line-verified before application, 0 assertion failures.
- **0 dangling references** (every `Ukr*Voice*`/`Ukr*Select` field resolves to a defined clone),
  **0 live retail voice references left** in our object/upgrade files, and **0 missing WAVs**
  (every `Sounds` entry in both Voice INIs exists on disk).
- Gates: **IniSanity PASS** (19 files, 0 problems), **CheckShipHygiene PASS** (1378 files,
  0 failures), full numeric WAV audit **151/151 PASS** (RMS 3183–3200 vs retail reference 3237;
  peaks ≤ 32000 ceiling; durations 1.17–3.03 s — median well under 2 s, answering "aim SHORTER").

## Census → units (who got what)

| Voice set (cloned events) | Units | Clips |
|---|---|---|
| UkrWorkerVoice* (13 events) | 4 workers (Zel/Hrom/Melnik variants share one set) | 15 |
| UkrRebelVoice* (pilot, reused) | Strilets + **Storm Volunteer/Dobrobat** (now re-pointed to the pilot's clones — no new audio needed) | 14 (existing) |
| UkrRPGTrooperVoice* (6) | RPG trooper | 10 |
| UkrQuadCannonVoice* (7) | **Shilka (QuadCannon)** — the user's complaint unit | 10 |
| UkrScorpionTankVoice* (5) | T-72 (Scorpion), light tank, **inflatable T-72 decoy** (shares automatically) | 8 |
| UkrMarauderTankVoice* (6) | Maruder/Trophy tank | 9 |
| UkrTechnicalVoice* (7) | Technical/Pickup | 9 |
| UkrBombTruckVoice* (5) | Bomb truck (incl. `VoiceDisguise`) | 8 |
| UkrScudLauncherVoice* (7) | HIMARS truck + **inflatable HIMARS decoy**, incl. `VoicePrimaryWeaponMode` (HiEx) and `VoiceSecondaryWeaponMode` (re-pointed to a neutral "Switching rocket type." line) | 10 |
| UkrCrusaderTankVoice* (5) | Abrams (tank crew) | 8 |
| UkrMigVoice* (6) | MiG (incl. `VoiceAttackAir`, `VoiceAirPatrol` guard) | 9 |
| UkrHijackerVoice* (8) | TrophyTeam/Hijacker (incl. `VoiceEnter`/`VoiceEnterHostile`) | 10 |
| UkrSaboteurVoice* (5) | Diversant/Saboteur **and Sokol** (shared set in retail) | 8 |
| UkrAngryMobVoice* (4) | Angry mob | 5 |
| UkrBlackLotusVoiceHack* (3) | Vesna (infiltrator hack barks; her select/move are `NoSound` by design — untouched) | 3 |
| UkrPilotVoiceEject (1) | Abrams eject; **also adopted by the F-16 unit** | 1 |
| UkrRaptorVoice* (7) | **F-16** (unit added by a parallel agent mid-rollout — see below) | 11 |
| UkrStingerSiteSelect (1) | Stinger site building click (the only building with a voice field) | 1 |
| UkrScorpionTankVoiceUpgradeRocket, UkrRadarVanVoiceUpgradeRadarScan | `Upgrade_UkrAPShells`, `Upgrade_UkrCounterBattery` ResearchSounds (our placeholders, now our voice) | 2 |

Line texts are our own plain-English radio-register barks (unit-appropriate: the Shilka crew
says "Shilka here. / Guns ready. / Aircraft targeted!" — never "quad cannon"); full list with
per-clip text at `mod\work\audio\tts\uk-en\rollout-lines.tsv`.

## Synthesis (unchanged from the pilot)

- Voice: custom `uk-en` espeak voice file — English dictionary + unconditional phoneme
  substitutions toward the Ukrainian inventory (`D→d, T→t, w→v, V→a, 3:→o, @2→a`); installed
  idempotently by the script, provenance at `mod\work\audio\tts\uk-en\uk-en-voice.txt`.
- **speed 150** wpm (pilot used 145; lines kept ≤ 5 words), pitch 42, amplitude 175.
- Radio chain: 300 Hz HP ×2 + 3400 Hz LP ×2 (cascaded RBJ biquads), soft knee 30000, ceiling
  32000, RMS target 3200 (retail `irebsea.wav` = 3237).
- Generator: `mod\work\audio\gen-voice-rollout.ps1` (single source of truth: lines table +
  clip synthesis + clone-INI emission from retail attributes extracted to
  `%TEMP%\opencode\event-attrs.txt`). Retail attributes (Control/Volume/MinVolume/Priority/
  Limit/PitchShift/Type, and MigVoiceAirPatrol's Attack/Decay radio-static lists) are copied
  verbatim, so in-game mixing behaviour matches retail exactly.

## Load-order safety (why clones are safe for GLA/USA/China)

Same evidence as the pilot, unchanged: `AudioManager::newAudioEventInfo`
(`GameAudio.cpp:843-853`) discards duplicate names, so retail events were not redefined;
`loadFileDirectory` (`INI.cpp:192-217`) loads flat `Data\INI\Voice.ini` first, then every file in
`Data\INI\Voice\` — our two files are purely additive. Retail `RebelVoice*`/`WorkerVoice*`/etc.
still resolve to the retail clips for every enemy faction, and Eva.ini/Upgrade.ini/FXList.ini
retail references are untouched.

## Deliberately left retail (with reasons)

- **`SoundStealthOn`/`SoundStealthOff` (10 fields across 5 units → `StealthOn`/`StealthOff`)** —
  mechanical camo mechanism SFX (`gsteal*` in SoundEffects.ini, `Type = world shrouded
  everyone`), not a unit voice; shared by every stealth unit in the game. Left per the
  "no mechanical SFX" rule.
- **F-16 `SoundAmbient = RaptorAmbientLoop`, `SoundEject = PilotSoundEject`,
  `Afterburner = RaptorAfterburner`** — engine/ejection mechanics, not voice.
- **All `NoSound` fields** (buildings without select voice, terrorist, drones, etc.) — A-17's
  silence decisions, respected.
- **`VoiceTaskComplete = NoSoundComplete`** (2) — already silent-by-design.
- **EVA** — done (A-18), untouched.

## Concurrency incidents during this pass (flag for the orchestrator)

1. `Object\UkraineFaction.ini` was written by a **parallel agent twice while I worked** (display
   names — `OBJECT:UkrStrilets` etc. — and a new F-16 unit). My census line numbers shifted
   mid-run; the repoint script re-parsed the live file and every edit was assertion-checked
   against its actual line, so no clobber occurred on my side, but a future writer who read the
   file before my write **could still revert my 227 re-points with one stale write**.
   **Before deploying, re-run this and expect zero output:**
   ```
   Select-String -Path mod\uk\Data\INI\Object\UkraineFaction.ini -Pattern '=(\s*)\S*Voice\w+|StingerSiteSelect' |
     Where-Object { $_.Line -notmatch '=\s*(Ukr|NoSound)' -and $_.Line -notmatch '^\s*;' }
   ```
2. The parallel agent's F-16 referenced 7 `UkrRaptorVoice*` events that did not exist (dangling
   = silent unit). I defined the 7 clones; its `VoiceEject` already pointed at my
   `UkrPilotVoiceEject`. If their session edits further, the dangling-ref check above (extended
   with `Ukr\w*Voice\w+` vs the Voice INI definitions) should be re-run.
3. The parallel agent left `UkraineFaction.ini.bak-pre-006` inside the ship tree (hygiene FAIL).
   I **quarantined** it (not deleted — it is theirs) to
   `mod\work\audio\quarantine-UkraineFaction.ini.bak-pre-006`, after which hygiene passed.

## Gates

| Gate | Result |
|---|---|
| `tools\IniSanity.ps1` | **PASS** — 0 problems across 19 INI files |
| `tools\CheckShipHygiene.ps1` | **PASS** — 1378 files, 0 failures (after quarantine of the parallel agent's .bak) |
| WAV format, all 151 | **PASS** — PCM 0x0001, mono, 22050 Hz, 16-bit |
| RMS vs retail `irebsea.wav` (3237) | 3183–3200 (target 3200) |
| Dangling clone refs / missing WAVs | 0 / 0 |
| Deploy | **NOT DONE** (orchestrator runs `DeployMod.ps1`; CheckDeployParity FAIL expected until then) |

## Rollback

Nothing retail is modified. Roll back by deleting `mod\uk\Data\INI\Voice\UkrVoiceRollout.ini`
(+ optionally `UkrVoicePilot.ini` and the 14 pilot WAVs for a full revert), deleting
`mod\uk\Data\Audio\Sounds\uk*.wav`, and reverting the Voice-field lines in
`Object\UkraineFaction.ini` / `Upgrade\UkraineUpgrade.ini` from `Ukr<Event>` back to `<Event>`
(the mapping is mechanical: strip the `Ukr` prefix; the pre-rollout state of every edited line
is `Event = <same name without Ukr>`, except the pilot's 13 which are listed in
SLAVIC-VOICE-PILOT.md).

## Honest limits (I cannot listen)

- **Synthetic accent, not human** — same espeak-based accent as the pilot, which the user has
  already approved by ear; quality is by construction identical.
- **One voice for several units by design**: workers share one set (retail did too), the
  saboteur set covers both Diversant and Sokol (retail did too), the T-72 set covers the light
  tank and the inflatable decoy (retail did too). Per-unit voice identity would need new event
  sets, not new audio.
- **Variant counts are lower than retail** (1–3 vs 5–7) — rapid repeated clicking repeats more;
  more variants are a content task with the pipeline already in place.
- **Prosody stays flat** (espeak limitation); urgent lines ("Fox two!", "Ejecting!") do not
  sound urgent.
- **A human should spot-listen at minimum**: `ukqsea` (Shilka select — the complaint unit),
  `ukwsea` (worker), `ukhmata` (HIMARS attack), `ukgapa` (MiG patrol), `ukura` (upgrade
  research — plays at purchase time, a different moment than barks), and confirm the
  decoys (inflatable T-72/HIMARS) sound like their real counterparts.
