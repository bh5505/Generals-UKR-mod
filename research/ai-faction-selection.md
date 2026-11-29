# New "Ukraine" Side — Engine Impact Research (GGC)

Repo: `C:\Users\libby\AppData\Local\Temp\opencode\ggc`
Mod data: `C:\Users\libby\Default Project\mod\work\INIZH\Data\INI`

## 0. Codebase layout (important for reading citations)

- `Generals/Code` = **Generals 1.0** (`RTS_GENERALS=1`, `Generals/Code/CMakeLists.txt:12-17`)
- `GeneralsMD/Code` = **Zero Hour** (`RTS_ZEROHOUR=1`, `GeneralsMD/Code/CMakeLists.txt:12-17`, "z stands for Zero Hour")
- `Core/` = shared code (both games compile against it).
- The user's citation `GUIUtil.cpp:232` is the **1.0** file; the ZH equivalent is `GeneralsMD/.../GUIUtil.cpp:234`. The mod is INIZH → **the ZH tree (`GeneralsMD`) is authoritative** unless noted.
- There are **no** classes named `AIBattlePlanMaker`, `AIMaster`, `AIUtil`, or `AIPlayerTemplate` anywhere in this engine (grep: 0 hits). AI template selection lives in `GameLogic::populateRandomSideAndColor`; AI build behavior is driven by `Data\INI\Default\AIData.ini`.
- Debug macro semantics (`Core/Libraries/Source/Lib/Include/Lib/Debug.h`): `DEBUG_CRASH`/`DEBUG_ASSERTCRASH` crash only in debug builds (`DEBUG_CRASHING`, Debug.h:72-77, 190-217); `DEBUG_ASSERTLOG` is a plain log (Debug.h:178, 186). In **release** builds all of these are no-ops — but code that *dereferences a null after* such a guard still crashes in release.

---

## 1. SKIRMISH AI — how AI PlayerTemplates are chosen

**Slot setup (UI).** The skirmish options menu creates slot 0 (local player, preferred faction) and slot 1 (AI state only), then restores the saved slot list.
- `GeneralsMD/.../Menus/SkirmishGameOptionsMenu.cpp:1292-1307`
- Saved/invalid template index falls back to `PLAYERTEMPLATE_RANDOM` (`SkirmishGameOptionsMenu.cpp:240-263`, `getPreferredFaction`; constants at `Core/.../GameNetwork/GameInfo.h:48-50`).

**Resolution at game start.** `populateRandomSideAndColor` is the only place random/`-1` templates get real values:
- ZH: `GeneralsMD/.../GameLogic/System/GameLogic.cpp:706-780` (called at `:1313`); 1.0: `Generals/.../GameLogic.cpp:686-744` (called at `:1148`).
- The pool `startSlots` (ZH `:712-738`) is **every PlayerTemplate with a non-empty `StartingBuilding`** minus:
  - `oldFactionsOnly() && !isOldFaction()` (ZH `:721-722`) — the ZH "old factions only" option; new templates with `OldFaction=No` are excluded only when that option is on;
  - **locked challenge generals** (ZH `:724-734`): a template whose *name* matches a `GeneralPersona` with `StartsEnabled=no` is excluded. Same guard at `GUIUtil.cpp:259-266`, `Core/.../Common/UserPreferences.cpp:536-543`.
- Selection: random pick from `startSlots` (ZH `:757-763`).

**Answer: AI can pick ANY PlayerTemplate, including all four Ukraine ones — there is no hardcoded side list.** There is no "only 3 sides" restriction anywhere in selection.

