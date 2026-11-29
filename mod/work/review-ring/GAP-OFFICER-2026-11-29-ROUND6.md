# GAP OFFICER — ROUND 6 — 2026-11-29 (morning)

**Read-only. No game launched (qa-lead holds the lock). No write outside `mod\work\review-ring\`.**
Every claim below has a file path and a count. Where I could not determine something, I say so.

---

# THE HEADLINE

## The HIMARS — the faction's signature superweapon and its best "wow" moment — is a **green GLA SCUD Storm with a HIMARS label on it**. It fires a retail GLA SCUD missile, and when it dies it leaves a **green anthrax poison field that damages your own units**.

Nobody in the ring is on this. `art-director` is on cameos, `audio-lead` on music, `architect` on the
pitch, `gameplay` on the first five minutes. The most cinematic thing a friend will ever see this faction
do is currently the most complete GLA reskin tell in the mod — and last night's fix removed the *button*
that said "Anthrax Warhead" while leaving every *pixel and every particle* behind it.

Here is the whole chain, all of it verified this session, not remembered:

| # | link | evidence |
|---|---|---|
| 1 | The Battery's only weapon is the **retail GLA SCUD Storm weapon** | `Data\INI\Object\Ukr-035_Ukr_HimarsBattery.ini:1207` → `Weapon = PRIMARY ScudStormWeapon` (display name "HIMARS Battery" at `:1190`) |
| 2 | `ScudStormWeapon` is retail and **not overridden by the mod** | `INIZH\Data\INI\Weapon.ini:1580`. Grep of `mod\uk\**\*.ini` for `Weapon ScudStormWeapon` → **0 hits** || 3 | That weapon's projectile is the **retail GLA SCUD missile model** | `Weapon.ini:1587` → `ProjectileObject = ScudStormMissile`; `INIZH\Data\INI\Object\WeaponObjects.ini:2090-2096` → `Model = UBScudStrm_M` — a GLA asset from `Art\W3D\UBScudStrm_*.W3D` |
| 4 | The launch sound is the **GLA SCUD launch** | `Weapon.ini:1590` → `FireSound = ScudStormLaunch`; `SoundEffects.ini:3297` → `Sounds = vtomweaa` (unmodified) |
| 5 | The aim reticle is **pure GLA green**, and the texture is literally named GLA | `UkraineCommandButton.ini:261` → `RadiusCursorType = SCUDSTORM` → `InGameUI.ini:304-311` → `Texture = SCCScudStorm_GLA`, `Color = R:33 G:255 B:67 A:255` |
| 6 | The mod's **own** delivery decal hardcodes the same GLA green | `ObjectCreationList\UkraineOCL.ini:10-15` → `Texture = SCCScudStorm_GLA`, `Color = R:33 G:255 B:67 A:255` |
| 7 | The building vents **72 green GLA "goo" particle bones** | `(Select-String 'ScudStormBuildingGoo' Ukr-035).Count` → **72** |
| 8 | Its death spawns a **poison field that damages everyone, including you** | line 1275 `CreationList = OCL_PoisonFieldMedium` → `System.ini:1823` `PoisonFieldMedium` → `MediumPoisonFieldWeapon` (`Weapon.ini:3444`) `DamageType = POISON`, `DeathType = POISONED`, `RadiusDamageAffects = ALLIES ENEMIES NEUTRALS`, `SoundAmbient = ToxicPoolAmbientLoop` |
| 9 | Its death FX is the **Bomb Truck's bio-bomb detonation** | line 1279 `DeathFX = WeaponFX_BombTruckHighExplosiveBioBombDetonation` |
| 10 | **All of it is in the shipped archive**, not just the tree | `probe_big_entry.ps1` on `mod\dist\UkraineMod.big` → `OCL_PoisonFieldMedium` ×1, `WeaponFX_BombTruckHighExplosiveBioBombDetonation` ×1, `ScudStormBuildingGoo` **×72** |

**What the friend actually sees.** Rank 5, spends a science point on "HIMARS Battery", builds a 5000-credit
building. Presses "HIMARS Salvo". A **green** ring appears on the ground. Six **GLA SCUD missiles** arc over,
trailing GLA exhaust, and detonate with the GLA SCUD sound. Then, when that battery is eventually destroyed,
a **green poison cloud** blooms out of the wreck and starts killing the Ukrainian infantry standing next to it.

That is not a balance problem. It is the moment the illusion dies, and it is at the climax of the session.

**Cost to close:** zero new art is strictly required. The decal colour and the death behaviours are INI-only
(≈20 minutes, `integrator`); swapping `ScudStormWeapon` for a HIMARS-plausible weapon and suppressing the
poison field is INI-only (≈1 hour). A new projectile model is the only art ask and `renderer`/`art-director`
already own that pipeline. **This is closable tonight.**

---

# TOP TEN, ranked by "how much does this reduce the chance the friends are impressed"

Ranking is by impression lost, not by effort. Effort is given so you can decide what fits before the LAN.

---

### 1. The HIMARS is a green SCUD Storm — and its death poisons your own army
*(the headline above)*

- **Missing:** a HIMARS-shaped weapon: correct projectile, correct sound, blue/yellow reticle, no poison.
- **Cost:** decal + death-behaviour INI ≈ 20 min; weapon swap ≈ 1 h; new projectile model = the only art ask.
- **Tonight?** **Yes**, except the projectile model, which is a stretch goal.
- **Owner:** `gameplay` proposes, `integrator` writes. Not on anyone's list.

---

### 2. `STATUS.md` says the score screen is Ukrainian. In LAN and skirmish it is the **retail USA/China/GLA score screen**, and the faction-page art is dead in this build.

`STATUS.md:23-25` — *"Everything the user can see in the first ten minutes is Ukrainian: … score screen, …
load screen …"*. **False.** Two independent code facts:

**(a) The score screen.** `ScoreScreenImage` is read in exactly one place in the game:
`GeneralsMD\…\Menus\ScoreScreen.cpp:2140`, inside `grabSinglePlayerInfo()` — i.e. **single-player campaign only**.
LAN and skirmish call `grabMultiPlayerInfo()` (dispatch at `:345` for LAN, `:350` for skirmish), which at
`:2057` does this and nothing else:

```cpp
const Image *image = TheMappedImageCollection->findImageByName("MutiPlayer_ScoreScreen");
```

`MutiPlayer_ScoreScreen` is **not redefined by the mod** (grep of
`UkraineMappedImages.INI` → 0 hits), its texture
`Art\Textures\mutiplayer_scorescreenuserinterface.tga` is **not in `UkraineMod.big`** (0 of 1,463 entries),
and the mod ships **zero** textures matching `*score*`. So after every LAN match a friend gets the stock
three-faction score screen. Corroborated numerically on the one real capture we have
(`A12c5-match1-scorescreen.png`, 1280×960, a defeat): **70.5 % near-black, 0.63 % GLA-green, 0.65 % yellow** —
it is not a Ukrainian page.

**(b) The load screen.** `getLoadScreen()` is read in two places, both in
`Core\…\GUI\LoadScreen.cpp`, both inside `#if RTS_GENERALS`. Zero Hour builds with `RTS_ZEROHOUR=1`
(`GeneralsMD\Code\CMakeLists.txt:13`) and takes the `#else`, which never calls `getLoadScreen()`. It instead
looks up a `GeneralPersona` by template name (`:1279`) and falls through to a hardcoded
`FactionAmerica`/`FactionGLA`/`FactionChina` table ending in `DEBUG_CRASH(("Unexpected player template"))`
(`:1295-1305`). The mod's `ChallengeMode.ini` defines **12 personas, 0 of them Ukraine**. So `localGeneral`
is null, `portrait` is null, and the enabling image is set to null.

