# AUDIO-LEAD — D7 ENGLISH SETTLEMENT

**Audio Lead report, 2026-11-29.** Lane L9 (`Eva.ini`, `Voice.ini`, `Speech.ini`, `SoundEffects.ini`).

---

# HEADLINE

| | |
|---|---|
| **Revert** | **VERIFIED BYTE-EXACT, 5/5.** SHA-256 against `mod\work\audio\pre-grok-eva\` — zero mismatches. |
| **`CheckEvaBlocks` diff** | Delivered and **proven**, not just proposed. §4. |
| **But the revert is not live** | **`mod\dist\UkraineMod.big` still contains the Ukrainian set.** Probed and hashed, §1.3. Needs a redeploy by release. |

**Two things in the brief I have to correct, both of which would otherwise be inherited as fact:**

1. **"0.88× retail" is inverted.** 1.964 / 1.719 = **1.14× retail — 14 % ABOVE**, not 12 % below. §3.
2. **"sibilance, not a noise floor" is half-proven.** Burst concentration holds and is strong.
   Flatness sits *below* the tool's own fricative band, and there **is** a floor at −54.1 dBFS.
   The VAD ratio in the same probe is unreliable. §3.4.

Neither correction weakens the case for the five clips. Both would mislead the agent who inherits
this file.

---

## 1. The revert

### 1.1 What was installed, and what came back

The five Ukrainian-language clips were at `mod\uk\Data\Audio\Speech\English\`, stamped 10:49:05.
Restored from `mod\work\audio\pre-grok-eva\` (the espeak English set, 27 Nov 14:04).

| clip | restored SHA-256 | vs backup |
|---|---|---|
| `EvaUkr_BaseUnderAttack.wav` | `151C41E4…B7025C` | **BYTE-EXACT** |
| `EvaUkr_BuildingLost.wav` | `90E81414…58793C` | **BYTE-EXACT** |
| `EvaUkr_GeneralLevelUp.wav` | `245985F3…EF2A27` | **BYTE-EXACT** |
| `EvaUkr_InsufficientFunds.wav` | `EEEC291B…9416 17` | **BYTE-EXACT** |
| `EvaUkr_UnitLost.wav` | `259FC31B…D0116A` | **BYTE-EXACT** |

Verified in both directions (installed → backup and backup → installed). Directory count still **43**.

**The backup was corroborated before I relied on it.** `pre-grok-eva\` is byte-identical to
`mod\work\audio\tts\en\`, which is the output the `ENGLISH-EVA.md` pipeline (A-18, 27 Nov) documents.
So the restore is not merely "matches some backup" — it matches the documented English set.

### 1.2 The Ukrainian five are kept, and are now single-sourced

Archived to **`mod\work\audio\grok-eva-ukrainian\`** (created this session). Hashes verified identical
to both the pre-revert installed files and `grok-eva-normalised\`.

**I copied rather than moved, deliberately.** `mod\work\audio\grok-eva-normalise.ps1`,
`-build.ps1`, `-final.ps1`, `-measure.ps1`, `-topend-proof.ps1` and `-floor-slope.ps1` all reference
`grok-eva-normalised\`. Moving it would have left six dangling references for no gain. There are now
two paths to one set of bytes, both hash-verified. The new path is the honest name; the old path still
works; nothing is broken.

### 1.3 ⚠ THE REVERT IS NOT PLAYER-VISIBLE YET

`UkraineMod.big` was built at **10:51:28** — two minutes *after* the 10:49 install. I extracted the
five entries from the archive and hashed them:

```
EvaUkr_BaseUnderAttack.wav         UKRAINIAN (wrong language)
EvaUkr_BuildingLost.wav            UKRAINIAN (wrong language)
EvaUkr_GeneralLevelUp.wav          UKRAINIAN (wrong language)
EvaUkr_InsufficientFunds.wav       UKRAINIAN (wrong language)
EvaUkr_UnitLost.wav                UKRAINIAN (wrong language)
```

Matching on filename and size would have been the trap here — the Ukrainian and espeak sets have
*different* sizes (51304 vs 49776 for `UnitLost`), but I hashed the extracted bytes anyway, because
size agreement is not byte agreement. **Anyone who installs `dist\` right now gets the wrong
language.** Required: `DeployMod.ps1` by release. That is outside my lane.

---

## 2. What else I changed

Exactly **6 files** differ from the pre-work snapshot `v2.29-pre-d7-english-revert`, all in lane L9.
Verified by full-tree hash comparison, not by memory:

```
CHANGED (6):
  Data\Audio\Speech\English\EvaUkr_BaseUnderAttack.wav
  Data\Audio\Speech\English\EvaUkr_BuildingLost.wav
  Data\Audio\Speech\English\EvaUkr_GeneralLevelUp.wav
  Data\Audio\Speech\English\EvaUkr_InsufficientFunds.wav
  Data\Audio\Speech\English\EvaUkr_UnitLost.wav
  Data\INI\Speech\EvaUkrainian.ini
