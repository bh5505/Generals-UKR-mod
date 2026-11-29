# AUDIO-RESKIN — A-17 audio identity pass

**Date:** 2026-11-27 · **Agent:** A-17 (audio identity) · Read with `HOW-AUDIO-WORKS.md`, `AUDIT.md`, `DESIGN.md`.
**Gates:** `tools\IniSanity.ps1` → **PASS** (0 problems / 16 files) · `tools\CheckShipHygiene.ps1` → **PASS** (0 failures / 1180 files).

## Headline counts

| Outcome | References |
|---|---|
| **Re-pointed (music, applied by me)** | **8** (4 PlayerTemplates × `LoadScreenMusic`/`ScoreScreenMusic`) |
| **Re-pointed to silence (proposed for UkraineFaction.ini, orchestrator applies)** | **53** |
| Could not fix without real Ukrainian voice acting | **207** |
| Already `NoSound` (deliberate silence, left alone) | 23 |
| Faction-named but faction-neutral mechanical SFX (kept, see §5) | 80 |
| Census base | 363 live `Voice*`/`Sound*` refs across 49 objects, 143 distinct event names |

**Zero references were re-pointed to another faction's voice set.** That was the policy decision this
pass was asked to make honestly, and the honest answer is that the base game contains **no neutral
speech at all** (§3), so "neutral reuse" is available for music and for mechanical SFX only — not
for voices.

---

## 1. What I changed (applied)

### 1.1 Load / score music — `mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini`

The faction played `Load_GLA` (→ `GLA_02.mp3`, the GLA theme) on every load screen and `Score_GLA`
on every score screen, on all four templates. This was the single most noticeable foreign-audio
element, as flagged in `DESIGN.md` §7 item 6.

**Decision: `Credits`.** I enumerated the complete retail score from the actual archives
(`mod\work\audio\idx\gen-Music.big.txt` — 49 tracks; ZH adds 7, all faction/cinematic-named):

- Every musical track is faction- or cinematic-branded by name and provenance:
  `USA_01..11`, `CHI_01..11`, `GLA_01..11`, `C_*` cinematics, `End_USA/Chi/GLA*`, `Track1/2/3`
  (= USA/GLA/China ambient themes), `Shell` (= `USA_11.mp3`).
- The only two tracks that belong to no faction: **`Credits`** (`Music.ini:209-211` →
  `End_Credits.mp3`, verified present in `Command and Conquer Generals\Music.big` at offset
  69986128, 1,085,756 bytes) and `Silence` / `Silence60.mp3`.
- Shipping a new music track was considered and rejected per the brief: I cannot listen, and
  unverifiable audio is worse than a neutral retail track. (Upgrade path in §7.)

`LoadScreen.cpp:1311-1322` and `ScoreScreen.cpp:440-451` construct `AudioEventRTS(pt->getLoadScreenMusic() /
getScoreScreenMusic())` directly from the PlayerTemplate string, so any `MusicTrack` name resolves —
`PlayerTemplate.cpp:102-103` is where the fields parse. `Credits` is declared in the base
`Music.ini` the engine loads at `GameAudio.cpp:222-230`; the mod ships no `Music.ini`, so nothing
shadows it.

**Applied, 8 lines:**

```
LoadScreenMusic   = Load_GLA   →  LoadScreenMusic   = Credits   (4 templates, lines 29/62/95/128)
ScoreScreenMusic  = Score_GLA  →  ScoreScreenMusic  = Credits   (4 templates, lines 30/63/96/129)
```

Verified: no other file under `mod\uk` references `Load_GLA`/`Score_GLA` (grep, 0 hits). One
character-judgement is outstanding: I cannot hear whether the credits piece is tonally right —
A-12 should listen once on a load screen and on the score screen (§7). Fallback if it is wrong:
literal silence (`MusicTrack Silence`, `Music.ini:40-42`) — also neutral, also correct.

---

## 2. What I propose (NOT applied — exact old → new for `Object\UkraineFaction.ini`)

53 value changes. Every target string was captured from the live file at 2026-11-27 (snapshot in
`mod\work\audio\targets-current.txt`; re-verify by string, not line number — the file is under
concurrent edit). `NoSound` is legal everywhere it is proposed: it is special-cased in
`AudioManager::addAudioEvent` (`GameAudio.cpp:784-786`), and every top-level field touched is a
legal `ThingTemplate` parse entry (`ThingTemplate.cpp:199/201/202/204/208/217`).

