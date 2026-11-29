# AGENTS.md — MANDATORY PROJECT INSTRUCTIONS (read before your first action)

This file is loaded into **every** session, including every subagent, before any work starts.
It exists because subagents begin with empty context and were rediscovering the same traps.
Do not skip it. Do not "explore first".

## 0. Two things you must do before acting

1. **Load the `ukrmod-ops` skill.** It holds the standing rules, the tooling map, and the
   known-bug list. Every task brief in this project assumes you have read it.
2. **Read `mod\work\DISPATCH-DOCTRINE.md`** if you are going to spawn or coordinate agents.

If you were given a brief that conflicts with this file, **this file wins** and you must say so.

---

## 1. The traps that have each cost hours. Do not rediscover them.

**Harness — these masquerade as mod bugs:**
- **`-noshellmap` is REQUIRED** on this install. Without it the process exits by itself in 5–70 s
  (code −1, no crash file) regardless of content. This produced hours of "non-deterministic" results.
- **`BigPack.ps1` needs an ABSOLUTE `-OverlayDir`.** A relative one writes entry names like
  ` Project\mod\work\foo\...`, the overlay is silently ignored, and the game boots on **retail** —
  a false "BOOTED" that invalidated several bisects. Verify entry names before trusting any pack.
- **`Release-GameLease` (in `GameLock.ps1`) kills ANY running Generals process.** `QaCap.ps1`
  deliberately does not call it.
- **Only ONE agent may hold `Generals.exe` at a time.** Two launches produce intermittent,
  worthless verdicts. Static analysis parallelises freely; the game does not.

**Evidence — a green gate is not proof:**
- **`PrintWindow` returns a black D3D surface.** Always. Use `tools\QaCap.ps1` (`CopyFromScreen`).
- **A whole-frame hash difference is NOT freshness.** The debug HUD clock ticks on a frozen frame;
  116 "distinct" screenshots were once one frozen frame. Never capture while unfocused.
- **Never read a full screenshot into your own context.** A few exceed the request limit and kill the
  agent (33.6 MB incident). Analyse numerically; downscale; **one** image, never a directory.
- **Never read a `.dmp`** (387 MB). Grep it for strings.
- **Never byte-grep a `.big` to audit an INI.** `BigPack.ps1` packs `*.bak*` too, so a grep matches
  stale backups and you "find" corruption that was already fixed. Read the named entry instead.

**INI / engine semantics — these fail silently:**
- **A single unindented `End` closes an INI block early.** 42 of 49 `EvaEvent` blocks in `Eva.ini`
  were broken this way; it killed the game at init with **no file and no line** while all 13 gates
  said PASS. `CheckEvaBlocks.ps1` guards it. **Count block headers vs col-0 `End`s in any INI you edit.**
- **`RequiredScience` at object top level is NOT a ThingTemplate field** — it is a silent no-op.
  It must live inside `Prerequisites`.
- **`AcademyClassify` has exactly three legal values**: `ACT_NONE`, `ACT_UPGRADE_RADAR`,
  `ACT_SUPERPOWER`. `ACT_UPGRADE` is not one and throws at load.
- **`ReleaseCrashInfo.txt` names the BLOCK START, not the bad line.**

**PowerShell 5.1 — the tool lies instead of erroring:**
- **`.ps1` must be pure ASCII.** Cyrillic only via `[char]` codepoints.
- **Nested functions do not reliably see the enclosing script's variables.** Use `$script:` state or
  inline the logic. **A "fixed 0 files" no-op result is the tell.**
- **`$Matches` is overwritten by the NEXT `-match`.** Capture it into a local immediately, or a later
  regex in the same loop silently gives you the wrong name. (This bug was live in a real gate.)
- **Array CLI args arrive comma-joined** — normalise with `-split ','`.

---

## 2. The faction INI is now 69 files, not one

`Data\INI\Object\UkraineFaction.ini` was split into `Ukr-NNN_<Object>.ini` files
(`tools\SplitFactionIni.ps1`, reversible with `-Recombine`). **Filename order == original line
order**, and the split tool self-tests byte-identical round-trip.

- **Each object file is an independent write lane.** That is the point: do not serialise behind one
  writer for the whole faction.
- Read the faction through **`tools\IniSource.ps1`** (`Resolve-FactionIni` / `Read-FactionIni`).
  Do not hardcode either the old filename or a single file.
- **Never run a tool that assumes one file.** If you find one, fix it to use the resolver.

---

## 3. Write lanes — never write a lane you do not own

One writer per lane (`mod\work\ORG.md` §2.1). Violating this is a process failure and your output
is rejected at merge.

| Lane | File(s) | Owner |
|---|---|---|
| L1 | `Data\INI\Object\Ukr-NNN_*.ini` | **integrator** |
| L2/L3 | `CommandButton\*.ini`, `CommandSet\*.ini` | **integrator** |
| L4 | `Science\*.ini`, `Upgrade\*.ini` | gameplay proposes, integrator writes |
| L5 | `English\generals.csf` | **text-lead** |
| L6/L7 | `Art\W3D\UKR*`, `Art\Textures\ukr_*` | art agents (exclusive tag namespace) |
| L8 | `ControlBarScheme\*.ini`, new MappedImages | **art-director** |
| L9 | `Eva.ini`, `Voice.ini`, `Speech.ini`, `SoundEffects.ini` | **audio-lead** |
| L11 | `AIData\*.ini` | **gameplay** |

Only **integrator** writes L1/L2/L3. Only **qa-lead** launches the game. Only **release** deploys
and tags versions.

---

## 4. Definition of Done — "produced" is not "delivered"

An object is delivered only when **all** of these are true (`mod\work\ORG.md` §5.2):

1. Model(s) + textures exist and resolve (`CheckSubObjects`, `ValidateFaction`).
2. **Manifest merged** into the faction INI — not just sitting in `mod\work`.
3. Display name, tooltip and button cameo are Ukrainian, not GLA.
4. A screenshot in-game, **that someone actually looked at**.
5. A version tag exists.

Anything less is "produced". Reporting produced work as done is the single biggest reporting
failure in this project.

---

## 5. Evidence standard

- **A check that has never failed is not a check.** Add `-SelfTest` cases that inject a broken
  input and prove the rule fires. Report the self-test result.
- **No false positives on the retail tree.** If a rule fires on retail, the rule is wrong.
- **A reliable red is worth more than a tidy story.** "I could not determine this" is an acceptable,
  respected answer. A confident wrong conclusion is not — the team builds on it.
- **Headline first.** A 900-line report whose key finding is in §7 gets skimmed and missed.
- **Say which layer you rule out, and on what evidence.** Excluding a layer is as valuable as a find.

---

## 6. Do not ask the user to remember state

Bring a **decision with a recommendation and a one-line trade-off**, or a screenshot for visual
work. Never an open "what should I do?" — and never ask the user to find a file or recall a fact.
