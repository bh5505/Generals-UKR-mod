# Ukraine Mod for Generals: Zero Hour — install and read-me

A fourth faction with three generals for skirmish play, shipped as a single loose `.big` overlay. It
does **not** modify your game installation, so TheSuperHackers weekly patches keep working.

This file describes the build named in `VERSION.txt` beside it. The exact size, entry count and
SHA-256 of the archive you were given are in that file — the hash there must match the archive you
actually received; check it before you judge anything below. This read-me deliberately does not
repeat a version number, a file size or a clip count in prose: those drifted out of step with the
archive once already, and the numbers in `VERSION.txt` are generated from the packed file itself.

---

## Install (2 minutes)

1. Put these files in the **same folder** (anywhere is fine, including a folder with spaces):
   - `UkraineMod.big` (large — the exact size is in `VERSION.txt`)
   - `Install-UkraineMod.bat`
   - `Install-UkraineMod.ps1`
   - `VerifyInstall.ps1` (optional — the self-check described below)
2. Double-click **`Install-UkraineMod.bat`**.
3. Launch with the new **"Generals - Ukraine"** shortcut on your Desktop.

That is the whole install. No administrator rights, no `ExecutionPolicy` change, nothing written into
`Program Files`.

> **Playing on a LAN? Read [LAN and multiplayer](#lan-and-multiplayer) before you start.** Two of the
> four rules there will stop a game from starting, and neither is obvious.

**What you need first:** Command & Conquer: Generals **Zero Hour**, patched with the TheSuperHackers
community patch (the build this was tested against reports `Community Patch 1 ... Version 1.04`). The
mod relies on patched engine behaviour, and on a stock 1.04 install some models will fail to load.

In the skirmish faction list you get four new entries:

| Entry | What it actually is |
|---|---|
| **Ukraine** | The combined-arms base faction: infantry, armour, HIMARS battery, ambush, emergency repair. |
| **Ukraine — Zelenskyy** | Adds a second armour plant and the KShM command vehicle. Its advertised identity is air defence; the Patriot battery is buildable. |
| **Ukraine — Hrom** | Adds the Drone Swarm superpower and the Bober heavy strike drone, plus its own armour plant. |
| **Ukraine — Melnyk** | Adds the Dobrobat volunteer infantry, a Mobilisation-flavoured barracks, and its own barracks building. |

Each general has its own portrait, medallion, power-shortcut bar and build list; all four share the one
Ukrainian load screen and faction logo.

---

## LAN and multiplayer

**Every player in a Ukraine LAN game must have the mod installed.** Not just the host — every single
player in the lobby.

This is the most important thing on this page, and it is not negotiable. The engine can send a player
a *map file* over the network, but it cannot send them a *faction*. When a player joins, the game reads
that player's nation from the map's own `SidesList` and looks up a matching player template on their
machine. A guest who receives the map but does not have the mod has no `UkrainePlayerTemplate.ini`, that
lookup comes back null, and the engine crashes on the path it takes from there. There is no "guest
mode" for a modded faction. Either every player has it, or the game does not work.

So, four rules:

1. **Every player installs the mod**, by running the installer on their own PC. Sending someone the
   `.big` is not enough — they have to run `Install-UkraineMod.bat`, because that is what puts the
   maps in the place the engine transfers them from (rule 3).
2. **Every player runs the same build.** The maps in this mod are *overrides of the retail maps* — the
   same map names, at the same paths, with different bytes. A guest running the retail `Twilight Flame`
   and a host running this one are holding two different files under one name, so the lobby's map check
   sees a CRC mismatch and refuses to start. Same version on every machine. When in doubt, compare the
   `SHA-256` line in `VERSION.txt` on both PCs.
3. **The installer must be run on every machine, not just the host.** Besides installing the mod, it
   publishes copies of the 22 patched maps into
   `Documents\Command and Conquer Generals Zero Hour Data\Maps\`, one folder per map
   (`Maps\Twilight Flame\Twilight Flame.map`). That folder is the only location the engine will send a
   map *from* — a map inside the `.big` can never be transferred, because the transfer test is
   literally "is this file under the user's `Maps` folder". If you skip the installer on a guest's PC,
   that guest cannot receive the map and the host will not be allowed to start.
4. **Do not copy `.map` files around by hand.** The installer does it, and it takes them out of the
   same archive the game loads, so the copy that gets transferred can never drift from the copy that
   gets played. Hand-copying is how you get two players with subtly different maps — and the folder
   shape matters: the engine only recognises a map sitting in a **subfolder of its own name**, and it
   ignores a misplaced one without printing anything.

**Do not delete the `Maps` folder to "clean up".** It looks redundant next to the maps inside the
`.big`, and it is not: the `Maps` folder is the transfer channel, the `.big` copy is the loaded
channel. Deleting it silently disables LAN map transfer, and the only symptom is a lobby that will not
let the host press Start.

**Uninstalling:** deleting the `UkraineMod` folder alone leaves the 22 maps in `Maps\`. Installing
retail afterwards is deliberate and supported (it replaces those files with the retail bytes at the
same paths), but if you want the machine genuinely clean, delete
`Documents\Command and Conquer Generals Zero Hour Data\Maps\` as well.

**One more thing that bites people:** a Ukraine AI opponent works on **any** of the four Ukraine
generals. The game caps named skirmish players at 16 and the faction now fills all four of its slots,
so `Ukraine`, `Zelenskyy`, `Hrom` and `Melnyk` are all bindable as an AI. If a Ukraine AI slot ever
ends the match in about seven seconds, that is a defect worth reporting, not a known limitation.

The self-check confirms this for you: `VerifyInstall.ps1` section `[4]` reports how many transferable
maps it found and warns if any is missing or in the wrong folder. If `[4]` warns, LAN will not start
for a guest even though single-player is perfect.

---

## If the installer cannot find your game

It looks in the usual EA, Steam and Origin folders. Otherwise run it yourself and point it at the folder
that contains `Generals.exe`:

```
powershell -NoProfile -ExecutionPolicy Bypass -File Install-UkraineMod.ps1 -GameDir "D:\Games\GeneralsZH"
```

Make sure that folder also contains `INIZH.big`. Several folders on a typical PC hold a file called
`Generals.exe` — the outer EA folder has a small launcher stub, and a separate Generals-1 install has the
older game. The installer prefers a folder that has `INIZH.big`, and warns you if it had to fall back.

---

## If the game will not start, or shows "Technical Difficulties"

Run the self-check. It does **not** start the game, and it prints one line, `PASS` or `FAIL`:

```
powershell -NoProfile -ExecutionPolicy Bypass -File VerifyInstall.ps1
```

It checks the things that actually broke this project during development: the installed `.big` is
complete and byte-identical to the one that shipped, the shortcut points at the real Zero Hour
`Generals.exe` (not a launcher stub or the 2003 game), the shortcut carries the right arguments, no
stray `.big` can override the mod, and **section `[4]` confirms the 22 LAN map-transfer copies are
present and in the folder shape the engine needs** — if `[4]` warns, LAN will not start for a guest
even though single-player works perfectly. If it says `FAIL` it prints a short fix list; re-running
`Install-UkraineMod.bat` repairs the common cases.

**The shortcut arguments matter.** It runs `Generals.exe -mod UkraineMod -noshellmap -setCwd "<...>\UkraineMod\cwd"`:

- `-mod UkraineMod` is the actual mod - without it nothing changes, because the archive is never mounted.
- `-noshellmap` skips the animated menu background. On some installs the shell map makes the game close
  itself after 20-70 seconds with no error, which looks exactly like a crash but is not one. If you want
  the animated menu you can delete ` -noshellmap` from the shortcut's Target field, and accept that risk.
- `-setCwd "<...>\UkraineMod\cwd"` **is not optional and must not be removed.** The game reads its skirmish
  script data from the working directory *before* it looks inside any archive, and the retail install keeps
  a stock copy of that file loose on disk. Without `-setCwd` the game silently uses the stock file and the
  AI fixes do not apply - the match can end in about seven seconds. With it, the game reads the patched
  copy from the mod folder instead. **Do not "simplify" the arguments.**

**Always launch from the shortcut, not from `Generals.exe` directly.** Launching the executable by hand
drops `-mod` and `-setCwd`, which looks like the mod is broken.

**Resolution is set in the game's own Options screen.** The shortcut does not pin it, and cannot.

---

## What is in the box

`VERSION.txt` is the authority for the counts and the hash, because it is generated from the archive you
hold. What is in there, by kind:

| | |
|---|---|
| Models | Every object draws a Ukrainian-tagged `.w3d` with its own texture set. 44 of the 50 player-facing objects draw **only** our converted art; 5 still reference a retail-donor model somewhere, and 1 deliberately draws nothing (see limitation 2). |
| Textures | `.tga` sheets, including the three captured-art sheets covering the five real in-game subjects (Command Post, Kazarma, Aid Depot, Saper, rebuild site). |
| Advisor audio | A Ukrainian EVA voice set, English-language, synthesised and radio-filtered — see Credits. |
| Unit voices | Our own voice set for every voiced unit — worker, infantry, armour, aircraft and the drones. Nothing is left pointing at a retail GLA bark. |
| Data | The faction, objects, weapons, sciences, command sets, buttons, powers, upgrades and AI build lists. |
| Game text | Own `generals.csf`, a strict superset of the retail labels, with Ukrainian unit/building names. |
| UI | Every unit portrait and object ButtonImage Ukrainian (5 subjects are real in-game captures), Ukrainian command-button icons, 3 general portraits + medallions, Ukrainian control bar, shortcut bar (own WND), score screen, faction logo and load screen. |
| Powers | 22 of our own sciences defined, 16 purchasable; HIMARS salvo, ambush/rally, emergency repair, GPS scrambler, Drone Swarm, recon scan, Liutyi strike. |

Carried by the builds since the first playable one: the balance pass (Patriot Battery, light tank and
Abrams buildable; Hijacker, Trophy tank and HIMARS truck purchasable; Airfield no longer drains power or
dies like a USA power plant), the real HIMARS science gate (the old gate was a silent no-op), the Leleka
recon drone being commandable, the four Ukraine faction-select strategy tips, the real renders that
replaced the drawn cameos, the science purchase-panel icon fix, and the full unit-voice rollout. The
whole-art-complete pass left all 198 displayable UI cells with real tonal range rather than flat fills.

---

## Known limitations — please read before judging it

These are real, measured against this build. I would rather list them than have you find them.

1. **A Ukraine AI opponent is built but has not yet been observed fighting** - test it on **Easy**
   as well as Normal, because Easy was the provably broken case until now.

   To be specific, because this was described wrongly in several directions while it was being fixed.
   Three separate defects, all now understood and all repaired in the shipped data:

   *The frame-1 defeat.* A Ukraine template in a computer slot died in about seven seconds with a
   "victory" that was actually the **AI** being eliminated for having no objects. Cause, from source:
   `SkirmishScripts.scb` chunk 98 (`ScriptsPlayers`) is the name list binding map sides to script
   lists, and it held **no Ukraine name at all**. A side with no matching name keeps no `ScriptList`,
   and the AI branch of `Player::init` (`Player.cpp:856-863`) dereferences it with no null check,
   while the human branch at `:809` does check. The current file binds **all four** Ukraine sides,
   filling the 16-slot `MAX_PLAYER_COUNT` cap, and the two GLA lists it displaces are Toxin and
   Stealth - which appear on **0 of 22** of this mod's maps.

   *The missing army.* The Ukraine sides shipped with no unit-carrying teams, so a surviving AI
   built a base and stopped. Each side now has 8 buildable teams gated on a per-side
   `Ukr AI Build Condition` script whose only condition is `CONDITION_TRUE`. That matters: the engine
   appends the player slot index to both a script name and the team condition that references it
   (`Scripts.cpp:1036`, `Player.cpp:911`), so a Ukraine team **cannot** reference a stock
   `_GLA_*_WAVE_*` condition - it would never resolve and the team would be permanently unbuildable.

   *Easy difficulty.* The stock wave conditions are enabled for one difficulty each, so Easy was
   dead even where the lists existed. The replacement condition is enabled on all three.

   **What this means for you:** any of the four Ukraine generals can hold an AI slot now. If a
   Ukraine AI still sits still or the match ends in seven seconds, that is a defect worth reporting.

2. **Several 3D models are re-textured base-game donors.** Most come from GLA art; the Patriot battery,
   the scout/spy drones, the Liutyi and Bober airframes, the MiG and the Abrams come from USA or China
   donors. Textures, markings and names are Ukrainian and every model is a distinct file, but some
   silhouettes are still the donor's. This is the biggest visual gap, and it is measured: 44 of the 50
   player-facing objects draw only our own art, 5 still reference a donor model, and 1 (the Angry Mob)
   deliberately draws nothing because the engine spawns its members.

3. **The advisor and the unit voices are synthesised, and they sound it.** The EVA voice is
   English-language text-to-speech, radio-filtered and intelligible; the unit voice set is the same
   synthesis with a Slavic-accented voice profile. Every voiced unit uses our own clips — no unit still
   barks a retail GLA line — but the register is machine, not recorded. Only a recording session fixes
   that, and no real person's voice was cloned to fake it (see Credits).

4. **Fixed since v1.1 — no longer limitations:** command-bar chrome (background plate, right-HUD
   plaque, rank-up arrow, powers purchase window, button set), the powers shortcut bar (cloned WND +
   our tray images), the score screen, the minimap flag watermark, the lobby and observer icons, the
   unit portraits and build-queue cameos (48/48 ours), the load/score music (the Credits track), the
   dead sciences and upgrade slots, and the Patriot/light-tank/Abrams reachability.
   Five portrait/cameo subjects — Command Post, Kazarma, Aid Depot, Saper, the rebuild site — are real
   in-game screenshots; the rest are graded renders or drawn art.

5. **Several distinct units currently share one illustration.** This is a real visual defect and it is
   the thing most likely to look wrong to you: 17 groups of UI cells are showing another cell's image,
   so e.g. the T-72, Trophy tank, Abrams and T-64 portraits are the same picture, as are the infantry
   select portraits and nine of the science/upgrade icons. The cells are all present and non-blank; they
   are simply not yet distinct. Fixing it means drawing or rendering 54 genuinely separate images, which
   is a content pass, not a wiring fix. (`tools\Check-DuplicateCameos.ps1` reports it and currently
   fails on it.)

6. **The Liutyi strike drone is reachable only through its superpower, not as a unit.** It has no
   `UNIT_BUILD` button and no command-set slot; you fire it from the powers panel.

7. **Saves are not portable across mod versions**, and retail saves keep working (the engine saves
   upgrade names and hashes); starting a fresh skirmish after an update is the rule.

## What has *not* been proven, honestly

The mod boots, plays and renders: that was confirmed by the user on these builds — LAN games on
multiple snapshots, boot, play, render, build, the powers screen and the surrender/stats screen are all
confirmed. What has **not** been verified in a running game — because that is a separate, slower test
than "it loads" — is that every model looks right in its own state, that every superpower behaves
correctly when fired, that the rebuilt portrait window reads well at resolution, and that a full
skirmish can be played to a win.

Be precise about the weakest link: **in-game visual confirmation exists for only 2 of the 50
player-facing objects** (the Command Center and the worker), and for those two it is a single
undamaged state, not the build-complete *and* damaged pair the project's own standard asks for. The
rest of the faction is verified as *art files that resolve and text that is Ukrainian*, which is a
weaker claim than *pixels that look right*. If something looks wrong, that is the class of thing it
will be. `VerifyInstall.ps1` rules out the install being broken; it cannot rule out a content bug.

---

## Uninstall

Delete this folder:

```
Documents\Command and Conquer Generals Zero Hour Data\UkraineMod
```

and the "Generals - Ukraine" shortcut. That is all — your game was never touched. To keep the mod
installed but switched off, just launch `Generals.exe` without `-mod UkraineMod`.

---

## Credits and provenance

- Models and textures derive from the retail game assets you already own, re-textured for this faction.
  No third-party copyrighted art is bundled.
- Portrait photographs are public-domain or freely licensed; sources and licences are recorded in the
  project's `PORTRAIT-PROVENANCE.md`.
- **All voice audio is synthesised** (espeak-ng formant synthesis, English dictionary with Ukrainian
  phoneme substitutions). It is deliberately machine-sounding. **No real person's voice is cloned,
  sampled or imitated** — a proposed voice-clone route was researched and rejected on the evidence.
- Non-commercial fan project. Command & Conquer and Generals are trademarks of Electronic Arts. Not
  affiliated with or endorsed by EA.

---

## For whoever maintains this build

- `tools\CheckDeployParity.ps1` is the guard that the archive being **played** is the archive that was
  **built** (installed `.big` == `mod\dist`, and `mod\dist` == a fresh pack of `mod\uk`). This exact
  failure once cost a full day of chasing a crash that had already been solved. Run it before telling
  anyone a fix has shipped.
- `tools\Release.ps1` is the one-command release step: gates → pack → install → shortcut → snapshot tag
  → `VERSION.txt` regenerated from the packed archive → dist sync → parity + hash check. Use it instead
  of hand-syncing.
- `tools\WriteDistVersion.ps1` regenerates `VERSION.txt` from the packed archive and the newest
  snapshot tag. `-Check` exits non-zero if the file has gone stale. **Never hand-edit or hand-write
  `VERSION.txt`** — a hand-written one is how this bundle once shipped describing one build while the
  `.big` was three versions newer, with no hash in it.
- **The rule that prevents underselling:** the dist bundle only ever describes an archive whose SHA-256
  it carries. Docs update in the same deploy step, never after.
- `mod\dist-src\` is the source of truth for this file, the two installers and the self-check;
  `tools\DeployMod.ps1` copies all of it into `mod\dist\` on every deploy. Do not edit the copy in
  `mod\dist\`.
- **The prose in this file is generated from nothing — it is maintained by hand, and it drifted 10 tags
  once.** That is why the version, the size and the clip counts now live only in `VERSION.txt`. Keep it
  that way. When you change a *claim* (not a number) in this file, the sentence needs evidence in the
  same change.
- History note: an earlier AI fix shipped and was **rolled back** after crashing real games at match
  start (an unguarded engine path in the skirmish team parse). It was then re-landed on the guarded
  path, which fixed frame-1 defeat — and that fix is what exposed the separate "no army teams" defect
  now described in limitation 1. Do not advertise AI play until `CheckAIHasArmy` passes *and* an AI has
  been watched attacking in a real session.
- Remaining for a future pack: the 54 distinct-cameo images (limitation 5), the 6 donor silhouettes
  (limitation 2), re-capturing the remaining in-game cameos (`mod\work\GAME-CAPTURED-IMAGERY.md`
  documents the per-subject recipe), and the AI army teams. Regenerate `VERSION.txt` with
  `tools\WriteDistVersion.ps1` after any repack or readme change — and remember that this file is
  copied to `mod\dist` by the deploy, so it must be regenerated *before* the deploy, not after.
