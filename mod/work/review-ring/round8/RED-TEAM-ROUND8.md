# RED TEAM — ROUND 8

**2026-11-30. Branch `cursor/org-audit-round8-eb88`. Read-only — no `Generals.exe`, no product writes (temp under `/tmp` only).**

---

## Headline

**Six of twelve Round 7 “GREEN / shipped / fixed” claims do not survive static falsification on this tree; the Soviet-star-on-shipped-chrome claim is stale (tryzub is on disk); three gates still PASS deliberately broken input.**

**Broken claims: 6** (verdict `broken` below). **Stands: 4.** **Unverifiable here: 2** (need `UkraineMod.big` / Windows retail paths).

---

## Gate that passes broken input (required finding)

| Gate | Injected fault | Command | Output (excerpt) | What would change my mind |
|---|---|---|---|---|
| `CheckVehicleArmor.ps1` | Object with `Armor = NoSuchArmorAT_ALL` | see §Claim 6 | `RESULT: PASS` … `0 FAIL` | Gate resolves `Armor =` against `UkraineArmor.ini` + retail store; self-test case with bogus name that must FAIL |
| `Check-DuplicateCameos.ps1` | `-MinColours 256` (excludes all shipped cells) | see §Claim 1 | `in-scope cells checked: 0` … `RESULT: PASS` | Exit non-zero when `excluded.Count -gt 0` or `rows.Count -eq 0` |
| `CheckMappedImageDecl.ps1` | Duplicate `MappedImage UkrFactionEmblem` block (temp INI) | see §Claim 8 | `RESULT: PASS` … `0 declaration/out-of-bounds defects` while `CheckDuplicates.ps1` → `FAIL` | Parser counts duplicate block names and fails |

---

## Claims attacked (≥8)

### Claim 1 — **Cameos: GREEN** (`GAP-OFFICER-ROUND7.md` §10; `Check-DuplicateCameos` PASS)

| Field | Value |
|---|---|
| **VERDICT** | **broken** (as a *safety* gate; pixel-uniqueness at default `MinColours=12` **stands**) |
| **Command** | `pwsh -NoProfile -File tools/Check-DuplicateCameos.ps1 -SkipFreshPack -MinColours 256` |
| **Output** | `in-scope cells checked: 0` / `distinct images: 0` / `excluded … 204` / `RESULT: PASS` (exit 0) |
| **Change mind** | `-MinColours 12` run shows a real duplicate group *not* on `$allowedPairs` (currently `204` cells, `203` distinct, exit 0 — data looks clean) |

At default: `in-scope cells checked: 204` / `distinct images: 203` / `RESULT: PASS` (re-run 2026-11-30). The Round 7 finding stands: **coverage can drop to zero and the gate still exits 0.**

---

### Claim 2 — **Text / language: GREEN** (`CheckTextCoverage` CLEAN; 0 Russian-only)

| Field | Value |
|---|---|
| **VERDICT** | **stands** |
| **Command** | `pwsh -NoProfile -Command '$CsfPath=(Resolve-Path mod/uk/Data/English/generals.csf).Path; $IniDir=(Resolve-Path mod/uk/Data/INI).Path; & tools/CheckTextCoverage.ps1 -CsfPath $CsfPath -IniDir $IniDir'` |
| **Output** | `PASS: every label the overlay references exists` … `PASS: no player-reachable string carries foreign-faction identity` … `RESULT: CLEAN - text coverage passes` |
| **Change mind** | A reachable `DisplayName`/`TextLabel` resolving to GLA/USA copy in CSF, or a referenced label missing from `generals.csf` (6801 labels parsed) |

---

### Claim 3 — **Models / textures: GREEN** (`CheckSubObjects` + `ValidateFaction`)

