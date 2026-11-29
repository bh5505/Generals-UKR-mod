# RELEASE DoD AUDIT — ROUND 6

**Author:** release manager
**Time:** 2026-11-29 03:30 local (report numbers frozen at 03:22; tree is still moving — §6)
**Question asked:** can the user sit down with friends in the morning, and what exactly must they do?

---

## 0. HEADLINE

**NO — not from the installer as it ships.**

The mod is in good shape and the host's machine is currently set up correctly. But **the
installer that a friend will double-click produces a shortcut that crashes the game at init on a
machine that has never run this mod before.** I proved this by running the shipped installer into
a sandbox and inspecting what it produced — not by reading code (§3.1).

There are two things the user must do, and only one of them needs work in the morning:

| # | Action | Who | Time |
|---|---|---|---|
| **1** | **Do not send anyone the installer. Send them the mod folder instead** — one 907 MB zip, unzip into `Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\`, then create the shortcut by hand with the exact argument string in §3.1. | host, tonight | ~15 min prep, ~3 min per friend |
| **2** | **Re-deploy the tree before anyone plays** — two hard deploy gates are currently RED and the deployed archive is missing tonight's art (§2, §6). | release, tonight | needs art freeze (§6) |

**Nothing else blocks the evening.** Maps transfer 22/22, versions can be compared, the archive is
patch-safe, entry names are clean, and the installed archive is byte-identical to `dist`.

If action 1 is not taken and a friend double-clicks `Install-UkraineMod.bat`, they get a shortcut
that the game dies on at "Uncaught Exception during initialization" — with no error message in
the UI, because the engine writes `ReleaseCrashInfo.txt` and exits.

---

## 1. THE ANSWER IN ONE LINE, AND WHY

> **If the user double-clicks the installer at 08:00, do they get a working Ukraine mod with no
> further intervention? — NO.**

**What is missing, precisely:** the installer stages a "shadow" working directory at
`<userData>\UkraineMod\cwd` containing **only** `Data\Scripts\SkirmishScripts.scb`, and then sets
the shortcut to `-setCwd "<that folder>"`. On this install there is **no `InstallPath` value in the
registry at all**, so `BIGFileSystem::init` finds archives **only** by scanning the working
directory (`BIGFileSystem.cpp:89`; the `InstallPath` branch at `:97` is skipped because the value
is absent). A working directory with zero `.big` files loads zero archives and the engine throws
at init.

Measured on this machine:

```
HKLM\SOFTWARE\WOW6432Node\Electronic Arts\EA Games\Command and Conquer Generals Zero Hour
  GetValueNames() -> Language, MapPackVersion, Version, Proxy
  InstallPath     -> VALUE NAME ABSENT ENTIRELY   (not empty - absent)
