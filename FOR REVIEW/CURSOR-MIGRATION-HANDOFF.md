# UKRAINE MOD — MIGRATION HANDOFF (for Cursor)

**From:** the orchestrating agent that performed the initial migration
**To:** Cursor
**Date:** 2026-11-29
**Repo:** https://github.com/bh5505/Generals-UKR-mod (PUBLIC)
**Branch:** `main` — HEAD `80ddb4790325c6f7367b37a6f67efc2bca55c7ae`

---

## 1. THE ISSUE YOU RAISED IS FIXED

You reported:

> *"`mod/work/Art` is absent, and `git check-ignore` still attributes `mod/work/Art/example.tga`
> to the `mod/work/*` rule. Image files under `mod/work/artdir` stay ignored by `mod/work/**/*.tga`.
> Those bytes would have to come from the original machine before they can be committed."*

**All three observations were correct, and the cause was a single character.**

### Root cause

```
mod/work/*      excludes the DIRECTORY ITSELF
```

When git excludes a directory, it **never descends into it** — so every `!` negation beneath it is dead.
`!mod/work/Art/`, `!mod/work/Art/**` and `!mod/work/artdir/**` were all present and all inert.

There was a second, independent bug: `mod/work/**/*.tga` and `mod/work/**/*.png` were excluded *after* the
negations, so even a working negation would have been overridden for exactly the file types we wanted.

### The fix, now committed and pushed

| before | after |
|---|---|
| `mod/work/*` | **`mod/work/**`** — excludes contents, leaves parents traversable |
| `mod/work/**/*.tga` (after negations) | **removed** — the art dirs are the point |
| `mod/work/**/*.png` (after negations) | **removed** |

### Verification (`git check-ignore -q`, exit code is authoritative)

```
mod/work/Art/example.tga                 exit=1  NOT ignored   (was: IGNORED)
mod/work/Art/backup-before-grok/*.tga    exit=1  NOT ignored
mod/work/artdir/x.tga                    exit=1  NOT ignored
mod/work/ccx/x.tga                       exit=0  IGNORED        (scratch still excluded)
mod/work/deploy-staging/x.ini            exit=0  IGNORED
mod/work/minrepro/y.txt                  exit=0  IGNORED
```

**And empirically:** `git add -A` now stages **1,122 files under `mod/work/Art*`** where it previously
staged zero.

```
commit 80ddb47  Fix gitignore negation bug: track the pre-edit art snapshots
80ddb47..80ddb47 pushed, remote == local
```

---

## 2. WHAT CURSOR STILL NEEDS FROM THE ORIGINAL MACHINE

**Nothing. This is the important answer, and it inverts your last sentence.**

You wrote *"Those bytes would have to come from the original machine before they can be committed."*
They did not — **the bytes were always on the original machine, and I am the agent running on it.** The
art snapshots are committed and pushed. Nothing needs to be sent anywhere.

**What you will find in the repo now:**

| path | files | size | what |
|---|---|---|---|
| `mod/uk/` | 1,481 | 218 MB | **the entire shipping mod** — models, textures, audio, 22 maps, INI tree, CSF |
| `mod/work/Art/` | ~999 | 118 MB | pre-edit art sheet snapshots (backups before each pass) |
| `mod/work/artdir/` | ~121 | 41 MB | art working files + backups |
| `mod/work/art-star/` | ~150 | — | star-removal before/after assets |
| `mod/work/starfix/`, `round6/`, `round7/`, `renderer/`, `audio/` | — | — | lane artefacts and montages |
| `tools/` | 836 | 4.7 MB | all gate and pipeline scripts |
| `mod/work/queue/`, `review-ring/` | — | — | merge packages and the approval ledger |
| `FOR REVIEW/`, `proposal/`, `art/`, `design/`, `research/` | 257 | 12 MB | design source and briefs |

**Repo total after the fix: ~589 MB.** GitHub's guidance is <1 GB ideal, <5 GB strongly recommended. No single
file exceeds 20 MB, and **no file approaches the 100 MiB hard limit.**

