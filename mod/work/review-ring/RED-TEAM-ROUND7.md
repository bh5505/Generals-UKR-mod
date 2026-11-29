# RED TEAM - ROUND 7

**2026-11-29, ~08:10. Read-only adversarial review. No file edited, no game launched.**

---

## THE SINGLE MOST DAMNING FINDING

**The Ukraine script libraries hold ONE script each. GLA holds 320.**

`SkirmishScripts.scb`, chunk 1 `PlayerScriptsList`:

```
ScriptList[ 3] side='SkirmishGLA'             groups=30 loose=0 scripts=320
ScriptList[12] side='SkirmishUkraineHrom'     groups=0  loose=1 scripts=1
```

The entire Ukraine army - all 8 teams, all 4 activated teams - points at GLA script names
(`GLA Guard Base`, `GLA Attack Sequence Center`, `GLA Behavior: Attack Back Rush`), and the only
script in the Ukraine list is `Ukr AI Build Condition`. Every behaviour path in the engine is a
name lookup into `TheSidesList->getSideInfo(i)->getScriptList()`:

- `Team::updateState()` -> `runScript(m_scriptOnCreate)` -> `Script not defined` (observed, 4x)
- `Team::updateGenericScripts()` -> `getGenericScript()` -> lookup fails (silent)
- every attack/move order in the shipped code is issued from `ScriptActions.cpp`, i.e. **from the
  same library**