**What happens when the AI is Ukraine.**
- `Player::init(pt)` copies `m_side = pt->getSide()` (`GeneralsMD/.../Common/RTS/Player.cpp:420`, ZH block `:418-425`); starting building/units are placed generically from the template fields (`GameLogic.cpp:536-590`, `placeNetworkBuildingsForPlayer`; objects must exist in `TheThingFactory`).
- `AISkirmishPlayer::newMap()` (ZH `GeneralsMD/.../AI/AISkirmishPlayer.cpp:1074-1099`; 1.0 `:1064-1099`) walks `TheAI->getAiData()->m_sideBuildLists` and requires `build->m_side == m_player->getSide()` (`:1078-1090`). With no `SkirmishBuildList Ukraine` section: the AI's build list stays **null**, `DEBUG_ASSERTLOG` fires (log-only, `:1091`), and the AI **builds nothing for the rest of the game** (no dozers, no trucks, no expansion) while its CC + starting dozer sit there. No crash.
- Per-side AI data is parsed from `AIData` INI (stub `Data\INI\AIData.ini` → `Data\INI\Default\AIData.ini`):
  - `SideInfo` — `GeneralsMD/.../AI/AI.cpp:204-238` (1.0 `:201-235`). Missing side → 0 supply-truck targets (`AIPlayer.cpp:198-212`), no base-defense structures (`AISkirmishPlayer.cpp:561-576`), no science skillset purchases (`AIPlayer.cpp:2987-2994` early return).
  - `SkirmishBuildList <side>` — `AI.cpp:276-291`.
  - Existing data: `SideInfo America/China/GLA` + 9 generals (`Default/AIData.ini:67-403`); `SkirmishBuildList America/China/GLA` + generals (`:405` onward). Note the pattern: **each ZH general has its own Side string** (e.g. `AmericaSuperWeaponGeneral`) with matching AI data — that is exactly how per-side AI works here.
- **CommandSets/OCLs are NOT side-keyed**: each building's `ThingTemplate` carries its own `CommandSet`; faction-triggered OCLs match the controlling player's side string against entries *in that building's own INI* (`GeneralsMD/.../Object/Update/OCLUpdate.cpp:196-219`) — no match, nothing triggers, no crash. Science-purchase command sets come from explicit template fields (`Core/.../GUI/ControlBar/ControlBar.cpp:189-195`). So Ukraine buildings work normally; only the AI build list data is missing.
- **Fix if AI-Ukraine should build:** add `SideInfo Ukraine…` and `SkirmishBuildList Ukraine…` entries (one per distinct side string you use) to `Data\INI\Default\AIData.ini` (or an override INI).

---

## 2. SIDE-KEYED LOOKUPS (string "Ukraine")

### HARD (would crash)
| Where | What | Trigger |
|---|---|---|
| `GeneralsMD/.../Menus/ScoreScreen.cpp:827-828` and `:943-945` | challenge win/loss screen dereferences `general` from `getGeneralByGeneralName(mission->m_generalName)` (returns null, `Core/.../GUI/ChallengeGenerals.cpp:140-149`) | only in a challenge campaign whose mission `GeneralName` doesn't match a persona's `BioNameString`. Avoidable by data. |
| `Core/.../Menus/ChallengeMenu.cpp:183-189` (`setGeneralCampaign`) | `playerTemplate->getDisplayName()` on possibly-null template (`getTemplateNumByName` → `-1`, `PlayerTemplate.cpp:290-299`; `getNthPlayerTemplate(-1)` → null, `:346-352`) | clicking a persona whose `PlayerTemplate` name doesn't exist. Avoidable by data. |
| `GeneralsMD/.../Common/RTS/Player.cpp:750-751` (1.0 `:747-751`) | `DEBUG_ASSERTCRASH` + deref when a saved map names a template that no longer exists | loading obsolete maps. Pre-existing. |