| Field | Value |
|---|---|
| **VERDICT** | **broken** (partial): shipped W3D hygiene **stands**; full faction validator **fails** in this workspace |
| **Command A** | `pwsh -NoProfile -File tools/CheckSubObjects.ps1 -Ini "$(pwd)/mod/uk/Data/INI/Object" -ShipDir "$(pwd)/mod/uk/Art/W3D"` |
| **Output A** | `models scanned: 462` / `bad sub-object names: 0` / `unresolved hide/show: 0` / `RESULT: PASS` |
| **Command B** | `pwsh -NoProfile -File tools/ValidateFaction.ps1 -Ini "$(pwd)/mod/uk/Data/INI/Object" -ShipDir "$(pwd)/mod/uk/Art/W3D" -Work "$(pwd)/mod/work"` |
| **Output B** | `missing hlod/refs: 5` / `bad animations: 785` / `RESULT: FAIL (790 problems)` |
| **Change mind** | `mod/work/index-w3d-gen.txt` + retail `.big` present and `ValidateFaction` → `RESULT: PASS` on same commit |

`463` `.w3d` files under `mod/uk/Art/W3D/` (filesystem count). Without retail indexes, **“all refs resolve” is not provable here** even though crash-class sub-object rules pass.

---

### Claim 4 — **Music shipped / Ukrainian music GREEN-on-ship** (`UKR_Theme.mp3`, `UKR_Score.mp3` in pack)

| Field | Value |
|---|---|
| **VERDICT** | **unverifiable** (pack); **stands** on overlay tree only |
| **Command** | `ls -la mod/uk/Data/Audio/Tracks/UKR_*.mp3`; `grep -n MusicTrack mod/uk/Data/INI/Music/UkrMusic.ini` |
| **Output** | `UKR_Theme.mp3` 3,029,412 B; `UKR_Score.mp3` 497,206 B; `UkrMusic.ini` declares both; `UkrainePlayerTemplate.ini` ×4 `LoadScreenMusic = UkrTheme` |
| **Change mind** | `CheckBigPayloads.ps1` byte-match on `Data\Audio\Tracks\UKR_Theme.mp3` inside `mod/dist/UkraineMod.big` (file **missing** on this VM) |

Provenance comment in `UkrMusic.ini:25-26`: **synthesised** render — “shipped” ≠ “recorded Ukrainian music.” Round 7 byte sizes differ (theme was 3,078,940 B in pack census); tree changed.

---

### Claim 5 — **Soviet five-pointed star still on shipped chrome** (Round 7 headline / `GAP-OFFICER-ROUND7.md` §1)

| Field | Value |
|---|---|
| **VERDICT** | **broken** on **live** `mod/uk` textures (claim is **stale** for Round 8) |
| **Command** | Patched `CheckForbiddenSymbols.ps1` (`$ROOT` → repo root): paths = live logo + `mod/work/starfix/*.orig.tga` |
| **Output** | Live `ukr_cb_logo.tga`, `ukr_faction_emblem.tga` → clean; **`FAIL ukr_cb_logo.orig.tga` corr 1.0**; **`FAIL ukr_ui_factionpage.orig.tga` corr 0.95**; `RESULT: FAIL - 2 of 4` |
| **Change mind** | Live files FAIL the guard at ≥0.75, or pixel audit shows five-point device (not tryzub) in `RightHUDImage` crop |

Supporting static cue: gold cluster bbox on live logo `97×78` px, radial hits in 12 directions consistent with compact emblem (not re-litigated as “star” without the guard). `ART-STAR-REMOVAL.md` documents the swap; **Round 7 “star still shipped” is falsified on 2026-11-30 mtime files.**

---

### Claim 6 — **Vehicle armour: GREEN** (`CheckVehicleArmor` PASS, 0 armourless)

| Field | Value |
|---|---|
| **VERDICT** | **broken** as a gate (data on real 70 blocks likely fine) |
| **Command** | Temp INI only: `/tmp/r8-armor2/inject.ini` with `Armor = NoSuchArmorAT_ALL`; `pwsh -NoProfile -File tools/CheckVehicleArmor.ps1 -Overlay /tmp/r8-armor2` |
| **Output** | `blocks parsed: 1` / `armourless vehicles/structures: 0 FAIL` / **`RESULT: PASS`** |
| **Change mind** | Gate greps armour **names** against `mod/uk/Data/INI/Armor/` + retail; bogus name → FAIL (Round 7 `RED-TEAM-ROUND7.md` §2a still accurate: keyword-only) |

