# UkraineMod — Operating Org Structure

**Status:** v1, written 2026-11-27 by the Chief of Staff / Gap Officer.
**Purpose:** define *how the project is run* so the orchestrator is never the bottleneck and nothing
stalls waiting for a human to notice a gap.

Read this before starting any session. It is the machine-readable contract; `ORG-CHART.html` is the
human view; `GAP-REPORT-001.md` is the current honest state of what is unowned.

---

## 0. Design principles (the reason this org exists)

1. **The orchestrator decides; it does not type.** Every hour spent by the orchestrator hand-merging
   `Model=` lines is an hour not spent on judgement. The single-writer rule is a *safety* rule, not a
   reason for one agent to be the only pair of hands. See §2.1 for the fix (write lanes).
2. **No gap is allowed to be unowned.** Every deliverable in the project has exactly one accountable
   role. If something has no owner it is, by definition, a bug (this is the Gap Officer's charter).
3. **Parallel by default, serialised only where the engine forces it.** Art, text, audio, UI and
   gameplay data touch disjoint files and must run concurrently. Only the faction INI is genuinely
   serial.
4. **Self-auditing beats being audited.** Each role owns a *check*, not just a task. A role that
   cannot state its own pass/fail test is not yet defined.
5. **Escalate decisions, never state.** Bring the user a recommendation + one-line trade-off.
6. **Honest colour.** Amber and red are information. A chart that is all green is a lie and will be
   treated as one.

---

## 1. How to read this document

Each role below has six fields, in this order:

| Field | Meaning |
|---|---|
| **Mandate** | one line: why the role exists |
| **Owns** | what it is accountable for (if it fails, this role is at fault) |
| **Must not** | the hard boundary; crossing it invalidates the work |
| **Reports to** | who arbitrates when two roles disagree |
| **Hands off** | what it produces, and to whom |
| **Self-check** | the question the role must be able to answer about its own domain |

`K` = standing role. `W` = per-wave role, staffed only while a work package is in flight.
Roles marked **(new)** are proposed in `GAP-REPORT-001.md` §4 and are **not yet approved**.

---

## 2. The org

Notation: **K** = standing role (permanent, always staffed), **W** = per-wave role (staffed while a
work package is in flight). `→` = hands off to.

```
                          ┌──────────────────────────────┐
                          │  PRODUCT OWNER (the user)    │
                          │  input + decisions only      │
                          └──────────────┬───────────────┘
                                         │ decisions, not state
                          ┌──────────────▼───────────────┐
                          │        ORCHESTRATOR  K       │
                          │  portfolio, priorities,      │
                          │  escalation, final sign-off  │
                          └──┬────────┬────────┬─────────┘
        ┌────────────────────┘        │        └────────────────────┐
        │                             │                             │
┌───────▼────────┐          ┌─────────▼──────────┐        ┌─────────▼─────────┐
│ CHIEF ARCHITECT│          │ INTEGRATION ENG.   │        │ CHIEF OF STAFF /  │
│        K       │          │        K           │        │ GAP OFFICER   K   │
│ design coherence│         │ single INI writer  │        │ finds the unowned │
└───────┬────────┘          └─────────┬──────────┘        └─────────┬─────────┘
        │                             │                             │
┌───────▼────────┐          ┌─────────▼──────────┐        ┌─────────▼─────────┐
│  ART DIRECTOR  │          │   QA / TEST LEAD   │        │  (audits every    │
│        K       │          │        K           │        │   other role)     │
└───────┬────────┘          └─────────┬──────────┘        └───────────────────┘
        │                             │
   ┌────▼─────┐              ┌────────▼─────────┐
   │CONCEPT   │              │ GAMEPLAY ENGINEER│
   │LAB  W×8  │              │        K         │
   └──────────┘              └────────┬─────────┘
                                     │
   ┌──────────────┐          ┌───────▼──────────┐       ┌──────────────────┐
   │TEXT & LOCAL- │          │ RELEASE MANAGER  │       │ UI / SHELL       │
   │ISATION    K   │         │        K         │       │ DESIGNER   (new) │
   └──────────────┘          └──────────────────┘       └──────────────────┘
```

### 2.1 Write lanes (the anti-bottleneck rule)

The engine forces serialisation only on **one file**: `Data\INI\Object\UkraineFaction.ini`.
Everything else has an exclusive owner and may be edited in parallel.

| Lane | File(s) | Exclusive writer |
|---|---|---|
| L1 | `Object\UkraineFaction.ini` | **Integration Engineer** |
| L2 | `CommandButton\*.ini` | Integration Engineer (tool-generated; see L2-auto) |
| L3 | `CommandSet\*.ini` | Integration Engineer (tool-generated) |
| L4 | `Science\*.ini`, `Upgrade\*.ini` (new) | Gameplay Engineer *proposes*, Integration Engineer *writes* |
| L5 | `English\generals.csf` | **Text & Localisation** (via `tools\CsfEdit.ps1`, verified with `tools\CsfVerify.ps1`) |
| L6 | `Art\W3D\UKR*` | the owning art agent (disjoint tag namespace) |
| L7 | `Art\Textures\ukr_*` | the owning art agent (first-wins; check before authoring) |
| L8 | `ControlBarScheme\*.ini`, MappedImages (new) | **UI / Shell Designer** |
| L9 | Audio INIs (`Eva.ini`, `Voice.ini`, `Speech.ini`, `SoundEffects.ini`) | **Audio Lead** |
| L10 | `PlayerTemplate\*.ini` | Chief Architect (design surface) → Integration Engineer applies |
| L11 | `AIData\*.ini` | Gameplay Engineer |

**The single-writer rule now means: one writer *per lane*, not one writer for the project.**
Any agent editing a lane it does not own is a process violation and its output is rejected at merge.

**Merge queue protocol (replaces "orchestrator applies everything in one pass"):**
1. An agent that needs an INI change writes a *manifest* into `mod\work\queue\<package>-<lane>.txt`
   in the exact form of the existing manifests (`mod\work\ukw3d\H1R1F1-INIRETARGET.txt` is the
   reference shape: old→new model mapping, plus a full replacement block where needed).
2. The Integration Engineer drains the queue in age order, one package at a time, running the gates
   after each package.
3. A package is *not* "delivered" when the models exist. It is delivered when the manifest has been
   merged, the gates pass, a screenshot shows it, and a version tag exists. (Today 5 manifests are
   sitting unmerged — see `GAP-REPORT-001.md` gap 8.)

---

## 3. Roles

### 3.1 ORCHESTRATOR — **K**

- **Mandate:** own the portfolio and the decisions; keep the project moving without being the keyboard.
- **Owns:** priority order; which wave runs next; resolving conflicts between roles; the user-facing
  summary; final sign-off before a release is called done; the escalation log.
- **Must not:** hand-edit the faction INI (that is L1 / Integration Engineer); author art or text;
  run a merge it has not been asked to run; make a design decision that belongs to the Chief Architect.
- **Reports to:** Product Owner.
- **Hands off:** work packages → Wave Owner; design questions → Chief Architect; merge queue →
  Integration Engineer; gaps found in its own reasoning → Gap Officer.
- **Self-check:** can it state, in one line each, the top 3 open risks and who owns them? If not, the
  org has failed it.

### 3.2 CHIEF ARCHITECT — **K**

- **Mandate:** keep the faction *coherent* — roster, tech tree, powers, generals' identities, and the
  rules that bind them.
- **Owns:** `PlayerTemplate` fields (Side/BaseSide/Science sets/StartingBuilding); the roster at each
  tier; which unit belongs to which general; naming contracts; the decision record for design calls.
- **Must not:** write the faction INI directly (proposes, Integration Engineer applies); author art;
  invent capability the engine does not have without a spike proving it.
- **Reports to:** Orchestrator.
- **Hands off:** exact INI field values → Integration Engineer; art direction constraints → Art
  Director; balance numbers → Roster/Balance Designer (new); powers/upgrade design → Gameplay Engineer.
- **Self-check:** for each tier (T0/T1/T2/T3) can it name the intended build order and the counter to
  each other faction? If a tier has no answer, the tech tree is broken.

### 3.3 ART DIRECTOR — **K**

- **Mandate:** one visual identity, consistently, across 44+ objects and every state variant.
- **Owns:** palette (`WAR-ART-DIRECTION.md`); approval of concepts before conversion; texture reuse
  policy and the first-wins registry; which object gets which silhouette treatment; the screenshot
  that proves an object reads as Ukrainian.
- **Must not:** edit the INI; deploy; approve a concept without a citable source; let two agents own
  the same mesh/texture namespace.
- **Reports to:** Chief Architect (design) / Orchestrator (delivery).
- **Hands off:** approved concept → wave art agents; finished family → Integration Engineer (manifest);
  visual QA verdict → QA/Test Lead.
- **Self-check:** can it show a screenshot where the object is identifiable as Ukrainian **without**
  reading a label? (Colour alone fails this test.)

### 3.4 INTEGRATION ENGINEER — **K** (the most load-bearing role)

- **Mandate:** be the only pen on the faction INI, and drain the merge queue fast enough that art is
  never stranded on disk.
- **Owns:** L1/L2/L3 writes; drain order of `mod\work\queue\`; the gates; the deploy; the version tag;
  the *integration debt* number (models produced vs models referenced vs models deployed).
- **Must not:** design the roster; author art or text; merge a package whose gates fail; deploy with
  `-SkipGates` outside a declared surgery window; merge two packages at once.
- **Reports to:** Orchestrator.
- **Hands off:** gate failures → the owning role; design ambiguity → Chief Architect; deploy artefact
  → QA/Test Lead; version tag → Release Manager.
- **Self-check:** every `Model=` in the INI resolves; every art file in the tree is referenced by
  something (or is explicitly parked); the deployed `.big` byte-count matches the tree.
- **Known load today:** 447 `.w3d` in the tree, 430 referenced by the faction INI, 440 in the deployed
  `.big`, 46 of 49 objects fully Ukrainian. As of 2026-11-27 02:00 the merge backlog is *cleared* — the
  remaining bottleneck is verification (0 screenshots of the 430 newly wired objects) and version
  control (no tag since `v0.2-holes`). This role's job has shifted from merging to *proving*.

### 3.5 QA / TEST LEAD — **K**

- **Mandate:** make "done" mean something. Own the oracles and the regression budget.
- **Owns:** gate definitions and their *coverage* (not just their pass rate); the screenshot protocol;
  the smoke matrix (boot / in-match / build each object / buy each power / each general); the
  regression list; the "what did we break" report per wave.
- **Must not:** accept a shell-only PASS as evidence; accept an agent's self-reported PASS without
  re-running the gate; write gameplay or art content; deploy.
- **Reports to:** Orchestrator.
- **Hands off:** failing gate → owning role; missing oracle → Gap Officer (it is an unowned gap);
  sign-off → Release Manager.
- **Self-check:** name the bug that would ship if each gate were removed. If a gate has no such bug,
  it is decoration.
- **Critical note:** today's gates (`CheckSubObjects`, `ValidateFaction`) check **art resolution only**.
  Nothing checks text, cameos, sciences, upgrades, reachability or display-name collisions.

### 3.6 CONCEPT LAB — **W** (8 agents: 5 brainstorm lenses + 3 reviewers)

- **Mandate:** produce and score Ukrainian visual identity concepts that survive the pipeline.
- **Owns:** `mod\work\concepts\brainstorm\<lens>.md`, `mod\work\concepts\reviews\<discipline>.md`;
  the rubric scores; the reject list.
- **Must not:** touch models/textures/INI; invent a source; reward a concept for being flattering;
  propose anything unbuildable with our tooling.
- **Reports to:** Art Director.
- **Hands off:** ranked top-5 → Art Director → wave briefs.
- **Self-check:** every concept has a source; every score ≤2 or ≥4 is justified.
- **State today:** **4 of 8 delivered.** `architecture.md` (51 KB), `folk-ethnography.md` (73 KB),
  `heraldry.md` (95 KB), `modern-war.md` (99 KB) exist. `reviews/` is **empty** — so no concept has been
  scored, which means the Art Director has 318 KB of prose and no ranked shortlist. Amber, not red: the
  work is real and substantial, the decision step is missing.
- **The missing piece is a decision, not more writing.** The next action for this role is one review
  pass + one ranked top-5, not a fifth lens.

### 3.7 GAMEPLAY ENGINEER — **K**

- **Mandate:** make the faction *play*: AI, powers, upgrades, special powers, OCLs, tech gating.
- **Owns:** `AIData\*.ini`; science and upgrade design (proposes to L4); special power enums and
  reload times; OCL contents; the AI bug track (`AI-BUG.md`).
- **Must not:** edit the faction INI (L1); change art; touch `PlayerTemplate` identity fields
  (Chief Architect's surface); "fix" balance by editing costs without the Balance Designer.
- **Reports to:** Chief Architect.
- **Hands off:** INI field values → Integration Engineer; balance deltas → Roster/Balance Designer;
  play-test findings → QA/Test Lead.
- **Self-check:** can it demonstrate, in a match, an AI opponent on a Ukraine template building,
  expanding and attacking? Today: **no** (see gap 10).

### 3.8 TEXT & LOCALISATION — **K**

- **Mandate:** every string the player can read is correct, Ukrainian, and not a leftover.
- **Owns:** L5 (`generals.csf`); all `DisplayName`, `TextLabel`, `DescriptLabel`, `ToolTip`, EVA
  caption text; the label registry (which key belongs to which object/button); the Ukrainian-language
  review gate.
- **Must not:** edit object/INI data; touch art; machine-translate into the shipped CSF without a
  native-quality review; renumber or reorder existing CSF labels (breaks the file).
- **Reports to:** Chief Architect (naming) / Orchestrator (delivery).
- **Hands off:** approved strings → `tools\CsfEdit.ps1` → `tools\CsfVerify.ps1` → Integration Engineer
  confirms build; naming conflicts → Chief Architect.
- **Self-check:** zero GLA-identity words in any player-visible string; zero `MISSING:` labels; every
  Ukrainian string reads as native Ukrainian, not translated English.

### 3.9 RELEASE MANAGER — **K**

- **Mandate:** turn a passing build into something a friend can install and a stranger can read about.
- **Owns:** version tags and their notes; the `.big` artefact; the install/uninstall instructions; the
  player-facing README and changelog; the "known issues" list.
- **Must not:** deploy without QA sign-off; tag a version that has not been screenshotted; ship a
  build whose install path only works on this machine.
- **Reports to:** Orchestrator.
- **Hands off:** artefact → Distribution/Support (new); notes → Technical Writer (new); regressions →
  QA/Test Lead.
- **Self-check:** can a person who has never seen this repo install it from the README alone?

### 3.10 CHIEF OF STAFF / GAP OFFICER — **K** (mandatory, standing, never optional)

- **Mandate:** answer "what are we not thinking about?" on a schedule, adversarially, with evidence.
- **Owns:** the gap register; the audit checklist in the ops skill; role/skill proposals; the
  *staleness* of every other role's claims (if a role says "done", the Gap Officer checks).
- **Must not:** do the work it identifies (it would then be marking its own homework); accept a claim
  without a `file:line` or a count; soften a finding to keep the chart green.
- **Reports to:** Product Owner (directly — it must not be filterable by the orchestrator).
- **Hands off:** ranked gaps → Orchestrator for assignment; role proposals → Product Owner for
  approval; false claims → the role that made them.
- **Self-check:** has it produced at least one finding that *contradicts* an existing document this
  cycle? If not, it is not looking hard enough.
- **Cadence:** at every wave boundary, and at least weekly. Output: `GAP-REPORT-<nnn>.md`.

---

## 4. Health model

Colour is derived from the ops-skill audit checklist, not from opinion.

| State | Meaning | Test |
|---|---|---|
| **green** | staffed, working, verified by a screenshot or a passing gate | evidence exists |
| **amber** | staffed, partially delivered | some evidence, known gaps |
| **red** | unstaffed, blocked, or absent | no owner, or a proven defect |
| **black** | claims to work, provably does not | a player-visible feature whose mechanism is absent or inert |

**Why black exists (added cycle 002).** Red understates an object that is *present* — named, costed, art
done, buildable — and does not function. `Ukr_FPVDrone` would be "green" on every existing test (model
resolves, name exists, button works) and cannot attack. That is the tryzub class: everything looks right and
the object is wrong. Black is reserved for it, so the chart cannot report that class as healthy.

**Superseded table below — current state is in `GAP-REPORT-002.md` §5.2 (2026-11-27, cycle 002), which
re-measures every domain and adds seven that were never measured (combat correctness, radar, buildability,
playtesting, onboarding, docs accuracy, art verification). Cycle 002 turned 3 rows amber and added 8 new
red/black rows; the honest summary is that the chart is *more* red than cycle 001 because cycle 001
measured what exists and cycle 002 measured what works.**

**Historical (2026-11-27, cycle 001 — see `GAP-REPORT-001.md` for the evidence):**

| Domain | State | One-line truth |
|---|---|---|
| 3D models + textures | **amber** | 447 `.w3d` on disk, 430 referenced, 440 deployed, 46 of 49 objects fully UKR. 0 screenshots of the new work. |
| General portrait *art* | **green** | 6 TGA files, provenance documented. |
| General portrait *wiring* | **red** | 0 INI references. Player still sees `GLA_Toxin` / `GLA_Stealth` / `GLA_Demo`. |
| Game text (CSF) | **red** | 23 of 49 objects show a GLA-identity name; only 14 have a Ukrainian name. 4 tooltips literally say "GLA". |
| Generals powers tree | **red** | 1 own science of 11 purchasable powers. Rank-1 tree is base GLA's, unmodified. |
| Upgrades | **red** | 0 own `Upgrade` definitions, 0 own upgrade buttons, 16 GLA upgrade buttons in 23 slots, 5 of them dead. |
| Command bars (sets) | **red** | 24 of 49 objects run a base GLA/USA/China `CommandSet`; the interaction layer was never rebranded. |
| Cameos / button art / logo / loading screens | **red** | 47 button images, all base art. 0 `MappedImage` blocks in the overlay. |
| Audio (EVA, voices) | **red** | 0 audio files, 0 audio INIs. EVA is *silent* for Ukraine (not GLA — silent). |
| Faction logo / loading screen | **red** | `GLA_Logo`, `SUFactionLogoPage_GLA`, `GLA_ScoreScreen`, `WatermarkGLA`. |
| Balance / tech tree | **amber** | Building economy faithfully copies GLA; unit layer and power layer do not. |
| Skirmish AI | **red** | AI-Ukraine builds nothing. One of the four published hypotheses is now disproven (see gap 10). |
| Distribution | **amber** | Tool works on this machine. Hardcoded paths; no README; no uninstall. |
| Version control | **red** | 1 tag total (`v0.2-holes`, 116 files). 417 of 447 models and 173 tree files postdate it. |

### 4.1 Cycle-002 health summary — **AUTHORITATIVE** (full evidence in `GAP-REPORT-002.md` §5.2)

The table below replaces the cycle-001 table for all decisions. It re-measures every domain and adds seven
that were never measured. Cycle 002's key finding is that cycle 001 measured *what exists*; this table
measures *what works*, which is why it is more red.

| Domain | 002 | One-line truth |
|---|---|---|
| 3D models + textures | **amber** | 447 on disk, 429 wired, 0 unresolvable — but 0 verified renders |
| Art verification | **red** | capture pipeline returns a frozen frame; 21/116 shots byte-identical; 3 show the desktop |
| General portrait *art* | **green** | 6 TGAs, provenance documented |
| General portrait *wiring* | **red** | 0 INI refs; player sees `GLA_Toxin` / `GLA_Stealth` / `GLA_Demo` |
| Game text (CSF) | **amber** | 47 own keys, 0 lost; but 23/48 GLA names, 7 GLA tooltips, 1 missing key, `<<ANGRY M0B>>` shipped |
| Generals powers tree | **red** | 1 own science of 11; rank 1 base GLA; rank 8 never granted so ID Check is unreachable |
| **Combat correctness** (new) | **black** | 3 units cannot fight; Technical has no body; Liutyi is a repair drone; 6 upgrades are dead money |
| Upgrades | **red** | 0 own definitions; 16 GLA buttons in 23 slots; **6 purchasable and inert** |
| Command bars (sets) | **red** | 25 of 48 objects run a base GLA/USA/China set; 4 of those buttons build actual GLA units |
| Cameos / button art / logo / loading | **red** | 47 base button images; 0 `MappedImage`; control bar = `InGameUIGLABase` |
| **Audio** | **amber** | EVA still silent, 38 objects GLA-voiced — but 374 MB staged in `mod\work\audio` and an owner exists |
| **UI / shell** | **amber** | 0 mapped images shipped — but a full 47-cameo atlas manifest + crops exist |
| **Radar / minimap** (new) | **black** | 0 `RadarUpdate`, 0 `RadarUpgrade`; only radar source is a buildable GLA vehicle |
| Balance / tech tree | **red** | 900-credit tank 46 % squishier than the 600 one, same name; Airfield −1 power with no plant |
| **Buildability** (new) | **red** | Abrams + Patriot advertised in `mod\README.md`, unbuildable |
| Skirmish AI | **red** | builds nothing; the leading hypothesis (map SidesList owns teams) is two cycles old and untested |
| **Playtesting** (new) | **black** | no match, no save, no 2-player test; 2 unexamined 700 MB crash dumps |
| **Onboarding** (new) | **red** | academy tips off, rank badge blank, score rows exclude Ukraine, no dossier |
| Distribution | **amber** | good README exists but it advertises false features; no installer; hardcoded paths |
| Version control | **red** | 1 tag / 116 files vs 1,108 live; 991 files with no rollback point |
| **Docs accuracy** (new) | **red** | `mod\README.md`, `BUILD-ORDER.md` and `GAP-REPORT-001.md` all contradict reality |
| **Overlay safety** (new) | **amber** | structurally clean (0 shadowed paths, 0 lost CSF keys) but never play-tested |

**Fifteen domains are red or black after two cycles. None turned green.** Amber gained: game text, audio,
UI/shell. Black was created for: combat correctness, radar, playtesting.

---

## 5. Standing protocols

### 5.1 Work package (replaces "wave")
A work package has: an owner (**Wave Owner**, W), a scope, a lane list, a manifest path, a gate
expectation, and a screenshot requirement. It is closed only by the Integration Engineer after gates +
screenshot + version tag. A package with no owner does not start.

### 5.2 Definition of Done (per object)
1. Model(s) + textures exist and resolve (`CheckSubObjects`, `ValidateFaction`).
2. **Manifest merged** into the faction INI (not just sitting in `mod\work`).
3. Display name, tooltip and button cameo are Ukrainian (not GLA).
4. Screenshot in-game at build-complete **and** damaged state, looked at by a human-equivalent check.
5. Version tag exists.

Anything less is "produced", not "delivered". This distinction is the single biggest reporting
failure in the project today.

### 5.3 Gates that must exist (QA owns)

Status 2026-11-28: **`CheckReachability` and `CheckDeployParity` now exist and are wired into
`DeployMod.ps1`.** `CheckTextCoverage` and `CheckIniFields` also exist and pass. Still missing:
`CheckCameos` (ButtonImage/SelectPortrait resolving to base art without a waiver) and
`CheckSciences` (a purchasable power with no display name, or a `RequiredScience` no rank grants).

| Gate | Catches |
|---|---|
| `CheckSubObjects` | invisible model, crash on upgrade (exists) |
| `ValidateFaction` | unresolved model/anim, hierarchy clash (exists) |
| `CheckTextCoverage` | player-visible string with no CSF entry, or a string containing a foreign faction name (exists) |
| `CheckReachability` | a construct button no command set references — content the player can never reach (exists, wired 2026-11-28) |
| **`CheckCameos`** | a `ButtonImage`/`SelectPortrait` that resolves to base art without a declared waiver |
| **`CheckSciences`** | a purchasable power with no display name, or a `RequiredScience` that no rank grants |
| `CheckIniFields` | a field key the engine silently ignores (exists) |
| `CheckDeployParity` | deployed `.big` file list ≠ working tree file list (exists, wired) |

### 5.4 Escalation
Bring the Product Owner: a decision, a recommendation, one-line trade-off, and (for visual work) a
screenshot. Never an open question, never state they must remember.

---

## 6. Role register (machine-readable)

```
role                          standing  reports_to            writes_lane        primary_artefact
ORCHESTRATOR                  K         PRODUCT_OWNER         -                  decisions log
CHIEF_ARCHITECT               K         ORCHESTRATOR          L10 (propose)      roster + tech tree
ART_DIRECTOR                  K         CHIEF_ARCHITECT       -                  palette + approvals
INTEGRATION_ENGINEER          K         ORCHESTRATOR          L1,L2,L3           merged INI + deploy
QA_TEST_LEAD                  K         ORCHESTRATOR          -                  gates + smoke matrix
CONCEPT_LAB                   W(x8)     ART_DIRECTOR          -                  concepts + reviews
GAMEPLAY_ENGINEER             K         CHIEF_ARCHITECT       L3,L4(propose),L11 AI + powers + upgrades
TEXT_LOCALISATION             K         CHIEF_ARCHITECT       L5                 CSF
RELEASE_MANAGER               K         ORCHESTRATOR          -                  version + docs
CHIEF_OF_STAFF_GAP_OFFICER    K         PRODUCT_OWNER         -                  gap register
ROSTER_BALANCE_DESIGNER       K(new)    CHIEF_ARCHITECT       L4(propose)        balance sheet
UI_SHELL_DESIGNER             K(new)    ART_DIRECTOR          L8                 logos/cameos/loading
AUDIO_LEAD                    K(new)    ART_DIRECTOR          L9                 EVA + voices
UKRAINIAN_LANGUAGE_REVIEWER   K(new)    TEXT_LOCALISATION     -                  language sign-off
PLAYTEST_DOGFOODING           W(new)    QA_TEST_LEAD          -                  play reports
DISTRIBUTION_SUPPORT          K(new)    RELEASE_MANAGER       -                  installer + support
TECHNICAL_WRITER              K(new)    RELEASE_MANAGER       -                  player docs
```

---

## 7. What changes from the previous org

| Before | After | Why |
|---|---|---|
| Orchestrator = single writer for the INI | Orchestrator decides; Integration Engineer is the single writer | The orchestrator was the critical path; 402 converted models are stranded because of it |
| "Agents report INI lines; orchestrator applies in one pass" | Per-lane writers + a queue directory + drain order | One pass cannot keep up with 40 parallel agents |
| Gap Officer = "run regularly" | Gap Officer reports **directly to the Product Owner**, has a cadence, and must contradict a document each cycle | A gap officer filtered by the orchestrator is useless |
| "A done milestone requires art and text and powers and a screenshot" | Same rule, plus **manifest merged + version tag**, and DONE is tracked per object | The rule existed; compliance was never measured |
| No balance / UI / audio / language owner | Four new standing roles proposed (§ `GAP-REPORT-001.md` §4) | Four red domains with no accountable role |

## 8. MODEL POLICY (user directive, 2026-11-28)
All subagent dispatches run on the cheapest adequate model: **console-commandcode/z-ai/glm-5.3-flash** (in All subagent dispatches run on **console-commandcode/deepseek/deepseek-v4.1-flash**.045 / out All subagent dispatches run on **console-commandcode/deepseek/deepseek-v4.1-flash**.15 per Mtok) or console-commandcode/deepseek/deepseek-v4.1-flash (in All subagent dispatches run on **console-commandcode/deepseek/deepseek-v4.1-flash**.06 / out All subagent dispatches run on **console-commandcode/deepseek/deepseek-v4.1-flash**.24). Qwen is exposed by the provider but NOT dispatchable (model id mismatch) - do not use it. (in $0.06 / out $0.24 per Mtok).
The orchestrator session stays on its model. Every new agent brief must pass
model = "console-commandcode/deepseek/deepseek-v4.1-flash" in the subagent call.
Running agents finish on their current model; no mid-flight switch.