> **Honest limit:** the code path is verified; I did **not** get a visual confirmation of a LAN match-load
> frame (qa-lead holds the lock). The prediction is falsifiable in one capture: if the ZH load screen shows
> the general-portrait block, `ukr_ui_factionpage.tga` will not appear there.

- **What is at stake:** `ukr_ui_factionpage.tga` is **4,194,322 bytes** — the single largest piece of art in
  the pack, a blue-and-yellow crest (8.3 % blue, 17.1 % yellow in its 800×600 loaded rect). If (b) holds, the
  biggest art asset in the mod is **never displayed**. Even if (b) is wrong, (a) is certain.
- **Cost:** (a) is a real gap — it needs a `MutiPlayer_ScoreScreen` replacement (one 1024 canvas + one
  MappedImage block). ~2 h with the new image model. (b) needs one capture to settle.
- **Tonight?** (a) **yes** if art-director takes it; (b) settle it in 5 minutes with one capture.
- **Owner:** `art-director` (asset) + `qa-lead` (the capture). **Nobody owns the multiplayer score screen** —
  it is not the "score screen" in anyone's brief.

---

### 3. Nobody has ever checked the *flag*. Two pieces of flag art exist; the one that is correct is orphaned, and the lobby badge is a muddy olive blob.

This is the "insulting or wrong" category you asked me to prioritise, and I ran it properly.

