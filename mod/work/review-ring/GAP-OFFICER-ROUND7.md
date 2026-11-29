# GAP OFFICER — ROUND 7 — 2026-11-29 (morning, ~08:05)

**Read-only. No game launched (qa-lead held `mod\work\.gamelock` for the whole of this audit — pid 15536, then 25432, then 23788). No product file written.**

Every number below was measured this session. Where the tree changed underneath me I say so and give
the timestamp. Where I could not determine something, I say so instead of guessing.

---

# THE HEADLINE

## The biggest remaining hole is **AROUND** the faction, and it is not closable before the next build. It is closable *tonight*, and the reason it will not be is that four of the five frame surfaces a friend stares at have **no owner at all**.

Three of your five dispatched agents are inside the faction (gameplay, text-lead, audio-lead) and the
other two are art and design. **Zero of the five own the shell, the picker, the score screen, or the
load screen.** I measured all four this hour and all four are still retail, still you-and-nobody.

But I am going to disagree with my own round-6 headline in the sharpest possible way, because I found
something worse than "around it":

> **The faction's own heraldic identity — the emblem on the command bar, the artwork on the load and
> score screens — is a gold five-pointed star. Not a tryzub. A Soviet star.**

I verified it by cropping both textures at native resolution and looking at them. It is the single most
damaging thing in the build, it is on screen for every second of every match, and it is **not** the fault
of any of your five agents. Details in §1.

And the one thing you asked me to settle — the LAN load-screen null portrait — **is still null, and I
can now prove it from a live capture rather than a code reading.** §2.

---

# §1. THE STAR — the highest-severity finding, and it is inside the faction, not around it

I did not take this from a report. I cropped the two textures and looked.

| asset | what it is | how I verified |
|---|---|---|
| `mod\uk\Art\Textures\ukr_cb_logo.tga` (256×128, 32 bpp) | gold **five-pointed star**, blue-over-yellow field, inside a gold ring | native crop, centre 140×110, 3× nearest-neighbour — `%TEMP%\opencode\g7\cb.png` |
| `mod\uk\Art\Textures\ukr_ui_factionpage.tga` (**1024×1024, 4,194,322 B — the largest asset in the pack**) | the **same** star roundel, full resolution | 520×520 1:1 crop — `%TEMP%\opencode\g7\fp-wide.png` |

`DESIGN-LAW.md:35` names this exact substitution: *"Soviet star, hammer-and-sickle → Tryzub"*. `L3` says
*"Anything the player can't distinguish from Russian art is a failure, not a compromise."*

**Reach — 12 consumer lines, all in the shipped archive:**

```
Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini
  :28  ScoreScreenImage  = UkrFactionLogoPage      :29  LoadScreenImage = UkrFactionLogoPage
  :61  ScoreScreenImage  = UkrFactionLogoPage      :62  LoadScreenImage = UkrFactionLogoPage
  :94  ScoreScreenImage  = UkrFactionLogoPage      :95  LoadScreenImage = UkrFactionLogoPage
  :127 ScoreScreenImage  = UkrFactionLogoPage      :128 LoadScreenImage = UkrFactionLogoPage

Data\INI\ControlBarScheme\UkraineControlBarScheme.ini
  :8   RightHUDImage UkrCB_Logo                    :96   RightHUDImage UkrCB_Logo
  :185 RightHUDImage UkrCB_Logo                    :274  RightHUDImage UkrCB_Logo
```

`probe_big_entry.ps1` on `mod\dist\UkraineMod.big` confirms `UkrCB_Logo` ×4 and `RightHUDImage` ×4 in the
shipped `UkraineControlBarScheme.ini`. Both textures are in the 1,476-entry pack. **It is shipped.**

**Why it matters more than the score screen.** The command-bar logo is drawn every frame of every match —
`UkraineControlBarScheme.ini:10723` bytes, `RightHUDImage` at the right HUD corner. A friend playing USA
on the other side of a LAN sees it continuously. This is not a 10-second end-of-match problem; it is the
faction's face for 20 minutes.

**Two agents found this independently within ten minutes of each other while I was measuring it** —
`mod\work\ART-REVIEW-faction-emblem.md` §2 and §9, and `mod\work\SOVIET-STAR-AUDIT.md`. Neither is one of
your five dispatched agents. `SOVIET-STAR-AUDIT.md` §5 gives the right fix (replace the device inside the
roundel, keep ring and layout, one texture per asset, reversible). `ART-REVIEW` §3 confirms a **correct
tryzub at 48×48 already exists and reads clean at native size**: `ukr_faction_emblem.tga`, 9,234 B, md5
`69A1A495…`.

