# ART DIRECTOR — ROUND 8 — 2026-11-30

**Read-only audit. Branch `cursor/org-audit-round8-eb88`. No art, INI, or `Generals.exe`. Numbers measured this session on Linux paths unless noted.**

# THE HEADLINE

**Soviet five-point star on the faction mark: FIXED on the live tree.** Round 7’s star crisis on `ukr_cb_logo.tga` and `ukr_ui_factionpage.tga` is **stale** — both textures were replaced **2026-11-30 ~02:43 UTC** and now fail the star signature test (correlation **0.028** / **0.013** vs threshold **0.75**). The friend-facing hole that remains is **shell identity**: **`MutiPlayer_ScoreScreen` still has zero mod definition**, lobby badge is **shipped as candidate A** (50/50 flag, no tryzub at 24×22), and the cameo sheet still reads **GLA olive** (29.45 % sand on the sidebar per Round 7 — not re-measured here).

**Star status (Round 8): still present → FIXED.**

---

## §1. Soviet star vs tryzub — numerical verification

Baselines: `GAP-OFFICER-ROUND7.md` §1, `ART-DIRECTOR-ROUND7.md`, `mod/work/review-ring/ART-STAR-REMOVAL.md`. DESIGN-LAW tryzub rule cited in Round 7 (`DESIGN-LAW.md:35` — *"Soviet star, hammer-and-sickle → Tryzub"*; file not present under `mod/` on this branch).

### Method

- **No images loaded into agent context.** Pixel logic via `tools/DdsOps.ps1` (dot-sourced with repo root).
- **Star detector:** gold-component correlation against `mod/work/starfix/star-reference-32x32.csv` (same maths as `tools/CheckForbiddenSymbols.ps1`, run inline because the shipped script hard-codes `C:\Users\libby\…`).
- **Roundtrip proof:** byte diff vs `mod/work/starfix/ukr_cb_logo.orig.tga` and `ukr_ui_factionpage.orig.tga` (pre-fix star assets).
- **Supplement:** `tools/ART-StarAnalyse.ps1` on `ukr_cb_logo.tga` (device bbox); radial harmonic on device region (star → dominant **k=5**; tryzub → not k=5).

### Results

| Texture | Size | sha256 (prefix) | mtime (UTC) | Star ref corr (max) | vs orig star file | Verdict |
|---|---|---|---|---|---|---|
| `mod/uk/Art/Textures/ukr_cb_logo.tga` | 256×128 | `53cb42bd…` | 2026-11-30T02:43:33 | **0.028** | **2,089 / 32,768 px (6.38%)** differ | **FIXED — not a star mark** |
| `mod/uk/Art/Textures/ukr_ui_factionpage.tga` | 1024×1024 | `d4f1f072…` | 2026-11-30T02:43:34 | **0.013** | **52,045 / 1,048,576 px (4.96%)** differ | **FIXED — not a star mark** |
| `mod/uk/Art/Textures/ukr_faction_emblem.tga` | 48×48 | — | (unchanged) | **0.130** | — | **Reference tryzub** (corr &lt; 0.75) |

Round 7 reference (for contrast): GAP officer reported **gold five-point star** on the same two paths with visual crops; those hashes are **not** the live tree.

**`ukr_cb_logo.tga` device (post-fix):** inner gold component **28×42 px**, centroid ~(69.5, 57.1), **482 px**; radial spectrum dominant harmonic **k=2** (not **k=5**). Ring/wreath geometry unchanged outside the edited disc (matches `ART-STAR-REMOVAL.md` “wreath changed 0 / outside disc 0” intent; pixel diff confined to ~5–6% of sheet).

**MappedImage reach (unchanged wiring):**

| Symbol | INI refs (`UkraineMappedImages.INI`) |
|---|---|
| `ukr_cb_logo.tga` / `UkrCB_Logo` | 1 |
| `ukr_ui_factionpage.tga` / `UkrFactionLogoPage` | 1 |
| `ukr_faction_emblem.tga` | 1 |

**Secondary sweep:** `tools/FindStarDevices.ps1 -Root <repo> -File …/ukr_cb_small.tga` → **NO STAR DEVICES FOUND** in scanned cells (35). Rank pip stars on `ukr_rank_badges.tga` remain **legitimate insignia** per `CheckForbiddenSymbols.ps1` design (`ART-STAR-REMOVAL.md` §2).

