# INTEGRATOR HANDOFF - v2.31-liutyi-fires, packed, NOT deployed

**Status: PACKED AND VERIFIED. Deploy is the `release` agent's step, deliberately not taken by me
(`AGENTS.md` §3: "Only **release** deploys and tags versions").**

Lane owners: L1/L2/L3 written by integrator. Nothing outside those lanes was touched.

---

## Headline

| | result |
|---|---|
| `CheckLiutyiFires` from the **tree** | `[FIRE-CAPABLE] Ukr-065_Ukr_Liutyi.ini Ukr_Liutyi (line 73)  L1=True L2=True L3=True` -> `RESULT: PASS` |
| `CheckLiutyiFires` from the **packed entry** | `[FIRE-CAPABLE] UkraineMod.big!Data\INI\Object\Ukr-065_Ukr_Liutyi.ini Ukr_Liutyi (line 73)  L1=True L2=True L3=True` -> `RESULT: PASS` |
| Gate suite after pack | **40 gates, 40 PASS, 0 FAIL, 0 ERRORED, 0 MISSING** -> `RESULT: PASS - all 40 gates green` |
| Pack | 1481 entries, 228,933,648 bytes, 0 bad entry names |
| dist SHA-256 | `8C614B518C8D733D52AF75B6CA225B5269C0BA49B5D9A9B74B6C9501DF236264` |

---

## 1. A defect in the Liutyi fix that no gate in the suite could see

The three-link fix was in the tree and `CheckLiutyiFires` said PASS. It was **also** about to ship a
load-time FATAL that would have killed the game at init with no file and no line.

**The defect.** The fix inserted `Behavior = HelixContain ModuleTag_09`. The object **already had**
`Behavior = CreateObjectDie ModuleTag_09` (it is in `mod\work\Liutyi-pre-gattling.ini.bak`, i.e.
pre-existing). Two modules, one tag.

**Why it is fatal.** `ThingTemplate.cpp:331-354` requires a module tag to be unique across one thing
template and throws `INI_INVALID_DATA` on collision. That is the bare-throw class this project has
paid for before: release builds `DEBUG_CRASH` on nothing useful and the dialog names no file.

**Why nothing caught it.** `CheckModuleSemantics.ps1` has the exact rule (`R3-duplicate-module-tag`,
severity FATAL). It is **not in `Run-GateSuite.ps1`'s 40**. So the suite was green on a tree with a
provable FATAL in it.

**The repair** (one line, tag only, no field changed):

```
-  Behavior = HelixContain ModuleTag_09
+  Behavior = HelixContain ModuleTag_Contain09
```

`CheckModuleSemantics` now: `LIVE: 0 FATAL, 0 WARN` / `RETAIL: 0 FATAL, 0 WARN` / `RESULT: PASS`.
Retail is clean on the rule, so the rule is right and the file was wrong.

**Cross-check against retail.** `AmericaAir.ini` (the donor) uses `HelixContain ModuleTag_09` and has
**no `CreateObjectDie` at all**, so retail never had to face the collision. Our object kept both.

---

## 2. What was merged, and the line counts

| lane | file | change |
|---|---|---|
| L1 | `Object\Ukr-065_Ukr_Liutyi.ini` | 1 line changed (module tag) + 2 comment lines |
| L2 | `CommandButton\UkraineHandwrittenButtons.ini` | 5 lines changed (`ButtonImage=`) |
| L8-adjacent | `MappedImages\HandCreated\UkraineMappedImages.INI` | +106 lines (5 new blocks + section comment) |
| L7 | `Art\Textures\ukr_upg_*.tga` | 5 new files, SHA-256 matched to source |

New textures, all **60x48, 32bpp, `desc 0x08`, TGA 2.0 footer present, transparent background**:

```
ukr_upg_field_repair.tga        11564 B   20BEFDDE0EE271EE...
ukr_upg_antidrone_netting.tga   11564 B   1AB942758D00BF5D...
ukr_upg_demolition_charges.tga  11564 B   4179A1C815492E30...
ukr_upg_kombat_atgm.tga         11538 B   F57804E05C9A51E9...
ukr_upg_capture_building.tga    11538 B   03CFFF64362C8377...
```

(The 26-byte difference between the 11564 and 11538 sets is the TGA 2.0 footer, verified as
`TRUEVISION-XFILE`, not a malformed header.)

**Five new MappedImage blocks**: `UkrUpgKombatAtgm`, `UkrUpgFieldRepair`, `UkrUpgAntiDroneNetting`,
`UkrUpgDemolitionCharges`, `UkrUpgCaptureBuilding` -- each `TextureWidth=60`, `TextureHeight=48`,
`Coords = Left:0 Top:0 Right:60 Bottom:48`.

**The five retail GLA names were NOT repointed.** Verified: `SSScorpionRocketBuild`, `SSTNT`,
`SSCaptureBuilding`, `SSJunkRepair`, `SUcamo` appear **zero** times as `ButtonImage` anywhere in the
Ukraine tree, so GLA's buttons are untouched.