**The correction I owe round 6.** My round-6 report said *"no Soviet or Russian-imperial iconography —
0 filename hits"*. That was true and it was useless: I searched **filenames**, and the star is **pixels**.
Twelve cycles of gates did not catch it for the same reason — `CheckMappedImageTextureSize` checks
dimensions, `Check-PlaceholderArt` checks flatness, `Check-DuplicateCameos` checks identity. **No gate in
this project reads image content.** My round-6 method was the same class of error as the gates I criticised.

**Cost:** one texture at 256×128 (the command bar) is a 30–45 min job with the existing 48 px tryzub
source; the 1024×1024 page is a 60–90 min job because the ring and page layout must be preserved.
**Not closable comfortably before the next build if the build is imminent; comfortably closable tonight.**

---

# §2. THE LOAD-SCREEN NULL PORTRAIT — **not fixed**, and now proved from a capture, not from code

Round 6 I said I could not confirm this without a launch. I have it now, from qa-lead's round-7 run
(no launch of my own).

**The code path, re-verified against the ZH build:**

```
Core\...\GUI\LoadScreen.cpp:1273-1277
  #if RTS_GENERALS
      const Image *loadScreenImage = findImageByName( pt->getLoadScreen() );   // <- Generals only
  #else
      const GeneralPersona *localGeneral = TheChallengeGenerals->getGeneralByTemplateName( pt->getName() );
      const Image *portrait = nullptr;
      if (localGeneral) { portrait = localGeneral->getBioPortraitLarge(); }
      else { FactionAmerica / FactionGLA / FactionChina → else DEBUG_CRASH("Unexpected player template"); }
      m_portraitLocalGeneral->winSetEnabledImage( 0, portrait );               // <- portrait is NULL for Ukraine
  #endif
```

`RTS_GENERALS` is defined **only** in `Generals\Code\CMakeLists.txt:13,16`. Zero Hour sets
`RTS_ZEROHOUR=1` (`GeneralsMD\Code\CMakeLists.txt:13,16`). So ZH takes the `#else`: it resolves a
`GeneralPersona` by template name, and there is none. `LoadScreenImage = UkrFactionLogoPage` is **dead in
Zero Hour** — the field is read only under `#if RTS_GENERALS`.

**The measured proof.** `MultiplayerLoadScreen.wnd` draws `LocalGeneralPortrait` as an
`ENABLED+IMAGE` window at `SCREENRECT UPPERLEFT 60 118, BOTTOMRIGHT 279 321` (800×600 design space).

| capture | rect (60,118)-(279,321) | verdict |
|---|---|---|
| `mod\work\review-ring\n-match-load.png` (round 6, 800×600) | mean RGB **20/43/53**, **192 distinct colours**, 71.0 % near-black, 18.0 % blue | **a flat near-black blue-grey box** — the classic null-image `ENABLEDDRAWDATA` fallback colour |
| `mod\work\qa\captures\evidence\ib2-02-loading.png` | mean RGB 128/102/63, **3,134 distinct colours**, 30.6 % yellow | matched the *in-match* frame, not the load screen |
| `mod\work\qa\captures\round7\R7-C4-loading.png` (this hour) | mean RGB 127/102/65, **3,008 distinct colours**, 29.8 % yellow | also matched the in-match frame |

I checked `R7-C4-loading.png` directly at 440 px — it is **already the live match** (Terrain, a Command
Center, `$50000`, the control bar). qa-lead's own step file used a fixed 4 s wait; the match had started.
So the *round-6* frame `n-match-load.png` (192 colours in that rect against 3,000+ for a real image) is the
one that actually caught the load screen, and it shows a **flat box where the general portrait should be**.

**Honest limit, stated so nobody over-reads this:** 192 distinct colours is consistent with a null image and
with a heavily-compressed empty panel. It is **not** a pixel-level identification of "no image". What I can
state without hedging is: (a) the code path is unambiguous — ZH never reads `LoadScreenImage`; (b) there is
no `GeneralPersona` for `FactionUkraine` in `ChallengeMode.ini` (12 blocks, **0** contain `FactionUkraine`);
(c) `winSetEnabledImage(0, nullptr)` is a legal call that stores null (`GameWindow.cpp:1594`) and renders
the window's plain fill. **The prediction is falsifiable in one capture: get a real load-screen frame in the
4 s before the terrain appears and read that rect.**

