# How Audio Works — UkraineMod / C&C Generals Zero Hour

**Status:** verified 2026-11-27. Every claim below carries a `file:line` citation.
Engine source: `C:\Users\libby\AppData\Local\Temp\opencode\ggc` (TheSuperHackers/GeneralsGameCode).
Base INI: `mod\work\inizzh\Data\INI\` (extracted from `INIZH.big`).
Base install: `C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\`

---

## 1. The audio chain in one page

```
Object block (INI)             AudioEvent (INI)              .wav file
  VoiceSelect = X      ->   AudioEvent X { Sounds = a b c }  -> Data\Audio\Sounds\<lang>\a.wav
                                                                  or Data\Audio\Sounds\a.wav
```

Three indirections, each in a different file. **Every one of them is a place a faction can be
mistaken for GLA.** Most of this project's audio problem lives in layer 1 (which event name an object
points at), not layer 3 (which .wav bytes are on disk).

---

## 2. Layer 1 — Unit voice fields in object INIs

### 2.1 The field table

`VoiceSelect`, `VoiceMove`, `VoiceAttack`, `SoundOnDamaged` etc. are **not** ad-hoc INI keys — they are
entries in `ThingTemplate`'s field-parse table:

`Core\GameEngine\Source\Common\Thing\ThingTemplate.cpp:199-247`
```
{ "VoiceSelect",   INI::parseDynamicAudioEventRTS, nullptr, offsetof(ThingTemplate, m_audioarray.m_audio[TTAUDIO_voiceSelect]) },   // :199
{ "VoiceMove",     ... TTAUDIO_voiceMove ... },                                                                                   // :201
{ "VoiceAttack",   ... TTAUDIO_voiceAttack ... },                                                                                 // :202
{ "VoiceEnter",    ... TTAUDIO_voiceEnter ... },                                                                                  // :203
{ "VoiceGuard",    ... TTAUDIO_voiceGuard ... },                                                                                  // :217
{ "SoundOnDamaged",        ... TTAUDIO_soundOnDamaged ... },                                                                      // :235
{ "SoundOnReallyDamaged",  ... TTAUDIO_soundOnReallyDamaged ... },                                                                // :236
{ "UnitSpecificSounds",  ThingTemplate::parsePerUnitSounds, ... },                                                                // :253
```

**Critical distinction, and the source of a real defect in our INI:**

The table above is the **complete** set of legal top-level voice fields. Anything else placed at
top level is an unknown field. `INI::initFromINI` handles unknown fields at
`Core\GameEngine\Source\Common\INI\INI.cpp:1566`:
```
DEBUG_CRASH(("[LINE: %d - FILE: '%s'] Unknown field '%s' in block '%s'", ...));
```
It logs a crash-dump line and **silently continues** — the value is discarded, no error is surfaced
to the player. So an invalid voice field is a *silent no-op*, which is the worst failure mode: it looks
wired in the INI and does nothing in game.

Fields like `VoiceCreate`, `VoiceSubdue`, `VoiceGarrison`, `VoiceEnter`, `VoiceGetHealed`,
`VoiceRepair`, `VoiceNoBuild` are **not** top-level. They are **per-unit sounds**, looked up by name at
runtime:

- `Core\GameEngine\Source\Common\Thing\ThingTemplate.cpp` — `getPerUnitSound()` returns
  `&s_audioEventNoSound` when the name is absent from `m_perUnitSounds` (and only `DEBUG_LOG`s it).
- Call sites by literal string: `ProductionUpdate.cpp:810` (`"VoiceCreate"`),
  `CommandXlat.cpp:521` (`"VoiceGetHealed"`), `CommandXlat.cpp:501` (`"VoiceRepair"`),
  `PlaceEventTranslator.cpp:297` (`"VoiceNoBuild"`), `CommandXlat.cpp:476` (`"VoiceSupply"`),
  `CommandXlat.cpp:703` (`"VoiceSubdue"`), `CommandXlat.cpp:582` (`"VoiceCrush"`),
  `CommandXlat.cpp:589` (`"VoiceSalvage"`), `CommandXlat.cpp:604` (`"VoiceMoveUpgraded"`),
  `CommandXlat.cpp:631` (`"VoicePrimaryWeaponMode"`), `CommandXlat.cpp:710` (`"VoiceDisarm"`),
  `EjectPilotDie.cpp:91/96` (`"VoiceEject"` / `"SoundEject"`).

Correct usage, straight from base GLA (`mod\work\inizzh\Data\INI\Object\GLAInfantry.ini:195-215`):
```ini
  VoiceSelect = RebelVoiceSelect
  VoiceMove   = RebelVoiceMove
  VoiceAttack = RebelVoiceAttack
  UnitSpecificSounds
    VoiceCreate  = RebelVoiceCreate
    VoiceSubdue  = RebelVoiceSubdue
    VoiceGarrison = RebelVoiceGarrison
    VoiceGetHealed = RebelVoiceMove
  End