### 2.1 Buildings — faction voice-over selects → `NoSound` (22 refs)

Every base building select is a faction voice-over clip: `CommandCenterGLASelect` → `bcmgsela`
(`SoundEffects.ini:1287`), `WarFactoryGLASelect` → `bwagsela` (`:1308`), `BarracksGLASelect` →
`bbagsela` (`:1329`), `SupplyCenterGLASelect` → `bsugsela` (`:1350`), `BlackMarketSelect` →
`bblasela` (`:1598`), `PalaceSelect` → `bpalsela` (`:1512`), `StingerSiteSelect` → `bstisela`
(`:1547`), `TunnelNetworkSelect` → `btunsela` (`:1583`), `UndergroundGeneratorSelect` → `bundsela`
(`:1371`), `ScudStormSelect` → `bscusela` (`:1554`), `PatriotBatterySelect` → `bpatsela` (`:1540`),
`AirfieldUSASelect` → `baiasela` (`:1378`). I enumerated **all 118 `*Select*` events** in base
`SoundEffects.ini` + `Voice.ini`: **there is no faction-neutral building select** — the only
unbranded one is `GUILogoSelect` (`:271`, a menu-logo blip), which is not a structure response.
So per the brief's rule there is nothing to reuse; the choice was silence or documented residue.

**Recommendation: silence, because** (a) fixed emplacements have no crew — the drone precedent
(`AUDIT.md` §5) and the shipped `Ukr_HimarsBattery` policy; (b) most clips name GLA/USA
institutions the mod does not contain (our ArmsDealer plays the *War Factory* voice, our DemoTrap
the *Underground Generator* voice — content mismatch on top of accent); (c) building clicks are the
highest-frequency foreign-audio exposure in a match. Reversible one-liners when real voices exist.

| Block (line) | Old | New |
|---|---|---|
| `Ukr_GLACommandCenter` (1243) | `VoiceSelect         = CommandCenterGLASelect` | `VoiceSelect         = NoSound` |
| `Ukr_Zel_UkraineCommandCenter` (1997) | same | same |
| `Ukr_Hrom_UkraineCommandCenter` (2758) | same | same |
| `Ukr_Melnik_UkraineCommandCenter` (3519) | same | same |
| `Ukr_GLABarracks` (4294), `Ukr_Melnik_GLABarracks` (5018) | `VoiceSelect = BarracksGLASelect` | `VoiceSelect = NoSound` |
| `Ukr_GLAPalace` (5843) | `VoiceSelect = PalaceSelect` | `VoiceSelect = NoSound` |
| `Ukr_GLAArmsDealer` (6740), `Ukr_Zel_GLAArmsDealer` (7644), `Ukr_Hrom_GLAArmsDealer` (8548) | `VoiceSelect = WarFactoryGLASelect` | `VoiceSelect = NoSound` |
| `Ukr_GLASupplyStash` (9223) | `VoiceSelect = SupplyCenterGLASelect` | `VoiceSelect = NoSound` |
| `Ukr_GLABlackMarket` (10050) | `VoiceSelect         = BlackMarketSelect` | `VoiceSelect         = NoSound` |
| `Ukr_GLATunnelNetwork` (10554) | `VoiceSelect = TunnelNetworkSelect` | `VoiceSelect = NoSound` |
| `Ukr_GLAHoleBase` (124), `Ukr_Zel_GLAHoleBase` (284), `Ukr_Hrom_GLAHoleBase` (444), `Ukr_Melnik_GLAHoleBase` (604) | `VoiceSelect = TunnelNetworkSelect` | `VoiceSelect = NoSound` |
| `Ukr_GLADemoTrap` (11346) | `VoiceSelect = UndergroundGeneratorSelect` | `VoiceSelect = NoSound` |
| `Ukr_HimarsBattery` (12661) | `VoiceSelect = ScudStormSelect` | `VoiceSelect = NoSound` |
| `Ukr_PatriotBattery` (13172) | `VoiceSelect = PatriotBatterySelect` | `VoiceSelect = NoSound` |
| `Ukr_Airfield` (14386) | `VoiceSelect         = AirfieldUSASelect` | `VoiceSelect         = NoSound` |