---

## 3. WHAT IS DELIBERATELY NOT IN THE REPO

This is a considered decision, not an oversight. Do not "fix" it.

| excluded | size | why |
|---|---|---|
| `mod/versions/` | **10.4 GB**, 81,210 files | per-release snapshots — **duplicates** of what git history now holds |
| `*.big` | 9.9 GB, 73 files over 100 MiB | build output; reproducible via `tools/BigPack.ps1` from `mod/uk` |
| `mod/work/ccx/` | 50,683 files | bisect scratch |
| `mod/work/deploy-staging/`, `minrepro`, extracted archives | — | deploy scratch, reproduces from source |

### If you ever need the excluded material

- **The shipped binary (218 MB):** attach it to a **GitHub Release**, not a commit. Release assets are free
  to 2 GiB per file and do not touch LFS quota.
- **Do not use LFS for `mod/versions`.** It is 10.4 GB against a **10 GiB** free LFS storage allowance — over
  before the first clone. LFS bandwidth is also 10 GiB/month, so a 10 GB asset set allows roughly **one clone
  per month** before LFS is disabled on a no-payment-method account.
- **The correct limits**, since these are easy to confuse:
  - **100 MiB** — hard per-file limit on a plain `git push`
  - **10 GiB** — free LFS storage *and* free LFS bandwidth per month (Free plan)

---

## 4. REPO CONVENTIONS YOU MUST FOLLOW

These are load-bearing. Each one cost this project hours.

### 4.1 The faction INI is 69 files, not one

`Data\INI\Object\UkraineFaction.ini` was split into `Ukr-NNN_<Object>.ini`.
**Filename order == original line order.** Each object file is an independent write lane.

**Read the faction through `tools/IniSource.ps1`** (`Resolve-FactionIni` / `Read-FactionIni`).
**Never hardcode either the old filename or a single file.** If you find a tool that assumes one file, fix it.

### 4.2 A single unindented `End` kills the game at init

…with **no file and no line**. 42 of 49 `EvaEvent` blocks were once broken this way while 13 gates said PASS.
**Count col-0 block headers against col-0 `End`s** in any INI you edit, and run
`tools\CheckBlockNesting.ps1`.

### 4.3 Silent no-op fields

- `RequiredScience` at **object top level is not a ThingTemplate field** — it is a silent no-op. It must be
  inside `Prerequisites`.
- `AcademyClassify` legal values are exactly `ACT_NONE`, `ACT_UPGRADE_RADAR`, `ACT_SUPERPOWER`.
  `ACT_UPGRADE` throws at load.
- `NoSound` is a **reserved token compared by literal string** (`GameAudio.cpp:386`, `INI.cpp:1183`).
  `NoSoundComplete` — a plausible typo found in this tree — matches nothing and silently kills the voice.

### 4.4 `ReleaseCrashInfo.txt` names the BLOCK START, not the bad line

Any throw from any field in the block produces the same string. Do not trust it as a line number.

### 4.5 Gates that could not fail

`-SelfTest` is **silently discarded** by most scripts in `tools\` because they lack `[CmdletBinding()]`.
**A report claiming "gate X PASS with -SelfTest" is unverifiable** unless the script has that attribute.
Verified: 650 of 657 scripts with `param()` blocks lack it.

**And 28 `Check*.ps1` scripts exist that `Run-GateSuite.ps1` never runs** — including `CheckModuleSemantics`,
which has a duplicate-`ModuleTag` FATAL that very nearly shipped a non-booting pack.

**Therefore: a green gate count does not mean what it sounds like.** Inject a known-bad input and watch the
gate go red before trusting it.

### 4.6 Source trees: there are three

```
%TEMP%/opencode/ggc/Core/        shared, compiled by both games — serialisation, field parse tables
%TEMP%/opencode/ggc/GeneralsMD/  Zero Hour game logic  <- THIS is the game we ship
%TEMP%/opencode/ggc/Generals/    the original Generals
```

**Name the tree on every source citation.** Two agents reached opposite conclusions by reading different
copies of the same file. `AISkirmishPlayer.cpp` exists in both `Generals` and `GeneralsMD` and they differ.

---

## 5. CURRENT SHIPPED STATE

```
installed == dist   D3C2A5222BE0F5A0AF561EB8FAB67EF524DD066FA439D7F451BCBC7D82758305
tag                 v2.30-gamedata-network-fix
size                228,871,444 B
gates               39 of 39 at pack time (see 4.5 — read that caveat)