```

And the sandbox run of the shipped installer (§3.1) produced:

```
<ud>\UkraineMod\cwd\  contains: Data\Scripts\SkirmishScripts.scb   (2,013,170 B)
<ud>\UkraineMod\cwd\  *.big count at root:  0        <-- must be 18
shortcut arguments:  -mod UkraineMod -noshellmap -setCwd "<ud>\UkraineMod\cwd"
```

**Why the host works today and a friend does not:** the host's `cwd` was populated by
`tools\Deploy-Mod.ps1` (a *different* deploy script) which copies the 18 retail `.big` in. Host
`cwd` has **18** `.big`. The installer has no such step. The reverted installer in `mod\dist-src`
is therefore the *correct* one and the deploy that overwrote it is the wrong one — the two scripts
disagree, and `Release.ps1` invokes the wrong one (§4.4).

---

## 2. DEFINITION OF DONE AUDIT (`AGENTS.md` §4)

Audited against the **tree at 03:22** and the **installed archive at `1512E1A6…`**.

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | Models + textures exist and resolve | **MET** | `ValidateFaction.ps1` → `RESULT: PASS`, 70 objects, 1343 model refs, 0 missing, 0 hierarchy clashes. `CheckSubObjects.ps1` → `RESULT: PASS`, 462 models, 0 bad. `Check-PlaceholderArt.ps1` → 199 cells, 0 placeholders. |
| 2 | **Manifest merged into the faction INI** | **PARTIAL** | Merged and shipped: all 70 `Ukr-NNN_*.ini` are inside the archive (`Data\INI\Object\Ukr-000…Ukr-070`). **But the merge is stale against the tree:** 15 files in `mod\uk` are not in the archive and 141 differ in size (§6). Tonight's 8 new cameos, 2 music tracks, `UkrMusic.ini` and the 3 rebuilt Zelenskyy portraits are **on disk only, not deployed**. |
| 3 | Display name, tooltip and cameo Ukrainian, not GLA | **PARTIAL** | Names/tooltips: `CheckDisplayNames.ps1` → `PASS`, 54 objects, 42 distinct names, 0 failures. `CheckTextCoverage.ps1` → `CLEAN`. **Cameos are the gap:** `Check-DuplicateCameos.ps1` → **`RESULT: FAIL - 43 cells across 14 groups show another cell's image`** (9× science block, 4× infantry, 4× aircraft, 4× portraits, etc.). Not GLA art any more — but a ninth of the sidebar is duplicate art, which is exactly the "samey icons" a friend notices in the first minute. |
| 4 | **A screenshot in-game that someone actually looked at** | **NOT MET** | `mod\work\qa\IN-GAME-PROOF.md` records in-game visual confirmation for **2 of 50 player-facing objects** (Command Center + worker), each in a single undamaged state. `mod\dist\READ-ME-FIRST.md:255-260` states this in the shipped docs. `Check-PlaceholderArt` and `Check-DuplicateCameos` are both **numeric** checks on files — neither is a person looking at a frame. qa-lead's latest runs (`QA-AI-VERDICT-0230.md`) launched 7 times and **could not see through fog** to count one AI unit. This criterion is still not met, plainly. |
| 5 | A version tag exists | **BROKEN — two ways** | (a) `mod\dist\VERSION.txt` names tag **`v2.22-ai-corrected`**, which **does not exist** in `mod\versions\` — a fabricated tag in the shipped artefact. (b) `WriteDistVersion.ps1 -Check` → **`VERSION.txt is STALE`**, exit 1. (c) `VERSION.txt` declares `SHA-256 745B4CCD…` / `224,326,812 B`; the archive actually beside it is **`1512E1A6…` / `224,327,604 B`**. The bundle describes an archive it does not carry — the exact failure `VERSION.txt` exists to prevent. |

**DoD score: 1 MET, 3 PARTIAL, 1 NOT MET.** Criterion 4 has now failed for the third consecutive
review round. Criterion 5 regressed from MET to BROKEN in this round.

---

## 3. THE LAN EVENING, WALKED END TO END

### 3.1 What the friend needs — and the blocker

**The friend must install the mod themselves. The host's mod does NOT propagate.** This is correct
and unavoidable: the engine will transfer a *map*, but a faction is a local `PlayerTemplate`
lookup, and a guest without it gets a null template. The readme says this in one line
(`READ-ME-FIRST.md:50-58`): *"Every player in a Ukraine LAN game must have the mod installed. Not
just the host."*

**Is that written down where the user can read it in thirty seconds while a friend waits on voice
chat?** Partly. `READ-ME-FIRST.md` is good and has a 4-rule LAN section at lines 48–100 — but it is
21,504 bytes (≈ 6 pages) and the four rules are 1,000 words in. **There is no one-page
`SEND-THIS-TO-YOUR-FRIEND.md`.** For the evening, the host needs a message they can paste, not a
readme they must explain.

**THE BLOCKER — proved by execution, not inspection.** I staged the shipped bundle into a sandbox
and ran the shipped installer exactly as a friend would, with `-UserData` and `-ShortcutDir`
redirected so nothing real was touched:

```
$ Install-UkraineMod.ps1 -UserData <sandbox>\ud -ShortcutDir <sandbox>\desk
Archive header verified (BIGF, size matches).
Installed to:   <sandbox>\ud\UkraineMod
Published 22 map(s) for LAN transfer to: <sandbox>\ud\Maps
Shadow .scb written: <sandbox>\ud\UkraineMod\cwd\Data\Scripts\SkirmishScripts.scb (2,013,170 bytes)
Arguments:      -mod UkraineMod -noshellmap -setCwd "<sandbox>\ud\UkraineMod\cwd"
EXIT=0
```

Result — note the `*.big` count:

```
<ud>\UkraineMod\cwd\Data\Scripts\SkirmishScripts.scb   2,013,170 B
<ud>\UkraineMod\cwd  *.big at root:  0        (18 are required; see §1)
```

The installer reports **success**. The resulting shortcut **cannot boot a machine that has never
had `cwd` populated.** This is a clean install → dead shortcut, with a green exit code.

**Two ways to fix it, and the no-code one is what the evening needs:**

- **Tonight, no build required.** Ship the friend the whole `UkraineMod` folder (907 MB zipped),
  not the installer. It already contains `cwd\` with all 18 `.big`. Then have them make a desktop
  shortcut to `Generals.exe` with:
  ```
  -mod UkraineMod -noshellmap -setCwd "C:\Users\<them>\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\cwd"
  ```
  Note: if OneDrive redirects Documents, the path is
  `...\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\cwd`. The installer
  resolves this with `[Environment]::GetFolderPath('MyDocuments')`; a hand-made shortcut does not,
  so the host must read the path off the friend's screen or have them paste it from the folder's
  address bar.
- **The real fix (needs a code change, ~10 lines):** the installer must copy the 18 `.big` from the
  game directory into `cwd\`, exactly as `tools\Deploy-Mod.ps1:93-101` already does. That script has
  the working implementation; `dist-src` has the broken one. **I ran that copy against my sandbox
  fresh-install and it produces the correct state:**

  ```
  copied 18 retail .big into the fresh-install cwd
  cwd .big count now = 18        <-- was 0
  cwd scb present    = True      (2,013,170 B)
  total cwd size     = 953,310,850 bytes (909 MB)
  ```

  And qa-lead has already proved this exact configuration boots and keeps a Ukraine AI alive to
  92.7 s, 41/41 samples (`mod\work\SETCWD-WORKS.md`). So the fix is not a hypothesis — the two
  halves have each been executed, just never wired together. **Note the disk cost: 909 MB per
  friend.** The readme must say so, or a friend on a small laptop will fail the install and not know
  why.

### 3.2 Map transfer — RE-VERIFIED AGAINST THE INSTALLED ARTIFACT

I did not trust the earlier verification. I extracted all 22 map entries **from the currently
installed `UkraineMod.big`** and compared them byte-for-byte with what is in
`<userData>\Maps\<Name>\<Name>.map`:

```
map entries in installed archive : 22
byte-identical to userData\Maps  : 22 / 22
ALL MATCH
```

Folder==stem rule re-checked against the live folder: **22 folders, 22 stems matching the folder
name, 0 mismatches, 0 stray files inside the map folders.** The transfer channel is intact.

One cosmetic warning from the shipped self-check: `VerifyInstall.ps1` section `[4]` reports
*"1 non-map file in the Maps folder — MapCache.ini"*. That file is written by the engine itself
(auto-generated cache, 33,331 B), is not ours, and is not a transfer risk. **The warning is a false
positive and should be whitelisted**, otherwise every friend sees a yellow warning on a healthy
install and learns to ignore warnings.

### 3.3 Version mismatch — can the user tell?

**Partly, and only out-of-band. There is no version string anywhere in the game UI.** I searched
all shipped INIs and the `.wnd`: the only hit is `FILE_VERSION = 2;` in
`GenPowersShortcutBarUkr.wnd`, which is a WND format field.

What actually happens if host and friend differ: the lobby's map CRC check fails and the **engine**
refuses with its own string — `GUI:JoinFailedCRCMismatch` = *"Failed to join - the game is a
different version"*, and `LAN:ErrorCRCMismatch` for the in-game case. Those strings **are** ours and
present in the CSF, so the user gets a real error, not silence. That is adequate.

What is **not** adequate: the documented way to compare builds is *"compare the `SHA-256` line in
`VERSION.txt` on both PCs"* (`READ-ME-FIRST.md:69`) — and **the `SHA-256` in the shipped
`VERSION.txt` is wrong for the shipped `.big`** (§2.5). Two players following the documented
procedure would either see a mismatch when they are identical, or match `VERSION.txt` bytes while
running different archives. **That instruction currently cannot work.**

Practical advice for the evening: have the host read the file size of `UkraineMod.big` aloud
(224,327,604) — crude, but it is true, and it distinguishes builds.

### 3.4 `-setCwd` — what the user sees if it is missing

**If `-setCwd` is absent the game boots retail silently — but it does not say so, and the mod is
still loaded.** The engine reads `data\Scripts\SkirmishScripts.scb` from local disk first
(`FileSystem.cpp:228`) and falls through to the archive only if absent (`:250`). A stock copy of
that file sits loose in `<install>\Data\Scripts\`. So without `-setCwd`, the **mod's archive is
still mounted** (faction list still shows Ukraine) but **the AI script data is retail** — the
Ukraine AI dies at ~7 s.

qa-lead measured exactly this A/B:

| launch | result |
|---|---|
| no `-setCwd` | defeat at **7.1 s**, 4 of 4 runs |
| `-setCwd` with our `.scb` + 18 archives | live to **92.7 s**, 41/41 samples |

**So there are two distinct failure modes and they must not be confused:**

- **`-setCwd` pointing at a folder with NO `.big`** → hard init crash. This is what the installer
  produces (§3.1). Loud in the sense that the game exits; silent in the sense that nothing on
  screen says why.
- **`-setCwd` absent entirely** → silent retail script data. The mod *looks* fine. This is the
  "single most likely way tonight's work gets thrown away" the brief asks about, and **there is no
  visible tell.**

**Is the shortcut set correctly right now?** On the host, **yes** — the live shortcut is:

```
Target   : ...\Command and Conquer Generals Zero Hour\Generals.exe
Arguments: -mod UkraineMod -noshellmap -setCwd "C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\cwd"
WorkDir  : ...\Command and Conquer Generals Zero Hour
```

and the shadow folder it points at has **18 `.big` + our `.scb` (2,013,170 B, md5 `5803F9F6`)**, so
the archive root is satisfied. **The host is fine. Only a fresh install is broken.**

**A first-run check the host can do in ten seconds, no tools:** right-click the shortcut → Properties
→ confirm the Target box contains `-setCwd` and the path in quotes. If it is missing the game boots
retail silently and every AI result is void. This belongs at the top of the readme, above the
install steps, not at line 141.

---

## 4. RELEASE HYGIENE

### 4.1 Patch-safe — MET

- Installer writes only under `<userData>\UkraineMod\` and `<userData>\Maps\`. Nothing into Program
  Files — confirmed by reading every `Copy-Item`/`New-Item` target in the shipped script.
- Overlay only: `-mod UkraineMod` loads a directory; the game directory is untouched.
- Survives a TheSuperHackers weekly update: yes for the mod itself. **Caveat, and it is a real
  one:** the `cwd` shadow duplicates 907 MB of retail archives. After a patch those copies go stale.
  The game still boots (it loads stale-but-valid archives from `cwd` plus anything new via
  `-mod`), but a patched `INIZH.big` will not be the one used. **Re-run deploy after every game
  patch** — this is in neither the readme nor the installer output.

### 4.2 Installed == dist, byte-identical — MET

```
installed : 1512E1A6D13054D3  224,327,604 bytes  11-29 00:52:42
dist      : 1512E1A6D13054D3  224,327,604 bytes  11-29 00:52:42
CheckDeployParity.ps1 -SkipFreshPack  ->  RESULT: PASS
```

SHA-256, not length. `CheckBigPayloads.ps1` independently compares **entry payloads** and reports
`byte-identical: 1458 / 1463` with 5 mismatches — all 5 are files edited in `mod\uk` after the pack
(§6), i.e. the tree is ahead, not the archive corrupt.

### 4.3 `BigPack` entry names — CLEAN

I parsed the index of the **installed** archive (not the source tree, not a grep):

```
entries            : 1,463
payload            : 224,266,849 bytes
names starting with a space or non-alnum : 0
residue entries (*.bak / *.orig / *.tmp) : 0
root prefixes      : Art 1149 · Data 291 · Maps 22 · Window 1
```

No ` Project\...` names. The relative-`-OverlayDir` bug is not present. Note `1,463` entries and
`224,327,604` bytes do **not** match the `VERSION.txt` figures (`1,463` / `224,266,056` payload) —
the entry count happens to agree, the payload and file size do not.

### 4.4 Every version tag + numeric sort

**49 tags** in `mod\versions\` (plus one non-version folder, `audio-lead-prefix`, which has no
leading `v` and sorts first — harmless but it should be renamed or moved out of `versions\`).

Numeric sort verified directly against `Version.ps1`'s comparator:

```
v2.9-himars-gate-fixed   index 33
v2.10-ai-rollback        index 34     (9 < 10  -> correct)
v2.20b-lan-docs          index 48
v2.20-art-merge          index 46
v2.15-decoy-fleet        index 39
v2.15a-decoy-csf         index 40     (2.15 < 2.15a  -> correct)
v2.15b-ai-maps           index 41     (2.15a < 2.15b  -> correct)
RESULT: NUMERIC SORT WORKS
```

Newest tag is now **`v2.21-round6-baseline`** (created 03:15:25, 1,475 files, 225,045,613 B,
note: *"Pre-merge baseline for round 6: 203/203 MappedImage consistent, gates green, queue has 2
audio packages"*). **That note is wrong on one word: the gates were not green** — see §5.

**Tag hygiene problem:** `VERSION.txt` names a tag that does not exist (`v2.22-ai-corrected`). Either
`WriteDistVersion.ps1` was run with an explicit `-Tag` for a build that was never snapshotted, or
`VERSION.txt` was generated against a different tree and then copied. Either way the shipped bundle
now makes a false claim, which is the one thing `VERSION.txt` was created to prevent.

---

## 5. TWO HARD GATES ARE RED — `Release.ps1` WILL REFUSE TO SHIP

`DeployMod.ps1` hard-fails on both of these, and `Release.ps1` calls `DeployMod.ps1` first. So a
release attempt **right now** exits 1 before it packs anything.

### 5.1 `CheckShipHygiene` → `RESULT: FAIL`

```
EDITOR BACKUP/JUNK    Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.pre-round6.bak
UNEXPECTED FILE TYPE  Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.pre-round6.bak
UNEXPECTED FILE TYPE  Data\Audio\Tracks\UKR_Score.mp3
UNEXPECTED FILE TYPE  Data\Audio\Tracks\UKR_Theme.mp3
```

Two separate issues, only one of them a defect:

- The `.pre-round6.bak` is genuine junk in the ship tree and **must be deleted**. (It is *not*
  currently in the archive — `BigPack` excludes residue — so this is a pre-ship hygiene failure,
  not a live bug.)
- The two `.mp3` files are **legitimate new content** (audio-lead's Ukrainian music, declared in
  `Data\INI\Music\UkrMusic.ini` with a well-written provenance header). `CheckShipHygiene` has a
  hardcoded `$allowedExt` list that does not include `.mp3`. **The gate is wrong, not the files.**
  Fix: add `.mp3` to `$allowedExt`. Note the gate is *correctly* strict — retail music is `.mp3`, so
  the allow-list should have had it from the start.

### 5.2 `CheckBigPayloads` → `RESULT: FAIL`

```
entries in archive : 1463
byte-identical     : 1458
MISMATCHED PAYLOADS: 5   (at 03:05)  ->  142  (at 03:22, 17 min later)
```

This gate compares the archive to the tree. It is **not** reporting corruption; it is reporting
that the tree is being rewritten faster than the archive is being rebuilt. Which brings us to the
central scheduling problem.

Quality gates that are **green** and matter (all run individually, `RESULT:` quoted):

```
ValidateFaction PASS · CheckSubObjects PASS · ValidateBuildable PASS · ValidateCommandSets PASS
IniSanity PASS · CheckDuplicates PASS · CheckTextCoverage CLEAN · CheckDisplayNames PASS
CheckEvaBlocks PASS · CheckBlockNesting PASS · CheckMappedImageLoadPath PASS
CheckMappedImageRects PASS · CheckReferences PASS · CheckReachability PASS · CheckOrphans CLEAN
CheckObjectFields PASS · CheckModuleFields PASS · CheckIniFields PASS · CheckUiRefs PASS
CheckWndRefs PASS · CheckW3DDrawRules PASS · CheckCombatModules PASS · CheckCombatWiring PASS
CheckBalance PASS · CheckLoadOrder PASS · CheckRetailTwins PASS · CheckReservedNames PASS
CheckSkirmishTeams PASS · CheckAIHasArmy PASS · Resolve-TeamConditions PASS
Check-RandomSlotFactions PASS · Check-PlaceholderArt PASS · CheckW3DFatal PASS
Check-DuplicateCameos FAIL (14 groups / 43 cells)   <-- art, not release
CheckShipHygiene FAIL (see above)                    <-- one real fix + one gate fix
CheckBigPayloads FAIL (tree ahead of pack)           <-- expected mid-wave
```

`CheckW3DFatal` is slow (it ran past 25 minutes in the background) but completed: **`RESULT: PASS`**.
No survivor from my first pass is left unverified.

---

## 6. WHAT I WOULD CUT, AND WHERE I WOULD FREEZE

**The tree is not a moving target in the abstract — it moved 141 files while I audited it.** At
03:08–03:22 audio-lead re-recorded ~130 `.wav` clips, added 2 `.mp3` tracks and `UkrMusic.ini`, and
art-director rewrote the three Zelenskyy portraits at 03:22:14 *seconds before* I read the tree. Two
`.bak`/`.mp3` gate changes landed in the same window. `v2.21-round6-baseline` was cut at 03:15 and
was already stale at 03:22.

**Deploying now would ship a half-written wave.** Worse, it would ship `VERSION.txt` describing an
archive that does not exist, and a `cwd` that is correct on the host by luck of history rather than
by the installer.

### Freeze point — hard rule

> **Freeze `mod\uk` when `CheckBigPayloads` reports 0 mismatches AND `CheckShipHygiene` reports 0
> failures, on a tree nobody has written to for 20 consecutive minutes. Not before.**
>
> In practice: audio-lead and art-director both report **"package closed"**, I take a
> `Version.ps1` snapshot, run `CheckBigPayloads` twice 20 minutes apart, and only if both are clean
> do I spend the 6 minutes on a release.

### What I would cut to get there

Cheapest-highest-value first. Every item below is a *smaller* mod that is *more* likely to work.

1. **CUT — the 8 new `ukr_port_*` cameos (and tonight's Zelenskyy rebuild).** They are wired into an
   unpacked `UkraineMappedImages.INI`, so they cannot half-land: either the INI and all 8 TGAs go
   together or none do. If art-director is not finished by the freeze, **revert
   `UkraineMappedImages.INI` to the archived copy and drop the 8 TGAs.** Cost: 8 cameos stay
   duplicate. Benefit: removes the only in-flight change to a 203-cell MappedImage table, which is
   the class of edit that has broken this project before. **This is my recommended cut if anything
   is still in flight at freeze.**
2. **CUT — `UKR_Theme.mp3` (3.0 MB).** Keep `UKR_Score.mp3` (497 KB). Music is the least
   head-turning element of the mod and the largest single new file. Cut the bigger one first.
3. **CUT — do NOT cut the ~130 re-recorded `.wav` clips.** These are already written and complete;
   they are the biggest *perceived* upgrade in the wave (Ukrainian unit voices vs GLA), and they are
   individually independent so they cannot partially fail. Ship them.
4. **CUT — `Check-DuplicateCameos`'s remaining 43 cells: not this release.** Chasing it is what
   would push the freeze past 08:00. It is a `FAIL` gate but **it is not wired into
   `DeployMod.ps1`**, so it does not block a ship. Be honest about it in the readme (it already is,
   at lines 211–216) rather than blocking on it.

### Minimum viable green release, in order

1. Delete `Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.pre-round6.bak`. *(30 s)*
2. Add `.mp3` to `CheckShipHygiene.ps1`'s `$allowedExt`. *(2 min, and it is a correctness fix)*
3. **Fix the installer** — add the 18-archive copy from `tools\Deploy-Mod.ps1:93-101` into
   `mod\dist-src\Install-UkraineMod.ps1`. **Without this, `dist` ships a broken installer no matter
   how green the gates are.** *(15 min incl. a sandbox re-run)*
4. **Reconcile the deploy scripts** — decide whether `Release.ps1` calls `DeployMod.ps1` or
   `Deploy-Mod.ps1`, and delete or rename the other. Two deploy paths that disagree on the
   shortcut argument string is how §3.1 happened. *(10 min)*
5. Run `Release.ps1 -Tag v2.22-<something> -Note "..."`. It will now regenerate `VERSION.txt`
   from the archive it just packed, which fixes §2.5 automatically.
6. Re-run the sandbox installer test (§3.1) and confirm `cwd` has **18 `.big`**. This is the one
   check that decides whether the evening works.

**Total ≈ 45 minutes of work, but only after the freeze.** If the freeze does not happen by 06:30,
ship what is already installed (`1512E1A6`) and hand-write nothing — it boots, it has 22 maps, and
the only thing lost is tonight's art and audio.

---

## 7. WHAT THE USER ACTUALLY DOES IN THE MORNING

**If §6 steps 1–6 land:**
1. Send each friend the **whole `UkraineMod` folder** zipped (907 MB), plus one line: *"unzip this
   into Documents\Command and Conquer Generals Zero Hour Data\ and use the shortcut inside."*
2. Both players launch from **"Generals - Ukraine"**. Do not launch `Generals.exe` directly.
3. Both pick **Twilight Flame**; host picks Ukraine, everyone picks a Ukraine general.
4. If a join fails with *"different version"*, compare `UkraineMod.big` **file size** —
   224,327,604 bytes.

**If §6 does not land:** ship the folder as-is (the host's install is verified working), accept GLA
cameos on 43 cells, and tell friends the AI is unreliable — which the readme already says.

**If a friend double-clicks `Install-UkraineMod.bat` from tonight's `dist`:** the game will die at
init and there will be no on-screen reason. Do not let that happen. **The installer in `mod\dist`
must not be distributed until §6 step 3 is done.**

---

## 8. THINGS I COULD NOT DETERMINE

Stated plainly rather than papered over:

1. **Whether a fresh install actually crashes.** I proved the installer produces `cwd` with 0
   `.big`, and I proved `InstallPath` is absent from the registry, and I read the source branch that
   makes CWD the only archive root. I did **not** launch the game to see the crash — qa-lead holds
   the lock and the brief forbids it. The chain is three verified facts, not one observed frame.
   **`SETCWD-WORKS.md` and `SETCWD-DOES-NOT-WORK.md` between them already contain an observed crash
   for exactly this configuration** ("an empty shadow folder loads zero archives and crashes at
   init"), so I am treating it as proven, but flagging the inference. I also closed the loop from the
   other side: populating that same sandbox `cwd` with the 18 archives produces the exact folder
   shape qa-lead measured as booting.
2. **`CheckW3DFatal`** — cleared. It runs very slowly (past 25 min here) but returned `PASS`. Worth
   noting because a slow gate is one people stop waiting for.
3. **Whether the 43 duplicate cameo cells look bad in game.** `Check-DuplicateCameos` is a byte
   comparison. Nobody has looked at a frame. That is criteria §2.4, still open.
4. **Whether the ~130 new `.wav` clips are intelligible.** They were written minutes ago; nobody has
   listened. `ukurb.wav` grew 133,652 → 139,634 B, which is consistent with a re-record, not proof.