ADDED (0)   REMOVED (0)
```

(`manifest.txt` appears only because it is the snapshot's own root metadata, not a tree file.)

**No other lane was touched.** I did not rename `EvaUkrainian.ini` and did not touch `Eva.ini`.

---

## 3. The measurement that survives — and two corrections

Written up durably at **`mod\work\audio\ENGLISH-EVA-TARGET.md`**, which is the file the English
re-delivery will be tested against.

### 3.1 Target

| metric | espeak (replaced) | Grok Ukrainian | **target for English five** |
|---|---|---|---|
| top end > 3.6 kHz, set mean | 0.182 % | **1.964 %** | **≥ 1.9 %** |
| ratio vs espeak | 1.0× | **10.77×** | **≥ 10×** |
| full-scale samples | 0 | **0** | **exactly 0** |
| peak % FS | 97.66 all five | 94.81–97.41 | 94–98 |
| burst concentration | 53.5–60.6 % | **89.7–94.5 %** | **≥ 85 %** |
| flatness, active frames | 0.049–0.093 | 0.226–0.317 | ≥ 0.20 |

I reproduced every one of these today rather than quoting them. The brief's 1.964 / 0.182 / 10.8×
are **correct** and I confirm them: 1.96376 % against 0.18228 %, ratio 10.77×.

### 3.2 Correction — "0.88× retail" is wrong

The retail GLA reference is **1.719 %** (277-clip mean, `AUDIO-LEAD-DORIAN.md` §5, reproducing round 7).

```
Grok       1.964 %
Retail     1.719 %
Grok/retail = 1.14x  -->  14% ABOVE retail
0.88 = retail/grok (1.719/1.964 = 0.875)  <-- inverted
```

The original sentence — *"0.88× retail, i.e. +1.2 dB ABOVE it"* — is self-contradictory: a value
below 1.0 cannot be above retail. **The correct claim is that the Grok set slightly exceeded the
retail announcer's top end.** A future agent aiming at 0.88 would deliberately ship a duller set
than the one already achieved.

**Honest caveat I owe you:** that 1.719 % is a *corpus* mean, diluted by quiet and short lines. The
one retail clip on disk, `egunitl.wav`, measures **3.2986 %**. So write it as a band, not a point:
the Grok set sits **between 0.60× and 1.14× of retail depending on the reference**. Every reading is
~10× better than espeak, which is the actual claim.

### 3.3 The procedure carries over unchanged

Crest-aware normalisation **+10 to +12 dB** to 94–98 % FS with no full-scale sample; soft-knee above
30000 ceiling 32000; sibling equalisation to 1.0000× spread. Source clips arrive at 36–42 % FS, which
is why the gain stage exists at all.

### 3.4 Correction — the "sibilance" claim is partly over-reached

I was asked to record that burst concentration and flatness prove sibilance and *not* a noise floor.
Two of four parts hold:

| claim | verdict |
|---|---|
| burst concentration 89.7–94.5 % shows HF in *short events* | **HOLDS — strongest result.** Hiss cannot do this. |
| flatness 0.226–0.317 ≫ espeak 0.049–0.093 | **HOLDS** — much less tonal than espeak. |
| "...therefore not a noise floor" | **DOES NOT HOLD.** Min frame is **−54.1 dBFS** on Grok vs **−180 dBFS** (true digital silence) on espeak. There *is* a floor; it is ~50 dB below peak. Say "the floor is quiet and does not carry the HF energy". |
| flatness proves *sibilance* | **DOES NOT HOLD ALONE.** The tool's own rubric is `0.4–0.7 = fricative/sibilant`, `< 0.3 = tonal`. 0.226–0.317 is below the fricative band. Burst is what carries the claim. |

**And do not quote the VAD ratio.** `grok-eva-topend-proof.ps1` returns **1.0** and **2.1** on
`GeneralLevelUp` and `BuildingLost` — values its own legend calls "hiss-like" — against 79× and 34,611×
elsewhere. The printed mean of 6,941× is an outlier artefact, not a measurement.

Use **burst** as the headline test. It is the one that would catch the failure mode we actually fear.

---

## 4. `CheckEvaBlocks.ps1` — the interface hole

### 4.1 The finding is confirmed, and it is silent

`-SelfTest` produces **byte-identical output to a plain run, exit 0**:

```
$ powershell -File tools\CheckEvaBlocks.ps1 -SelfTest
RESULT: PASS (no premature EvaEvent terminators)
EXITCODE=0            <-- indistinguishable from a plain run
```

This is worse than an error, because a CI job that invokes the gate with `-SelfTest` believes it has
proved the gate and has proved nothing.

**Mechanism — measured, not guessed.** The script declares `param([string]$File = ...)` with **no
`[CmdletBinding()]`**. I isolated the behaviour on a two-line probe:

```
param([string]$File = 'DEFAULT')
$ powershell -File t.ps1                    -> File = [DEFAULT]
$ powershell -File t.ps1 -SelfTest          -> File = [DEFAULT]   <-- silently DISCARDED
$ powershell -File t.ps1 -NonExistentParam  -> File = [DEFAULT]   <-- silently DISCARDED
$ powershell -File t.ps1 -F "xyz"           -> File = [xyz]        <-- prefix-matches -File
```

So without `[CmdletBinding()]`, **any unrecognised `-Name` token is silently thrown away** — it is
not bound positionally (a bogus token would have set `$File` and we would have seen `[SelfTest]` or
an error). `-SelfTest` is not a prefix of `-File`, matches nothing, and evaporates.

**This is a class of hole, not one script's bug:** every gate in `tools\` that lacks
`[CmdletBinding()]` will silently accept any misspelled or unsupported switch and report the same
result as a plain run. Adding `[CmdletBinding()]` converts the whole class into a hard error
("A parameter cannot be found that matches parameter name 'SelfTest'").

### 4.2 What the patch does

1. **Declares `[switch]$SelfTest`.** This is the entire interface hole.
2. **Extracts the detector into `Get-EvaPrematureEnd -Path -Show`**, so the self-test and the real run
   execute *the same code*. A self-test that reimplements the check proves nothing about the check.
3. **Injects the documented defect** into a temp file — a `SideSounds` group, a column-0 `End`, then a
   *second* `SideSounds` — and asserts exactly **1** hit.
4. **Adds a negative control** — a clean two-group `EvaEvent` — and asserts **0** hits, so a detector
   that fires on everything cannot pass.
5. **Prints per-case PASS/FAIL with the observed count, then `SELFTEST RESULT: PASS|FAIL`, and exits
   1 on failure.**

### 4.3 I proved it, three ways

```
=== plain run (live tree) ===      RESULT: PASS (no premature EvaEvent terminators)   exit=0
=== -SelfTest ===                  PASS A: injected column-0 End before SideSounds -> detected (1 hit)
                                   PASS B: clean two-group EvaEvent -> 0 hits (negative control)
                                   SELFTEST RESULT: PASS                                exit=0