**The trap in the obvious fix — do not add the personas without knowing this.**

The naive fix is "add four `GeneralPersona` blocks for Ukraine". Three problems:

1. **`NUM_GENERALS` is a compile-time 12** (`ChallengeGenerals.h:39`, `#define NUM_GENERALS (12)`), and the
   mod's `ChallengeMode.ini` already uses all 12. Adding more is impossible; you must **replace** four.
2. **`PopulatePlayerTemplateComboBox` will hide a Ukraine template if its persona is `StartsEnabled = no`** —
   `GUIUtil.cpp:262-266` (`disallowLockedGenerals = TRUE`; `startsLocked → continue`). So the four personas
   you add for the load screen must be `StartsEnabled = yes` or you **delete the faction from the picker**.
   That is a one-line mistake that removes the whole mod from the lobby.
3. **Replacing a persona removes a general from the Generals Challenge.** `ChallengeMenu.cpp:145-166` iterates
   all 12 and enables by `isStartingEnabled()`. Whatever you overwrite is gone from that menu.

**And even then it fixes nothing visible**, because `UkrFactionLogoPage` — the image those personas would
display — is the star. Fix §1 first or the fix is "we replaced a blank box with a Soviet star".

**Cost:** ~25 min of careful INI + a re-capture. **Owner: `integrator` writes, `architect` rules.** It is on
nobody's list, and after tonight the person who tries it will hit trap 2 unless this report is read first.

---

# §3. THE SCORE SCREEN — **still retail**, and I can now name the exact image it wants

Round 6 I said it was retail. Re-verified, plus two facts I did not have:

```
ScoreScreen.cpp:2042  void grabMultiPlayerInfo()
ScoreScreen.cpp:2057      const Image *image = findImageByName("MutiPlayer_ScoreScreen");
ScoreScreen.cpp:689       initSkirmish()             → grabMultiPlayerInfo()
ScoreScreen.cpp:1035      initLANMultiPlayer()       → grabMultiPlayerInfo()
ScoreScreen.cpp:1064      initInternetMultiPlayer()  → grabMultiPlayerInfo()
ScoreScreen.cpp:2140      initSinglePlayer()         → grabSinglePlayerInfo() → pt->getScoreScreen()
```

So `ScoreScreenImage = UkrFactionLogoPage` **is read**, but only by `grabSinglePlayerInfo()`
(`:2140`) — i.e. **single-player campaign**. Skirmish and LAN hardcode `MutiPlayer_ScoreScreen`.

**New fact 1 — the exact asset it wants:**
```
INIZH\Data\INI\MappedImages\HandCreated\HandCreatedMappedImages.INI:96 and :167
  MappedImage MutiPlayer_ScoreScreen
    Texture = MutiPlayer_ScoreScreenuserinterface.tga   /   MutiPlayer_ScoreScreen.tga
    TextureWidth = 1024  TextureHeight = 1024
    Coords = Left:0 Top:0 Right:799 Bottom:599          <- exactly one 800x600 page
```
Retail ships `Art\Textures\mutiplayer_scorescreenuserinterface.tga` (3,145,772 B, from
`mod\work\index-texzh.txt`). The mod ships **zero** textures matching `score`.

**New fact 2 — the side icon on that screen is ours, and it is the olive blob.**
`ScoreScreen.cpp:2210` sets `sg.m_sideImage = player->getPlayerTemplate()->getSideIconImage()`, drawn at
`:2557-2561` per player row. `UkrainePlayerTemplate.ini:35, 68, 100, 134` all set
`SideIconImage = GameinfoUkr`. Measured this session:

```
mod\uk\Art\Textures\ukr_ui_gameinfo.tga
  24x22, 32bpp, 2,130 B, md5 5E7325434039D9DA13BB8C256D2BD39E
  mean RGB 62/60/39   blue 5.7%   yellow 0.4%   other 93.2%
```
That is a **dark olive-brown rectangle**. It is the faction chip on the score screen, in the lobby list
(`GameInfoWindow.cpp:187`, `GadgetListBoxAddEntryImage(..., 22, 25)`), and on the observer panel
(`ControlBarObserver.cpp:265`). **Unchanged since round 6** — same 2,130 bytes, timestamp
`2026-11-28 15:26:57`. **art-director's AD7 session is on it right now** (three candidate 2,130-byte
files at `mod\work\review-ring\ad7\out\badge-{A,B,C}.tga`, 07:53). That one is moving. Good.