- **`ukr_ui_flagwm.tga` is an orphan.** 160×96, 24-bit, exactly **50.0 % blue / 50.0 % yellow**, and I read
  the pixels row by row in visual orientation: rows 0–1 blue, rows 2–3 yellow. **Blue on top. Correct.**
  It is referenced by **no INI and no WND** in the entire mod (grep `flagwm` across `mod\uk\**\*.ini,*.wnd` → 0 hits).
- **`WatermarkUkr` does the right thing.** 96×160 with `ROTATED_90_CLOCKWISE`; unrotated the blue band is on
  one long edge and yellow the other, so after rotation it reads blue-above-yellow. Fine.
- **The lobby/tooltip badge is not Ukrainian.** `GameinfoUkr` (24×22, used for `EnabledImage` **and**
  `SideIconImage` on all four templates) measures **0.2 % blue, 1.7 % yellow, mean RGB 62/60/39** — a
  dark olive-brown blob. On the lobby roster, next to your name, that is the faction's identity.
  It does not read as Ukraine at 24×22; it reads as an untextured placeholder.
- **No wrong-orientation flag found.** I checked specifically for the blue-on-bottom error and there is
  none in the shipped art. Good news, and worth recording so nobody "fixes" it.
- **No Soviet/Russian-imperial iconography in art.** Grepped every texture and W3D filename for
  `soviet|ussr|cccp|star|hammer|sickle|ribbon|eagle|imperial|russ` → **0 hits** in `mod\uk\Art\Textures`
  and `mod\uk\Art\W3D`.
- **No Russian-only letters in any Ukrainian string.** Read the live CSF dump (8,063 lines) as UTF-8 and
  searched for `ы э ъ ё` → **0 hits**. Searched for Russian place-name spellings
  (`Киев Одесс Харьков Днепр Львов Николаев …`) → **0 hits**.

**So the embarrassing-content audit comes back clean on language and heraldry, and dirty on the two things
that are actually *seen*: the badge and the unused flag.** Cost to close the badge: one 24×22 image — the new
image model makes this a 5-minute job. **Nobody owns it.**

---

### 4. There is no victory screen. Winning a LAN match drops to the retail score table.

I checked where the game's `Victorious` / `Defeated` / `GameOver` art is used. `findImageByName("Victorious")`,
`("Defeated")`, `("GameOver")` appear **zero times** anywhere in the engine source. The only win/lose art on
the score screen is `general->getImageVictorious()` / `getImageDefeated()`
(`ScoreScreen.cpp:828, :945`) — and both are inside `displayChallengewinLoss()`, reached only when
`TheCampaignManager->isVictorious()` is meaningful, i.e. **the Generals Challenge**. The mod defines no
`GeneralPersona`, so even that path has no image for Ukraine.

**Net: when a friend wins, the game shows the retail multiplayer score screen** (see Gap 2) **and nothing that
says "Ukraine won".** The words exist in the CSF (`GUI:YouAreVictorious` → "You are Victorious!") but nothing
in a skirmish/LAN end-of-match path renders them.

- **Cost:** medium. The honest cheap version is Gap 2's `MutiPlayer_ScoreScreen` replacement, which is what a
  friend actually stares at. A dedicated victory sting is a `ShellMenuScheme` / WND job, larger.
