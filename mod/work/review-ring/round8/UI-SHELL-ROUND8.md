# UI / shell designer — Round 8 read-only audit

**Headline:** **Friend-facing shell is still mostly retail** (main menu, MP score page, load-screen portrait, army picker imagery). Ukrainian **MappedImage + PlayerTemplate wiring exists** (`UkrFactionLogoPage`, `GameinfoUkr`, `UkrCB_*`, `WatermarkUkr`) but **Zero Hour code paths do not read several of those fields**; the mod ships **one** `.wnd` override. **Recommend approving `UI_SHELL_DESIGNER` as a standing role this cycle.**

**Auditor:** proposed UI / shell designer (read-only)  
**Repo evidence:** `mod/uk/**` (no `GeneralsMD/` or `Core/` trees in workspace)  
**Engine citations:** `research/engine-mod-loading.md`, `research/ai-faction-selection.md`, prior gap reports with `GeneralsMD\…` / `Core\…` line refs  
**Date:** 2026-11-30

---

## 1. Friend-facing frame map

Legend: **UKR** = mod override present and resolvable in `UkraineMappedImages.INI`; **DEAD** = wired in INI but engine path documented as not consuming it in ZH; **RETAIL** = no mod MappedImage / INI / WND; **PARTIAL** = mixed.

| Frame | Seconds (typical) | Verdict | Ukraine overrides (INI / art) | Still retail | MappedImage / wiring notes |
|---|---|---|---|---|---|
| **Main menu / shell** | ~5 every session | **RETAIL** | None | `MainMenuRuler`, `ShellMenuScheme`, `ModBanner` (per Round 7 census) | `rg 'MainMenuRuler|ShellMenuScheme' mod/uk` → **0 hits**. No `Data\INI\ShellMenuScheme.ini` in overlay (`mod/work/audio/idx/zh-INIZH.big.txt` lists only base entries). |
| **Army picker** (skirmish / LAN setup) | ~30 at decision | **PARTIAL (text only)** | 4 templates, distinct `Side` → 4 combo rows; `SIDE:Ukraine*` strings in CSF dumps (`mod/work/review-ring/csf-r8-live.tsv`) | Combo UI furniture; **no portrait/medal/emblem** | `PopulatePlayerTemplateComboBox` (`research/engine-mod-loading.md` quotes `GUIUtil.cpp:234-278`) adds **text + colour only** — Round 7: `LanGameOptionsMenu.cpp` grep for image setters → **0 hits**. `GeneralImage` / `Medallion*` wired in `UkrainePlayerTemplate.ini` but **not used here**. |
| **Challenge “pick a general”** (campaign) | N/A for Ukraine | **RETAIL roster; UKR art orphaned** | 12× medallion MappedImages (`UkrGeneral_*`, `UkrZelGeneral_*`, …) + template `MedallionRegular/Hilite/Select` | Ukraine not in `ChallengeMode.ini` | `rg 'FactionUkraine' mod/uk/Data/INI/ChallengeMode.ini` → **0**. Medallions only consumed from `ChallengeMenu.cpp` (`research/engine-mod-loading.md:621` `getMedallionNormal()`; Round 7: `getMedallion*` call sites **ChallengeMenu.cpp:155-264** only). |
| **Match load** (MP / skirmish) | ~4–25 s | **DEAD field + RETAIL body** | `LoadScreenImage = UkrFactionLogoPage` (×4), `LoadScreenMusic = UkrTheme`, `Features` → CSF bio line | Load **background** plate (`MDSkirmishLoadB` per Round 7); ZH **portrait** path | ZH branch: `LoadScreen.cpp:1273-1308` (`#else` under `RTS_ZEROHOUR`) uses **GeneralPersona** `BioPortraitLarge`, not `getLoadScreen()` (`#if RTS_GENERALS` only). **No Ukraine personas.** `UkrFactionLogoPage` mapped at `UkraineMappedImages.INI:406-412` (`ukr_ui_factionpage.tga`). Ukrainian **text** still shows: `getGeneralFeatures()` → `MultiplayerLoadScreen.wnd:LocalGeneralFeatures` (`ARCHITECT-ROUND7.md`, `LoadScreen.cpp:1304-1306`). |
| **In-match chrome** | ~1,200 s | **UKR (with known logo defect)** | `ControlBarScheme` ×4 (`mod/uk/Data/INI/ControlBarScheme/UkraineControlBarScheme.ini`); `UkrCB_*` MappedImages; `GenPowersShortcutBarUkr.wnd`; `WatermarkUkr`; object cameos / `SelectPortrait` | Some rank-badge suffix paths unknown side (`PopupPlayerInfo.cpp` per `research/ai-faction-selection.md`) | `RightHUDImage UkrCB_Logo`; shortcut bar `SpecialPowerShortcutWinName = GenPowersShortcutBarUkr.wnd` (all 4 templates). `CheckWndRefs` class: one shipped `.wnd`, `IMAGE: UkrCB_Tray` / `UkrCB_TraySmall` in `GenPowersShortcutBarUkr.wnd`. |
| **Score / victory** (end of match) | ~10 s | **RETAIL page; PARTIAL row icon** | `ScoreScreenImage = UkrFactionLogoPage` (campaign-only path); `SideIconImage = GameinfoUkr`; `ScoreScreenMusic = UkrScore` | **`MutiPlayer_ScoreScreen`** full page; dedicated MP victory/defeat art | Skirmish/LAN: hardcoded `findImageByName("MutiPlayer_ScoreScreen")` at `ScoreScreen.cpp:2057` → `grabMultiPlayerInfo()` (`GAP-OFFICER-ROUND7.md`). `rg 'MutiPlayer_ScoreScreen' mod/uk` → **0**. SP campaign: `pt->getScoreScreen()` at `:2140` **would** use `UkrFactionLogoPage`. Per-row chip: `SideIconImage` → `GameinfoUkr` (`UkrainePlayerTemplate.ini:35,68,101,134`). Challenge-only win/loss images: `displayChallengeWinLoss()` (Round 6/7). |