`GeneralsMD\Code\GameEngine\Source\GameLogic\System\GameLogicDispatch.cpp` and
`...\GameLogic\ScriptEngine\ScriptActions.cpp` are the ONLY emitters of `groupAttack*`,
`groupMoveToPosition`, `groupGuardPosition` for the AI. `GeneralsMD\...\GameLogic\AI\` contains
exactly two order calls, one of which (`AIPlayer.cpp:2833-2844`) is **commented out** and the other
(`AIPlayer.cpp:928`, `guardSupplyCenter`) is only reachable from `ScriptActions.cpp:6449`.

So: the AI builds units it cannot order, and the on-disk evidence agrees - `Generic script` message
count is **0 in all seven transcripts**. Not "the behaviour is wrong"; the behaviour code never ran.

**This is not as good as we think. Do not put "the AI builds a base, produces units and activates
army teams" in the release note as a positive.** The honest sentence is: *the AI's production
layer now works; its command layer is still empty.*

---

## CLAIM 1 - "The AI works" (8 -> 6, 4 activated, nine unit types)

**VERDICT: BROKEN** - and the reason is structural, not arithmetic.

### 1a. "activated" does not mean anything

`GeneralsMD\Code\GameEngine\Include\Common\Team.h:309`

```cpp
void setActive() {if (!m_active) { m_created = true; m_active = true;}}
```

Two booleans. That is the whole of `AIPlayer.cpp:2855`. The OnCreate script is not run there - it is
run one frame later by `Team::updateState()` (`GeneralsMD\...\Common\RTS\Team.cpp:1816-1818`), which
is why the log shows `team activated.` @1488 and `***Script not defined:***` @1489.

`ScriptEngine::runScript` on a miss (`GeneralsMD\...\GameLogic\ScriptEngine\ScriptEngine.cpp:6070-6073`)
appends a message and **returns**. It does not throw, retry, or fall back. The team then sits with
`m_active=true` and no script ever granted it an order.

**Is an activated-then-failed team functionally different from a never-activated one?** Yes, in one
respect that matters and one that does not:
- it now emits `1 already exist` instead of `Factory/tech missing` (saturated, not blocked), and its
  units stop being recruit-able by other teams;
- it does **not** get orders. So for the user, both look identical in the game: units standing still.

The claim that "activated" is progress is therefore true of the *bookkeeping* and false of the
*outcome*. Note `AI-WORKS.md:97-101` already admits this - "team activated does not mean the team
fought" - and then the title, the table and the release note all treat activation as the win.

### 1b. `1 already exist` = success signal  ->  THE CLAIMER IS RIGHT

`GeneralsMD\...\GameLogic\AI\AISkirmishPlayer.cpp:352-366`, verified:

```cpp
Bool AISkirmishPlayer::isAGoodIdeaToBuildTeam( TeamPrototype *proto ) {
    if (!proto->evaluateProductionCondition()) return false;
    if (proto->countTeamInstances() >= proto->getTemplateInfo()->m_maxInstances){
        str.format("Team %s not chosen - %d already exist.", proto->getName().str(), proto->countTeamInstances());
        return false;   // Max already built.
    }
```

So yes: `already exist` means the AI holds an instance and is declining a duplicate. The reversal is
correct, and reading it as rejection (qa-lead session 1) was wrong.

**One caveat that undercuts the conclusion anyway:** it means *an instance exists*, not *the instance
works*. A team stuck forever because its script is missing also emits `1 already exist`. So the line
discriminates "saturated" from "blocked" but says nothing about "engaged". With the script libraries
empty, all four "activated" teams fall into the stuck bucket and the metric cannot tell.

### 1c. The 8 -> 6 reconciliation -> CORRECT (reproduced independently)

```
$ for f in every transcript: count distinct teams emitting "Factory/tech missing or busy"

A12c-run-UKRAINE-full.txt          Factory=1296  distinct=8
a12b-pane-ukraine-verbatim.txt     Factory= 280  distinct=8
oracle-transcript.txt              Factory= 656  distinct=8
IB-RUN-messages.txt                Factory= 789  distinct=6
IB-RUN-pane-raw.txt                Factory= 248  distinct=6
IB-RUN-pane-raw2.txt               Factory= 636  distinct=6
IB2-reader-raw.txt                 Factory= 885  distinct=6
IB2-transcript-full.txt            Factory= 501  distinct=6
IB2-transcript-late.txt            Factory= 831  distinct=6
IB2-snapshot.txt                   Factory= 391  distinct=6
```

Every experiment transcript says 6; no transcript says 2; both baselines say 8. The six names are
identical everywhere. **The reconciliation is sound and the metric is the right one.** I could not
break it.

**But the "789 / 499" census is from ONE transcript.** `IB2-reader-raw.txt` gives 885 / 712, and
`IB-RUN-pane-raw.txt` gives 248 / 80. Those are the same experiment at different windows, so the
headline numbers in `AI-WORKS.md` are quoted from a single capture and should not be read as
"the census".

### 1d. "Nine unit types queued" -> **FALSE. Four.**

```
$ grep -o 'Queuing .* for' IB-RUN-messages.txt | group
Ukr_GATankScorpion      x13
Ukr_GAVehicleQuadCannon x 4
Ukr_GAVehicleTechnical  x 2
Ukr_GLAInfantryRebel    x 2
                       = 21, four types
```

All six transcripts agree: **4 distinct types, 21 instances.** "Nine distinct unit types" appears in
both `AI-WORKS.md:22` and `AI-RESULT-RECONCILED.md:69`. It is not supported by any grep I can write.
This is the one hard factual error in the headline - and it is in the sentence most likely to be
quoted.

### 1e. "Four teams activated" -> 4 in IB-RUN, **6 in IB2**

```
IB-RUN-messages : activated @1488, 2473, 6285, 8402        (4)
IB2-reader-raw  : activated @1488, 2473, 6285, 8402, 9790, 11259  (6)
```

`IB2-reader-raw.txt` shows `teamUkrGuardScreenHrom6 - team activated.` @9790 and
`teamUkrWave1VehiclesHrom6` @11259. `AI-WORKS.md:17-19` calls GuardScreen "BLOCKED, 158x, zero
progress" - true of IB-RUN, false of IB2. The per-team table was built from the **shorter** run and
presented as the result.

### 1f. Both "structures" were really three, and the CC is destroyed and rebuilt

`AISkirmishPlayer::adjustBuildList` (`GeneralsMD\...\GameLogic\AI\AISkirmishPlayer.cpp:977-982`)
finds the player's command centre, calls `onStructureUndone`, **destroys it**, then rebuilds it from
the build list. So the frame-0 log lines are the CC being re-created, not three independent
inst-constructs. The headline "both structures created at frame 0" undersells what happened and
misdescribes it.

---

## CLAIM 2 - "The armour fix is complete, all names resolve"

**VERDICT: PARTLY BROKEN.** The data is fine; the gate is blind.

### 2a. The gate never resolves a name -> CONFIRMED, and it is worse than stated

`tools\CheckVehicleArmor.ps1:78`

```powershell
$hasArmor = ($b.Body -match '(?m)^\s*ArmorSet')
if($hasArmor){ continue }
```

Presence of the keyword. I injected a bogus name in memory (no file edited):

```
injected Armor=NoSuchArmorAT_ALL -> findings=0 verdict=PASS
```

So `Armor = NoSuchArmorAT_ALL` passes. `INI::parseArmorTemplate`
(`Core\GameEngine\Source\Common\INI\INI.cpp:1261-1264`) assigns **null** on a miss and only
`DEBUG_CRASH`es - which is compiled out of the release build - so a typo is a silent 1.00x armour,
exactly the bug this gate was written to catch.

The `-SelfTest` is honest about *what it tests* (8/8 pass, 0 retail false positives) but **no self-test
case carries a bogus armour name**, so the blindness could not be found by the self-test.

### 2b. All four names DO resolve -> claim stands on the data

```
Armor UkrCagedTruckArmor   -> mod\uk\Data\INI\Armor\UkraineArmor.ini:14   DEFINED
Armor UkrCagedTankArmor    -> mod\uk\Data\INI\Armor\UkraineArmor.ini:60   DEFINED
Armor TruckArmor           -> mod\work\INIZH\Data\INI\Armor.ini:188       DEFINED
Armor TankArmor            -> mod\work\INIZH\Data\INI\Armor.ini:124       DEFINED
```

### 2c. "2 and 3 ArmorSet blocks" -> the brief's numbers are wrong, and one really is dead

```
Ukr_GATankScorpion   : 2 ArmorSets - Conditions=None (TankArmor), Conditions=PLAYER_UPGRADE (UkrCagedTankArmor)
Ukr_GAVehicleBombTruck: 3 ArmorSets - None (TruckArmor), PLAYER_UPGRADE (UkrCagedTruckArmor) x2
```

Scorpion's **two** are the legal conditional pattern (it is `UkrCagedTankArmor`, not
`UpgradedTankArmor`; my first grep truncated the block and misread it). **No dead data.**

BombTruck's two `PLAYER_UPGRADE` blocks are **byte-identical** - ukr file lines 66-70 and 345-349,
both `Armor = UkrCagedTruckArmor`, `DamageFX = TruckDamageFX`. The second is genuinely redundant.
It also carries **two** `ArmorUpgrade` modules for the same trigger (`ModuleTag_UkrCageB` line 73,
`ModuleTag_BombTruckCages` line 341); `ArmorUpgrade::upgradeImplementation`
(`GeneralsMD\...\Object\Upgrade\ArmorUpgrade.cpp:87-98`) just calls `setArmorSetFlag(...)`, which is
idempotent - so the second module is a no-op.

### 2d. Is a second unconditional ArmorSet ignored, or an error? -> **silent append, first wins on ties**

`Core\GameEngine\Source\Common\Thing\ThingTemplate.cpp:924-949`

```cpp
void ThingTemplate::parseArmorTemplateSet( INI* ini, void *instance, ... ) {
    ...
    ArmorTemplateSet ws; ws.parseArmorTemplateSet(ini);
#if defined(RTS_DEBUG)
        ... if (it->getNthConditionsYes(0) == ws.getNthConditionsYes(0))
                DEBUG_CRASH(("dup armorset condition in %s",self->getName().str()));
#endif
    self->m_armorTemplateSets.push_back(ws);   // ALWAYS appended
```

So: **it always parses and always appends. The duplicate check is `#if defined(RTS_DEBUG)` only.**
In the release build there is no error, no log, no assert. Selection is by
`SparseMatchFinder::findBestInfoSlow` (`GeneralsMD\Code\GameEngine\Include\Common\SparseMatchFinder.h:160-170`),
which iterates in order and only replaces on a **strictly better** score - so on an exact tie the
**first** entry wins and the later one is dead data. Answer to the question asked: *silently ignored*,
not an error.

**What would change my mind:** a gate that resolves `Armor =` through the armour store and self-tests
with a bogus name. That single grep would make 2a real.

---

## CLAIM 3 - "The duplicate cameo gate passes, one deliberate decoy allowed"

**VERDICT: BROKEN AS A GATE.** The number is real; the gate cannot fail.

```
$ python tools\Check-DuplicateCameos.ps1 -SkipFreshPack
   in-scope cells checked: 199   distinct images: 198
RESULT: PASS - every cell shows a different image (1 deliberate decoy duplicate(s) allowed)
```
Reproduced exactly. But:

```
$ tools\Check-DuplicateCameos.ps1 -SkipFreshPack -MinColours 256
   in-scope cells checked: 0   distinct images: 0
   excluded from the check (below 256 colours, still shipped): 199
RESULT: PASS - every cell shows a different image        <-- EXIT 0
```

```
$ tools\Check-DuplicateCameos.ps1 -SkipFreshPack -MinColours 199
   in-scope cells checked: 10   distinct images: 10
   excluded: 189
RESULT: PASS                                            <-- EXIT 0
```

**A gate that checks zero cells reports PASS with exit 0.** The coverage warning at
`tools\Check-DuplicateCameos.ps1:132-135` prints the excluded set but never fails on it - so the
exact failure mode the comment says it was written to prevent ("those cells fell below MinColours and
simply VANISHED from this gate, which under-reported the damage") is still live. It is now
*visible* but not *fatal*.

**The self-test does not test the gate.** `Check-DuplicateCameos.ps1:50-88` exercises `Get-CellHash`
only - three synthetic cells and a hash comparison. It never touches `$allowedPairs`,
`Test-AllowedPair`, the `MinColours` floor, or the parser. A self-test that passes is not evidence.

### The allowance, and how it widens

`Check-DuplicateCameos.ps1:143-148` - four hardcoded pairs:

```powershell
$allowedPairs = @(
  @('UkrSUScudLauncher','UkrSUInflatableHimars'),
  @('UkrSUScorpion','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUScorpion'))
```

and `:155-166` - a group is tolerated only if **every pair inside it** is allowed. So:
- **Yes, it can be widened** - one line, no reviewer-visible signal, and the PASS string becomes
  "(N deliberate decoy duplicate(s) allowed)" which reads as a growing feature.
- A 4-cell group where all six pairs are on the list would pass as one "allowed" group. The pair-wise
  rule is not the same as a cell-count cap.
- The `UkrSUMarauder` pairs are already an admission that the decoy may share art with *two*
  different real units - the "decoy" story is being stretched to cover a 3-cell group.

---

## CLAIM 4 - "The archive is correct: v2.24a, CheckBigPayloads 0 mismatched"

**VERDICT: BROKEN right now, measured live.**

I ran the actual gate twice, ten minutes apart, against what is installed. Same command, same bytes
of tool, different answer:

```
08:0x  === CheckBigPayloads summary ===
       compared to source   : 1476
       byte-identical       : 1476
       MISMATCHED PAYLOADS  : 0
       RESULT: PASS

08:11  === CheckBigPayloads summary ===
       entries in archive   : 1476
       compared to source   : 1476
       byte-identical       : 1475
       NOT IN SOURCE TREE   : 0
       MISMATCHED PAYLOADS  : 1
          SIZE  Data\English\generals.csf  archive=980413 source=980447
       RESULT: FAIL
```

Cause: `mod\uk\Data\English\generals.csf` was rewritten at 07:48, **2 h after** the 05:49 pack.
The archive is one text revision behind:

```
CONTROLBAR:ToolTipUkrArmory   archive: "...T-72, T-64, Shilka, Leopard 2A4. The M142 joins them once HIMARS Delivery lands."
                              live   : "Armour Plant - builds and repairs vehicles. Each general's plant differs..."
GUI:UkrFeaturesUkraine        archive: "Drones and deep strike"
                              live   : "Drones and donated armour"
(6 labels differ in total)
```

So the answer to "is the archive correct?" is **no, not as of this review** - and the check itself
flips verdict without anyone touching the archive, which means *it is not a stable gate: it is a race
between the packer and every L5/L8 writer*.

### DeployMod repacks from the live tree -> CONFIRMED, and that is what happened

```
tools\DeployMod.ps1:12    $ov = Join-Path $w 'mod\uk'
tools\DeployMod.ps1:366   & tools\BigPack.ps1 -OutPath $big -OverlayDir $ov
```

Unconditional, no snapshot, no verify-then-install. The CSF drift above is exactly the failure class
release warned about, firing today. `-SkipGates` is the only guard and it is opt-out, not opt-in.

### "v2.24a is shipped" -> FALSE. v2.25a is installed.

```
$ cat mod\dist\VERSION.txt
Tag        : v2.25a-initiallybuilt-experiment
Summary    : EXPERIMENT BUILD - one confirming run, NOT the artifact of record (v2.24a-debugai-off remains shipped)
SHA-256    : E42C07C638803D30840B7654C9EBA698D2B3B2F6F76D89E2271FDAE160C717BE
NOTE: archive was packed 1 min BEFORE the tag ... so this tag describes a NEWER tree than these bytes

$ sha256 dist\UkraineMod.big      = E42C07C6...C717BE
$ sha256 <userData>\UkraineMod\UkraineMod.big = E42C07C6...C717BE
```

dist and install agree byte-for-byte. But the only install present **is the experiment build**, and
VERSION.TXT still says v2.24a is what ships. Anyone reading the doc and then playing gets a different
binary than the doc names.

**Where the install actually lives** (the brief's own trap): `UkraineMod.big` is **not** in
`C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\`. It is
`C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\UkraineMod.big`,
loaded via `-mod UkraineMod` resolved against `getPath_UserData()`
(`Core\GameEngine\Source\Common\CommandLine.cpp:1091-1126`). Correct, but "verify against what is
installed" must be checked at the **userData** path; a check of the install dir would have reported
"not installed" and a check of `dist` would have reported a clean tree.

Also present in the shadow cwd and **live**: `Data\INI\AIData\UkraineAIData.ini` (with
`InitiallyBuilt = Yes`, lines 359/380) and `Data\INI\GameData.ini` with `DebugAI = No` (line 66,
correctly off). Those loose files shadow the archive, so the initially-built experiment is **in the
install**, not just in the tree.

---

## CLAIM 5 - `InitiallyBuilt = Yes`

**VERDICT: the premise is mostly wrong (good news), and there is a real balance hazard (bad news).**

### 5a. "No shipped data has ever exercised the Yes branch" -> FALSE

`GeneralsMD\...\GameLogic\AI\AISkirmishPlayer.cpp:1000`

```cpp
if (tTemplate && tTemplate->isKindOf(KINDOF_COMMANDCENTER)) {
    foundInBuildList = true;
    buildPos = *cur->getLocation();
    cur->setInitiallyBuilt(true);        // <-- unconditional
}
```

`adjustBuildList` sets `InitiallyBuilt = true` on the command-centre entry **on every skirmish match**,
before `newMap()` reads it. So the `Yes` branch runs constantly; only the *INI spelling* of it is new.
That materially reduces the risk of the experiment (the code path is well travelled) and should be
recorded, because it is the opposite of what the brief assumed.

### 5b. `duplicate()` preserves it, `xfer()` serialises it -> CONFIRMED

- `Core\GameEngine\Source\GameLogic\Map\SidesList.cpp:992-1010` `BuildListInfo::duplicate()` is a
  plain `*first = *this` struct copy -> preserves the flag. (Note: it copies `m_objectID` too, which
  is a latent aliasing bug, not a blocker.)
- `SidesList.cpp:1036` `xfer->xferBool(&m_isInitiallyBuilt)` -> serialised, in file version 2.
- Editor: `SidesList.cpp:976` parses it; `BuildList.cpp:775` writes `InitiallyBuilt = Yes`; and
  `wbview3d.cpp:1176` `if (!BuildListTool::isActive() && !pBuild->isInitiallyBuilt())` - the editor
  refuses to place/move a build-list object unless it is flagged, so the flag has editor meaning that
  the INI path now shares. Fine.

### 5c. Save/load does not double-build -> SAFE

`GeneralsMD\...\GameLogic\System\GameLogic.cpp:2139-2140`

```cpp
// final step, run newMap for all players
if( loadingSaveGame == FALSE )
    ThePlayerList->newMap();
```

A load skips `newMap()` entirely, so the `InitiallyBuilt` structures are restored from the save, not
re-built. No double-spawn. This was a plausible disaster and it is not one.

### 5d. Does the AI account the structure as its own? -> YES, fully

`AIPlayer::buildStructureNow` (`GeneralsMD\...\GameLogic\AI\AIPlayer.cpp:456-511`) calls
`buildObjectNow(..., m_player)` with `m_player` as owner, then sets `info->setObjectID(bldg->getID())`
and `setObjectTimestamp(getFrame()+1)`. `findFactory` (`AIPlayer.cpp:1449-1479`) walks the build list
by `getObjectID()`, checks `getControllingPlayer() == m_player`, and skips
`OBJECT_STATUS_UNDER_CONSTRUCTION` - which `buildStructureNow` explicitly clears (`:480`). So the
structure is owned, on the build list, and usable as a factory in the same frame. **This part stands.**

### 5e. **THE REAL HAZARD: `InitiallyBuilt` builds for free.**

`AIPlayer::buildStructureNow` contains no money handling at all:

```
$ select-String AIPlayer.cpp:451-512 -Pattern withdraw|countMoney|calcCost  -> (nothing)
```

Compare `doBaseBuilding` (`AIPlayer.cpp:822-832`), the normal path:

```cpp
Int cost = bldgPlan->calcCostToBuild( m_player );
if (m_player->getMoney()->countMoney() >= cost) {
    m_player->getMoney()->withdraw( cost );
    bldg = buildStructureNow(bldgPlan, info);
```

The `newMap()` / `InitiallyBuilt` path (`AISkirmishPlayer.cpp:1103-1104` -> `buildStructureNow`)
**withdraws nothing**. So the experiment hands the AI:

```
Ukr_Hrom_GLAArmsDealer  BuildCost = 2500      -> free
Ukr_GLABarracks         BuildCost =  500      -> free
                                             = 3000 credits, at frame 0
```

That is 30% of a $10,000 start, gifted, in the shipped build. If this experiment survives into a
release it is a silent AI economy cheat - and it lands in the same transcript the "AI works" claim is
built on, so **the result may be partly bought rather than earned.** I cannot separate the two with
the evidence on disk (one run, no cost-control arm).

### 5f. `Rebuilds = -1` -> **cannot determine**, and the comment is unverified

`Core\GameEngine\Include\GameLogic\SidesList.h:262` `enum {UNLIMITED_REBUILDS=0xFFFFFFFF};` against
`UnsignedInt m_numRebuilds;`. `isBuildable()` (line 383-386) is
`getNumRebuilds() > 0 || getNumRebuilds() == UNLIMITED_REBUILDS`. The INI comment claims `-1` means
unlimited. Whether the reader yields `0xFFFFFFFF` (fine) or `0` (Arms Dealer never rebuilds) depends
on how `INI` parses a negative into an unsigned field - I did not run it and **will not guess**.
This is a one-line live question for qa-lead and it decides whether the temporary driver leaves the
6 blocked teams permanently unreachable, which is the exact thing the comment says it is preventing.

---

## THINGS THAT WOULD EMBARRASS US IN FRONT OF FRIENDS

1. **`mod\dist\VERSION.txt` says an experiment build is "NOT the artifact of record" and that
   v2.24a "remains shipped" - and the experiment build is the only thing installed.**

2. **`Ukr_GAVehicleBombTruck` has 3 `ArmorSet` blocks and 2 `ArmorUpgrade` modules for one
   upgrade.** It works, and that is the problem: nothing flags it, so the next agent will copy it.

3. **`CheckBigPayloads` is a moving target.** It PASSes and FAILs against the same archive depending
   on whether a teammate is mid-edit. A gate whose verdict depends on the clock is not a gate.

4. **`DumpScbScripts.ps1` cannot parse the shipped `.scb`** - it throws
   `unknown value type 48 at 3821`. The script-audit tool, on the file it exists to audit. (I used
   `mod\work\aitest\DumpScb.ps1` instead, which parses fine.)

5. **Three documents, three framings of one run.** `AI-WORKS.md` ("five of eight teams, four
   activated"), `AI-RESULT-RECONCILED.md` ("two of eight clear the factory gate, six still cannot
   start"), `AI-ARMY-TEAMS.md` ("proven to the source line"). Only the third is right about what has
   been proven. The title of the first is what will get quoted.

6. **`AI-WORKS.md` and `AI-RESULT-RECONCILED.md` both contain "nine distinct unit types".** Four.

---

## WHAT I RULE OUT, AND ON WHAT EVIDENCE

- **The `-mod` overlay is not being silently ignored.** Installed userData `UkraineMod.big` SHA-256
  equals `dist` equals `VERSION.txt` (`E42C07C6...C717BE`), and the loose
  `cwd\Data\INI\AIData\UkraineAIData.ini` is byte-identical to the tree. The experiment is really
  being read.
- **The side-demotion bug is fixed.** The log shows `teamSkirmishUkraineHrom6 - creating team
  instance` and `player1 purchases from SkillSet2 SCIENCE_UkrRecon` - a Ukraine-side AI player with
  a skill set. `AI-BUG.md`'s root cause is genuinely resolved.
- **`InitiallyBuilt` does not double-spawn on load** (`GameLogic.cpp:2139`).
- **`duplicate()` and `xfer()` do preserve/serialise the flag** (both source-read).
- **All four armour names resolve** (all four greps).
- **The 8 -> 6 metric and the six team names** (reproduced in all 10 transcripts).

## WHAT I CANNOT DETERMINE

- Whether the AI **fought**. No capture, no `Generic script` message, no attack line. With the script
  libraries at 1 script, I believe it did not - but "the code path is empty" is stronger evidence than
  "the units never moved", and neither is a screenshot.
- The exact value `Rebuilds = -1` parses to (5f). One line, one launch, qa-lead's call.
- Whether the `InitiallyBuilt` free-build materially inflated the production numbers (5e). Would need
  a cost-controlled arm.

---

## THE HONEST RELEASE NOTE (drop-in replacement)

> **The Ukraine AI's production layer now works and its command layer is still empty.** An AI set to
> a Ukraine side gets a real `AIPlayer`, builds a base, and queues infantry, tanks, AA and transport
> (4 unit types, 21 instances). Six of eight army teams still cannot start - at least one because
> Hrom's Arms Dealer command set has no Light Tank button. **The teams that do activate cannot be
> given an order:** `SkirmishScripts.scb` gives each Ukraine side **one** script where GLA has 320,
> so every `OnCreate`, every generic behaviour hook and every attack/move action resolves to nothing.
> In game, expect a base and units that stand still. This is a large improvement over "nothing at all"
> and it is not yet an opponent.

Line-by-line this is defensible and it is the version that survives a friend loading it.

---
---

# CORRECTION - appended after the background file scan completed

**I was wrong about the 8 -> 2 metric. I am recording it in full rather than editing the text above,
because the above is what I actually concluded and the team needs to see which of my claims to
doubt.**

## What I got wrong

In Claim 1e I wrote that the reconciliation's rejection of "8 -> 2 PASS" was sound. **It was not.**
I reproduced the union (`ever blocked`) and reported 6; I never computed the **converged** set. Those
are different numbers and only one of them is the experiment's target.

`mod\work\qa\Test-InitiallyBuiltOracle.ps1` already draws exactly this distinction
(`BlockedLast` vs `GenuinelyBlocked`), was written before my review, and I did not read it until a
background scan surfaced it. That is my error, not the team's.

## The converged series - measured, 203 poll ticks, `IB2-reader-raw.txt`

```
2 6 6 6 ... 6 2 5 5 ... 5 6 6 6 2 5 ... 5 2 4 4 ... 4 5 ... 5 2 4 ... 4 2 3 ... 3 4 ... 4 2 2 2 2 ... 2
```

```
min=2  max=6  distinct values seen: 2, 3, 4, 5, 6
```

Monotone staircase down from 6 (all eight teams polled) to **2**, and the final 2 **holds for the
last ~30 poll ticks to frame 11,275**. The transient 2s early on are the frames before every team has
been polled. So:

- **8 -> 2 is the correct metric on the correct quantity.**
- **q&a-lead's original "8 -> 2 PASS" was right**, and my endorsement of its retraction was wrong.
- `AI-RESULT-RECONCILED.md`'s "8 -> 6" is the **union over the run**, which by construction
  overstates the defect (a team blocked once early, then given a producer, stays in the union).

## The surviving two, and why that is a real result

```
Wave2Fast / Wave2Mixed  'starting team build' lines = 0 in ALL FIVE transcripts
```

The two teams still blocked at convergence are the only two that **never start a build in any run**.
That is internally consistent and independently confirms the 8 -> 2 reading from a different line
type. And the mechanism is static-proven (`QA-INITIALLYBUILT-RUN.md` section 4):

- `Ukr_Hrom_GLAArmsDealerCommandSet` has **no LightTank slot** (slot 3 is assigned twice, last-wins
  - that is a real INI defect).
- `Ukr_GLAInfantryRPGTrooper` needs `Ukr_GLATunnelNetwork`, and both Tunnels in the Hrom build list
  are `AutomaticallyBuild = No` with `Queueing building = 0`, so it is never built.

## Three other things in that report I must credit, because they beat my checks

1. **`Test-InitiallyBuiltOracle.ps1 -SelfTest` = 9/9**, and the cases are the ones that matter:
   dozer-completion rejected, empty transcript rejected, garbage rejected, and **"USA AI, perfect
   PASS shape (must be refused) -> WRONG-FACTION"**. On the real transcript it returns
   `VERDICT: PASS`, `converged=2`, naming the two survivors. Unlike three of the five gates I broke
   tonight, **this one has been shown to fail.**

2. **`CheckBigPayloads` was proven non-vacuous** by flipping one byte in a copy of the archive and
   watching it go `MISMATCHED PAYLOADS : 1 / RESULT: FAIL`. I only ever ran it on the real tree, so I
   could not distinguish "correct" from "cannot fail". Credit where due - and note this means my
   Claim 4 finding stands *and* the gate is trustworthy; the drift I found is real, not a tool bug.

3. **The archive provenance was verified the right way** - the named entry extracted and hashed
   (`off=18452992 size=18799 sha=09FD197F...`), matching tree and shadow. Not a byte-grep.
   **This independently reproduces my Claim 4 conclusion** that the overlay is genuinely loaded.

## What survives unchanged, and it is the part that matters for the release note

The **8 -> 2 production result is real.** What is still unsupported is the step after it:

- all four Ukraine `ScriptList`s contain **1 script** vs GLA's **320** (`DumpScb.ps1 -ScriptNames`,
  re-run against the live file today);
- **`Generic script` count = 0 in all seven transcripts** - the behaviour hooks never fire;
- every attack/move/guard order in the shipped code is emitted from `ScriptActions.cpp`, i.e. from
  the library that is empty for Ukraine;
- `teamExecutesActionsOnCreate = 0` on all eight teams, and the only AI-side order call that is not
  script-driven (`AIPlayer.cpp:2833-2844`) is commented out.

So the corrected sentence is:

> **The AI now BUILDS. It does not yet FIGHT.**

8 -> 2 is a genuine, measured, convergence-held result on the production axis - six of eight teams
reach `starting team build`, four unit types are queued, and the two survivors have named,
statically-proven causes (no LightTank button; no TunnelNetwork). That is real progress and it is the
first good news on this question in twelve cycles. It is also not an opponent: the teams that
activate cannot be given an order, because their script library is one script wide.

**Revised release note - this supersedes the one above:**

> **The Ukraine AI's production layer now works.** Six of eight army teams reach `starting team
> build` and queue infantry, tanks, AA and transport (4 unit types, 25 instances). The last two are
> blocked by a missing Light Tank button in Hrom's Arms Dealer command set (slot 3 is assigned
> twice) and a Tunnel Network that is never auto-built. **What it cannot yet do is fight:** each
> Ukraine side's script list holds one script where GLA holds 320, so no team OnCreate, behaviour
> hook or attack order resolves. In game: a base, units, and no orders.

## Should the 8 -> 2 number go in the release note?

**Yes, with the scope stated.** "Blocked army teams fell 8 -> 2 and held" is defensible and measured.
"Five of eight teams engage; four activate" is not - activation is a two-boolean flag whose script
then fails, and no evidence on disk shows an activated team doing anything.