### SOFT (missing art/lines/rows, no crash)
- **Side display names**: dropdown/lobby names come from translation key `SIDE:%s` (`GeneralsMD/.../GameNetwork/GUIUtil.cpp:269-277`; also `WOLQuickMatchMenu.cpp:313`, `WOLLobbyMenu.cpp:320`, `WOLGameSetupMenu.cpp:437`). Missing key → the UI literally shows `MISSING: 'SIDE:Ukraine'` (`Core/.../GameClient/GameText.cpp:1270-1298`). Add `SIDE:Ukraine`, `SIDE:UkraineZelenskyy`, … to your translations.
- **Rank images** (player-info popup): `lookupRankImage(BaseSide, rank)` builds `Rank_<Rank><_USA|_China|_GLA|Elite>`; unknown side → image name like `Rank_SergeantUkraine` → not found → `DEBUG_ASSERTCRASH` (debug only) + blank image (release) (`GeneralsMD/.../Menus/PopupPlayerInfo.cpp:108-133`, call at `:1063`).
- **Eva side-flavored lines**: `SideSounds` entries per side in `Eva.ini`; no match → event name left empty → no voice line (`GeneralsMD/.../GameClient/Eva.cpp:507-522`; parsing at `:178-196`). **Confirmed safe.**
- **ControlBarScheme**: schemes are matched by `Side` (`Core/.../GUI/ControlBar/ControlBarScheme.cpp:1089-1148` by template, `:1150-1216` by player); unknown side → falls back to scheme `"Default"` (`:1142`, `:1210`) which **exists** (`Default/ControlBarScheme.ini:41`); all `m_currentScheme->` uses are null-guarded (`:1062-1086`, `:1146-1147`, `:1214-1215`). The header warning in `PlayerTemplate.ini:7-13` ("otherwise it will use the Observer8x6 control bar") is stale — the real fallback is `Default`. Works; you just lose side-styled bar art unless you add a `ControlBarScheme` with `Side Ukraine…`.
- **Score screen fixed-3 logic**: ally/enemy aggregate rows hardcode `USA/China/GLA` (comment admits it: `GeneralsMD/.../Menus/ScoreScreen.cpp:2150-2177`, compare at `:2194`); battle-honor achievement if-chains on side (`:1228-1234`, `:1291-1299`); campaign-name checks `:851-873`. Ukraine players just don't appear in those rows/achievements. No crash.
- **WOL ladder quick match**: faction dropdown filters by `ladderInfo->validFactions` (server/ladder data, `GeneralsMD/.../Menus/WOLQuickMatchMenu.cpp:317-321`; parsed in `Core/.../GameSpy/LadderDefs.cpp:129-166`) — Ukraine won't be in retail ladder lists → hidden in ladder QM. Skirmish/LAN/regular WOL unaffected.
- **GameSpy result packets** send the raw side string (only `America`→`USA` conformed): `Core/.../GameSpy/StagingRoomGameInfo.cpp:649-656` (and `:743-746`). Server-side behavior unknown; GGC GameSpy is optional anyway.
- **WOL welcome screen 3-faction stats bar** (1.0 only): `Generals/.../Menus/WOLWelcomeMenu.cpp:344-357`.
- **No `'ScoreScreen_'+side` / `'Load_'+side` name derivation exists.** All screen art is explicit per-template fields: `ScoreScreenImage`, `LoadScreenImage`, `SideIconImage`, `FlagWaterMark`, `HeadWaterMark`, `GeneralImage`, `Medallion*` (`PlayerTemplate.cpp:100-119`). Just set them on the new templates.
- **Academy** (see §3) — soft.
- **OCL faction triggers** — soft (see §1).

---

## 3. BASESIDE USAGE

`Player::init` stores it (`GeneralsMD/.../Common/RTS/Player.cpp:420`). Consumers:
- `Core/.../Common/RTS/AcademyStats.cpp:107-121` — if `BaseSide` ∉ {USA, China, GLA} → `m_unknownSide = TRUE` → **"don't provide ANY advice"** (comment at `:118-119`). Soft: Ukraine players get no academy tips.
- `AcademyStats.cpp:810`, `:1025` — GLA/China-specific tip gating. Soft.
- `GeneralsMD/.../Menus/ScoreScreen.cpp:2194` — side grouping for the aggregate rows (see §2). Soft.
- `GeneralsMD/.../Menus/PopupPlayerInfo.cpp:1063` — rank image suffix (see §2). Soft.

**Conclusion: an unknown `BaseSide = Ukraine` is safe** (no crash path); cost is lost academy tips + blank rank badge + no score-screen grouping. (Academy stats also key achievements on side strings like the loyalty counts at `ScoreScreen.cpp:1228-1299` — simply never trigger.)

---

## 4. CHALLENGE MODE

- Fixed to **12 slots**: `NUM_GENERALS (12)` (`Core/.../GameClient/ChallengeGenerals.h:39`), array `m_position[12]` (`:124`), parse table `GeneralPersona0..11` (`Core/.../GameClient/GUI/ChallengeGenerals.cpp:99-114`), loaded from `Data\INI\ChallengeMode` (`:55-59`). Buttons are `ChallengeMenu.wnd:GeneralPosition0..11` (`Core/.../Menus/ChallengeMenu.cpp:130-137`). Adding a 13th slot would need .wnd + code changes; **repurpose an existing slot instead.**