---

## §2. `GameinfoUkr` 24×22 badge candidates

| Asset | State |
|---|---|
| **Shipped** `mod/uk/Art/Textures/ukr_ui_gameinfo.tga` | 2,130 B, 24×22, **alpha-zero 0**, palette **50.0 % blue / 50.0 % gold** (cell census). MD5 `1f91cf025e34da514ab961378bb43020`. |
| **Before Round 7** backup | `mod/work/review-ring/ad7/backup/ukr_ui_gameinfo.BEFORE-round7-20261129-081423.tga` — **0.0 % blue / 0.4 % gold** (olive blob). |
| **Candidate A** `mod/work/review-ring/ad7/out/badge-A.tga` | **Byte-identical to shipped** (same MD5). **Selected design.** |
| **Candidate B** | MD5 `40c4cf4c…` — blue **42 %**, gold **56.2 %**; bold tryzub variant (Round 7 rejected at 24 px as unreadable mush). |
| **Candidate C** | MD5 `d5c423b8…` — blue **80.7 %**, gold **17.2 %** (blue-heavy variant). |

**INI:** `MappedImage GameinfoUkr` → `ukr_ui_gameinfo.tga`, 24×22, `Status = NONE`, full rect (`UkraineMappedImages.INI:874–880`). **PlayerTemplate:** `EnabledImage` + `SideIconImage` = `GameinfoUkr` on all four templates (`UkrainePlayerTemplate.ini:33/35, 66/68, 99/101, 132/134`).

**Gap:** no in-game capture this audit (qa-lead / `Generals.exe` only).

---

## §3. `MutiPlayer_ScoreScreen` override

| Check | Result |
|---|---|
| `rg 'MutiPlayer_ScoreScreen' mod/uk` | **0 hits** |
| `MappedImage MutiPlayer` in overlay | **None** |
| `mod/uk/Art/Textures/*score*` | **None** |

**Exists in mod:** **No.** Skirmish/LAN still resolve retail name at engine hardcode (`ScoreScreen.cpp:2057` per Round 6/7). Drop-in fix shape unchanged: one page texture + one `MappedImage MutiPlayer_ScoreScreen` block (see `round8/UI-SHELL-ROUND8.md` §2.1).

---

## §4. Cameo distinctness

**Run this session:** `tools/Check-DuplicateCameos.ps1` (repo-relative root)

```
in-scope cells checked: 204   distinct images: 203
RESULT: PASS - every cell shows a different image (1 deliberate decoy duplicate(s) allowed)
```

**Census artifact (Round 7, still valid for language split):** `mod/work/review-ring/ad7/AD7-census.csv` — 203 cells; six rendering languages on the button surface (`ART-DIRECTOR-ROUND7.md` §1). **Not re-run:** sidebar palette share (0.18 % blue / 29.45 % sand) — remains the dominant “reskin” read.

**Uncovered class (Round 7):** one `ButtonImage` wired to two commands — not duplicate pixels, duplicate *meaning* (`ART-DIRECTOR-ROUND7.md` §1); no gate in tree.

---

## §5. L6/L7 identity orphans / collisions

**Filename collisions:** `find mod/uk/Art/W3D -name '*.w3d' | sort | uniq -d` → **empty** (no duplicate basenames in ship tree).

**Identity-relevant orphans (0 `MappedImage` / INI texture refs under `mod/uk`):**

| Texture | Size | Identity note |
|---|---|---|
| `ukr_ui_flagwm.tga` | 160×96, 46,098 B, 24 bpp | Placeholder 50/50 flag plate; **not sampled**. Live watermark is `ukr_ui_watermark.tga` (1 ref). Round 7: delete to stop false “missed fix” narrative. |
| `ukr_ccx_tryzub.tga` | 128×128, 65,554 B | Gilt tryzub relief for CCX door stack; **0 refs in entire `mod/uk` tree** (`rg ukr_ccx_ mod/uk` → empty). |
| **All 13** `ukr_ccx_*.tga` | — | CCX urban set on disk; **none referenced** in overlay INI (tools `CCXCompose.ps1` wiring not merged into ship lane). |