Keep in those blocks: `SoundOnDamaged`/`SoundOnReallyDamaged` (`BuildingDamagedStateLight`,
`BuildingDestroy` — neutral damage SFX), `SoundEnter`/`SoundExit` (`GarrisonEnter`/`GarrisonExit` —
neutral), `SoundStealthOn/Off` — all kept.

### 2.2 `Ukr_GLAInfantryTerrorist` — GLA suicide-bomber voice set → `NoSound` (10 refs)

The set is GLA's Terrorist set (retail owner: `GLAInfantryTerrorist`, base `GLAInfantry.ini`; also
`Demo_GLAInfantryTerrorist` in `DemoGeneral.ini`). I cannot listen to the clips and do not claim to
know what they say; the claim is about the set's owner: the faction the mod replaces, whose
signature unit is a suicide bomber, speaking on a Ukrainian soldier. Silence, not a US/China trade.

```
VoiceSelect = TerroristVoiceSelect   → NoSound      (17117)
VoiceMove   = TerroristVoiceMove     → NoSound      (17118)
VoiceAttack = TerroristVoiceAttack   → NoSound      (17119)
VoiceFear   = TerroristVoiceFear     → NoSound      (17120)
VoiceGuard  = TerroristVoiceMove     → NoSound      (17121)
  VoiceGarrison     = TerroristVoiceMove          → NoSound   (17123)
  VoiceCreate       = TerroristVoiceCreate        → NoSound   (17124)
  VoiceEnter        = TerroristVoiceEnter         → NoSound   (17125)
  VoiceEnterHostile = TerroristVoiceEnterHostile  → NoSound   (17126)
  VoiceGetHealed    = TerroristVoiceMove          → NoSound   (17127)
```

### 2.3 `Ukr_Vesna` (SBU operative) — GLA Black Lotus set → `NoSound` (13 refs)

Retail owner: `ChinaInfantryBlackLotus` / `Boss_InfantryBlackLotus` (`ChinaInfantry.ini`,
`BossGeneral.ini`). Same rule as §2.2 — and the set is already half-silenced in our file
(`VoiceAttack = NoSound ;BlackLotusVoiceAttack` at 18369), so this completes a decision already
partially shipped.

```
VoiceSelect = BlackLotusVoiceSelect             → NoSound   (18367)
VoiceMove   = BlackLotusVoiceMove               → NoSound   (18368)
VoiceGuard  = BlackLotusVoiceMove               → NoSound   (18370)
VoiceFear   = BlackLotusVoiceFear               → NoSound   (18371)
VoiceTaskComplete = BlackLotusVoiceCaptureComplete → NoSound (18372)
  VoiceCreate                  = BlackLotusVoiceCreate          → NoSound (18377)
  VoiceGarrison                = BlackLotusVoiceMove            → NoSound (18378)
  VoiceEnter                   = BlackLotusVoiceMove            → NoSound (18379)
  VoiceEnterHostile            = BlackLotusVoiceMove            → NoSound (18380)
  VoiceStealCashComplete       = BlackLotusVoiceCashComplete    → NoSound (18381)
  VoiceDisableVehicleComplete  = BlackLotusVoiceDisableComplete → NoSound (18382)
  VoiceCaptureBuildingComplete = BlackLotusVoiceCaptureComplete → NoSound (18383)
  VoiceGetHealed               = BlackLotusVoiceMove            → NoSound (18384)
```

Keep: `SoundStealthOn/Off` (18373/18374, neutral), `VoiceAttack` (18369, already silent).

### 2.4 `Ukr_Shtab` (the president's mobile HQ) — GLA/China Troop Crawler set → `NoSound` (8 refs)

Retail owner: `ChinaVehicleTroopCrawler*` (`ChinaMiscUnit.ini`). A battlefield taxi's chatter on
the faction HQ vehicle is an identity failure. Keep the mechanical sounds: `SoundMoveStart` /
`SoundMoveStartDamaged` (20634/20635, `TroopCrawlerMoveStart` — engine noise) and
`SoundEnter`/`SoundExit` (`HumveeEnter`/`HumveeExit`, 20636/20637 — doors).