packed, NOT deployed
                    8C614B518C8D733D52AF75B6CA225B5269C0BA49B5D9A9B74B6C9501DF236264
tag                 v2.31-liutyi-fires  (1481 entries, CheckBigPayloads 0/0)
```

**`v2.31` is safe to install.** An earlier revision of this document claimed a bone blocker; that was wrong — see §6.1.

---

## 6. OPEN DEFECTS, HIGHEST VALUE FIRST

### 6.1 Liutyi: the three-link fix is correct, and my bone caveat was WRONG

**CORRECTED 2026-11-29.** An earlier revision of this document named a gunner-bone mismatch as the
highest-priority blocker for `v2.31`. **It is not a defect. Do not chase it.**

What is true: three links are required and all are now present (`CheckLiutyiFires` reports L1/L2/L3 True,
`1 fire-capable`, PASS):

1. `GattlingTemplateName` — the only `++m_okToFireHowitzerCounter` sits inside `if (gattling && …)`
   (`SpectreGunshipUpdate.cpp:623` → `:639`)
2. a **Contain** module — `:233` wraps the entire gunner spawn in `if (shipContain)`
3. `GattlingStrafeFXParticleSystem` — required under `RETAIL_COMPATIBLE_CRC` (`:621`)

What was wrong about the bone claim, verified directly:

- **Our INI contains ZERO `AttachToBoneInContainer` lines.** There is nothing to mismatch.
- `C3CHASSIS` is genuinely in the model (22,366 B) — but it is a *pivots* name, and the model also carries
  `CHASSIS`, `ROOTTRANSFORM`, `TURRET01`, `MUZZLE01`.
- **A bone miss does not fail, crash or block.** `W3DDependencyModelDraw.cpp:141-149`: on a miss it logs
  `DEBUG_LOG` and falls back to `mtx = *theirDrawable->getTransformMatrix()`.
- **The fire path never consults a bone at all.** `:602` is
  `TheWeaponStore->createAndFireTempWeapon(wt, gunship, &attackPositionWithRandomOffset)` — it fires from
  the **gunship object** at a computed ground position. Bones affect only where the gun *draws*.

**Therefore the remaining uncertainty for the Liutyi is not mechanical, it is empirical: nobody has watched it
land damage in game.** That needs one run with a target and a health bar, not a code change.

### 6.2 The AI produces but never attacks

The attack order comes from a script resolved **by name** (`AIPlayer.cpp:2822` →
`findScriptByName(m_productionCondition)` → `script->getAction()`). The Ukraine script lists hold **one script
where GLA holds 320**. Teams reference `GLA Attack Sequence Center` and `GLA Guard Base` — names that exist in
the file but belong to the **GLA side's** list, so they cannot resolve for Ukraine.

It defends because defensive behaviour is engine-side; it never attacks because attacking is script-side.

**The fix is a `.scb` writer, which does not exist in this project.** Any change to
`SkirmishScripts.scb` needs a byte-level round-trip proof first — this file has been corrupted by three
different agents in one night.

### 6.3 28 unwired gates

`tools/Run-GateSuite.ps1` runs 39 of 67 `Check*.ps1` scripts. Triage and wire the rest, and add a completeness
guard so an unwired gate warns.

### 6.4 Palace upgrades serialise through one player-wide lock

`ProductionUpdate.cpp:288-294` — a second `UPGRADE_TYPE_PLAYER` cannot be queued while one is in production
**anywhere**. With a 600 s F-16 upgrade this blocks all other Palace upgrades for ten minutes.
**Planned fix (user-approved):** move F-16 and HIMARS Delivery to `UPGRADE_TYPE_OBJECT`, granted by their own
producing buildings, keeping the 600 s timer.

**Checked and confirmed:** an object upgrade is tested `obj->hasUpgrade(...)` — **per building**. So building A
finishing the research does **not** let building B build the F-16. If the user wants "one building upgrades,
all of them can build it", that requires a different mechanism and was not verified.

### 6.5 Smaller, confirmed

- **Minefield has no placement reticle** while every other build button does. 18 `DOZER_CONSTRUCT` buttons use
  identical fields, so the cause is in the object, not the button. Unresolved.
- **FPV drone was in the Barracks as well as the Aerodrome.** Fixed: removed from both Barracks sets, added
  at slot 4 in both Aerodrome sets.
- **5 upgrade icons** were retail GLA art; all five replaced and wired with new `MappedImage` blocks (not by
  repointing the retail ones, which would have changed GLA's buttons too).
- **EVA is 38/43 clips of robotic espeak.** Unit voices measure **0.92× separable** — two different units
  sound closer than two takes of one line.

---

## 7. THINGS THAT LOOK LIKE BUGS BUT AREN'T

**Read this before "fixing" any of them.**

- **`mod/work/*` must stay `mod/work/**`.** Reverting to `/*` re-breaks every negation. This is the bug you
  reported and it is now fixed; see §1.
- **A black screen with music during load is normal.** `GameLogic.cpp:2217` runs
  `while(!isProgressComplete()) { updateLoadProgress(101); testTimeOut(); Sleep(100); }` — it **does not pump
  window messages**, so the window is unresponsive and cannot be alt-tabbed. **It self-heals at ~60 s**
  (`testTimeOut` sets `m_forceGameStartByTimeOut`).
- **`InitiallyBuilt = Yes` on two entries is intentional** — a shipped experiment in
  `SkirmishBuildList UkraineHrom`. Both structures are created at frame 0. `AutomaticallyBuild` is untouched
  on all 56 entries.
- **`AutomaticallyBuild = Yes` cannot work as a build driver.** `canMakeUnit(dozer, bldgPlan)` at
  `AISkirmishPlayer.cpp:218` runs *before* `bldgPlan` is assigned at `:230`, so it is `CANMAKE_NO_PREREQ`
  on the first iteration. Do not "fix" the AI by flipping that flag.
- **Two structures in the AI base at frame 0 are at their build-list datum, transformed onto the start
  position** — ~270 units from the Command Center, not off in the map.
- **The faction has 70 objects.** The cap is 16 *purchasable* objects; do not confuse the two.

---

## 8. FIRST THINGS TO DO IN CURSOR

1. `git clone https://github.com/bh5505/Generals-UKR-mod`
2. **Verify the ignore fix:** `git check-ignore -q mod/work/Art/test.tga; echo $?` → must print **1**.
3. **Read `AGENTS.md` §1** (traps) and `mod/work/UKR-VS-UKR-SHOULD-WORK.md`.
4. **Resolve §6.1 before touching anything else** — `v2.31` is packed and gated and may still be broken.
5. Run `tools/Run-GateSuite.ps1` and read §4.5 before trusting the number.

---

## 9. WHAT I COULD NOT DETERMINE

- **Whether the Liutyi actually fires.** Gate-green, zero pixels, and the bone question in §6.1 is open.
- **Whether two Ukraine slots work in a real LAN.** Static analysis says yes (two humans never enter the
  `playerIsSkirmish` code path), but `RTS_MULTI_INSTANCE` is release-disabled so it could not be tested on one
  machine. It needs two PCs.
- **Whether the theme music is good.** It measures correct on mode (Dorian, B natural and C natural), metre
  (2/4) and tempo (76 BPM). No gate can tell you whether a tune is good.
