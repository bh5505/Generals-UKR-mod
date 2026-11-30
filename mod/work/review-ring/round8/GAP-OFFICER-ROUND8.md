# GAP OFFICER — ROUND 8 — 2026-11-30

**Read-only. No `Generals.exe`. No product writes. Numbers measured on branch `cursor/org-audit-round8-eb88` unless noted.**

# THE HEADLINE

**Round 7’s top severity claim (Soviet star on every in-match frame) is falsified on the live tree, but the friend-facing shell is still mostly retail — and this VM cannot ship or gate-check a `.big` because `mod/dist/UkraineMod.big` is absent and half the tool suite hard-requires `C:\Users\libby\…`.**

---

## §1. ORG.md §4.1 domains (re-measured)

| Domain | R8 | One line of truth | Artefact |
|---|---|---|---|
| 3D models + textures | **GREEN** | 463 `.w3d` under `mod/uk/Art/W3D`; `CheckSubObjects.ps1` → 0 bad subs, 0 unresolved hide/show (Linux paths) | `mod/uk/Art/W3D/*.w3d`; `tools/CheckSubObjects.ps1` |
| Art verification | **RED** | Cannot determine in-match renders on this VM; QA-ROUND8 cites **2/50** objects with human-looked screenshots | `mod/work/review-ring/round8/QA-LEAD-ROUND8.md` §DoD |
| General portrait *art* | **GREEN** | 53/53 in-faction `SelectPortrait = Ukr*` on objects; portrait MappedImages in pack | `grep SelectPortrait mod/uk/Data/INI/Object/Ukr-*.ini` |
| General portrait *wiring* | **AMBER** | Templates set `GeneralImage` / medallions; **0** `FactionUkraine` in `ChallengeMode.ini` → load-screen persona path empty in ZH | `mod/uk/Data/INI/PlayerTemplate/UkrainePlayerTemplate.ini`; `ChallengeMode.ini` |
| Game text (CSF) | **GREEN** | `CheckTextCoverage.ps1` → CLEAN: 357 labels, 0 foreign-faction reachable strings, 0 placeholders | `mod/uk/Data/English/generals.csf`; `tools/CheckTextCoverage.ps1` |
| Generals powers tree | **AMBER** | 22 `Science` blocks in `UkraineScience.ini`; dual `SCIENCE_GLA` + `SCIENCE_Ukr` on all 4 templates by design; HIMARS still `Enum = SPECIAL_SCUD_STORM` | `mod/uk/Data/INI/Science/UkraineScience.ini`; `UkraineSpecialPower.ini` |
| Combat correctness | **BLACK** | 2 units `CAN_ATTACK` with **no** `WeaponSet`: `Ukr_Sokol`, `Ukr_GAVehicleTechnical`; HIMARS weapon chain fixed, shell/audio still GLA-named | `Ukr-050_Ukr_Sokol.ini:114`; `Ukr-057_Ukr_GAVehicleTechnical.ini:88` |
| Upgrades | **AMBER** | 15 `Upgrade` defs in overlay; `CheckCombatWiring.ps1` PASS; orphan `Upgrade_UkrSalvage` per GAMEPLAY-ROUND8 | `mod/uk/Data/INI/Upgrade/`; `round8/GAMEPLAY-ROUND8.md` |
| Command bars (sets) | **RED** | 15 object lines still bind base `GLA`/`America`/`China` `CommandSet` values (not Ukraine sets) | `grep CommandSet mod/uk/Data/INI/Object/Ukr-*.ini` |
| Cameos / button art / logo / loading | **AMBER** | 208 MappedImages; `Check-DuplicateCameos` PASS (204 cells / 203 distinct); **0** `MutiPlayer_ScoreScreen`; load page wired but ZH-dead | `UkraineMappedImages.INI`; `tools/Check-DuplicateCameos.ps1` |
| Audio | **AMBER** | 199 files under `mod/uk/Data/Audio`; **97,125,366 B** staged in `mod/work/audio`; EVA/voice completeness not re-run here | `du mod/work/audio`; `mod/uk/Data/Audio/` |
| UI / shell | **RED** | **1** shipped `.wnd`; 0 `MainMenu`/`ShellMenuScheme` overrides; army picker text-only per UI-SHELL-ROUND8 | `mod/uk/Window/GenPowersShortcutBarUkr.wnd`; `round8/UI-SHELL-ROUND8.md` |
| Radar / minimap | **GREEN** (static) | `RadarUpdate` + `RadarUpgrade` on all four command centres | `Ukr-005_Ukr_GLACommandCenter.ini:722+` (and Zel/Hrom/Melnik CC) |
| Balance / tech tree | **AMBER** | Cannot run `CheckBalance.ps1` on Linux (hardcoded `C:` retail `SoundEffects.ini`); static DEAD-001 PASS cited in GAMEPLAY-ROUND8 only | `round8/GAMEPLAY-ROUND8.md` §2 |
| Buildability | **AMBER** | README still advertises Patriot/Abrams; construct buttons present in `UkraineCommandSet.ini` — reachability gate not re-run (path bug) | `mod/README.md:67,141`; `UkraineCommandSet.ini` |
| Skirmish AI | **RED** | Build lists exist; Ukraine script library still effectively empty vs GLA (~320 scripts) per Round 7 + GAMEPLAY-ROUND8; `CheckAICommandSets` **2 FAIL** (Zelenskyy T-64) | `round8/GAMEPLAY-ROUND8.md` §3 |
| Playtesting | **BLACK** | No game binary, no `.gamelock`, no new match capture this cycle | `mod/work/.gamelock` absent; `ORCHESTRATOR-ROUND8-DISPATCH.md` |
| Onboarding | **RED** | Rank-badge MappedImage block comment-only in `UkraineMappedImages.INI`; academy tips not re-audited | `UkraineMappedImages.INI` rank-start comment |
| Distribution | **AMBER** | `mod/dist-src/` installer trio + `VERSION.txt` present; **`mod/dist/UkraineMod.big` missing** on this tree | `ls mod/dist/`; `mod/dist-src/VERSION.txt` |
| Version control | **RED** | **0** `git tag` in repo; `VERSION.txt` claims `v2.31-liutyi-fires` / 1,481 entries / 228,933,648 B pack not on disk here | `git tag -l`; `mod/dist-src/VERSION.txt` |
| Docs accuracy | **RED** | `mod/README.md:5` points at **`mod/work/STATUS.md`** — file **does not exist**; README big hash prose stale vs absent archive | `mod/README.md`; `test ! -f mod/work/STATUS.md` |
| Overlay safety | **AMBER** | Text/INI structurally clean (`CheckTextCoverage`, `CheckIniFields` PASS); deploy parity **cannot determine** without `.big` | `tools/CheckTextCoverage.ps1`; `tools/CheckIniFields.ps1` |

