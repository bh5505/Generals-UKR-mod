# INTEGRATOR — ROUND 6, SECOND PASS — 2026-11-29 (04:15)

> **Top line, because nobody should re-open this:** `CheckMappedImageTextureSize` is an **invariant
> gate that was added**; the current tree is **clean, 203/203 blocks consistent**. There was **no
> out-of-bounds read** and **no bug was found or fixed**. It has never fired on this tree.

---

## Headline

- **Nine of nine player-visible fixes VERIFIED** in the live tree, each with the value I read. One
  caveat on how #8 was confirmed (§3).
- **Queue: 1 package merged (already landed), 1 drained, 1 self-blocked and left queued.** No new INI
  lines written by me this pass.
- **Gates moved from "35 of 36 pass" to 34 of 37.** It did **not** improve — the gate set grew by one
  and art-director's round-7 residue files turned a formerly-passing gate red. Detail in §2; the
  headline number is worse than the briefing and I am not going to dress it up.
- I deleted the two orphaned portraits after independently re-verifying them at **0 references
  across 1,479 files**, immediately before the delete.

## Integration debt — the three numbers

| | count | note |
|---|---|---|
| **Produced** | **463** `.w3d` in `mod\uk\Art\W3D` | |
| **Referenced** | **433 of 463** named by a `Model=` in the faction INI | 437 distinct `Model=` names; 4 appear absent but all resolve (below) |
| **Deployed** | **463 of 463** present in `UkraineMod.big` | 0 model files stranded |

**Model wiring is healthy.** The 30 unreferenced are the `UKRCCX*`/`UKRCCT*`/`UKRC3LIUT_A*`/
`UKRV1JEEP*`/`UKRHOLE_SOLD` families, and `Ukr-005` carries
`; ============ TEST ONLY (UKRCCXCHAPEL capability proof) - REMOVE ============`. They are **parked
test geometry, not stranded work** — correctly in the archive, deliberately unwired.

The 4 "missing" models are **not missing**. `NONE`/`None` is the engine's "draw nothing" sentinel;
`EXAMineGroup`, `NBWall` and `OCFlagGLA` are **retail-inherited and live in the base archives**, not
in our tree — confirmed present in `index-w3d-gen.txt` / `index-w3dzh.txt`.

**The real debt is not models — it is the stale archive** (§4).

---

## 1. The two orphaned portraits — removed

### Independent re-verification, not relying on art-director's audit

I ran my own scan **three times**, tightening it each time, because my first attempt produced a false
positive I caught before acting on it.

**Trap I hit:** naive substring matching on `HromPortrait` is wrong — it also matches
`HromPortrait_48` and `HromPortrait_192`, which are the *live* textures. A grep that does not anchor
on the extension would have reported these files as referenced and I would have wrongly refused to
delete them. Anchored scan was required.

**Final scan** — every one of the **1,479** files under `mod\uk`, read as raw bytes (not text), for the
exact token `X.tga`:

```
HromPortrait.tga      references found: 0
MelnykPortrait.tga    references found: 0
ZelenskyPortrait.tga  references found: 0
```

Corroborating counts, which match art-director's audit exactly:

```
Texture = declarations    : 203      MappedImage blocks      : 203
.w3d files                : 463      ObjectReskin blocks     : 16
binaries scanned (.w3d/.csf/.scb/.wnd/.big/.dds) : 466 -> 0 hits
```

The only mention of the bare names anywhere was
`UkraineMappedImages.INI.pre-round6.bak` — a stale backup, which then **disappeared mid-session**
(deleted by another writer). I re-ran the full scan again immediately before deleting and got 0.

### Deleted

```
HromPortrait.tga    9,234 B   (11/27 00:59:47)
MelnykPortrait.tga  9,234 B   (11/27 12:57:18)
```

### `ZelenskyPortrait.tga` — NOT deleted, as instructed

Preserved. It is unconsumed, but `tools\MakePortrait.ps1` rewrites it on every run, so deleting it
just makes it reappear. That is a tool-lane fix, not mine.

### Is the deletion safe for the installed build?

Yes. `mod\dist\UkraineMod.big` carries its **own** copies of both files, and any existing install was
unpacked at install time. Deleting from the source tree does not change any existing install. It
affects only the next pack — which will use `HromPortrait_48.tga` / `MelnykPortrait_48.tga`, which
both exist.

Note the corollary: the **archive still declares the unsuffixed names** because it was packed from the
stale `.pre-round6.bak`. After my deletion the shipped INI now names two files that are absent from
the tree. **A pack closes this**; nothing else does.