**The 12 entries in `mod\work\INIZH\Data\INI\ChallengeMode.ini`:**
| # | PlayerTemplate | StartsEnabled | Campaign |
|---|---|---|---|
| 0 | FactionAmericaAirForceGeneral | yes | CHALLENGE_0 |
| 1 | FactionGLAToxinGeneral | yes | CHALLENGE_1 |
| 2 | FactionChinaNukeGeneral | yes | CHALLENGE_2 |
| 3 | FactionAmericaSuperWeaponGeneral | yes | CHALLENGE_3 |
| 4 | FactionChinaTankGeneral | yes | CHALLENGE_4 |
| 5 | FactionAmericaLaserGeneral | yes | CHALLENGE_5 |
| 6 | FactionGLAStealthGeneral | yes | CHALLENGE_6 |
| 7 | FactionChinaInfantryGeneral | yes | CHALLENGE_7 |
| 8 | FactionGLADemolitionGeneral | yes | CHALLENGE_8 |
| 9 | **FactionBossGeneral** | **no** | unimplemented |
| 10 | *(none)* | no | unimplemented (placeholder `Circle_Small03_Black`) |
| 11 | *(none)* | no | unimplemented (placeholder) |

**Persona fields** (`ChallengeGenerals.cpp:64-94`): `StartsEnabled`, `BioNameString`, `BioDOBString`, `BioBirthplaceString`, `BioStrategyString`, `BioRankString`, `BioBranchString`, `BioClassNumberString`, `BioPortraitSmall`, `BioPortraitLarge`, `Campaign`, `PlayerTemplate`, `PortraitMovieLeftName`, `PortraitMovieRightName`, `DefeatedImage`, `VictoriousImage`, `DefeatedString`, `VictoriousString`, `SelectionSound`, `TauntSound1..3`, `WinSound`, `LossSound`, `PreviewSound`, `NameSound`. All optional at parse level (missing = default/empty).

**Which slot to repurpose:** **`GeneralPersona10` (or 11)** — completely unimplemented, nothing to break. **Avoid slot 9**: if you overwrite its `PlayerTemplate`, `FactionBossGeneral` (which has a `StartingBuilding = Boss_CommandCenter`, `PlayerTemplate.ini:459-474`) no longer matches any persona, the locked-general guards (`GUIUtil.cpp:262-266`, `GameLogic.cpp:724-734/2013-2024`) stop hiding it, and it becomes a selectable/idle-AI faction.