Live overlay run: `blocks parsed: 70` / `0 FAIL` / `RESULT: PASS` (2026-11-30).

---

### Claim 7 — **“DeployMod wired set: 24 gates, all PASS”** (`STATUS.md`-class claim; `GAP-OFFICER-ROUND7.md` §5)

| Field | Value |
|---|---|
| **VERDICT** | **broken** (stale inventory + bypass) |
| **Command** | `grep -c Check mod/work/review-ring/round8/QA-LEAD-ROUND8.md` (measured 28 deploy invocations); `rg CheckForbiddenSymbols tools/DeployMod.ps1` → no match |
| **Output** | `Release.ps1` header still says “24 wired gates”; **`CheckForbiddenSymbols` not in `DeployMod`**; **`CheckBigPayloads` not in `DeployMod`**; **`Check-DuplicateCameos` not in `DeployMod`** (`QA-LEAD-ROUND8.md` §1.3) |
| **Change mind** | Deploy block lists 24 gates **and** a green deploy log on this branch with `.big` present |

---

### Claim 8 — **MappedImage declaration gate “PASS = safe”** (`CheckMappedImageDecl` in wired set)

| Field | Value |
|---|---|
| **VERDICT** | **broken** (duplicate blocks invisible) |
| **Command** | Copy `UkraineMappedImages.INI`, append duplicate `MappedImage UkrFactionEmblem` block; `CheckMappedImageDecl.ps1 -Tree /tmp/r8-mi2`; `CheckDuplicates.ps1 -IniDir …/HandCreated` |
| **Output** | `CheckMappedImageDecl` → `FAIL` only on **missing textures** (207), **no duplicate mention**; `CheckDuplicates` → `DUPLICATES: MappedImage UkrFactionEmblem … :431 AND :1799` / **`RESULT: FAIL`** |
| **Change mind** | `CheckMappedImageDecl` fails when two blocks share the same `MappedImage` name |

Round 7 duplicate was removed from live tree (`rg '^MappedImage UkrFactionEmblem' mod/uk/.../UkraineMappedImages.INI` → **1** hit). Blindness is in the **tool**, not current data.

---

### Claim 9 — **Archive / pack integrity GREEN** (`CheckBigPayloads` 0 mismatched)

| Field | Value |
|---|---|
| **VERDICT** | **unverifiable** |
| **Command** | `pwsh -NoProfile -File tools/CheckBigPayloads.ps1` (default path) |
| **Output** | `Could not find file '.../mod/dist/UkraineMod.big'` (`mod/dist/` absent) |
| **Change mind** | Built `.big` on disk; tool reports `MISMATCHED PAYLOADS: 0` or documents intentional delta |

Round 7 live FAIL on 34-byte CSF drift is neither confirmed nor cleared here.

---

### Claim 10 — **Skirmish AI “production GREEN / works”** (STATUS-adjacent; Round 7 AMBER table)

| Field | Value |
|---|---|
| **VERDICT** | **broken** (if read as “opponent”) — **stands** only for “builds units” |
| **Command** | Read-only: `RED-TEAM-ROUND7.md` correction + `GAMEPLAY-ROUND8.md` §3; `pwsh -NoProfile -File tools/CheckAICommandSets.ps1` (if runnable) |
| **Output** | `GAMEPLAY-ROUND8.md`: Ukraine script library still empty vs GLA ~320; **2** `CheckAICommandSets` FAIL (Zelenskyy T-64); no new transcript disproving `Script not defined` |
| **Change mind** | `DumpScb.ps1` shows Ukraine `ScriptList` >>1 script **and** match transcript with attack orders |

Not re-launched; structural emptiness not falsified.

---