---

## 2. Mission confirmations

### 2.1 `MutiPlayer_ScoreScreen`

| Check | Result | Evidence |
|---|---|---|
| Mod redefines name? | **No** | `rg '^MappedImage MutiPlayer' mod/uk` → empty; `rg 'MutiPlayer_ScoreScreen' mod/uk` → empty |
| Template field helps MP? | **No** | `ScoreScreenImage = UkrFactionLogoPage` on all four templates — read only on **single-player** `grabSinglePlayerInfo()` (`ScoreScreen.cpp:2140`, per gap reports) |
| MP path | **Hardcoded** | `ScoreScreen.cpp:2057` inside `grabMultiPlayerInfo()`; init from skirmish/LAN/internet (`:689`, `:1035`, `:1064`) |
| Pack | **No score textures** | Round 6/7: 0 `*score*` entries in `UkraineMod.big`; retail texture name documented as `mutiplayer_scorescreenuserinterface.tga` / 800×600 coords in base `HandCreatedMappedImages.INI` |

**Drop-in fix shape (not executed this audit):** one 1024×1024 canvas + `MappedImage MutiPlayer_ScoreScreen` block matching retail coords — **no PlayerTemplate edit**.

### 2.2 `LoadScreenImage` — ZH-dead path

| Check | Result | Evidence |
|---|---|---|
| INI wiring | **Present** | `UkrainePlayerTemplate.ini:29,62,95,128` → `LoadScreenImage = UkrFactionLogoPage` |
| MappedImage | **Present** | `UkraineMappedImages.INI:406-412` |
| ZH reads field? | **No** | `LoadScreen.cpp` ZH `#else`: persona portrait (`GAP-OFFICER-ROUND7.md:94-108`, `GAP-OFFICER-2026-11-29-ROUND6.md:83-89`) |
| Ukraine `GeneralPersona` | **0 of 12** | `rg 'FactionUkraine' mod/uk/Data/INI/ChallengeMode.ini` → empty |
| Visible Ukrainian content on load | **Text only** | `Features` / `GUI:UkrFeatures*` via `LocalGeneralFeatures` (`ARCHITECT-ROUND7.md`) |
| Capture state (Round 7) | **Null portrait rect likely** | `n-match-load.png` portrait rect stats in `GAP-OFFICER-ROUND7.md:114-123` — **not re-run this audit** (no `Generals.exe`) |

### 2.3 `GameinfoUkr` badge

| Check | Result | Evidence |
|---|---|---|
| MappedImage | **Yes** | `UkraineMappedImages.INI:874-880` — 24×22, `ukr_ui_gameinfo.tga`, `Status = NONE` |
| Template refs | **Yes** | `EnabledImage` + `SideIconImage` = `GameinfoUkr` on all four templates (`UkrainePlayerTemplate.ini:33-35`, etc.) |
| Reachable surfaces | **Yes (where SideIcon/Enabled used)** | Score row side icon (`ScoreScreen.cpp:2210` per Round 7); lobby list / observer (`GameInfoWindow.cpp`, `ControlBarObserver.cpp` per Round 7) |
| Content quality | **PARTIAL** | Round 7 measured mean RGB ~62/60/39, low blue/yellow; AD7 candidates exist under `mod/work/review-ring/ad7/` (art pass in flight, not re-measured here) |