```

### 2.2 How the event name becomes a filename

`Core\GameEngine\Source\Common\Audio\AudioEventRTS.cpp:761-790` builds the path:

```
generateFilenamePrefix():  m_audioRoot + "\" + (Tracks | Speech | Sounds) + "\" [+ language + "\"]
generateFilename():        prefix + chosen sound name + "." + m_soundsExtension
```

with `m_audioRoot = Data\Audio`, `m_streamingFolder = Speech`, `m_soundsFolder = Sounds`,
`m_soundsExtension = wav` — all set in `mod\work\inizzh\Data\INI\AudioSettings.ini:3-8`.

Random selection among `Sounds` is `AudioEventRTS.cpp:344-357` (`Control = random`).

**Localization trick worth knowing:** `adjustForLocalization()`
(`AudioEventRTS.cpp:793-806`) *tries the language subdirectory first* and falls back to the plain path:
```
Data\Audio\Sounds\English\irebsea.wav   <- tried first
Data\Audio\Sounds\irebsea.wav           <- fallback
```
Both files exist in the base install for many sounds (`gen-AudioEnglish.big` holds
`Data\Audio\Sounds\English\irebsea.wav`; `gen-Audio.big` holds the un-suffixed equivalents), so the
English SKU plays the English clip even if a generic clip exists.

---

## 3. Layer 2 — AudioEvent definitions

### 3.1 Where they live

`Core\GameEngine\Source\Common\Audio\GameAudio.cpp:222-230` — the load order:
```
Data\INI\AudioSettings
Data\INI\Default\Music      -> Data\INI\Music
Data\INI\Default\SoundEffects -> Data\INI\SoundEffects
Data\INI\Default\Speech     -> Data\INI\Speech
Data\INI\Default\Voice      -> Data\INI\Voice
Data\INI\MiscAudio
```
`Data\INI\Voice\` is loaded with `INI_LOAD_OVERWRITE`, and `loadDirectory` loads `.ini` files **sorted
by name** (`INI.cpp:245-250`) so behaviour is deterministic across machines.

Counts in base ZH data:
| File | Block type | Count |
|---|---|---|
| `Voice.ini` | `AudioEvent` | 666 |
| `SoundEffects.ini` | `AudioEvent` | 743 |
| `Speech.ini` | `DialogEvent` | 2568 |

- `AudioEvent` → `AT_SoundEffect` (`INIAudioEventInfo.cpp:91`)
- `DialogEvent` → `AT_Streaming` (`INIAudioEventInfo.cpp:118`) — these are the EVA/streamed lines

### 3.2 Unit voice sets are NOT all in Voice.ini

This surprised me and matters for any port: **building** select sounds live in `SoundEffects.ini`,
not `Voice.ini`. `AudioEvent CommandCenterGLASelect` is at `SoundEffects.ini:1287`:
```ini
AudioEvent CommandCenterGLASelect
  Sounds= bcmgsela
  Limit= 1
  Volume= 40
  Type = ui player
End
```
The same file holds `WarFactoryGLASelect:1308`, `BarracksGLASelect:1329`,
`SupplyCenterGLASelect:1350`, `UndergroundGeneratorSelect:1371`, `AirfieldUSASelect:1378`,
`PalaceSelect:1512`, `PatriotBatterySelect:1540`, `StingerSiteSelect:1547`, `ScudStormSelect:1554`,
`TunnelNetworkSelect:1583`, `BlackMarketSelect:1598`.
So "audit Voice.ini" would have missed every building in the faction.

### 3.3 Redefinition semantics — important constraint

`AudioManager::newAudioEventInfo` (`GameAudio.cpp:843-853`):
```
AudioEventInfo *eventInfo = findAudioEventInfo(audioName);
if (eventInfo) {
    DEBUG_CRASH(("Requested add of '%s' multiple times..."));
    return eventInfo;              // <-- returns the EXISTING object
}
m_allAudioEventInfo[audioName] = newInstance(AudioEventInfo);
```
Defining the same event name twice does **not** replace it — the second definition is thrown away and
the first wins. Same for `addAudioEventInfo` (`GameAudio.cpp:863`). So a mod that re-declares
`RebelVoiceSelect` gets a crash-log line and **no change**. To change an event you must either use a
**new name**, or override the **.wav file** (see §5).

---

## 4. Layer 3 — EVA (the announcer)

### 4.1 EvaEvent blocks

`mod\work\inizzh\Data\INI\Eva.ini`. Parsed by `INI::parseEvaEvent`
(`GeneralsMD\Code\GameEngine\Source\GameClient\Eva.cpp:160-177`), loaded from `Data\INI\Eva\`
(`Eva.cpp:190-195`).

49 `EvaEvent` blocks. Each holds one `SideSounds` sub-block **per faction side**:
```ini
EvaEvent UnitLost
  Priority = 1
  SideSounds
    Side = GLA
    Sounds = EvaGLA_UnitLost
  End
  ...