---

## §2. Round 7 §10 domains (re-measured)

| Domain | R8 | One line of truth | Artefact |
|---|---|---|---|
| Heraldry / national symbol | **GREEN** (tree) | `ukr_cb_logo.tga` + `ukr_ui_factionpage.tga` mtime **2026-11-30 02:43 UTC**; sha256 `53cb42bd…` / `d4f1f072…` — **not** Round 7 star hashes; `CheckForbiddenSymbols.ps1` **cannot run** on Linux (`C:` root) | `mod/uk/Art/Textures/ukr_cb_logo.tga`; `mod/work/review-ring/ART-STAR-REMOVAL.md` |
| End-of-match presentation | **RED** | `rg MutiPlayer_ScoreScreen mod/uk` → **0**; no `*scorescreen*` texture in overlay | `round8/UI-SHELL-ROUND8.md` §2.1 |
| Match-load presentation | **RED** | `LoadScreenImage = UkrFactionLogoPage` wired ×4; ZH uses `GeneralPersona` only; **0** Ukraine personas | `UkrainePlayerTemplate.ini:29,62,95,128`; `ChallengeMode.ini` |
| Faction-select / picker | **RED** | Ukrainian combo **text** only; no code path draws `GeneralImage`/medals in LAN picker | `round8/UI-SHELL-ROUND8.md` §1 |
| Shell / main menu | **RED** | 0 `MainMenuRuler` / `ShellMenuScheme` overrides in `mod/uk` | `round8/UI-SHELL-ROUND8.md` §1 |
| In-match chrome | **GREEN** | `UkraineControlBarScheme.ini` 5,578 B; `RightHUDImage UkrCB_Logo` ×4; `GenPowersShortcutBarUkr.wnd` shipped | `mod/uk/Data/INI/ControlBarScheme/UkraineControlBarScheme.ini` |
| Models / textures | **GREEN** | Same as §1 models row | `CheckSubObjects.ps1` |
| Text / language | **GREEN** | Same as §1 CSF row | `CheckTextCoverage.ps1` |
| Cameos | **GREEN** | `Check-DuplicateCameos` PASS | `tools/Check-DuplicateCameos.ps1` |
| Vehicle armour | **GREEN** | `CheckVehicleArmor.ps1` → 0 armourless (Linux paths) | `tools/CheckVehicleArmor.ps1` |
| Music / audio | **AMBER** | Tracks in tree; ear QA not run here | `mod/uk/Data/Audio/Tracks/` |
| Signature superweapon | **AMBER** | HIMARS salvo mechanism fixed; GLA reticle tex + `ScudStormInitiated` sound remain | `round8/GAMEPLAY-ROUND8.md` §1 |
| Skirmish AI | **RED** | Same as §1 AI row | `round8/GAMEPLAY-ROUND8.md` §3 |
| Gate honesty | **AMBER** | 62 `Check*.ps1`; 49 in suite; **29** with `-SelfTest` param; `CheckCameos`/`CheckSciences` still absent per QA-ROUND8 | `round8/QA-LEAD-ROUND8.md` |
| Release integrity | **RED** | No packed `.big` in workspace; `ValidateFaction.ps1` → **FAIL 790** on this VM (missing retail W3D/anim resolution paths) | `tools/ValidateFaction.ps1` output 2026-11-30 |