**Measured on the only real end-of-match capture we have** (`A12c5-match1-scorescreen.png`, 1280×960):
62.1 % near-black at the frame, **0.04 %** strict flag-yellow. It is not a Ukrainian page.

**Cost:** one 800×600 canvas + one `MappedImage MutiPlayer_ScoreScreen` block. The mapping is a **drop-in
override of an existing retail name**, so no INI wiring is needed at all — just a texture and a block.
**~90 min including the page design. Owner: `art-director`, and it is not in their brief.**

---

# §4. THE FRAME, END TO END — every screen, measured, with the artefact that proves it

Ranked by **seconds a friend looks at it**, which is the only ranking that matters for your bar.

| # | screen | seconds | verdict | evidence |
|---|---|---|---|---|
| 1 | **In-match chrome** — control bar, sidebar, radar | **~1,200 s uninterrupted** | **Ukrainian, BUT the logo is a Soviet star** | `UkraineControlBarScheme.ini:8/96/185/274` → `UkrCB_Logo` → `ukr_cb_logo.tga`; crop at `%TEMP%\opencode\g7\cb.png` |
| 2 | **Skirmish/LAN lobby + army picker** | **~30 s at the decision** | **Ukrainian text, retail furniture, and NO IMAGERY** | `r7-07-dd-clean.png` — the picker is a **text-only dropdown**: `Ukraine`, `Ukraine - General Hrom`, `USA Super Weapon General`… no portraits, no medals, no emblem |
| 3 | **Score screen** (skirmish + LAN) | ~10 s | **RETAIL** | `ScoreScreen.cpp:2057`; 0 score textures in the pack; `A12c5-match1-scorescreen.png` = 62.1 % near-black, 0.04 % yellow |
| 4 | **Victory / defeat** | ~0 s | **DOES NOT EXIST** | `findImageByName("Victorious"/"Defeated"/"GameOver")` = 0 call sites; the only win/lose art is `displayChallengeWinLoss()`, unreachable outside the Generals Challenge |
| 5 | **Match-load** (LAN + skirmish) | ~4–25 s | **RETAIL 800×600** + **null portrait** | `LoadScreen.cpp:1273-1308`; `n-match-load.png` rect = 192 distinct colours, 71 % near-black |
| 6 | **Main menu / shell** | ~5 s, every session | **RETAIL** | `MainMenuRuler` → `MainMenuRuleruserinterface.tga`; **0** mod overrides for `MainMenuRuler` / `MainMenu` / `ShellMenuScheme` / `ModBanner`; mod ships **1** `.wnd` total |
| 7 | **Faction select (Skirmish→Army)** | same 30 s as #2 | **Ukrainian labels only** | see #2 |
| 8 | **Post-match return** | ~2 s | retail | falls through to the lobby; nothing Ukrainian |

**The single most important line in this table is #2.** Thirty seconds of decision, and the picker shows
**words**. `PopulatePlayerTemplateComboBox` (`GUIUtil.cpp:234-277`) adds text entries with a *colour*
swatch — `GadgetComboBoxAddEntry(combo, TheGameText->fetch(side), def->getColor())` — and **never an image**.
There is no code path in the LAN/skirmish army picker that draws `GeneralImage`, `MedallionRegular`, or
`SideIconImage`. I grepped `LanGameOptionsMenu.cpp` for `winSetEnabledImage|getGeneralImage|getSideIconImage|
getEnabledImage|Image"` → **0 hits**.

That means: **the 48 px portraits, the three-faces-of-Zelenskyy work, the real-photograph correlation of
0.879, and the twelve 48 px medallions — none of them are visible where the friend makes the decision.**
They are visible in `PopupPlayerInfo` (right-click a player) and in the Generals Challenge, which Ukraine
is not in. §6 has the count.

---

# §5. CONTRADICTING A DOCUMENT

`STATUS.md:23-25`:

> **The mod boots, plays and renders Ukrainian.** Everything the user can see in the first ten minutes is
> Ukrainian: portraits, cameos, control bar, powers window, shortcut bar, **score screen**, watermark,
> **lobby icon**, **load screen**, EVA, music.

Measured, this hour:

| element | STATUS | measured |
|---|---|---|
| score screen | Ukrainian | **retail.** `MutiPlayer_ScoreScreen` hardcoded at `ScoreScreen.cpp:2057`; 0 `*score*` textures in the 1,476-entry pack |
| lobby icon | Ukrainian | **partially.** `GameinfoUkr` is ours — but it is mean RGB **62/60/39**, 5.7 % blue / 0.4 % yellow. It is ours and it is not Ukraine-coloured |
| load screen | Ukrainian | **retail body** (`MDSkirmishLoadB`, 0 mod overrides) + **null portrait** (`LoadScreen.cpp:1298`) |
| portraits | Ukrainian | **true — and invisible in the lobby.** 48/48 `SelectPortrait = Ukr*` re-verified; but the LAN picker draws no image at all |
| cameos, control bar, powers window, shortcut bar, watermark, EVA, music | Ukrainian | **agree** — `Check-DuplicateCameos` PASS (199 cells, 1 deliberate decoy), `UkrCB_*` in pack, `GenPowersShortcutBarUkr.wnd` in pack, `WatermarkUkr` in pack, `UKR_Theme.mp3`/`UKR_Score.mp3` now **in the pack** (3,078,940 / 497,206 B, verified by entry enumeration) |

**7 of 11 right. The 4 that are wrong are the frame.** Same shape as round 6, one element narrower — and
the reason it keeps happening is that `STATUS.md` keeps asserting the frame is done, so the frame is never
staffed.

**Second contradiction, and this one is new.** `STATUS.md:69` says *"DeployMod wired set: 24 gates, all
PASS"*. This cycle's suite logs say otherwise:

```
rt6-gatesuite.log  FAIL CheckShipHygiene      FAIL Check-DuplicateCameos (14 groups)  FAIL CheckBigPayloads
int6-gates.log     FAIL CheckShipHygiene      FAIL Check-DuplicateCameos (13 groups)  FAIL CheckBigPayloads
```

Re-run by me just now:
- `CheckShipHygiene` → **PASS** (1,476 files, 0 failures) — fixed since.
- `Check-DuplicateCameos` → **PASS** (199 cells, 198 distinct) — **this one is genuinely fixed, your table is right.**
- `CheckBigPayloads` → **FAIL**: 1 mismatched payload, `Data\English\generals.csf` archive 980,413 vs tree 980,447 B.

That last one is a **34-byte** delta because text-lead is writing the CSF as I type this (tree file
timestamp 07:48:41). It is honest mid-wave drift, not corruption — but it means **the pack does not contain
the CSF the tree has**, and `CheckBigPayloads` is currently a real red, not a stale one.

**Third: I caught a duplicate `MappedImage UkrFactionEmblem` at 07:34 and it was gone by 07:39.** Two blocks,
two different textures (`ukr_ui_factionemblem.tga` vs `ukr_faction_emblem.tga`). The engine's
`ImageCollection::addImage` is a plain map assign (`Image.cpp:213`), so **last definition wins and nothing
warns**. `art-director` found and removed their own copy at 07:53 (`ART-REVIEW-faction-emblem.md` §4) —
correct, and their reasoning (first-wins per L10) is right.

**But the gate that should have caught it cannot.** I proved this by injection:

```
injected 2 identical `MappedImage UkrFactionEmblem` blocks into a temp copy
  tools\CheckMappedImageDecl.ps1 -IniDir <temp>  →  RESULT: PASS - 203 MappedImage blocks, 0 defects
  tools\CheckDuplicates.ps1     -IniDir <temp>  →  RESULT: FAIL  (it does catch it, correctly)
```

So `CheckDuplicates` covers it and `CheckMappedImageDecl` **silently ignores a whole duplicate block** —
it parses by name into a hash and never counts. `CheckMappedImageDecl` is one of the gates `STATUS.md`
lists as PASS. **It is measuring nothing on the input class it appears to guard.** Not urgent, but it is
exactly the "which gate has never failed" answer you asked for: see §7.

---

# §6. THE UNOWNED

Five real ones. Not padded.