### 2.4 `GeneralPersona` gap

| Check | Result | Evidence |
|---|---|---|
| Slots available | **12 fixed** | `NUM_GENERALS (12)` / `ChallengeMenu.wnd` (`research/ai-faction-selection.md:82`, `engine-mod-loading.md:587-588`) |
| Ukraine occupancy | **0** | No `FactionUkraine` in `ChallengeMode.ini` |
| Downstream effects | **Load portrait null (ZH)**; **medallions unused**; debug builds may `DEBUG_CRASH` on unexpected template (`LoadScreen.cpp:1295-1305`, `ai-faction-selection.md:110`) | Persona add is **integrator + architect** (slot swap / `StartsEnabled` trap per Round 7) |

### 2.5 Medallion call sites

| Item | Detail |
|---|---|
| INI | 12 MappedImages + 4×3 template fields (`UkrainePlayerTemplate.ini:40-42`, …) |
| Engine consumers | **`ChallengeMenu.cpp` only** — Round 7: `getMedallion*` **3 call sites, lines 155-264**; `research/engine-mod-loading.md:621` shows `getMedallionNormal()` → `findImageByName` in `setEnabledButtons()` |
| Not consumed | Army picker (`GUIUtil.cpp`), MP load portrait (persona path), `PopupPlayerInfo` (uses `GeneralImage` per `engine-mod-loading.md:695-697`) |
| Ukraine visibility | **None today** — not on challenge roster |

---

## 3. `.wnd` inventory — shipped vs needed

### 3.1 Shipped (mod overlay)

| File | Purpose | MappedImage deps |
|---|---|---|
| `mod/uk/Window/GenPowersShortcutBarUkr.wnd` | Powers shortcut tray (10 buttons) | `UkrCB_Tray`, `UkrCB_TraySmall`; buttons use power cameos via command bar |

Gate: `tools/CheckWndRefs.ps1` — PASS when deployed (Round 6 integrator log).

### 3.2 Not shipped — engine-hardcoded names (mod may override via same path in `.big` / loose `Window\`)

| Window (retail name) | Needed for? | Mod status | Notes |
|---|---|---|---|
| `MultiplayerLoadScreen.wnd` | Load layout; `LocalGeneralPortrait` rect | **RETAIL** | Portrait bitmap comes from **code** (persona / ZH branch), not WND `IMAGE:` |
| `GameSpyLoadScreen.wnd` | Online load | **RETAIL** | Same persona trap (`LoadScreen.cpp:1544-1563` per research) |
| `LanGameOptionsMenu.wnd` / skirmish setup wnds | Army picker layout | **RETAIL** | **Images not bound by current code** — WND alone does not surface `GeneralImage` |
| `ChallengeMenu.wnd` | Challenge general grid | **RETAIL** | Required only if Ukraine enters challenge slots (12-button fixed layout) |
| `MainMenu.wnd` | Main menu | **RETAIL** | `tools/DriveGame.ps1` cites retail path |
| `Menus/ScoreScreen.wnd` (if used) | Score layout chrome | **RETAIL** | Background page is **`MutiPlayer_ScoreScreen` MappedImage**, not WND |
| `ControlBar.wnd` | HUD layout | **RETAIL** | Mod uses **INI** `ControlBarScheme` instead (appropriate) |
| `PopupPlayerInfo.wnd` | Player popup | **RETAIL** | Would need rank suffix art for `BaseSide=Ukraine` (soft blank in release) |

**Count:** **1 shipped**, **0** other shell `.wnd` overrides in `mod/uk/Window/`.

---

## 4. MappedImage shell summary (208 blocks in `UkraineMappedImages.INI`)

| Cluster | Examples | Shell relevance |
|---|---|---|
| Faction page / load (DEAD in ZH MP) | `UkrFactionLogoPage` | Largest art asset if ZH ever read `LoadScreenImage` |
| MP score page (missing) | *(none)* | Need `MutiPlayer_ScoreScreen` |
| Lobby / row chrome | `GameinfoUkr`, `WatermarkUkr` | **Live** |
| Portraits / emblem | `UkrFactionEmblem`, `Ukr*Portrait*`, medallions | Live in **popup / challenge only** (challenge N/A) |
| In-match chrome | `UkrCB_*` (40+ blocks) | **Live** via schemes + `.wnd` |
| Cameos / science | `UkrSU*`, `ukr_sci_*`, … | In-match build UI, not pre-match shell |