- **Tonight?** The score-screen art: yes. A true victory screen: no.
- **Owner:** `art-director` for the art, `architect` for deciding whether it is worth a WND.

---

### 5. The first thirty seconds are silent and anonymous.

You asked what the very first thing is. I traced it:

- **No intro video, no music track in the pack.** `mod\uk` contains **zero** `.bik`. Two `.mp3` files
  (`Data\Audio\Tracks\UKR_Theme.mp3`, `UKR_Score.mp3`) landed at **03:00 and 03:18 this morning** — after the
  00:52 pack — and `probe_big_entry.ps1` confirms **neither is in `UkraineMod.big`**. The tree's
  `UkrMusic.ini` and the four `LoadScreenMusic = UkrTheme` lines in `UkrainePlayerTemplate.ini` are likewise
  **not in the pack**. (This is audio-lead's lane and they are on it — noting it so the ring knows the pack
  is behind, not that the work is missing.)
- **No match-start voice line.** The Ukraine EVA set is real — **196 `Side = Ukraine*` blocks in `Eva.ini`
  and 172 `EvaUkr_` sound references** — but the ScudStorm events are wired to the *existing* enum
  (`SPECIAL_SCUD_STORM`), and `SuperweaponReady_Ally_ScudStorm` / `_Enemy_` are explicitly `NoSound`
  (64 such lines). A friend's opening minute has no "General on deck" moment.
- **The alert sound for your own superweapon is GLA.** `SpecialPower Ukr_SuperweaponHimars` sets
  `InitiateSound = ScudStormInitiated` (`UkraineSpecialPower.ini:7`) → `SoundEffects.ini:3308` →
  `Sounds = sscuread`, unmodified and not overridden by the mod.

- **Cost:** low for the audio cue (INI), the music is already produced and just needs a pack.
- **Tonight?** Yes — but it is `audio-lead`'s and `release`'s, so I am not claiming it. Flagging that it is
  **unshipped**, which is different from unowned.

---

### 6. Four Ukraine generals share one gold player colour, and LAN silently randomises three of them.