---

## §3. Unowned surfaces (shell / picker / score / load / medallions / …)

| # | Surface | Accountable role (proposed) | Evidence |
|---|---|---|---|
| 1 | **`MutiPlayer_ScoreScreen`** (skirmish/LAN end page) | **ui-shell designer** (new) / **art-director** | 0 matches under `mod/uk`; `UI-SHELL-ROUND8.md` §2.1 |
| 2 | **Army picker imagery** (30 s decision, text-only) | **architect** (UI composition) + **ui-shell** | `UI-SHELL-ROUND8.md` §1; 1 total `.wnd` in overlay |
| 3 | **Load-screen portrait** (`GeneralPersona` + `NUM_GENERALS=12` trap) | **architect** rules, **integrator** writes | `ChallengeMode.ini` 0× `FactionUkraine`; Round 7 §2 traps |
| 4 | **Main menu / shell furniture** | **ui-shell** | 0 `MainMenuRuler` overrides |
| 5 | **12 medallion textures** (Challenge-only call sites) | **art-director** or delete | `UkrainePlayerTemplate.ini` 12× `Medallion*`; Ukraine not in challenge roster |
| 6 | **Ukraine skirmish script library** (1 vs ~320 GLA scripts) | **gameplay** L11 | `GAMEPLAY-ROUND8.md` §3 |
| 7 | **`CheckCameos` / `CheckSciences` gates** (ORG §5.3 still unbuilt) | **qa-lead** | `QA-LEAD-ROUND8.md` §3 |
| 8 | **Standing `UI_SHELL_DESIGNER` role** | **product owner** approval | `ORG.md` §6 `UI_SHELL_DESIGNER (new)`; `UI-SHELL-ROUND8.md` headline |
| 9 | **MP victory/defeat art** | **ui-shell** / **art-director** | Engine path unreachable outside Challenge (`Round 7 §4`) |
| 10 | **Pack/deploy mutex on cloud audit VMs** | **release** + **integrator** | `mod/dist/UkraineMod.big` missing; gates assume Windows install |

---

## §4. Document contradiction (required)

**Primary — Round 7 severity vs live art (measured):**  
`GAP-OFFICER-ROUND7.md` §1 and headline assert a **gold five-pointed star** on `ukr_cb_logo.tga` and `ukr_ui_factionpage.tga` with Round 7 MD5s and pixel crops. Live tree **2026-11-30 02:43 UTC**:

| File | Bytes | sha256 (prefix) |
|---|---|---|
| `mod/uk/Art/Textures/ukr_cb_logo.tga` | 131,090 | `53cb42bda712…` |
| `mod/uk/Art/Textures/ukr_ui_factionpage.tga` | 4,194,322 | `d4f1f0723dac…` |

`mod/work/review-ring/ART-STAR-REMOVAL.md` documents star→tryzub replacement and guard design. **Round 7’s star headline is stale**, not authoritative for Round 8 — but **no content gate ran on this Linux VM** to prove tryzub (`CheckForbiddenSymbols.ps1` dies on `C:\Users\libby\Default Project`).

**Secondary — README vs tree:**  
`mod/README.md:5` cites user verification in **`mod\work\STATUS.md`**. `find /agent/repos/generals-ukr-mod -name STATUS.md` → **0 files**. The “boots/plays/renders Ukrainian” claim has **no matching status artefact** in-repo.

**Tertiary — STATUS-style score/load claims (Round 7 table) still hold:**  
`rg MutiPlayer_ScoreScreen mod/uk` → **0**; `ChallengeMode.ini` → **0** `FactionUkraine`. Round 7 was **wrong on the star**, **right on the frame**.

---

## §5. Top 10 open items by impression damage

| Rank | Item | Owner role |
|---|---|---|
| 1 | Retail **`MutiPlayer_ScoreScreen`** every skirmish/LAN end (~10 s) | **ui-shell** / **art-director** |
| 2 | Army picker shows **words only** at faction choice (~30 s) | **architect** + **ui-shell** |
| 3 | Load screen **null portrait** + retail body (ZH code path) | **integrator** + **architect** |
| 4 | **Main menu / shell** still retail (~5 s every session) | **ui-shell** |
| 5 | **Sokol + Technical** fightable in UI but weaponless (`CAN_ATTACK`, no `WeaponSet`) | **gameplay** propose → **integrator** |
| 6 | Skirmish AI **cannot script attacks** (empty Ukraine library) | **gameplay** |
| 7 | **No shippable `.big`** in `mod/dist/` on this branch/VM | **release** + **integrator** |
| 8 | **0 git tags** vs `VERSION.txt` tag prose | **release** |
| 9 | **77 KB medallion art** with no player-visible consumer | **art-director** |
| 10 | HIMARS **SCUD-shaped shell** + GLA initiate sound (power reads wrong before it fires) | **art-director** L6/L7 + **audio-lead** L9 |

---

## §6. Fleet floor (12 audits)

| Metric | Value | Artefact |
|---|---|---|
| Doctrine floor | **12** concurrent agents | `mod/work/DISPATCH-DOCTRINE.md` §2 |
| Registered spawn roster | **12** roles (incl. proposed `ui-shell`) | `round8/ORCHESTRATOR-ROUND8-DISPATCH.md` lines 16–29 |
| Round-8 report files on disk (before this write) | **7** | `ls mod/work/review-ring/round8/*.md` |
| **Will this cycle hit 12?** | **YES at dispatch** — orchestrator registered 12 agent IDs; reports still landing | Table above |

---

## §7. What this report does not claim

- Did **not** launch `Generals.exe` or capture new frames.
- Did **not** run `CheckForbiddenSymbols`, full `ValidateFaction`, `CheckDeployParity`, `CheckBalance`, or `CheckReachability` to a trustworthy verdict on Linux (hardcoded `C:` / missing retail / missing `.big`).
- Did **not** visually classify emblem pixels (numeric `imgstat` only: `ukr_cb_logo.tga` mean lum 26.6; `ukr_ui_gameinfo.tga` 137.3 / sat 0.991).
- Did **not** read screenshot directories into context (28 top-level `n-*.png` under `review-ring` counted only).

---

## §8. One sentence

**The Soviet-star crisis Round 7 escalated is gone from the texture tree, but every shell surface a friend still judges you on — score page, picker, load portrait, main menu — remains unowned and largely retail, and this environment cannot prove a ship-ready pack.**