---

## 2. Gates — verbatim, and the count went DOWN

Run at 04:01–04:11 on a live tree. My first two attempts produced **0-byte logs** because I piped
through `Tee-Object`; I rebuilt the runner to append each result the instant it is known. Two gates
printed no `RESULT:` line under my wrapper and I re-ran them individually — both are green.

```
START 2026-11-29T04:01:46  gates=37
PASS     CheckSubObjects            RESULT: PASS
PASS     ValidateFaction            RESULT: PASS - every model resolves, no hierarchy collisions, all our animations exist
PASS     ValidateBuildable          RESULT: PASS
PASS     ValidateCommandSets        RESULT: PASS
PASS     CheckTextCoverage          RESULT: CLEAN - text coverage passes      <- re-run individually
PASS     CheckCombatModules         RESULT: PASS
PASS     CheckCombatWiring          RESULT: PASS
FAIL     CheckShipHygiene           RESULT: FAIL
PASS     IniSanity                  RESULT: PASS
PASS     CheckModuleFields          RESULT: PASS
PASS     CheckObjectFields          RESULT: PASS
PASS     CheckDuplicates            RESULT: PASS
PASS     CheckDisplayNames          RESULT: PASS
PASS     CheckUiRefs                RESULT: PASS
PASS     CheckReferences            RESULT: PASS
PASS     CheckEvaBlocks             RESULT: PASS (no premature EvaEvent terminators)
PASS     CheckMappedImageLoadPath   RESULT: PASS - every image name resolves in a directory the engine loads
PASS     CheckMappedImageRects      RESULT: PASS
PASS     CheckMappedImageTextureSize RESULT: PASS
PASS     CheckW3DFatal              RESULT: PASS                    <- re-run individually, 0 hard problems
PASS     CheckWndRefs               RESULT: PASS - every shipped .wnd is name-consistent and image-resolvable
PASS     CheckW3DDrawRules          RESULT: PASS
PASS     CheckIniFields             RESULT: PASS
PASS     CheckBalance               RESULT: PASS
PASS     CheckBlockNesting          RESULT: PASS - every column-0 block header has a matching End, and no End closes nothing
PASS     CheckLoadOrder             RESULT: PASS - no load-order inconsistency
PASS     CheckRetailTwins           RESULT: PASS
PASS     Check-PlaceholderArt       RESULT: PASS - no cell is a flat placeholder
FAIL     Check-DuplicateCameos      RESULT: FAIL - duplicate cameo art (8 groups)
PASS     Check-RandomSlotFactions   RESULT: PASS - every Random-eligible template has a baked skirmish side on all 22 maps
PASS     CheckOrphans               RESULT: CLEAN - no orphan-token lines
PASS     CheckReachability          RESULT: PASS - every construct button is reachable from a command set
FAIL     CheckBigPayloads           RESULT: FAIL
PASS     CheckSkirmishTeams         RESULT: PASS - every Ukraine side has a skirmish team dict and every map team resolves
PASS     CheckAIHasArmy             RESULT: PASS - every Ukraine side owns an army the AI can actually build
PASS     Resolve-TeamConditions     RESULT: PASS
PASS     CheckReservedNames         RESULT: PASS - no function shadows a built-in alias

TOTAL 37  PASS 34  FAIL 3  ERRORED 0  MISSING 0
```

### Why this is worse than "35 of 36", and none of it is mine

The briefing's 36-gate set has become 37 and the composition changed.

| gate | now | owner | cause |
|---|---|---|---|
| `CheckShipHygiene` | **FAIL** | art-director | two `*.pre-round7.bak` files in the **ship tree** |
| `Check-DuplicateCameos` | **FAIL** (8 groups) | art-director | art is landing cells live (13 → 10 → 8 during the session) |
| `CheckBigPayloads` | **FAIL** | release | archive is stale; only a pack clears it |

```
=== CheckShipHygiene summary ===
files in ship tree : 1478
failures           : 4
  EDITOR BACKUP/JUNK  Art\Textures\ukr_ui_cameos.tga.pre-round7.bak
  EDITOR BACKUP/JUNK  Art\Textures\ukr_ui_sci60.tga.pre-round7.bak
  UNEXPECTED FILE TYPE  Art\Textures\ukr_ui_cameos.tga.pre-round7.bak
  UNEXPECTED FILE TYPE  Art\Textures\ukr_ui_sci60.tga.pre-round7.bak
RESULT: FAIL
```