| # | unowned | who should own it | why nobody does |
|---|---|---|---|
| 1 | **The Soviet star on `ukr_cb_logo.tga` + `ukr_ui_factionpage.tga`** | `art-director` — and it needs a **one-line brief addition**, because it is 2 textures and not a workstream | Two agents found it independently (`ART-REVIEW-faction-emblem.md` §9, `SOVIET-STAR-AUDIT.md`) and **both recorded it as "queued, needs a decision"** rather than doing it. It is not in art-director's AD7 scope (AD7 is the 24×22 badge). It is 12 consumer lines and the biggest asset in the pack, and both agents stopped at the same boundary: "not mine to change". |
| 2 | **The army picker draws no imagery at all** | `architect` (it is a UI-composition ruling) + `art-director` (assets already exist) | This is the one nobody has even noticed. It needs a `.wnd` change or a `ShellMenuScheme` change, and the mod ships **1** `.wnd` file. The portraits everyone spent four cycles on are unreachable from the decision screen. No role owns *"is the thing we made actually on the screen where it is needed"*. |
| 3 | **`MutiPlayer_ScoreScreen`** — skirmish + LAN end-of-match page | `art-director` | Round 6 flagged it; **no agent has touched it in round 7.** I grepped every `.md` written since 06:00 for `MutiPlayer_ScoreScreen` / `score screen` → **0 hits.** My round-6 line was right and it is still true. |
| 4 | **`GeneralPersona` for Ukraine — the load-screen portrait** | `architect` rules, `integrator` writes | Needs a `NUM_GENERALS`-bounded slot swap (see §2 trap 2 — get it wrong and the faction disappears from the picker). Nobody will attempt it without the constraint written down, so it has been skipped four cycles. |
| 5 | **The 12 Ukraine medallion textures are dead art** | `art-director` (or delete them) | `UkrGeneral_{slvr,blue,orng}`, `UkrZelGeneral_*`, `UkrHromGeneral_*`, `UkrMelnykGeneral_*` = 12 × 6,418 B = **77,016 B shipped**, referenced **only** by `MedallionRegular/Hilite/Select` in `UkrainePlayerTemplate.ini`, and `getMedallion*` is called **only** from `ChallengeMenu.cpp:155-264`. Ukraine has **0** `GeneralPersona` blocks, so it is never in the Challenge menu. **Orphan art, not a defect — but it is four cycles of work that renders nowhere.** Same shape as `ukr_ui_flagwm.tga` (still 0 references). |

**Not listing** (already assigned and moving): HIMARS (`gameplay`), CSF (`text-lead`), music/voice
(`audio-lead`), cameos (`art-director`), the 24×22 badge (`art-director` AD7 — three candidates on disk at
07:53), design pitch (`architect` — `ARCHITECT-ROUND7.md` landed 08:03).

---

# §7. "GATE PASS" IS NOT "WORKS" — the gate that has never failed

You asked me to name it. Here are three, with the proof.

**1. `CheckMappedImageDecl` — ignores a whole duplicate block.** Injection test above: 2 identical
`MappedImage` blocks → `RESULT: PASS - 203 MappedImage blocks, 0 declaration/out-of-bounds defects`. It
cannot fail on duplication because it never counts occurrences. It is listed in `STATUS.md:74` as part of the
"Unwired PASS set".

**2. `CheckMappedImageTextureSize` / `CheckMappedImageRects` / `Check-PlaceholderArt` / `TexAlphaAudit` —
none can see the star.** The two worst assets in the build pass all four. That is not a bug in any one gate;
it is the structural fact that **no gate in this project inspects image content**, and
`SOVIET-STAR-AUDIT.md` §4 says so explicitly. Twelve cycles of green, one gold star.

**3. `Check-DuplicateCameos` — genuinely fixed, and I want to be fair about it.** 14 groups → 13 → 0 across
the two suite logs and my own run (199 cells, 198 distinct, 1 deliberate decoy allowed). **Your table is
right on this row.** It also has a self-test, which most do not:

```
58 Check*.ps1 files. 20 have a SelfTest switch. 0 are exercised by the gate suite.
```

That last number is the real finding. `AGENTS.md` §5 says *"A check that has never failed is not a check.
Add `-SelfTest` cases."* **Twenty gates can demonstrate they fire. The suite runs none of them.** So
`CheckMappedImageDecl` passes both on the real tree and on an injected duplicate, and nothing anywhere
compares the two results. That is a process gap, not a code gap, and it is one line in `DeployMod.ps1`.

---

# §8. FLEET ACTUALLY RUNNING THIS CYCLE

**Nine distinct lanes wrote to `mod\work` between 07:00 and 08:05**, measured by grouping files by
path+filename fingerprint:

| lane | files | what it is |
|---|---|---|
| qa-lead (owns `Generals.exe`, pid 15536→25432→23788) | 102 | round-7 capture drive |
| art-director (AD7) | 39 | the 24×22 badge + orphan-flag audit |
| emblem-compare agent | 17 | `fd-prev\*`, `FD-*.ps1` — found the star |
| audio-lead | 17 | `probe-music-scb`, `probe-scb-*`, FFT |
| text-lead | 17 | `text-r7\*` — CSF, 76-line delta vs v220 |
| soviet-star auditor | 12 | `starfix\*` + `SOVIET-STAR-AUDIT.md` |
| gameplay | 2 | `GAMEPLAY-ROUND7.md`, `COMMANDset-ROOT-CAUSE.md` |
| art/buildings | 1 | `BUILDINGS-LAND-IN-BASE.md` |
| ai-timeline | 1 | `AI-RUN-TIMELINE-VERIFIED.md` |

**The floor is 12. This cycle is at 9 — 3 short.** And the *shape* is the finding again:

- **Inside the faction:** gameplay, text-lead, audio-lead, art-director, architect. **5.**
- **On the frame:** qa-lead (capture only, no ownership). **0 owners.**
- **On the star:** 2 agents, **both of whom stopped at "queued, needs a decision".**

So yes — **my round-6 headline still holds, and it is the answer to your meta-question.** Your five
dispatched agents are all inside the faction and all doing good work. The frame has zero owners in round 7,
exactly as it had zero in round 6.

**One correction to my own round-6 fleet number.** I said 7 lanes and blamed 35 stale `ACTIVE` rows. The
roster still carries them, but the real count this cycle is 9, and the cause is narrower than "stale
roster": **it is that the frame is not a lane.** Nothing is under-staffed because of a bookkeeping error;
it is under-staffed because no role's brief contains the shell.

---

# §9. THE THREE CHEAPEST FIXES WITH THE BIGGEST EFFECT

Brutal about what cannot be done tonight. Costs are wall-clock for one agent already holding the context.

| # | fix | effect | cost | owner | tonight? |
|---|---|---|---|---|---|
| **1** | **Replace the star device in `ukr_cb_logo.tga` with the existing 48 px tryzub.** Keep ring, layout, palette. | Kills the most-seen wrong asset in the build. Every second of every match. | **35–45 min** | `art-director` — **needs a one-line brief addition**, it is not in AD7 | **YES** |
| **2** | **Replace `MutiPlayer_ScoreScreen`: one 800×600 page + one `MappedImage` block.** It is a drop-in override of an existing retail *name* — zero INI wiring. | Turns "retail USA/China/GLA scoreboard" into a Ukrainian page at the end of every match. | **90 min** (60 min design, 30 min block + verify) | `art-director` | **YES, tight** |
| **3** | **The 24×22 `GameinfoUkr` badge.** Already 80 % done — three candidates on disk at 07:53. | The faction chip on the lobby list, score-screen rows and observer panel. | **15 min to pick + write** | `art-director` (AD7, in flight) | **YES** |

**What cannot be done tonight, and should not be attempted:**

- **The 1024×1024 `ukr_ui_factionpage.tga`** — 60–90 min *after* the command-bar fix lands and proves the
  tryzub reads at that scale. Doing both at once risks shipping a half-fixed star. **Do #1 tonight, #4
  tomorrow.**
- **The army picker imagery.** Needs a `.wnd` layout change to a file the mod does not ship. The mod has
  **1** `.wnd`. This is a new UI workstream, not a patch. **Not tonight, and do not let anyone promise it.**