---

## 5. Ranked open items (shell owner lens)

| Rank | Item | RAG | Owner if staffed | Falsifier |
|---|---|---|---|---|
| **1** | **`MutiPlayer_ScoreScreen` override** (MappedImage + texture) | RED | UI shell + art-director (asset) | One post-match capture showing Ukrainian 800×600 page |
| **2** | **Load-screen identity** — ZH persona path vs 4.19 MB `UkrFactionLogoPage` | RED | UI shell (frame spec) + architect (persona policy) + integrator | Load-screen capture: portrait non-null **or** documented acceptance of null + retail body |
| **3** | **Army picker has no imagery** — assets exist, UI does not show them | RED | UI shell (surface map) + architect (code/data options) | Lobby capture with emblem/portrait visible without opening popup |
| **4** | **`GameinfoUkr` colour / tryzub** (24×22) | AMBER | art-director | AD7 badge on score row + lobby list (pixel read) |
| **5** | **Main menu / `ShellMenuScheme` retail** | AMBER (low pain) | UI shell + art-director | Optional; mod banner / menu still
| **6** | **12 medallions — orphan art** unless challenge slots taken | AMBER | UI shell + architect (slot decision) | Ukraine on `ChallengeMenu` **or** explicit cull |
| **7** | **Victory/defeat sting for MP** (not challenge) | RED | UI shell + art-director | No documented MappedImage path today (Round 6/7) |
| **8** | **`ukr_ui_flagwm.tga` / watermark cousins** | LOW | art-director | 0 INI/WND refs (Round 6) |

---

## 6. Role recommendation — `UI_SHELL_DESIGNER`

**Verdict: APPROVE as standing role (K) this cycle.**

| Criterion | Assessment |
|---|---|
| ORG.md slot | `UI_SHELL_DESIGNER K(new) → ART_DIRECTOR, lane L8, artefacts: logos/cameos/loading` (`mod/work/ORG.md:404`) |
| Round 7 staffing | Listed in Round 8 dispatch as **proposed / unstaffed** (`ORCHESTRATOR-ROUND8-DISPATCH.md:29`) |
| Gap | Round 7: *"No role owns **is the thing we made actually on the screen where it is needed**"* (army picker, score page name split, ZH load path) |
| Overlap | **Not duplicate of art-director** (pixels) or integrator (merge). Shell designer owns **frame × engine consumer matrix**, `.wnd` / MappedImage **name** alignment, and falsifiable capture specs per surface |
| Scope guard | **No `Generals.exe` in cloud** — role produces specs, grep/capture checklists, and accepts integrator/qa evidence |

**First-cycle deliverables if approved:**

1. Shell consumer map (maintain §1 table; update when engine research changes).  
2. Own ranked items **1–3** above with one capture spec each.  
3. `MutiPlayer_ScoreScreen` brief (coords + filename contract).  
4. Decision memo: **persona slots vs accept null portrait** (architect co-sign).

---

## 7. Evidence index (this pass)

| Source | Use |
|---|---|
| `mod/uk/Data/INI/PlayerTemplate/UkrainePlayerTemplate.ini` | All shell fields ×4 templates |
| `mod/uk/Data/INI/MappedImages/HandCreated/UkraineMappedImages.INI` | 208 MappedImages; chrome + page |
| `mod/uk/Data/INI/ControlBarScheme/UkraineControlBarScheme.ini` | In-match chrome |
| `mod/uk/Window/GenPowersShortcutBarUkr.wnd` | Only shipped WND |
| `research/engine-mod-loading.md` | Challenge menu, combo box, WND override rules |
| `research/ai-faction-selection.md` | Persona cap, load-screen DEBUG_CRASH, side dedup |
| `mod/work/review-ring/GAP-OFFICER-ROUND7.md` | Frame table, score/load code paths, picker imagery |
| `mod/work/review-ring/GAP-OFFICER-2026-11-29-ROUND6.md` | `MutiPlayer_ScoreScreen` / `LoadScreenImage` ZH branch |

**Not re-verified this audit:** live `Generals.exe` captures, deployed `UkraineMod.big` entry list, post-AD7 badge pixels.

---

*End of report — read-only; no product files modified.*