```
VoiceSelect = TroopCrawlerVoiceSelect   → NoSound   (20630)
VoiceMove   = TroopCrawlerVoiceMove     → NoSound   (20631)
VoiceGuard  = TroopCrawlerVoiceMove     → NoSound   (20632)
VoiceAttack = TroopCrawlerVoiceAttack   → NoSound   (20633)
  VoiceCreate = TroopCrawlerVoiceCreate → NoSound   (20640)
  VoiceCrush  = TroopCrawlerVoiceCrush  → NoSound   (20645)
  VoiceUnload = TroopCrawlerVoiceUnload → NoSound   (20646)
  VoiceEnter  = TroopCrawlerVoiceMove   → NoSound   (20647)
```

---

## 3. Why no faction-to-faction voice trades anywhere

Measured, not assumed: `SoundEffects.ini` + `Voice.ini` contain 1409 `AudioEvent`s. Of the 118
`*Select*` events, **every one is a faction voice set or a UI blip** — there is no "generic soldier",
no civilian voice bank usable as unit response, no shared military radio set. The same holds for the
other voice verbs. So for *speech* the brief's option (a) — neutral shared sounds — does not exist;
the only neutral reuse available is mechanical (§5) and music (§1). Everything foreign that speaks
therefore splits into "keep and document" (§4/§6) or "silence on identity grounds" (§2).
Silencing *all* speech was rejected: a faction where nothing acknowledges orders reads as broken,
and our own shipping precedent is *partial* silence (drones), not total.

---

## 4. What I deliberately did NOT change — and the honest residue (207 speech refs)

These stay foreign-accented because only a recorded Ukrainian voice fixes an accent, and we have
none (the full argument is `DESIGN.md`; `VOICE-CORPUS-AUDIT.md` proved the Zelensky-corpus route
cannot cover game vocabulary). Keeping functional crew feedback beats a foreign accent; a completely
mute army does not.

**Policy line: crews of frequently-ordered units speak (wrong accent, right feedback); identity
failures and emplacements are silent (§2).**

| Object | Speech sets kept (refs) | Note |
|---|---|---|
| `Ukr_GLAInfantryWorker` + 3 hero variants (68) | `WorkerVoice*` (all 17 verbs) | GLA labourer set; the least faction-loaded lines in the game per `DESIGN.md` §6 |
| `Ukr_GLAInfantryRebel` / `Ukr_StormVolunteer` (24) | `RebelVoice*` | GLA militia set on our militia/volunteers |
| `Ukr_GLAInfantrySaboteur` / `Ukr_Sokol` (22) | `SaboteurVoice*` | GLA saboteur set on our infiltrators |
| `Ukr_GLAInfantryRPGTrooper` (10) | `RPGTrooperVoice*` | "TunnelDefender" set |
| `Ukr_GLAInfantryHijacker` (10) | `HijackerVoice*` | |
| `Ukr_GLAInfantryAngryMob` (5) | `AngryMobVoice*` | crowd/chanting — actually fits a volunteer levy; loop kept too |
| `Ukr_GATankScorpion` / `Ukr_GALightTank` (13) | `ScorpionTankVoice*` | |
| `Ukr_GATankMarauder` (8) | `MarauderTankVoice*` | |
| `Ukr_GAVehicleQuadCannon` (9) | `QuadCannonVoice*` | |
| `Ukr_GAVehicleBombTruck` (6) | `BombTruckVoice*` | |
| `Ukr_GAVehicleTechnical` (9) | `TechnicalVoice*` | |
| `Ukr_GAVehicleHimarsTruck` (9) | `ScudLauncherVoice*` | **worst content risk in the residue** — GLA Scud-crew set on a HIMARS. Kept for feedback; flagged for a listen: if the clips name GLA/Scuds audibly, silence it the same way as §2 |
| `Ukr_AmericaTankAbrams` (7) | `CrusaderTankVoice*` | US crew on a US-built tank — wrong nationality, closest hardware; no worse than the GLA sets |
| `Ukr_ChinaJetMIG` (7) | `MigVoice*` | the aircraft *is* a MiG; the least-wrong set in the file |