All four `PlayerTemplate` blocks set `PreferredColor = R:255 G:215 B:0` (`UkrainePlayerTemplate.ini:17, 50,
83, 116`). `GameLogic.cpp:668` `checkForDuplicateColors()` clears a duplicate colour to random. Retail does
**not** do this — it differentiates per general (`FactionGLA` green, `FactionGLAToxinGeneral` also green, but
USA's three generals differ from the base). So in the exact scenario the user described — a LAN with friends —
if two people pick Ukraine, one of them plays a **random colour** and their units no longer look like the
faction they chose.

- **Cost:** 4 lines of INI. **Tonight? Yes.** ~5 minutes.
- **Owner:** `architect` (it is a design call about faction identity), `integrator` writes.
- **Why it is nobody's:** it looks like a cosmetic line, so no gate reads it and no role owns "two players on
  the same faction".

---

### 7. The `-mod` / `-setCwd` launch hazard is documented but the doc that friends read is not the doc that ships.

The read-me is genuinely good now — `LAN and multiplayer` is present and correct. But
`VERSION.txt` in `mod\dist` reports **`WARNING: dist-src\VerifyInstall.ps1 differs from tools\VerifyInstall.ps1
- re-copy it`**, and the pack is **1463 entries / 224,326,812 B** while `VERSION.txt` was generated at
`2026-11-29 00:23:49`. The tree has since moved: newest tree files are `ZelenskyPortrait.tga` at **03:22:15**,
`UKR_Theme.mp3` at **03:18:21**, `UkrainePlayerTemplate.ini` at **03:15:46** — all after the pack.

- **What it costs a friend:** if the evening's install is built from the current dist, they get a build without
  last night's music, portraits and the latest template edits, and `VerifyInstall` will flag its own mismatch.
- **Cost:** one `Release.ps1` run. **Tonight? Yes** — but it must happen *last*, after the ring stops writing.
- **Owner:** `release`. Already assigned (R6-REL). Not counted against the ring.

---

### 8. Discovery: there is nothing to find. The whole roster is visible on the first builder.

`mod\uk\Data\INI\Object` holds **71 `Ukr-NNN_*.ini` object files**, and the science tree is
`SCIENCE_UkrHimars` gated on `SCIENCE_Ukr SCIENCE_Rank5` (`UkraineScience.ini:267-273`) — i.e. everything is a
known, listed purchase. There is no hidden unit, no unlock that rewards poking, no "what is *that*?" moment.
The decoy fleet (`Ukr_GAVehicleInflatableT72`, `…InflatableHimars`) is the nearest thing, and both are visible
buttons from minute one.

- **Cost:** this is `architect`'s "wow moment" question and they are on it. I am **not** claiming it as
  unowned — I am recording that the current answer is "no discovery", so the architect's pitch has to carry
  the whole load of the head-turn on its own.

---

### 9. Nine `SpecialPower` sounds and the whole `Ukr` voice rollout are shipped; the *music* is not.

Cross-check that matters for your evening: I confirmed the voice work is real and **in the pack**
(197 `.wav` entries) while the music is **not** (0 `.mp3`). That asymmetry means a friend will hear Ukrainian
voices over retail end-credits music. Half the audio identity is landing, half is not — and the half that is
missing is the one that plays first.

*(audio-lead owns this. Listed so it is not lost between rounds, not claimed as unowned.)*

---

### 10. The `.bak` and ship-hygiene class is still live in the tree.

`mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.pre-round6.bak` exists in the **ship tree**.
I did not find it in the pack (the 1,463-entry enumeration is clean), so this is a hazard, not a shipped
defect — but `CheckShipHygiene` was red last cycle for exactly this shape of file, and a `-SkipGates` deploy
would pack it.

- **Cost:** delete a file. **Tonight? Yes.** 1 minute.
- **Owner:** `integrator`.

---

# THE TOP THREE, AND WHO SHOULD OWN EACH

| Rank | Gap | Owner | Why that role, and why nobody has it |
|---|---|---|---|
| **1** | **The HIMARS is a green SCUD Storm; its death poisons your own units** | **`gameplay` proposes, `integrator` writes.** If the projectile model is wanted, `art-director`/`renderer`. | `gameplay` owns "everything the player clicks does what the tooltip says" — and the tooltip says *"Fires a six-rocket HIMARS salvo"* while the game fires GLA SCUDs. It fell through because last night's fix was scoped to the **anthrax button**, and the button was the visible half of a much bigger defect. No gate reads a weapon's projectile or a death OCL. |
| **2** | **The multiplayer score screen is retail; `LoadScreenImage` is ZH-dead** | **`art-director`** for the asset, **`qa-lead`** for the one capture that settles (b). | Art owns *assets*, UI-composition falls between art and architect, and "which image the score screen picks in LAN vs campaign" is an engine question no role asks. `STATUS.md` asserting it is done actively suppressed the question. |
| **3** | **The faction badge is an olive blob and the correct flag art is orphaned** | **`art-director`** (5-minute fix with the new image model) | Art is deep in 54 cameo cells. A 24×22 badge is beneath the resolution anyone is looking at — but it is on the lobby roster next to the player's name, which is the *first* place a friend sees the faction after the picker. |

**Do you need a new lane?** For #1, no — but it needs a **one-line addition to `gameplay`'s brief**:
*"verify every weapon and every death OCL on the 71 faction objects is not a retail GLA asset."* That check
does not exist and would have caught this. For #2 and #3, no new lane: `art-director` already owns both, they
are simply not in the list.

---

# CONTRADICTING A DOCUMENT

**The claim:** `mod\work\STATUS.md:23-25`

> **The mod boots, plays and renders Ukrainian.** Everything the user can see in the first ten minutes is
> Ukrainian: portraits, cameos, control bar, powers window, shortcut bar, **score screen**, watermark, lobby
> icon, **load screen**, EVA, music.

**The tree, measured:**

| element | STATUS claims | measured |
|---|---|---|
| score screen | Ukrainian | **retail.** `getScoreScreen()` has one call site, campaign-only (`ScoreScreen.cpp:2140`); LAN/skirmish hardcode `"MutiPlayer_ScoreScreen"` (`:2057`); that image is not redefined by the mod and its texture is **not in the pack** (0 / 1,463) |
| load screen | Ukrainian | **`LoadScreenImage` is not read by the ZH build.** Both `getLoadScreen()` call sites are inside `#if RTS_GENERALS`; ZH sets `RTS_ZEROHOUR=1` and takes the `#else`, which resolves a `GeneralPersona` the mod does not define (0 of 12) |
| music | Ukrainian (`:53` "Music — done") | **not in the pack.** `UKR_Theme.mp3` and `UKR_Score.mp3` exist on disk (03:00 / 03:18) but `probe_big_entry` finds **neither** in `UkraineMod.big`; `UkrMusic.ini` and the `LoadScreenMusic = UkrTheme` lines are also absent from the pack |
| portraits / cameos / control bar / powers window / shortcut bar / watermark / lobby icon / EVA | Ukrainian | **agree** — verified: 48/48 `SelectPortrait = Ukr*`, `UkrCB_*` chrome in pack, `GenPowersShortcutBarUkr.wnd` present, `WatermarkUkr` present, 197 `.wav` in pack |

**Six of twelve are right. The three that are wrong are the three the friend sees at the *beginning* and the
*end* of the session** — the load screen, the score screen, and the music. `STATUS.md` is not lying about the
middle of the game; it is wrong about the frame around it.

**Second, smaller contradiction.** `STATUS.md:69` says *"DeployMod wired set: 24 gates, all PASS"*.
Last cycle's re-measurement found `CheckShipHygiene` red, and `mod\uk\…\UkraineMappedImages.INI.pre-round6.bak`
is in the ship tree today. I did not re-run the suite (no game, and `integrator` is mid-merge), so I state
this as **unverified, not as a failure** — that is the honest form. What I can say is that the artifact the
gate exists to catch is present.

---

# DOMAIN RATINGS

| Domain | Rating | One line of truth | Artefact |
|---|---|---|---|
| Models / textures | **GREEN** | 463 `.w3d` in the pack, all MappedImage textures resolve, 0 missing | `mod\uk\Art` |
| Boot / stability | **GREEN** | Boots and plays; nothing found this cycle contradicts it | `CheckEvaBlocks.ps1` |
| Text / language | **GREEN** | 0 Russian-only letters, 0 Russian place-name spellings across 8,063 CSF rows | `csf-r6-live.tsv` |
| Heraldry / "nothing insulting" | **GREEN on art, AMBER on visibility** | 0 Soviet/Russian-imperial assets; correct 50/50 blue-over-yellow flag exists — but it is **orphaned**, and the badge in use is an olive blob | `ukr_ui_flagwm.tga` (unreferenced), `ukr_ui_gameinfo.tga` |
| **Signature superweapon** | **RED** | HIMARS fires a GLA SCUD model with a GLA sound, green GLA reticle, 72 GLA goo bones, and a poisonous anti-friendly death field - in the shipped pack | `Ukr-035_Ukr_HimarsBattery.ini:1207,1275,1279`; `UkraineOCL.ini:10-15` |
| **End-of-match presentation** | **RED** | LAN/skirmish score screen is retail `MutiPlayer_ScoreScreen`, not in the pack; no reachable victory/defeat art for Ukraine | `ScoreScreen.cpp:2057`; 0 score textures in `UkraineMod.big` |
| **Match-load presentation** | **AMBER** | `LoadScreenImage` is not read in the ZH build; faction-page art (4.19 MB, the largest asset) is likely never shown — needs one capture | `LoadScreen.cpp:1274` under `#if RTS_GENERALS` |
| **Faction identity in lobby** | **AMBER** | Badge is 0.2 % blue / 1.7 % yellow olive; 4 generals share one `PreferredColor` | `UkrainePlayerTemplate.ini:17,50,83,116` |
| LAN / multiplayer | **AMBER** | Read-me LAN section is correct and thorough; maps publish 22/22. Gaps 6 and 7 are the remaining edges | `mod\dist\READ-ME-FIRST.md` |
| Audio (identity) | **AMBER** | Voices real and shipped (197 `.wav`); music produced but **not shipped**; own superweapon alert is GLA `sscuread` | `mod\uk\Data\Audio\Tracks` vs pack |
| Release integrity | **AMBER** | Pack is 1463 entries / 224,326,812 B at 00:52; tree is 2.5 h ahead; `VERSION.txt` warns its own `VerifyInstall` differs | `mod\dist\VERSION.txt` |
| Cameos | **AMBER** | Owned and moving (new image model unblocked it). Not my finding to grade | — |
| Gate honesty | **AMBER** | No gate reads weapon/projectile identity, death OCLs, player-colour collisions, or which image the score screen picks. Four blind spots, all of which have a live defect behind them | — |
| AI | **AMBER, unmeasured** | I did not test it and will not guess. qa-lead is on it | — |

---

# THE UNOWNED

Each of these has **no agent on it this cycle**, with the reason it fell through.

| # | Unowned thing | Who should own it | Why nobody does |
|---|---|---|---|
| 1 | **Weapon / projectile / death-OCL identity on all 71 objects** | `gameplay` | Nobody's brief says "check the *asset* behind the stats". Last night's HIMARS fix stopped at the button. No gate compares a weapon's `ProjectileObject` against the donor faction. |
| 2 | **The multiplayer score screen** | `art-director` | Everyone reads "score screen — done" in `STATUS.md`. The field that makes it work in single-player (`ScoreScreenImage`) is not the field LAN reads, and no one had checked which. |
| 3 | **The lobby faction badge (24×22 `GameinfoUkr`)** | `art-director` | It is smaller than a cameo, already "wired", and passes every gate. It is also the first pixels of the faction a friend sees after the picker. |
| 4 | **`PreferredColor` collision across the four Ukraine generals** | `architect` (design), `integrator` (write) | Reads as a cosmetic line. It only bites in the exact LAN scenario the user described, and only when two people pick Ukraine. |
| 5 | **Orphan-art census** | `art-director` | `ukr_ui_flagwm.tga` is correct, deliberate, 46 KB, and referenced by nothing. No gate checks the inverse direction — "is shipped art reachable?" `CheckMappedImageRects` checks the forward direction only. |
| 6 | **Cross-faction alert audio on Ukraine superweapons** | `audio-lead` | `InitiateSound = ScudStormInitiated` is one line inside a file audio-lead is already editing for other reasons. Nobody asked "does our superweapon sound like theirs?" |
| 7 | **Pack freshness gate** | `release` | `VERSION.txt` prints a `WARNING` about its own `VerifyInstall.ps1` and nobody fails on it. A warning in a generated file is not a gate. |

---

# FLEET ACTUALLY RUNNING THIS CYCLE

**Distinct workstreams that wrote to `review-ring` in the last 95 minutes: 7.**
Measured by grouping the artefacts by filename fingerprint:

```
gameplay        11 artefacts   (gp6-*)
art-director     3 artefacts   (AD-*, ART-DIRECTOR-*)
orchestrator     1 artefact    (ROUND6-REVIEW-RECORD)
gates/release    1 artefact    (rt6-gatesuite)
text-lead        1 artefact    (csf-r6-live)
audio-lead       1 artefact    (AUDIO-LEAD-*)
other            1 artefact
```

**The floor is 12. This cycle is at 7 — 5 short.** Per `AGENTS.md` and `DISPATCH-DOCTRINE.md` that is
itself a finding, and here is why it happened rather than the old stale-`ACTIVE` failure:

- The roster in `AGENTS.md` carries **35 rows marked `ACTIVE`**, including about a dozen (`A-12`, `A-20`,
  `A-27`, `A-28`, `A-29`, `B-07`, `B-09`, `B-10`, `A-15b`, `B-08b`, `CONCEPT-LAB`, `A-12e`) from cycles that
  ended hours ago. **Read the roster and you would conclude the fleet is over-staffed at 35.** It is not.
- The *shape* is the problem, not just the count: **five of seven live workstreams are inside the faction's
  own content** (art, text, audio, gameplay, plus the review record). **Zero** are on the frame around the
  match — no one is on menus, score screen, load screen, or victory. That is exactly where every one of my
  top findings lives.

**One-line cause:** the ring was staffed against the *faction*, and the user's bar is about the *session*.
The session's edges — boot, load, win, lose — have been "done" in `STATUS.md` for days and were therefore
never staffed.

---

# WHAT I RULED OUT (so round 7 does not re-derive it)

- **No wrong-orientation flag anywhere.** `ukr_ui_flagwm.tga` is 50.0 % / 50.0 % with blue on top in visual
  orientation, and `WatermarkUkr`'s `ROTATED_90_CLOCKWISE` also lands blue-above-yellow. Do not "fix" either.
- **No Soviet or Russian-imperial iconography.** 0 filename hits across all textures and models; the only
  `Soviet*` strings in the CSF are retail map props (`OBJECT:SovietBuilding` → "Old Office Building") and one
  campaign location line, all unreachable from a Ukraine skirmish.
- **No Russian spelling in Ukraine's own text.** 0 hits for `ы э ъ ё` and 0 for Russian place-name forms.
- **`Victorious` / `Defeated` / `GameOver` art is not merely unused-by-accident — it is unreachable in any
  multiplayer mode.** `findImageByName` never names them; they are dead retail assets. A "victory screen"
  cannot be fixed by pointing `ScoreScreenImage` at them.
- **The `.pre-round6.bak` is not in the shipped pack.** Enumerated all 1,463 entries — clean. It is a ship-tree
  hazard only.
- **All MappedImage textures resolve.** Checked every `Texture =` line against `Art\Textures` — zero missing.
  The missing-art class is not the problem here; the *wrong art* class is.
- **The voice rollout is genuinely shipped** (197 `.wav` in the pack). Do not reopen a voice workstream. The
  music is the only audio item that is produced-but-unshipped.
- **`Ukr_SuperweaponHimars`'s `Enum = SPECIAL_SCUD_STORM` is not, by itself, a defect.** The enum is the only
  way to get a superweapon into the shortcut bar; retail does the same aliasing. The defect is the *assets and
  behaviours* it drags in, not the enum.

---

# WHAT I COULD NOT DETERMINE

1. **Whether a LAN match-load frame shows `ukr_ui_factionpage.tga`.** The code says no (Gap 2b). One capture
   settles it. I did not launch the game.
2. **Whether the AI builds anything.** Not my lane, not tested, no opinion.
3. **Whether the poison field from a dying HIMARS actually reaches friendly units in practice** — the weapon
   says `RadiusDamageAffects = ALLIES ENEMIES NEUTRALS` and `PrimaryDamageRadius = 80`, but I did not observe
   it in a match. The INI is unambiguous; the in-game consequence is inferred.
4. **The current gate suite result.** `rt6-gatesuite.log` was empty when I read it. I state `CheckShipHygiene`'s
   status as unverified rather than guessing.

---

# RECOMMENDED ORDER (next 2 hours, if you want the LAN to land)

1. **Tell `gameplay` to fix the HIMARS chain** — reticle colour, decal texture, `ScudStormBuildingGoo`,
   `CreateObjectDie`/`OCL_PoisonFieldMedium`, `FXListDie`, and `ScudStormWeapon` → a HIMARS-plausible weapon.
   *Every one of those is an INI line. This is the single highest impression-per-minute item in the project.*
2. **One `QaCap` capture of a LAN match-load** to settle Gap 2b. Five minutes, `qa-lead` already holds the lock.
3. **`art-director`: the 24×22 `GameinfoUkr` badge.** It is the lobby roster icon. Five minutes with the new
   model.
4. **`architect`: four `PreferredColor`s.** Five minutes, and it is the difference between "we are two Ukraine
   players" and "why is your army orange".
5. **`release`: one `Release.ps1` run, last**, after the ring stops writing — the music, portraits and template
   edits are all sitting outside the pack, and `VERSION.txt` is already warning about its own `VerifyInstall`.
6. **`integrator`: delete `UkraineMappedImages.INI.pre-round6.bak`.** One minute.

---

*Written by the Gap Officer, round 6, 2026-11-29. Every number is from a command run this session against
`mod\uk`, `mod\dist\UkraineMod.big`, `mod\work\INIZH`, or the GeneralsGameCode source at
`%TEMP%\opencode\ggc`. No game was launched. No product file was written; the only writes are this file and
two read-only probes in `%TEMP%`.*