```

**Mutation test — can the self-test actually fail?** I renamed the detector's regex `^SideSounds` →
`^ZZZSideSounds` in a throwaway copy:

```
FAIL A: injected defect got 0 hits, expected 1
SELFTEST RESULT: FAIL            exit=1
```

**A check that cannot fail is not a check, and this one can.**

**Real historical input.** `v0.4-eva-ukrainian\Data\INI\Eva.ini` now reports
**42 premature column-0 `End` lines** — reproducing the exact documented count, independently. The
patched gate flags v0.4–v0.13 as FAIL and the current tree as PASS. It separates the broken era from
the fixed one on real files, not just synthetic ones.

**Robustness:** self-test runs with a nonexistent `-File` (CI-portable); plain run on a file with no
`SideSounds` returns PASS; missing file returns `SKIP` as before. Pure ASCII, 69 lines.

### 4.4 The diff you asked for

The file is small, so this is the cleanest form — the full replacement. Note the historical header
comment block (lines 1–26 of the current file) is **preserved verbatim in the patch**; I have elided
it here for width and marked the elision.

```diff
-- tools\CheckEvaBlocks.ps1
+++ tools\CheckEvaBlocks.ps1  (patched)
@@
   # ... 26-line historical bug write-up, UNCHANGED ...
@@
-param(
-  [string]$File = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini'
-)
-$ErrorActionPreference = 'Stop'
-if (-not (Test-Path $File)) { 'RESULT: SKIP (no Eva.ini)'; exit 0 }
-
-$lines = [IO.File]::ReadAllLines($File)
-$problems = 0
-for ($i = 0; $i -lt $lines.Count; $i++) {
-  # A terminator at column 0 means "end of this EvaEvent".
-  if ($lines[$i] -match '^End\s*$') {
-    $j = $i + 1
-    while ($j -lt $lines.Count -and $lines[$j].Trim() -eq '') { $j++ }
-    if ($j -lt $lines.Count -and $lines[$j].Trim() -match '^SideSounds') {
-      $problems++
-      if ($problems -le 20) {
-        Write-Host ("  PREMATURE End at line {0}: EvaEvent closed before SideSounds at line {1}" -f ($i + 1), ($j + 1))
-      }
-    }
-  }
-}
-if ($problems -gt 0) {
-  Write-Host "  $problems premature column-0 'End' line(s) inside EvaEvents"
-  'RESULT: FAIL (Eva.ini prematurely terminates EvaEvents)'
-  exit 1
-}
-'RESULT: PASS (no premature EvaEvent terminators)'
+param(
+  [string]$File = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini',
+  [switch]$SelfTest            # <-- THE FIX: previously absent, so -SelfTest was accepted and ignored
+)
+$ErrorActionPreference = 'Stop'
+
+# Extracted so the self-test exercises THE SAME code the real run uses.
+function Get-EvaPrematureEnd {
+  param([string]$Path, [int]$Show = 20)
+  $lines = [IO.File]::ReadAllLines($Path)
+  $problems = 0
+  for ($i = 0; $i -lt $lines.Count; $i++) {
+    # A terminator at column 0 means "end of this EvaEvent".
+    if ($lines[$i] -match '^End\s*$') {
+      $j = $i + 1
+      while ($j -lt $lines.Count -and $lines[$j].Trim() -eq '') { $j++ }
+      if ($j -lt $lines.Count -and $lines[$j].Trim() -match '^SideSounds') {
+        $problems++
+        if ($problems -le $Show) {
+          Write-Host ("  PREMATURE End at line {0}: EvaEvent closed before SideSounds at line {1}" -f ($i + 1), ($j + 1))
+        }
+      }
+    }
+  }
+  return $problems
+}
+
+if ($SelfTest) {
+  $ok = $true
+  $tmpGood = Join-Path $env:TEMP 'ceb-selftest-good.ini'
+  $tmpBad  = Join-Path $env:TEMP 'ceb-selftest-bad.ini'
+  # GOOD: two SideSounds groups, correctly nested.
+  @(
+    'EvaEvent LowPower',
+    '  SideSounds Side=America',
+    '    Sounds = EvaAmerica_LowPower',
+    '  End',
+    '  SideSounds Side=Ukraine',
+    '    Sounds = EvaUkr_LowPower',
+    '  End',
+    'End'
+  ) | Set-Content -Path $tmpGood -Encoding ASCII
+  # BAD: the historical defect -- column-0 End closes the EvaEvent, leaving SideSounds at top level.
+  @(
+    'EvaEvent LowPower',
+    '  SideSounds Side=America',
+    '    Sounds = EvaAmerica_LowPower',
+    '  End',
+    'End',
+    '  SideSounds Side=Ukraine',
+    '    Sounds = EvaUkr_LowPower',
+    '  End'
+  ) | Set-Content -Path $tmpBad -Encoding ASCII
+  $nBad = Get-EvaPrematureEnd -Path $tmpBad -Show 0
+  if ($nBad -ne 1) { "  FAIL A: injected defect got $nBad hits, expected 1"; $ok = $false }
+  else { "  PASS A: injected column-0 End before SideSounds -> detected (1 hit)" }
+  $nGood = Get-EvaPrematureEnd -Path $tmpGood -Show 0
+  if ($nGood -ne 0) { "  FAIL B: clean file got $nGood hits, expected 0"; $ok = $false }
+  else { "  PASS B: clean two-group EvaEvent -> 0 hits (negative control)" }
+  Remove-Item $tmpGood, $tmpBad -Force -ErrorAction SilentlyContinue
+  "SELFTEST RESULT: " + $(if ($ok) { 'PASS' } else { 'FAIL' })
+  exit $(if ($ok) { 0 } else { 1 })
+}
+
+if (-not (Test-Path $File)) { 'RESULT: SKIP (no Eva.ini)'; exit 0 }
+
+$problems = Get-EvaPrematureEnd -Path $File
+if ($problems -gt 0) {
+  Write-Host "  $problems premature column-0 'End' line(s) inside EvaEvents"
+  'RESULT: FAIL (Eva.ini prematurely terminates EvaEvents)'
+  exit 1
+}
+'RESULT: PASS (no premature EvaEvent terminators)'
```

**Routing note for whoever applies this:** `tools\` is not my lane, so I have not written it. A
tested copy is at `%TEMP%\opencode\CheckEvaBlocks.patched.ps1` if you want to diff or run it before
committing. It is pure ASCII and I verified the plain-run output is unchanged, so applying it should
not move any gate result — it only adds the ability to prove the gate.

**Optional follow-on I recommend but did not do** (also needs a `tools\` owner): add
`[CmdletBinding()]` to the other gates that lack it. I counted the scope:

```
tools\*.ps1 with a param() block        :  657
  ... WITH    [CmdletBinding()]         :    7
  ... WITHOUT [CmdletBinding()]         :  650