End
```
`EvaSideSounds` fields: `Side`, `Sounds` (`Eva.cpp:191-196`).

The 13 sides hard-coded into base `Eva.ini`:
`America`, `AmericaAirForceGeneral`, `AmericaLaserGeneral`, `AmericaSuperWeaponGeneral`, `Boss`,
`China`, `ChinaInfantryGeneral`, `ChinaNukeGeneral`, `ChinaTankGeneral`, `GLA`, `GLADemolitionGeneral`,
`GLAStealthGeneral`, `GLAToxinGeneral`.

### 4.2 THE DECISIVE FINDING — EVA is silent for `Side = Ukraine`

`Eva.cpp:507-527`:
```cpp
AsciiString side = rts::getObservedOrLocalPlayer()->getSide();
Int numSides = storedIt->m_evaInfo->m_evaSideSounds.size();

// clear it. If we can't find the side we want, don't play anything
m_evaSpeech.setEventName(AsciiString::TheEmptyString);

for (Int i = 0; i < numSides; ++i) {
    if (side.compareNoCase(storedIt->m_evaInfo->m_evaSideSounds[i].m_side) == 0) {
        ... set event name ...
        break;
    }
}
```
`Player::getSide()` returns the **PlayerTemplate's `Side` string verbatim**
(`Player.cpp:420` — `m_side = pt->getSide();`, `Player.h:227`).

Our templates set `Side = Ukraine` / `UkraineZelenskyy` / `UkraineHrom` / `UkraineMelnyk`
(`mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini:12,45,78,111`).

**None of those strings appear in `Eva.ini`'s 13 sides.** Therefore, for every one of the 49 EvaEvents,
the loop finds no match, the event name stays empty, and `AudioManager::addAudioEvent` returns
`AHSV_NoSound` immediately for an empty name (`GameAudio.cpp:784-786`).

> **Consequence: today a Ukrainian player hears *no EVA at all* — not GLA, nothing.**
> "EVA still speaks as GLA" is **false** — that was a reasonable guess from the INI, but the engine
> does not work that way. The real bug is *silence*, which is worse for playability and much easier
> to fix (we only need to add sides, we do not need to beat GLA audio out of the way).

This also means the EVA fix is **purely additive**: append `SideSounds` blocks for our four side
strings. No override fight, no file replacement.

### 4.3 EVA sound events → files

`EvaGLA_UnitLost` etc. are `DialogEvent`s in `Speech.ini:37-175`:
```ini
DialogEvent EvaGLA_UnitLost
  Filename =  egunitl.wav
