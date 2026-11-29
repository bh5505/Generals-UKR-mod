# AUDIT — Audio state of the Ukraine faction

**Audited:** 2026-11-27. Source of truth: `mod\uk\Data\INI\Object\UkraineFaction.ini` (837,614 bytes
at time of audit; the file is under concurrent edit, so treat line numbers as indicative and match on
object names). Base tables in `mod\work\inizzh\Data\INI\`, engine at
`C:\Users\libby\AppData\Local\Temp\opencode\ggc`.

**Headline:** the faction is **254 / 354 (72%) GLA by voice-event reference**, and its EVA
announcer is **completely silent** — not GLA, silent. See §4.

---

## 1. Method

1. Parsed every `Object` block in the faction INI, collecting `VoiceSelect / VoiceMove / VoiceAttack /
   VoiceGuard / VoiceAttackAir` plus everything under `UnitSpecificSounds ... End`.
2. Classified each referenced event name by which faction's voice set it belongs to (name prefix, then
   verified against `Voice.ini` / `SoundEffects.ini` sound list).
3. Verified all 331 non-`NoSound` references resolve to a real `AudioEvent` (result: **0 unresolved** —
   good news, nothing is dangling).
4. Verified all voice fields are legally placed (result: **184 correctly inside
   `UnitSpecificSounds`, 0 mis-scoped top-level** — no silent field drops).
5. Checked EVA separately (§4).

---

## 2. Voice reference census

331 live event references across 48 voiced objects:

| Class | Count | Share |
|---|---|---|
| **GLA** | **254** | **72%** |
| Non-voice SFX (`BuildingDestroy`, `BuildingDamagedStateLight`, `StealthOn/Off`, ambient loops) | 57 | 16% |
| `NoSound` (deliberate silence) | 23 | 6% |
| USA | 13 | 4% |
| China | 7 | 2% |

So: **not one voice line in the faction is Ukrainian**, and 7 in 10 are the specific GLA lines
(a Levantine/Arabic-inflected English performance) the mod is supposed to replace.

---

## 3. Per-object GLA assignment

`VS` = `VoiceSelect`, `VM` = `VoiceMove`. Every name below is a GLA set unless marked.

### 3.1 Infantry — 13 blocks, 10 GLA voice sets

| Object | In-game name | VS / VM | Verdict |
|---|---|---|---|
| `Ukr_GLAInfantryRebel` | Rebel | `RebelVoiceSelect` / `RebelVoiceMove` | **GLA** |
| `Ukr_StormVolunteer` | UkrVolunteer | `RebelVoiceSelect` / `RebelVoiceMove` | **GLA** (our new unit, inherited) |
| `Ukr_GLAInfantryRPGTrooper` | TunnelDefender | `RPGTrooperVoiceSelect` | **GLA** |
| `Ukr_GLAInfantryTerrorist` | Terrorist | `TerroristVoiceSelect` | **GLA** — worst-case, suicide-bomber lines |
| `Ukr_GLAInfantryAngryMob` | AngryMobNexus | `AngryMobVoiceSelect` | **GLA** — crowd/chanting |
| `Ukr_GLAInfantryHijacker` | Hijacker | `HijackerVoiceSelect` | **GLA** |
| `Ukr_GLAInfantrySaboteur` | Saboteur | `SaboteurVoiceSelect` | **GLA** |
| `Ukr_Sokol` | UkrSokol | `SaboteurVoiceSelect` | **GLA** — our named unit, borrowed set |
| `Ukr_Vesna` | UkrVesna | `BlackLotusVoiceSelect` | **GLA** — *and female-coded*, assigned to a drone-ops unit |
| `Ukr_GLAInfantryWorker` | Worker | `WorkerVoiceSelect` | **GLA** |
| `Ukr_Zel_GLAInfantryWorker` | Worker | `WorkerVoiceSelect` | **GLA** |
| `Ukr_Hrom_GLAInfantryWorker` | Worker | `WorkerVoiceSelect` | **GLA** |
| `Ukr_Melnik_GLAInfantryWorker` | Worker | `WorkerVoiceSelect` | **GLA** |

### 3.2 Vehicles — 14 blocks

| Object | In-game name | VS / VM | Verdict |
|---|---|---|---|
| `Ukr_GATankScorpion` | Scorpion | `ScorpionTankVoiceSelect` | **GLA** |
| `Ukr_GALightTank` | Scorpion | `ScorpionTankVoiceSelect` | **GLA** |
| `Ukr_GATankMarauder` | Marauder | `MarauderTankVoiceSelect` | **GLA** |
| `Ukr_GAVehicleQuadCannon` | QuadCannon | `QuadCannonVoiceSelect` | **GLA** |
| `Ukr_GAVehicleBombTruck` | BombTruck | `BombTruckVoiceSelect` | **GLA** |
| `Ukr_GAVehicleHimarsTruck` | UkrHimarsMobile | `ScudLauncherVoiceSelect` | **GLA** — a HIMARS with Scud crew chatter |
| `Ukr_Shtab` | UkrShtab (staff HQ, a *vehicle*) | `TroopCrawlerVoiceSelect` | **GLA** |
| `Ukr_AmericaTankAbrams` | UkrAbrams | `CrusaderTankVoiceSelect` | USA (wrong, but not GLA) |
| `Ukr_ChinaJetMIG` | UkrMiG | `MigVoiceSelect` | China (wrong, but not GLA — and a MiG is at least plausible) |
| `Ukr_Bober` | UkrBober | `NoSound` | silent ✔ |
| `Ukr_FPVDrone` | UkrFPV | `NoSound` | silent ✔ |
| `Ukr_SpyDrone` | UkrReconDrone | `NoSound` | silent ✔ |
| `Ukr_Liutyi` | UkrLiutyi | `NoSound` | silent ✔ |
| `Ukr_GAVehicleTechnical` | (Technical) | *(no VoiceSelect at all)* | dead — Techincal has no voice |

> `Ukr_GLADemoTrap` (a building) requires `TroopCrawlerVoiceMove` — that is the correct pattern for buildings.

### 3.3 Buildings — 21 blocks, all GLA except one

| Object | In-game name | VS | Verdict |
|---|---|---|---|
| `Ukr_GLACommandCenter` | UkrCommandCenter | `CommandCenterGLASelect` | **GLA** |
| `Ukr_Zel_UkraineCommandCenter` | CommandCenter | `CommandCenterGLASelect` | **GLA** |
| `Ukr_Hrom_UkraineCommandCenter` | CommandCenter | `CommandCenterGLASelect` | **GLA** |
| `Ukr_Melnik_UkraineCommandCenter` | CommandCenter | `CommandCenterGLASelect` | **GLA** |
| `Ukr_GLABarracks` | Barracks | `BarracksGLASelect` | **GLA** |
| `Ukr_Melnik_GLABarracks` | Barracks | `BarracksGLASelect` | **GLA** |
| `Ukr_GLAArmsDealer` | ArmsDealer | `WarFactoryGLASelect` | **GLA** |
| `Ukr_Zel_GLAArmsDealer` | ArmsDealer | `WarFactoryGLASelect` | **GLA** |
| `Ukr_Hrom_GLAArmsDealer` | ArmsDealer | `WarFactoryGLASelect` | **GLA** |
| `Ukr_GLASupplyStash` | SupplyStash | `SupplyCenterGLASelect` | **GLA** |
| `Ukr_GLABlackMarket` | BlackMarket | `BlackMarketSelect` | **GLA** |
| `Ukr_GLAPalace` | Palace | `PalaceSelect` | **GLA** |
| `Ukr_HimarsBattery` | UkrHimars | `ScudStormSelect` | **GLA** — superweapon select on a HIMARS battery |
| `Ukr_GLAStingerSite` | StingerSite | `StingerSiteSelect` | **GLA** |
| `Ukr_GLATunnelNetwork` | TunnelNetwork | `TunnelNetworkSelect` | **GLA** |
| `Ukr_GLAHoleBase` + Zel/Hrom/Melnik variants (4) | GLAHole | `TunnelNetworkSelect` | **GLA** |
| `Ukr_GLADemoTrap` | DemoTrap | `UndergroundGeneratorSelect` | **GLA** |
| `Ukr_PatriotBattery` | UkrPatriot | `PatriotBatterySelect` | USA (wrong, not GLA) |
| `Ukr_Airfield` | UkrAirfield | `AirfieldUSASelect` | USA (wrong, not GLA) |

---

## 4. EVA announcer — **currently SILENT, not GLA**

This is the most important correction to the brief's premise.

`Eva.cpp:507-527` (ZH build) resolves EVA speech by **exact string match** of
`Player::getSide()` against the `Side = ...` entries in each `EvaEvent`. If no entry matches, it
explicitly clears the event name — the code comment reads *"clear it. If we can't find the side we
want, don't play anything"* — and `addAudioEvent` returns `AHSV_NoSound` for an empty name.

- Our four templates declare `Side = Ukraine`, `UkraineZelenskyy`, `UkraineHrom`, `UkraineMelnyk`
  (`UkrainePlayerTemplate.ini:12,45,78,111`).
- `Eva.ini` contains exactly 13 side strings — **none of them ours**:
  `America, AmericaAirForceGeneral, AmericaLaserGeneral, AmericaSuperWeaponGeneral, Boss, China,
  ChinaInfantryGeneral, ChinaNukeGeneral, ChinaTankGeneral, GLA, GLADemolitionGeneral,
  GLAStealthGeneral, GLAToxinGeneral`.
- `Eva.ini` has **49** `EvaEvent` blocks. **49/49 have zero match for us.**

**Consequence:** in any real match a Ukrainian player gets *no* "low power", *no* "unit lost",
*no* "base under attack", *no* "insufficient funds", *no* superweapon warnings. Zero. The player loses
a competitive information channel that the AI opponents still have.

Two further notes:
- The good part: the fix is purely **additive**. We do not have to fight GLA for the slot; we add our
  own `SideSounds` entries. Nothing about GLA's own EVA changes.
- `BuildingLost` is `NoSound` for **every** side in base data, so that one is legitimately silent by
  design, not our bug.

### EVA file inventory (for reference)

GLA EVA clips are `DialogEvent`s in `Speech.ini:37-175`, e.g. `EvaGLA_UnitLost → egunitl.wav`, resolved to
`Data\Audio\Speech\English\egunitl.wav` and present in `gen-SpeechEnglish.big` (68442 B). All are
mono/22050/16 PCM.

---

## 5. Things that are *not* broken (worth recording so nobody re-does the work)

- **0 unresolved audio event names.** All 331 references resolve.
- **0 mis-scoped voice fields.** All 184 per-unit sounds sit correctly inside
  `UnitSpecificSounds ... End`. (This was the highest-risk silent-failure mode — an event field at top
  level is dropped with only a `DEBUG_CRASH` log. It did not happen here.)
- **Drones are already silent** (`Ukr_Bober`, `Ukr_FPVDrone`, `Ukr_SpyDrone`, `Ukr_Liutyi`) — correct,
  and a useful precedent: "silence" is an accepted, shipping answer.
- **`Ukr_Shtab`** correctly gets a `VoiceMove` for a structure.

## 6. Known defects found while auditing

| # | Defect | Evidence | Severity |
|---|---|---|---|
| D1 | EVA entirely silent for all 4 Ukrainian sides | `Eva.cpp:507-527` vs `Eva.ini` 13 sides | **critical** (playability) |
| D2 | 254 GLA voice references on Ukrainian units | §2 census | high (identity) |
| D3 | `Ukr_Vesna` uses `BlackLotusVoiceSelect` — a female-coded GLA assassin voice on a drone unit | `UkraineFaction.ini:17929-17931` | high (wrong + jarring) |
| D4 | `Ukr_GLAInfantryTerrorist` uses `TerroristVoiceSelect` | same file | high (tone) |
| D5 | `Ukr_HimarsBattery`/`Ukr_GAVehicleHimarsTruck` use Scud voice sets | same file | medium |
| D6 | `Ukr_Shtab` (HQ) uses `TroopCrawlerVoiceSelect` | same file | medium |
| D7 | `Ukr_GAVehicleTechnical` has **no** `VoiceSelect`/`VoiceMove` at all | block ~20448 | medium (silent unit) |
| D8 | `Ukr_Sokol`, `Ukr_StormVolunteer` (our named units) borrow GLA sets | same file | medium |

---

## 7. Bottom line

- **Audio is a red domain and worse than assumed**: EVA is dead, not wrong.
- **Identity damage is real but concentrated**: 254 references, 10 infantry sets + 8 vehicle sets +
  13 building sets carry the GLA performance.
- **Nothing is structurally broken** — no dangling names, no mis-scoped fields. Every fix below is a
  *value change*, not a rebuild.
- Two of our three "least wrong" options are fully available (§DESIGN.md) and one of them can be done
  today with zero voice acting.