gate-like scripts (Check*/Validate*/Sim*/Audit*) without it :  63
```

`CheckEvaBlocks.ps1` is one of those 63 — including `ValidateFaction.ps1`, `CheckSubObjects.ps1`,
`CheckShipHygiene.ps1`, `CheckUnknownBlocks.ps1` and `SimEvaParse.ps1`, i.e. the gates this project
leans on hardest. **Every one of them silently accepts an unsupported switch and reports the same
result as a plain run.** That is a systemic evidence hole, not one script's bug: any report that
says "gate X PASS, with `-SelfTest`" is currently unverifiable for 63 gates. `grok-eva-measure.ps1`
already shows the right pattern — explicit `[switch]`, injected defect, negative control, exit code —
and it is one of the 7 that get it right.

---

## 5. `EvaUkrainian.ini` header

A 19-line header block now sits above the generated notice. **Comment-only** — the file is
structurally untouched, re-verified after the edit:

- `CheckEvaBlocks` on `Eva.ini`: **PASS**
- `CheckEvaBlocks` on `EvaUkrainian.ini`: **PASS**
- `DialogEvent` headers **43**, column-0 `End` **43** — balanced
- non-ASCII lines: **0**

It states plainly that the filename and `EvaUkr_` prefix are **historical**, that the clips are
**English with a Ukrainian accent per D7** with the user's own words quoted, that the file must
**not** be renamed, and that the Ukrainian takes were withdrawn and live in
`mod\work\audio\grok-eva-ukrainian\` and are not shipped. It also corrects the old line 3, which
claimed the clips were "synthesised with espeak-ng" — true of the installed set but it would have
silently mis-described the Grok set too.

---

## 6. Honest verdict — unchanged from your own

**"Ship the five, the EVA is not fixed" was right, and it is still right with the language fixed.**

- **38 of 43 installed clips are still espeak.** The announcer is 5/43 improved, and the improved
  five are still robots with a band-limit. When the English five land it will be *five good clips*,
  not a good announcer.
- **Nobody has heard any of this.** Every number I have published is spectral. The measurement can
  say the top end exists; it cannot say the words are intelligible through the radio filter or that
  the accent reads as Ukrainian. That still needs ears, and it is still the gap.
- **Unit voices are untouched and still 0.92× separable** (78 between-set / 260 within-set pairs) —
  a Strilets and a Volunteer are closer in timbre than two takes of one line. This is the larger
  problem and none of tonight's work touches it.
- **The score screen and load screen music are real now.** That part of the audio lane is genuinely
  done. The announcer is not; the unit barks have not started.

**What I will not let this report imply:** that the audio lane is finished. One fifth of the
announcer is about to become real. The rest is a synthesiser, and two of the three audio domains
(unit voices, and 38/43 of the announcer) are still untouched.

---

## 7. Handoff

| to | action |
|---|---|
| **release** | **`DeployMod.ps1` — required.** `dist\UkraineMod.big` still ships the Ukrainian five (§1.3). Verify after packing by hashing the five entries against `pre-grok-eva\`. |
| **integrator** | no INI action needed; wiring unchanged, 43 events balanced. |
| **tools owner** | apply §4.4. Consider `[CmdletBinding()]` sweep (§4.4 note). |
| **audio-lead (next)** | when English five arrive: `ENGLISH-EVA-TARGET.md` §1 is the acceptance test; reject any file with a full-scale sample or top end < 1.0 %. |
| **qa-lead** | the five clips are now byte-identical to a previously shipped set — no new in-game risk, and no listening proof exists for either language. |

**Snapshot for revert:** `v2.29-pre-d7-english-revert` was taken *before* this work and contains the
Ukrainian set in both tree and archive, should anyone need to undo it.