- **A victory/defeat screen.** Unreachable in multiplayer (§4 #4). Anything built would not render.
- **Ukraine `GeneralPersona` blocks.** Needs the `NUM_GENERALS` slot swap with the `StartsEnabled` trap
  understood. Doable in 25 min *by someone holding §2 of this report*; a coin-flip that can remove the
  faction from the picker if done from memory. **Tonight only if `integrator` reads §2 first.**

**One thing not to do:** do not ask `art-director` to take all three *and* the page. They are one agent and
they are already running AD7. **#1 and #3 are theirs; #2 needs a second art session or it slips.**

---

# §10. DOMAIN RATINGS

| Domain | Verdict | One line of truth | Artefact |
|---|---|---|---|
| **Heraldry / national symbol** | **RED** | Gold five-pointed star on the command bar (every frame) and on the 4.19 MB load/score page, 12 consumer lines, shipped | `ukr_cb_logo.tga`, `ukr_ui_factionpage.tga`; crops in `%TEMP%\opencode\g7` |
| **End-of-match presentation** | **RED** | Skirmish + LAN hardcode `MutiPlayer_ScoreScreen`; 0 score textures in 1,476 entries; no reachable victory art | `ScoreScreen.cpp:2057`; `A12c5-match1-scorescreen.png` |
| **Match-load presentation** | **RED** (was AMBER) | Retail 800×600 body; `LoadScreenImage` dead in ZH; portrait null (`LoadScreen.cpp:1298`); 192 distinct colours in the portrait rect | `n-match-load.png` |
| **Faction-select / picker** | **RED for impression** | Ukrainian *words*, zero imagery. 30 s of decision with no portrait, no medal, no emblem | `r7-07-dd-clean.png`; `GUIUtil.cpp:234-277` |
| **Shell / main menu** | **AMBER** | Untouched retail, and deliberately so — it is the least damaging retail surface | 0 overrides for `MainMenuRuler`/`MainMenu` |
| In-match chrome | **GREEN on coverage, RED on the logo** | 35-rect `UkrCB_*` set resolves; the logo in it is the star | `UkraineControlBarScheme.ini` |
| Models / textures | **GREEN** | 463 `.w3d` in pack, all refs resolve | `CheckSubObjects`, `ValidateFaction` |
| Text / language | **GREEN** | 0 Russian-only letters, 0 Russian place-name spellings, 379 Ukraine rows | `csf-r6-live.tsv` |
| Cameos | **GREEN** | 199 cells, 198 distinct, 0 duplicate groups — **genuinely fixed** | `Check-DuplicateCameos` PASS |
| Vehicle armour | **GREEN** | 70 blocks parsed, 0 armourless — **your table is right** | `CheckVehicleArmor` PASS |
| Music / audio | **GREEN on ship, AMBER on ear** | both tracks now in the pack (verified by entry enumeration); *synthesised* per `UkrMusic.ini` provenance | `UKR_Theme.mp3` 3,078,940 B, `UKR_Score.mp3` 497,206 B |
| Signature superweapon | **RED** | unchanged since round 6 — `gameplay` owns it, do not re-list | `Ukr-035_Ukr_HimarsBattery.ini` |
| Skirmish AI | **AMBER, honest** | builds, produces, 4 of 8 teams activate, **every activation fails `Script not defined`**; 3 teams factory-blocked | `AI-WORKS.md` |
| Gate honesty | **AMBER** | 20 of 58 gates have a self-test, **0 are run**; `CheckMappedImageDecl` provably blind to duplicates | §7 |
| Release integrity | **AMBER** | pack 1,476 entries / 228,895,248 B at 05:49:50; **2 tree files newer**; `CheckBigPayloads` FAIL on a 34-byte CSF delta | `VERSION.txt`, `CheckBigPayloads` |

---

# §11. WHAT THIS REPORT DOES NOT CLAIM

- **I did not launch the game.** qa-lead held `.gamelock` throughout; all captures cited are qa-lead's.
- **I did not prove the load-screen portrait is null at the pixel level.** I proved the code path
  (`LoadScreen.cpp:1273-1308` + `RTS_ZEROHOUR=1`) and that the portrait rect in the one frame that caught the
  load screen has 192 distinct colours against 3,000+ for a real image. Falsifiable in one capture; §2 says how.
- **I did not establish that the 12 medallions render nowhere in every possible mode** — I established
  `getMedallion*` has 3 call sites, all in `ChallengeMenu.cpp`, and that Ukraine has 0 `GeneralPersona`
  blocks, so it is not in that menu. If a `.wnd` elsewhere binds them, I did not find it.
- **I did not test the AI.** I read `AI-WORKS.md` and `AI-RESULT-RECONCILED.md` and I am quoting their
  honest version, not adding to it.
- **The tree moved under me repeatedly** — a duplicate `MappedImage` at 07:34 was gone at 07:39; the CSF
  changed at 07:48; `ARCHITECT-ROUND7.md` landed at 08:03. Every number above is timestamped to when I took
  it. Re-verify before acting on any of them.

---

# §12. THE ONE SENTENCE

**The biggest remaining hole is around the faction — four of the five frame surfaces a friend looks at have
no owner in this cycle, exactly as in round 6 — and it is closable tonight but not before the next build,
because the two fixes that matter most (the command-bar star and the multiplayer score screen) are both
90 minutes of `art-director` time that is not currently in their brief.**

And the single most uncomfortable thing in this report is not the frame at all: **the faction's own crest
is a Soviet star, it has been in the pack for days, twelve cycles of gates passed it, and two agents found
it tonight and both stopped to ask permission.**