**What a working Ukraine general needs:**
- `PlayerTemplate = <Ukraine template name>`, `StartsEnabled = yes`, `Campaign = <new campaign name>`, plus medallion images (button art comes from the *template's* `Medallion*` fields — `ChallengeMenu.cpp:151-166`), bio strings, portraits, sounds.
- A matching `Campaign <name>` entry with `IsChallengeCampaign yes` in `Campaign.ini` (pattern: `CHALLENGE_0` at `Campaign.ini:31-78`); each mission's `GeneralName` **must equal the persona's `BioNameString`** or the win/loss screen crashes (hard item, §2).
- Caveats: `getPlayerGeneralByCampaignName` DEBUG_CRASHes on unknown campaign names (`ChallengeGenerals.cpp:128-138`) — the campaign must exist; and battle-honor tracking only covers `CHALLENGE_0..8` (`MAX_GLOBAL_GENERAL_TYPES = 9`, `Core/.../Common/GameCommon.h:126`; loop at `ScoreScreen.cpp:875-884`) — a `CHALLENGE_9`/custom campaign plays fine but earns no battle-honor credit.
- Bonus: registering the template in an enabled persona also satisfies the ZH multiplayer load-screen expectation (see below).

**ZH load-screen gotcha (debug crash):** `MultiPlayerLoadScreen::init` and `GameSpyLoadScreen::init` (ZH branch of `#if RTS_GENERALS`) require the local template to either match a GeneralPersona or be `FactionAmerica/FactionGLA/FactionChina`, else `DEBUG_CRASH(("Unexpected player template"))` (`Core/.../GUI/LoadScreen.cpp:1279-1298` and `:1544-1563`). Release: portrait just stays null (`winSetEnabledImage(0, nullptr)` is safe, `Core/.../GUI/GameWindow.cpp:1581-1597`). So in debug builds, **every** Ukraine template that isn't a registered persona trips this when loading a multiplayer game.

---

## 5. REPLAYS / SCORE ENUMERATION

- `ReplayMenu.cpp` (ZH): **no side/faction logic at all** (grep 0 hits) — replays store/restore the `GameInfo` with template *indices*; as long as the templates still exist in the same store order, replays work. Keep the 4 new templates appended *after* the existing 15 (see ordering note below) so old replays/save-game stats stay valid.
- `ScoreScreen.cpp`: the per-player list has **no fixed side enumeration**; only the three soft fixed-3 spots from §2 (aggregate rows `:2150-2177`, battle honors `:1228-1299`, campaign checks `:851-873`).
- Template index stability: INI load order is `PlayerTemplate.ini` first, then files in `Data\INI\PlayerTemplate\` sorted by name (`Core/.../Common/INI/INI.cpp:192-281`); store order = parse order (`PlayerTemplate.cpp:387-406`). Adding templates to a new file in the `PlayerTemplate\` directory appends them at the end → existing indices (used by saved battle honors / "favorite side" stats, `ScoreScreen.cpp:1639-1648`, `PopupPlayerInfo.cpp:1020-1034`) don't shift.
- **Dropdown dedup (affects human pick, not just AI):** `PopulatePlayerTemplateComboBox` shows **one entry per side string** — first template per side wins (`GeneralsMD/.../GUIUtil.cpp:269-277`; 1.0 `GUIUtil.cpp:254-263`). With your 4 *distinct* Side values (Ukraine, UkraineZelenskyy, UkraineHrom, UkraineMelnyk) all 4 appear as separate entries; if they all shared `Side=Ukraine`, only the first one in store order would be selectable. (Same dedup in `WOLQuickMatchMenu.cpp:299-335`.)

---

## 6. MP TEAM COLORS / PreferredColor

**Confirmed: no per-side fixed color table.**
- Colors are generic slot indices into `TheMultiplayerSettings` color list (chosen per slot in every lobby UI); `MultiplayerSettings` only holds the color definitions + `ShowRandomPlayerTemplate` flag (`GeneralsMD/.../Common/MultiplayerSettings.cpp:64-82`).
- `PreferredColor` is a plain per-template RGB field (`PlayerTemplate.cpp:75`), used as the player's default color at `Player::init` (`GeneralsMD/.../Common/RTS/Player.cpp:424`), default black if omitted (`PlayerTemplate.cpp:200`). Set it per Ukraine template as with the others (e.g. `R:0 G:255 B:255`).

---

## Summary of required data work (no code changes needed)

1. 4 PlayerTemplates (already planned) with distinct `Side` strings, `BaseSide=Ukraine`, `PlayableSide=Yes`, `StartingBuilding`, `PreferredColor`, and the art fields (`ScoreScreenImage`, `LoadScreenImage`, `SideIconImage`, `FlagWaterMark`, `Medallion*`, `GeneralImage`).
2. Translations: `SIDE:<side>` for each distinct side string (else `MISSING: '…'` in all faction dropdowns).
3. `Data\INI\Default\AIData.ini`: `SideInfo <side>` + `SkirmishBuildList <side>` per side you want AI-playable (else AI-Ukraine spawns but never builds).
4. Optional: `ControlBarScheme` with `Side <side>` (else the generic `Default` bar is used — functional).
5. Optional: `Eva.ini` `SideSounds Side=<side>` for flavored Eva lines.
6. Optional: repurpose `GeneralPersona10` + a new `IsChallengeCampaign` entry in `Campaign.ini` for a challenge-mode Ukraine general.
7. Debug builds: register all Ukraine templates you may play in multiplayer (any enabled persona) to dodge the `LoadScreen.cpp:1298/1563` DEBUG_CRASH, or accept debug-only crashes.

**Hard blockers found: none for the templates/side itself** — only data-consistency crash paths (challenge `GeneralName`, persona `PlayerTemplate` names) that are avoided by correct data.