Distinct GLA sets remaining: `Worker ×17 verbs`, `Rebel ×8`, `Saboteur ×5`, `RPGTrooper ×5`,
`Hijacker ×7`, `AngryMob ×4`, `ScorpionTank ×6`, `MarauderTank ×6`, `QuadCannon ×6`,
`BombTruck ×4`, `Technical ×5`, `ScudLauncher ×7`; plus USA `CrusaderTank ×5` and China `Mig ×6`.
Retail ownership of every set was verified by locating the base object that uses it
(`mod\work\audio\attrcheck.ps1` output reproduced in §6 of `AUDIT.md` style — e.g.
`SaboteurVoiceSelect` → `GLAInfantrySaboteur`, `CrusaderTankVoiceSelect` → `AmericaTankCrusader`,
`MigVoiceSelect` → `Boss_JetMIG`).

---

## 5. Faction-named but faction-neutral — kept on purpose (80 refs)

Event *names* carry faction unit names, the *audio* is not speech. Kept, no change:

- `BuildingDestroy` ×21, `BuildingDamagedStateLight` ×21 — generic damage SFX.
- `StealthOn`/`StealthOff` ×10, `GarrisonEnter`/`GarrisonExit` ×2 — generic.
- Engine/mechanical: `ScorpionTankMoveStart` ×4, `TechnicalMoveStart` ×2, `BombTruckMoveStart` ×2,
  `QuadCannonMoveStart` ×2, `MarauderTankMoveStart` ×2, `ScudLauncherMoveStart` ×2,
  `CrusaderTankMoveStart` ×2, `TroopCrawlerMoveStart` ×2, `MigAmbientLoop` ×1,
  `AngryMobAmbientLoop` ×1, `HumveeEnter`/`HumveeExit` ×4 — engine starts, loops, doors.
- `PilotSoundEject` ×1 (canopy/eject SFX; the paired `PilotVoiceEject` ×1 is speech — counted in
  the residue under `Ukr_AmericaTankAbrams`).

Do **not** "fix" these names: renaming them buys nothing and risks dangling references.

---

## 6. Untouched and already correct

- **EVA is Ukrainian** (37 `EvaUkr_*` espeak clips, `Speech\EvaUkrainian.ini`, replaced `Eva.ini`) —
  shipped and confirmed in-game; not my scope, listed so nobody re-does it.
- **0 unresolved event references** before and after my proposed set: every target of every
  proposed `NoSound` is a *removal*, and every event I keep was already resolving
  (`AUDIT.md` §5 verified 331/331 at audit time; my census re-verified the same property on
  today's file).
- **No new audio assets were created or claimed.** I shipped no WAV and authored no speech.

---

## 7. Verification requests for A-12 (in-game oracle)

1. **Load screen**: Ukrainian faction load screen should no longer play the GLA theme; expect the
   credits track. Confirm it is not GLA music and is not silence.
2. **Score screen**: same check after a match ends.
3. **Buildings**: click each Ukrainian structure — expect *silent* select (no GLA voice-over).
4. **Silenced units**: select/move Terrorist-class unit, Vesna, Shtab — expect silence.
5. **Listen check on `ScudLauncherVoice*`** (`Ukr_GAVehicleHimarsTruck`): if the HIMARS crew
   audibly says GLA/Scud things, apply §2-style silencing to its 9 refs.
6. **Listen check on `Credits`** (§1): if the credits piece is tonally wrong for a load/score
   screen, switch both fields to `Silence` — that is also correct.

## 8. Files

| File | What |
|---|---|
| `mod\work\audio\AUDIO-RESKIN.md` | This report. |
| `mod\work\audio\census.ps1` / `census-refs.tsv` | Regenerate/inspect the 363-ref census. |
| `mod\work\audio\analyze.ps1` / `census-classified.tsv` | Faction classification. |
| `mod\work\audio\neutralscan.ps1` / `base-events.tsv` | All 1409 base events with their wav lists (the "no neutral speech exists" proof). |
| `mod\work\audio\attrcheck.ps1` | Retail owner of each voice set. |
| `mod\work\audio\finalcount.ps1` | The headline arithmetic, rerunnable. |
| `mod\work\audio\targets-current.txt` | Exact current Voice/Sound lines for every touched object. |
| `mod\work\ui\WHAT-IS-STILL-GENERIC.md` | Residue recorded there (§ audio). |

**Bottom line: 61 references re-pointed (8 music applied, 53 silence proposed), 0 traded to another
faction, 207 honestly unfixable without voice actors, 80 kept as neutral mechanical SFX, 23 already
silent by design.**