End
```
`AT_Streaming` → path `Data\Audio\Speech\<lang>\egunitl.wav`. Confirmed present:
`gen-SpeechEnglish.big` → `Data\Audio\Speech\English\egunitl.wav` (68442 bytes).
Fallback set (`egpower`, `egfunds`, `egplvic`) is in the same archive.

---

## 5. Packaging — and can a mod override an audio file?

### 5.1 Where the sounds are

Two archives, and **the older one matters** (same trap as the art pipeline):

| Archive | Entries | Contents |
|---|---|---|
| `Command and Conquer Generals\AudioEnglish.big` | 1772 | **English** SFX/voices, `Data\Audio\Sounds\English\*` |
| `Command and Conquer Generals\Audio.big` | 1720 | generic SFX `Data\Audio\Sounds\*` |
| `Command and Conquer Generals\SpeechEnglish.big` | 1552 | EVA + briefing speech |
| `Command and Conquer Generals\Speech.big` | 18 | misc streamed |
| `...Zero Hour\AudioEnglishZH.big` | 794 | ZH-added English voices |
| `...Zero Hour\AudioZH.big` | 287 | ZH generic SFX |
| `...Zero Hour\SpeechEnglishZH.big` | 2430 | ZH speech/EVA (incl. `xg*`/`xu*`/`xc*` GLA/China/USA sets) |
| `...Zero Hour\SpeechZH.big` | 12 | misc |

GLA unit voices are in the **Generals (older)** archive, e.g.
`gen-AudioEnglish.big` → `Data\Audio\Sounds\English\irebsea.wav` (35520 B).

### 5.2 Format (verified by byte inspection)

All extracted clips are plain **RIFF/WAVE, PCM (codec 0x0001), mono, 22050 Hz, 16-bit**:
```
egunitl.wav : RIFF codec=0x0001 ch=1 rate=22050 bits=16 len=68442
euunitl.wav : RIFF codec=0x0001 ch=1 rate=22050 bits=16 len=43138
ecunitl.wav : RIFF codec=0x0001 ch=1 rate=22050 bits=16 len=51868
irebsea.wav : RIFF codec=0x0001 ch=1 rate=22050 bits=16 len=35520
```
No ADPCM, no MP3, no odd sample rates. **This is trivial to author.**

### 5.3 YES — a mod can override an audio file

Path lookup order, `Core\GameEngine\Source\Common\System\FileSystem.cpp:207-253` (`openFile`):

1. **Local (loose) file system first** — `TheLocalFileSystem->openFile(...)`; if the file exists on disk
   it wins outright.
2. Archive file system only if step 1 returned nothing.

And within the archive system, mods are inserted at the **front** of each file's resolution list:
`ArchiveFileSystem::loadIntoDirectoryTree` (`ArchiveFileSystem.cpp:118-142`) inserts with
`dirInfo->m_files.insert(fileIt, ...)` at `begin()` when `overwrite == TRUE`; `m_files` is a
`std::multimap` and `get_range(key, instance)` picks instance 0 =
first = **highest priority** (`ArchiveFileSystem.cpp:213-222`, `STLUtils.h:127-151`).

`BIGFileSystem::loadMods` (`BIGFileSystem.cpp:266-289`) calls `loadIntoDirectoryTree(archiveFile, TRUE)`
for `-mod`, and `loadArchiveFilesFromDirectory(m_modDir, "*.big", TRUE)` for a mod directory.
It runs after base archives are loaded (`GameEngine.cpp:395 / :459`).

> **So: shipping `Data\Audio\Sounds\English\irebsea.wav` inside `UkraineMod.big` replaces GLA's Rebel
> select voice for every Rebel-derived unit that still points at `RebelVoiceSelect`.** No INI change
> needed. This is the single most powerful lever available and it is fully under our control.

`tools\BigPack.ps1` already packs an arbitrary overlay tree, so the mechanism is in place.

---

## 6. Subtitles — does the engine support them?

**Answer: yes at the engine level, no at the EVA level.** Be precise about the difference.

- There **is** a military-caption renderer: `InGameUI::militarySubtitle(label, duration)`
  (`InGameUI.h:380`, `InGameUI.cpp:4455-4526`), typed-on, 4 lines max
  (`InGameUI.h:243`), colour/position/font/speed from `InGameUI.ini:16-28`.
- It is driven by **map scripts** (`ScriptActions.cpp:2835`, `:3918`) and one debug keybind
  (`CommandXlat.cpp:4986-4989`). There is **no hook from EvaEvent to it** — `Eva::playMessage` only
  calls `TheAudio->addAudioEvent` (`Eva.cpp:530-532`).
- The CSF contains an unused parallel namespace of subtitle strings, e.g.
  `DIALOGEVENT:EvaChina_UnitLostSubtitle` in `mod\work\base-csf-dump.tsv:4759-4765`. **Nothing in the
  engine reads `DIALOGEVENT:*Subtitle`** — no `Subtitle` string-building code exists in
  `GameAudio.cpp`, `INIAudioEventInfo.cpp`, or `Eva.cpp`. It is dead data EA authored and never wired.

> So: we **cannot** get per-EVA-line on-screen subtitles from INI. EVA text appears on screen only
> where the UI already prints text (tooltips, messages), not as captions for speech.

What we *can* do for text: the faction/unit names, tooltips and any player-visible strings are CSF
(`Data\English\generals.csf`), and our overlay already ships a CSF. Those can be Ukrainian/English
correct even when audio is not. That is the Text & Localisation track, and it is the only real
"text fallback".

---

## 7. Correspondence table — where to change what

| Want to change | Edit | Risk |
|---|---|---|
| Which voice set a unit uses | object INI `VoiceSelect/Move/Attack/Guard` | low, but field must be a legal top-level name |
| A per-unit sound (create/heal/subdue) | object INI inside `UnitSpecificSounds ... End` | low |
| What a voice set contains | `AudioEvent X { Sounds = ... }` **with a new name** | re-declaring an existing name is silently ignored (`GameAudio.cpp:843`) |
| The actual audio bytes | ship same path in `UkraineMod.big` | none — by design |
| EVA lines | append `SideSounds` to each `EvaEvent` | additive, safe, see AUDIT/DESIGN |
| EVA line audio | ship same `Data\Audio\Speech\English\*.wav` path | none |

## 8. Verification method used

- Archive listings: `tools\BigIndex.ps1` → `mod\work\audio\idx\*.txt` (all 8 audio/speech archives).
- Extraction: `tools\BigExtract.ps1` → `mod\work\audio\ex` (SpeechEnglish), `exv` (AudioEnglish).
- Format: read RIFF header bytes at offsets 20/22/24/34.
- INI base data: `mod\work\inizzh\Data\INI\` (note: this is a different extraction from `INIZH`, both exist).
- Engine: direct source reading, line numbers above.