**Not orphans (wired):** `ukr_cb_logo`, `ukr_ui_factionpage`, `ukr_faction_emblem`, `ukr_ui_gameinfo`, `ukr_ui_watermark`.

**Challenge medallions (dead art, identity noise):** twelve `Ukr*General_*` / `UkrZelGeneral_*` textures referenced only from `UkrainePlayerTemplate.ini` medallion fields with **no** Ukraine `GeneralPersona` in ZH (`GAP-OFFICER-ROUND7.md` §3 item 5) — ship weight, zero reach.

---

## §6. Ranked open art / identity items (owner + effort)

| P | Item | Owner | Effort | Evidence / notes |
|---|---|---|---|---|
| **1** | **`MutiPlayer_ScoreScreen` page + MappedImage** | **ui-shell** (layout) + **art-director** (art) | **~90 min** | §3; RED in `GAP-OFFICER-ROUND8.md` |
| **2** | **Stencil palette → flag-blue family** (`StencilLib.ps1` + re-bake `ukr_ui_cameos` / portraits / sci60) | **art-director** (+ **you** — one-commit visual pivot) | **1–2 h** automated bake + review | Round 7 headline: **29.45 % sand** vs **0.31 % flag** on sidebar |
| **3** | **Five retail GLA `ButtonImage` leaks** (new 60×48 cells on `ukr_ui_upg60`) | **art-director** draw → **integrator** wire | **~2 h** art + **15 min** INI | `ART-DIRECTOR-ROUND7.md` §1 table |
| **4** | **Lobby badge in-game proof** | **qa-lead** | **15 min** capture | Shipped = candidate A; static gates PASS |
| **5** | **Delete `ukr_ui_flagwm.tga`** (+ pack hygiene) | **release** / **art-director** | **10 min** | §5; 0 refs |
| **6** | **CCX / `ukr_ccx_tryzub`:** wire to `UKR_UTDoor` stack or delete 13 orphans | **integrator** + **art-director** | **30 min–2 h** | 0 refs entire CCX set |
| **7** | **P1 cameo redraws** (exposure-ranked) | **art-director** / gen pass | **hours** | `mod/work/review-ring/ad7/AD7-rank.csv` top: `UkrSSSpySat`, `UkrSSGLAAmbush`, `UkrSUJermanKell1` |
| **8** | **`CheckForbiddenSymbols.ps1` Linux root** | **release** / tooling | **30 min** | Hard-coded `C:\Users\libby…`; inline corr run here |
| — | **Soviet star on cb_logo / factionpage** | — | **Done** | §1 — **FIXED** |

**Rank badge art (`ukr_rank_badges.tga`):** ten `Rank_*Ukraine` MappedImages **are defined** (`UkraineMappedImages.INI:1622–1690`); small stars on shields are **rank pips**, exempt from the faction-mark guard. Onboarding reach still **AMBER/RED** for other reasons (`GAP-OFFICER-ROUND8.md` §1 onboarding row).

---

## §7. Baseline reconciliation

| Round 7 claim | Round 8 measure |
|---|---|
| Star on every in-match HUD / load page | **Falsified on texture tree** — star signature absent; tryzub-class device in logo disc |
| `GameinfoUkr` olive blob | **Fixed** — shipped = candidate **A**, 50/50 flag |
| `MutiPlayer_ScoreScreen` missing | **Still true** |
| `Check-DuplicateCameos` hygiene | **PASS** (204/203) |
| `ukr_ui_flagwm` orphan | **Still true** (0 refs) |

---

## §8. Artifacts (re-runnable)

| Script / file | Purpose |
|---|---|
| Inline corr + diff (this audit) | Star vs tryzub on three TGAs |
| `tools/Check-DuplicateCameos.ps1` | Cameo PASS output above |
| `tools/FindStarDevices.ps1 -Root $PWD` | Per-cell star census |
| `mod/work/starfix/ukr_cb_logo.orig.tga` | Pre-fix star control |
| `mod/work/review-ring/ad7/out/badge-{A,B,C}.tga` | Lobby badge candidates |

**Deliverable path:** `mod/work/review-ring/round8/ART-DIRECTOR-ROUND8.md`