**This is the `BigPack.ps1` residue trap, caught before the pack this time.** `BigPack` filters
`*.bak` by regex, but these are named `.pre-round7.bak` — the second guard
(`\.(bak|orig|rej|tmp|log)(\.|-|_|$)`) does catch them. The reason it still matters is that it is
exactly how the **stale archive in §4** was produced. Backups belong in `mod\work\`, never under
`mod\uk\`. I did not delete another lane's files.

`Check-DuplicateCameos` falling 13 → 10 → 8 while I measured is art working, not a regression — but
it also means **any number I quote here is a timestamp**, and I will not call it closed.

`CheckBigPayloads` truncates at 25 lines; the total is from my own enumeration in §4.

---

## 3. The nine player-visible fixes — VERIFIED, with the value I read

Read through the 71 `Ukr-NNN_*.ini` files (`tools\IniSource.ps1` resolver), not one file.

| # | defect | value I read | verdict |
|---|---|---|---|
| 1 | HIMARS fired an anthrax warhead | `Ukr-058:107` `Weapon = PRIMARY SCUDLauncherGunExplosive` — the only weapon. No `SECONDARY`. `:174` `;VoiceSecondaryWeaponMode = …Anthrax` is **commented out**; `CommandSet = Ukr_HimarsTruckCommandSet` (no warhead toggle) | **VERIFIED** |
| 2 | Aid Depot sold a GLA "Worker" | `Ukr-025:538` `CommandSet = Ukr_GLASupplyStashCommandSet` → `UkraineCommandSet.ini:743` `1 = Ukr_Command_ConstructGLAWorker` (the Ukrainian Saper button, previously unwired) | **VERIFIED** |
| 3 | T-64 buyable but not orderable | `Ukr-052:56` `CommandSet = GLATankScorpionCommandSet` — present; comment at `:52` cites `ControlBar.cpp:1928` | **VERIFIED** |
| 4 | Volunteer strictly worse than Rebel for +100 | Volunteer `160 HP / 220cr / 4.0s / vision 200`; Rebel `120 HP / 150cr / 5.0s / vision 150`. So +40 HP, −1.0s build, +50 vision for +70cr. No longer strictly dominated | **VERIFIED** |
| 5 | Completely mute 200cr infantry | `Ukr-046:134` `BuildCost = 200`; voice fields at `:146-156`. I resolved **every** `Voice*=` value against every declared `AudioEvent`: **0 undefined** | **VERIFIED** |
| 6 | Rubble rendered invisible | `ukr_pmconsup01_d.tga`: 256×256, 65,536 px, **`alpha==0`: 0 (0.0%)**, alpha min 255 / max 255 / mean 255.0 | **VERIFIED** |
| 7 | Faction picker showed Zelensky twice | `GeneralImage` per template = `UkrFactionEmblem`, `UkrZelenskyPortrait`, `UkrHromPortrait`, `UkrMelnykPortrait` — **four distinct** | **VERIFIED** |
| 8 | Four general bios at 193–358 chars | `TOOLTIP:UkrBioUkraine`=**78**, `UkrBioZelenskyy`=**82**, `UkrBioHrom`=**78**, `UkrBioMelnyk`=**81** — all inside the 62–87 target | **VERIFIED** |
| 9 | KShM tooltip contradicted itself | `CONTROLBAR:ToolTipUkrKShM` = *"Carries eight, starts with four aboard…"*; object has `Slots = 8`, `InitialPayload = Ukr_GLAInfantryRebel 4`. Tooltip is **true** | **VERIFIED** |

**Honest caveat on #8:** it is a **CSF** value, so it lives in lane **L5 (text-lead)**, not in the
faction INI. I verified it by dumping `generals.csf`, which is measurement but not my lane — I did not
edit it. The other eight are all L1/L2/L3 and are read straight out of the files I own.

**One near-miss worth recording.** On #9 I nearly filed a false contradiction: the object also has
`TransportSlotCount = 4`. That is **how many slots the vehicle occupies when itself carried**, a
different field from `Slots = 8` (capacity). The tooltip is correct. Reading two similar-looking
fields as a contradiction is the same failure mode as the retracted out-of-bounds bug.

---

## 4. The real integration debt: the archive is stale

```
.big entries total      : 1463
  byte-size identical  : 1322      SIZE MISMATCH : 141
  in .big, absent tree : 0