**Header/End parity** after adding blocks: `MappedImage` headers = 208, column-0 `End` = 208, and those
are the only two column-0 token kinds in the file. `CheckBlockNesting` PASS.

---

## 3. Integration debt (the metric that matters, not the gate count)

```
MODELS PRODUCED   (mod\uk\Art\W3D)            463
MODELS REFERENCED (faction INI)               436
MODELS DEPLOYED   (in mod\dist\UkraineMod.big) 463

referenced but NOT deployed   : 0      <- this is the one that used to be 400
produced but NEVER referenced : 27
```

**27 orphan models, 2,552 KB, of which 15 files / 1,857 KB are Command Centre footprints.** They are
the donor `CCT`/`CCX` skin variants, superseded by `UkrCmdHQ*`/`UkrCmdHQEG*` (which are what
`Ukr-005/007/009/011` actually draw). Two more groups:

- `UKRC3LIUT_A`, `_A1`, `_A2` (3 files) - Liutyi attack-run states, unreferenced.
- the `_D` REALLYDAMAGED variants for `UKRL1TANK`, `UKRV1JEEP`, `UKRV1TECH`, `UKRV1VAN`,
  `UKRI1REBF`, `UKRI2VOLF`, `UKRBARRKSEG_RS`, `UKRARTTOWED`, `UKRBKX`.

These are **parked, not loaded** - the engine never reads an unreferenced `.w3d`. They cost archive
size, not correctness. Recommend parking them in `mod\work\` rather than shipping them, but that is a
`release`/`art-director` call, not mine.

---

## 4. Two Liutyi caveats a future owner must know (NOT fixed here - both need a model/C++ change)

**(a) The gunner's attach bone does not exist in our model.** Retail's gunner
(`SpectreGunshipGattlingCannon`) uses `AttachToBoneInContainer = CHASIS`. Our `UKRC3LIUTYI.w3d`
hierarchy contains **`C3CHASSIS`** and has **no `CHASIS` pivot**. If the container has no matching
bone the attachment cannot resolve. The howitzer does not depend on this bone; the gattling does.
`CheckLiutyiFires` passes L1/L2/L3 without testing bone names.

**(b) The howitzer and the gattling fire the same weapon.** `WeaponSet PRIMARY = Ukr_LiutyiStrikeWarhead`
**and** `HowitzerWeaponTemplate = Ukr_LiutyiStrikeWarhead`. Retail separates them
(`SpectreHowitzerGun` for the orbit, `SpectreGattlingGun` on the gunner). Worth a look before anyone
reports "the power now does full damage" on the strength of this fix alone.

---

## 5. What is still queued

`mod\work\queue\` holds two packages, both self-declaring **blocked**/**deferred**, so neither blocks a
freeze (verified via `Freeze-And-Pack` C3 PASS):

- `AUDIO-MUSIC-SCRIPT-L4.txt` - in-match music, `SkirmishScripts.scb` is not an L9 file. Status: blocked.
- `ROUND7-B3-E1.md` - two items, status: deferred.
  - **B3**: Zelenskyy cannot build `Ukr_GALightTank`. **I re-measured it this run and it is still live:
    `CheckAICommandSets.ps1` -> `RESULT: FAIL - 2 command-set gap(s)`, teams `teamUkrWave2FastZelenskyy`
    and `teamUkrWave2MixedZelenskyy`.** Needs `architect` sign-off (it spends a decoy slot).
  - **E1**: superweapon `InitiateSound = ScudStormInitiated` -> `AirRaidSiren`. Needs `audio-lead`.

Note for QA: `CheckAICommandSets` is **not** in the 40-gate suite. The 40/40 above is true and it does
not mean the AI build list is complete. 27 `Check*.ps1` gates exist outside the suite; 8 I sampled all
pass except this one.

---

## 6. What `release` must do next

1. `DeployMod.ps1` (it runs its own gates; do not pass `-SkipGates`).
2. Prove **installed == dist by SHA-256**. Right now they differ because I deliberately did not deploy:

```
installed (Documents\...\UkraineMod\UkraineMod.big) : D3C2A5222BE0F5A0AF561EB8FAB67EF524DD066FA439D7F451BCBC7D82758305
dist      (mod\dist\UkraineMod.big)                 : 8C614B518C8D733D52AF75B6CA225B5269C0BA49B5D9A9B74B6C9501DF236264
```

3. Regenerate `VERSION.txt` against the **final** bytes into both `dist-src` and `dist`.
4. `CheckDeployParity -SkipFreshPack`.
5. Release tag `v2.31-liutyi-fires` already carries the `Version.ps1` snapshot (1481 files,
   22,398 INI lines) - that is the rollback point, not a release tag.

**No screenshot exists for any of this.** Definition of Done item 4 is unmet: the Liutyi power and the
five upgrade icons have green gates and zero pixels. `qa-lead` owns `Generals.exe` and must capture
them.