### Claim 11 — **Heraldry / faction mark acceptable** (Round 8 GAP “GREEN (tree)” after star fix)

| Field | Value |
|---|---|
| **VERDICT** | **stands** on **forbidden-symbol guard** for live chrome textures |
| **Command** | Patched `CheckForbiddenSymbols.ps1 -Path mod/uk/Art/Textures/ukr_cb_logo.tga,…/ukr_ui_factionpage.tga` |
| **Output** | `RESULT: PASS - 3 texture(s) clean` (full tree scan: `700 texture(s) clean`) |
| **Change mind** | FAIL on live logo/page, or human in-match screenshot shows wrong national device |

**Caveat:** guard is **not wired to `DeployMod`** and **hard-codes `C:\Users\libby\Default Project`** — default invocation **fails on Linux** (`QA-LEAD-ROUND8.md`). Star could return without anyone running the patched path.

---

### Claim 12 — **In-match chrome GREEN** (coverage; `UkrCB_*` resolves)

| Field | Value |
|---|---|
| **VERDICT** | **stands** (static wiring); **friend impression** still gated by score/load/shell RED from Round 7 |
| **Command** | `rg RightHUDImage mod/uk/Data/INI/ControlBarScheme/UkraineControlBarScheme.ini`; texture sizes `ukr_cb_logo.tga` 131090 B |
| **Output** | `RightHUDImage UkrCB_Logo` ×4; scheme file present |
| **Change mind** | Broken `MappedImage` rect/OOB on `UkrCB_Logo` (not run on full texture set here) |

Round 7 “GREEN on coverage, RED on logo” collapses to **coverage GREEN / device clean** after star removal.

---

## Summary table

| # | Round 7 / catalogue claim | Verdict |
|---|---|---|
| 1 | Cameos GREEN | **broken** (gate vacuity) |
| 2 | Text GREEN | **stands** |
| 3 | Models GREEN | **broken** (ValidateFaction FAIL here) |
| 4 | Music shipped GREEN | **unverifiable** (no `.big`) |
| 5 | Soviet star still shipped | **broken** (stale) |
| 6 | Vehicle armour GREEN | **broken** (gate blind) |
| 7 | 24 deploy gates all PASS | **broken** |
| 8 | MappedImageDecl PASS = safe | **broken** (duplicates) |
| 9 | Archive / CheckBigPayloads GREEN | **unverifiable** |
| 10 | AI “works” | **broken** (command layer) |
| 11 | Heraldry acceptable (R8) | **stands** |
| 12 | In-match chrome GREEN | **stands** (static) |

**Broken count: 6** (claims 1, 3, 5, 6, 7, 8 — plus 10 if “AI works” counted as GREEN; claim 5 is falsification of an outstanding Round 7 **alarm**, not proof the mod is worse).

---

## What I rule out (this session)

- **Sub-object / hide-show crash class** on shipped W3D: `CheckSubObjects` PASS (462 models).
- **Reachable CSF foreign-faction strings** on overlay: `CheckTextCoverage` CLEAN.
- **Live command-bar / faction-page textures carrying the reference star device:** guard PASS on shipped files, FAIL on `.orig` backups.
- **All 70 faction vehicles lacking `ArmorSet` keyword:** `CheckVehicleArmor` PASS on real tree.

## What I cannot determine here

- Byte identity of overlay vs packed archive (`UkraineMod.big` missing; `CheckBigPayloads` unrunnable).
- Whether `ValidateFaction` FAIL is **only** missing retail indexes vs real shipped defects.
- In-match audio “Ukrainian ear” (synthesis vs performance).
- Whether AI ever received attack orders (no new transcript).

---

## Honest one-liner for release notes

**Static gates green-lit several classes of silent failure (bogus armour names, zero cameo coverage, duplicate MappedImages, deploy bypass of the star guard). The star on shipped chrome is gone on this tree; the frame (score screen, load portrait, picker imagery) is still mostly retail per Round 7/8 gap reports — not re-proven here.**