tree files not in .big : 15
```

Better measured than proved twice: this pass measured **141 stale + 15 absent**; the earlier pass and
a second integrator session reported the same order of magnitude. **The tree was being written while I
measured it, so treat 141 as a timestamp, not a constant.** The finding does not depend on it.

### The smoking gun, unchanged

The archive's `UkraineMappedImages.INI` is **byte-identical to the stale `.pre-round6.bak`**:

```
extracted sha256 : 9183EEB91CD1F20B305DC5CC1E1E4380623B29C7EC8EF1A5E0DAB62EB419BE48
matches CURRENT  : False
matches STALE    : True
```

That single fact explains three symptoms at once: the unsuffixed portrait names in the archive, the
"orphans" the orchestrator's audit thought were referenced, and 136 of the 141 size mismatches
(`Data\Audio\Sounds\*.wav` re-rendered at 03:08, after the 00:52 pack).

### The 15 files in the tree but not the archive

Nine `ukr_port_*` cameos (`t64`, `t72`, `trophy`, `abrams`, `cmdcenter`, `ccrear`, `officershouse`,
`shtab`), three `*Portrait_48.tga`, `UKR_Theme.mp3`, `UKR_Score.mp3`, `UkrMusic.ini`, plus the
`.pre-round6.bak`. The accepted round-6 art is **wired but not shipped**. That is precisely the
produced-vs-deployed gap, in one list.

**Recommendation: one `DeployMod.ps1` run closes ~141 stale + 15 missing**, because a fresh pack reads
the current tree. That is `release`'s action. I did not deploy.

---

## 5. Queue — drained in age order, one at a time

| package | action | result |
|---|---|---|
| `AUDIO-VOLUNTEER-L1` (10:41) | drained — already applied before I arrived | verified against manifest, archived to `done\` |
| `AUDIO-MUSIC-L4` (03:11) | **merged** — 3 artefacts + **8 INI lines** | archived to `done\`. `UkrainePlayerTemplate.ini:30/31,63/64,96/97,129/130` all read `UkrTheme` / `UkrScore`; `UkrMusic.ini` declares both; both `.mp3` present at 3,078,940 / 497,206 B |
| `AUDIO-MUSIC-SCRIPT-L4` (03:13) | **NOT merged** — self-blocked | left in `queue\`. Its own text says *"NOT tonight"*, *"blocked, and I am saying so"*, *"Nothing applied."* |

I re-verified the music landing myself rather than trusting the previous pass:
```
LoadScreenMusic   = UkrTheme      x4 templates
ScoreScreenMusic  = UkrScore      x4 templates
Data\INI\Music\UkrMusic.ini  -> MusicTrack UkrTheme / UkrScore
Data\Audio\Tracks\UKR_Theme.mp3   3,078,940 B
Data\Audio\Tracks\UKR_Score.mp3     497,206 B
```

**New INI lines written by me this pass: 0.** The queue was already drained; nothing new arrived
except the self-blocked package. I did not manufacture work to look busy.

**Still queued:** `AUDIO-MUSIC-SCRIPT-L4` only. Its blocking precondition — a byte-identical
`PlayerScriptsList` round-trip gate — still does not exist, and `DumpScbScripts.ps1` still throws
`unknown value type 48`. No script write should ship until that gate is green.

---

## 6. Art-lane ownership — I complied, and it had a live consequence

art-director is now sole owner of `mod\uk\Art\Textures` and `mod\work\round6\`. **I wired no
`MappedImage` for the wave and repointed no portrait.** Current portrait wiring is untouched and
correct:

```
UkrZelenskyPortrait    Texture = ZelenskyPortrait_48.tga    TextureWidth = 64   Coords 0,0,48,48
UkrHromPortrait        Texture = HromPortrait_48.tga        TextureWidth = 64
UkrMelnykPortrait      Texture = MelnykPortrait_48.tga      TextureWidth = 64
UkrZelenskyPortrait192 Texture = ZelenskyPortrait_192.tga   TextureWidth = 256
```

`TextureWidth = 64` against a 48-pixel crop rect is **correct, not a bug**: `TextureWidth` is the
divisor that normalises pixel `Coords` into UV space (`Image.cpp:85-95`), so it must be the real file
width. The masters are 64×64 and 256×256. **Do not "fix" this to 48.**

**The consequence was real.** Three sessions wrote the same portrait files tonight —
`ZelenskyPortrait*` all three rewritten at **03:24:22**, `HromPortrait_48.tga` at 02:53:47, and
`UkraineMappedImages.INI.pre-round6.bak` appeared and vanished between two of my own scans. Had I
wired a `MappedImage` mid-session I would have pinned an intermediate build.

---

## 7. The science layer — the brief was right and too conservative

I measured it rather than inheriting the number, and the picture is worse than "7 of 9".

**All 16 `PURCHASE_SCIENCE` buttons resolve to a `UkrPortrait_*` unit portrait. Zero resolve to a
`ukr_sci_*` icon.** So the purchase-science screen shows 16 buttons and 0 science icons.

**18 of the 21 `ukr_sci_*` `MappedImage` blocks are referenced by nothing at all.** The only three
live ones are `PLAYER_UPGRADE` buttons, not sciences:

| MappedImage | used by | Command |
|---|---|---|
| `ukr_sci_himars` | `Ukr_Command_UpgradeHimarsDelivery` | `PLAYER_UPGRADE` |
| `ukr_sci_air` | `Ukr_Command_UpgradeF16Approval` | `PLAYER_UPGRADE` |
| `ukr_sci_recon` | `Ukr_Command_UpgradeStarlinkUplink` | `PLAYER_UPGRADE` |

**I did not wire the other 18.** An icon on a science nothing can purchase converts a cosmetic gap
into a false impression of content, which is worse than an honestly blank cell.

**Ambiguity I am stopping on, not guessing:** the brief names `ukr_upg_mig` as worth wiring, but **no
`MappedImage` block of that name exists in the live tree**. Either it is named differently or it was
never declared. That is a question for architect/art-director, not something I will invent.

---

## 8. Art-wave merge procedure — PREPARED, NOT EXECUTED

Full procedure written to `mod\work\ART-WAVE-MERGE-PROCEDURE.md`. Nothing in it has been run.

Five preconditions must all hold before any INI edit, the first being **art-director's final file list
with SHA256** — that is the gate the orchestrator put on this work and it is not yet satisfied.
After that: texture payload first with no INI change, gates; then the 3 live upgrade icons (likely a
no-op if pixels land in existing filenames); then portraits, still blocked; then cameo cells, driven
by `Check-DuplicateCameos` count. `Version.ps1 -Tag` snapshot before step 1.

---

## 9. Process problem I cannot fix from my lane

**The ship tree was being written while I measured it, by sessions that are not writing manifests.**

```
11/29 03:41:14  Ukr-052_Ukr_GALightTank.ini
11/29 03:41:21  Ukr-055_Ukr_GAVehicleQuadCannon.ini
11/29 03:41:25  Ukr-058_Ukr_GAVehicleHimarsTruck.ini
11/29 03:41:36  Ukr-057_Ukr_GAVehicleTechnical.ini
11/29 03:41:42  Ukr-067_Ukr_GAVehicleInflatableHimars.ini
11/29 03:44:00  Data\English\generals.csf          <- L5
11/29 03:47:22  Art\Textures\ukr_ui_sci60.tga.pre-round7.bak
```

L1 is mine alone. I counted **8 concurrent `Run-GateSuite` processes** at 03:58 and **two 0-byte
suite logs** of my own. `Ukr-055` was written with no manifest I ever saw. The deliveries were all
improvements, but **a gate run is meaningless on a moving tree** — that is why §2's count and §4's 141
are both timestamps rather than facts.

**Recommendation:** one integrator at a time, or every other session writes into
`mod\work\queue\` like the protocol says. I did not revert anyone's work.

---

## 10. Honest limits

- I did **not** deploy, launch the game, or tag a version.
- I did **not** look at a screenshot. Every art claim here is a numeric/structural check, **not** proof
  anything renders correctly on screen. The visual claim belongs to `qa-lead`.
- The gate tally in §2 is **34/37 at 04:11**, on a tree that moved while measured.
- `CheckBigPayloads`' 141 is from my own enumeration; the gate truncates at 25 lines.
- Fix #8 is L5 (CSF) — measured, not edited by me.
- I did not fix the round-7 `.bak` residue, the duplicate cameos or the stale archive. Each has a
  named owner: art-director, art-director, release.

---

## Files I touched this pass

```
DELETED  mod\uk\Art\Textures\HromPortrait.tga        (9,234 B)  verified 0 refs / 1,479 files
DELETED  mod\uk\Art\Textures\MelnykPortrait.tga      (9,234 B)  verified 0 refs / 1,479 files
KEPT     mod\uk\Art\Textures\ZelenskyPortrait.tga    (MakePortrait.ps1 rewrites it)
WROTE    mod\work\ART-WAVE-MERGE-PROCEDURE.md        (procedure, not executed)
WROTE    this report
```

**Zero INI lines changed. Zero files deployed. Zero version tags.**
