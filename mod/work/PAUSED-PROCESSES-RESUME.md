# PAUSED PROCESSES — resume inventory (post-GitHub migration)

**Written:** 2026-11-30 (America/Chicago) by the "Paused work continuation" agent.
**Sources:** `FOR REVIEW/CURSOR-MIGRATION-HANDOFF.md`, evening report 2026-11-28,
integrator v2.31 handoff, queue residue, open GitHub PRs #1–#6, live Round 8 audits.
**Repo:** `bh5505/Generals-UKR-mod` · `main` @ `3a3ce35` (OpenCode ACP harness merged).

This file answers: *what was in flight before the OpenCode→GitHub pause, and where
each process sits now?* It is the orchestrator resume board. Do not treat a green
gate count as proof — see `AGENTS.md` §1 and handoff §4.5.

---

## 0. Headline

| Layer | State |
|---|---|
| **Migration** | Done. Art snapshots tracked (`80ddb47`). Nothing else needed from the old machine. |
| **Harness on Cursor** | Done. PRs #1 (Flow MCP), #2 (Flow request docs), #3 (OpenCode ACP) **MERGED**. |
| **Audio pipeline** | In flight on GitHub. `main` has **5** Flow EVA lines; PR #4 has **32**; PR #5 tip claims near-full speech + music but is **CONFLICTING** with #4. |
| **Round 8 org audit** | In flight (PR #6). 11/12 role reports landed; art-director still pending; synthesis not written. **B3 APPROVED.** |
| **Ship** | `v2.31-liutyi-fires` packed on the Windows machine, **not deployed from this Linux VM** (no `.big` in git). Release R8 = **NO-SHIP**. |
| **Missing skill** | `ukrmod-ops` was never migrated into Cursor skills. Briefs currently fall back to `AGENTS.md` + `ORG.md`. |

---

## 1. Processes that were active before the pause

### A. Ship / correctness (migration handoff §5–§6)

| ID | Process | Pre-pause status | Now | Owner | Resume action |
|---|---|---|---|---|---|
| A1 | Deploy `v2.31-liutyi-fires` | Packed + gated; installed SHA ≠ dist SHA | Unchanged on Linux; `.big` not in repo | **release** (Windows) | Run `DeployMod.ps1`, prove installed==dist SHA, tag |
| A2 | Liutyi empirical fire test | Gate-green, zero pixels; bone caveat **withdrawn** | Still untested in a match | **qa-lead** | One match, target + health bar. Not a code change |
| A3 | Instant-win / Ukraine teams in `.scb` | Deployed on Windows (`v2.21`); mechanism proven | Needs user LAN confirmation (Twilight Flame) | user → gameplay | Confirm AI places CC+worker |
| A4 | AI produces but never attacks | Root-caused: Ukraine script list empty vs GLA ~320 | Still open; no `.scb` writer | **gameplay** | Build SCB round-trip writer before any edit |
| A5 | Wire 28 unwired `Check*.ps1` into suite | Known debt | Still open (R8: ~49 of 62 in suite) | **qa-lead** | Triage + completeness guard; start with `CheckModuleSemantics`, `CheckAICommandSets` |
| A6 | Palace upgrade player-wide lock | User-approved plan: F-16/HIMARS → `UPGRADE_TYPE_OBJECT` | Not applied | gameplay → integrator | Design brief then L4 write |
| A7 | Minefield placement reticle | Confirmed defect (object-side) | Agent **Mine field placement preview** RUNNING | that agent | Do not duplicate |
| A8 | FPV barracks mis-slot | Fixed (Aerodrome only) | Done | — | — |
| A9 | 5 GLA upgrade icons | Replaced + MappedImages | Done in tree; needs in-game look | qa-lead | Screenshot DoD |

### B. Audio (Day 3 campaign + Flow)

| ID | Process | Pre-pause status | Now | Owner | Resume action |
|---|---|---|---|---|---|
| B1 | Flow Batch 01 (5 FIRST EVA) | Installed on Windows | On `main` | audio-lead | Human listen in match |
| B2 | Flow Batches 02–32 (203 files) | Paste docs through Batch 10; rest table-only | PR **#4** (32 clips) OPEN; PR **#5** (pickup / expanded) OPEN + CONFLICTING | audio-lead | **Merge one branch of record** (prefer #5 tip completeness *or* #4 purity — not both). Refresh DONE/REMAINING ledger |
| B3 | Google Flow MCP | Built for Cursor | PR #1 MERGED | — | Use for future batches |
| B4 | Paste-ready batch map | Batches 02–10 issued | On `main` via PR #2 | user / Flow | Cap ≤9; convert MP4→WAV with project ffmpeg recipe |
| B5 | In-match Ukraine music | Blocked — needs `SkirmishScripts.scb` Ukraine Music branch | Queue `AUDIO-MUSIC-SCRIPT-L4.txt` still **blocked**; same SCB-writer dependency as A4 | audio proposes / script owner | Unblock only after SCB writer |
| B6 | Superweapon siren E1 | Deferred (`ScudStormInitiated` → `AirRaidSiren`) | Still in `ROUND7-B3-E1.md` | audio-lead approve → integrator | One-line L4-adjacent after listen |

### C. Gameplay / roster

| ID | Process | Pre-pause status | Now | Owner | Resume action |
|---|---|---|---|---|---|
| C1 | Zelenskyy T-64 slot (B3) | Deferred — needs architect | **R8-B3 APPROVED** (lose one HIMARS decoy) | **integrator** L3 | Apply both Arms Dealer sets; expect `CheckAICommandSets` 2→0 |
| C2 | Sokol + Technical weaponless | Not in evening report; found R8 | Combat **BLACK** | gameplay → integrator | Add `WeaponSet`s |
| C3 | HIMARS residual GLA (reticle + enum + sound) | Partial | Combat mechanism fixed; shell/audio GLA-named | art L8 / audio / gameplay | After E1 + reticle art |
| C4 | Mountain Guns / Rocky Rampage Zelenskyy slot | User decision pending | Still backlog | maps / gameplay | Needs PO call |
| C5 | Decoy toggle retirement | Architect recommend retire | Still pending PO | architect / integrator | Needs PO call |
| C6 | `UPGRADE_TYPE_OBJECT` for F-16/HIMARS | User-approved plan | Not shipped | see A6 | — |

### D. Art / shell / identity

| ID | Process | Pre-pause status | Now | Owner | Resume action |
|---|---|---|---|---|---|
| D1 | Distinct cameo / science art (B-07 residue) | 63 duplicate cells; Grok briefs | R8: duplicates largely PASS; T64/T72 **identical mesh** | renderer / art-director | Geometry split T64/T72; do not re-brief Soviet star (R8-STAR: stale) |
| D2 | Friend-facing shell (score / picker / load / menu) | Known gap | R8 UI-SHELL **RED**; recommend standing `UI_SHELL_DESIGNER` | PO + ui-shell | Approve role; score screen first |
| D3 | Buildings retool | Post-migration | Agent **Buildings retool** RUNNING | that agent | Do not duplicate |
| D4 | GLA-looking workers (A-15) | Needs diagnosis | Still open in catalogue | art / integrator | Resume after shell P0 |

### E. Org / harness / process

| ID | Process | Pre-pause status | Now | Owner | Resume action |
|---|---|---|---|---|---|
| E1 | OpenCode ACP harness + DeepSeek default | Built on Cursor | PR #3 MERGED | — | Done |
| E2 | Round 8 org-chart audit | Started after migration | PR #6 OPEN (base wrongly on already-merged harness branch); synthesis pending | orchestrator (org-audit agent) | Finish art-director report → `ROUND8-SYNTHESIS.md` → retarget PR base to `main` |
| E3 | Merge queue protocol | Queue exists | Residue: music (blocked) + B3/E1 (B3 now unlocked) | integrator | Drain B3 next |
| E4 | `ukrmod-ops` skill | Assumed present in OpenCode | **Absent** in Cursor skills | orchestrator | Recreate from `AGENTS.md` traps + tooling map, or document permanent fallback |
| E5 | Campaign Days 2–7 | Planned Nov 29–Dec 4 | Calendar slipped; R8 is the review substitute | orchestrator | Re-date campaign or treat R8 as Day-7-style review |

---

## 2. Open GitHub PRs (coordination)

| PR | Title | State | Relation |
|---|---|---|---|
| #1 | Google Flow MCP | MERGED | Done |
| #2 | Flow audio request + batches | MERGED | Done |
| #3 | OpenCode ACP harness | MERGED | Done |
| #4 | Install Flow clips (32) | OPEN | Audio install branch |
| #5 | Windows Flow handoff pickup | OPEN + CONFLICTING | Overlaps #4; tip may be fuller — pick one |
| #6 | Round 8 org-chart audit | OPEN (base=`opencode-acp-harness-c4f9`) | Retarget to `main` before merge |

**Do not** land #4 and #5 both. **Do not** start new Flow pastes until the DONE/REMAINING ledger matches tip reality.

---

## 3. Concurrent agents already owning work (do not steal)

| Agent | Focus |
|---|---|
| Org-chart audit wave | Round 8 synthesis / PR #6 |
| Buildings retool | Building art/INI retool |
| Mine field placement preview | Minefield reticle |
| Round 8 role agents | Mostly IDLE after reports |

This resume agent owns the **inventory and orchestrator recommendation**, not their lanes.

---

## 4. Recommended next moves (decision + trade-off)

1. **Merge audio once.** Close or abandon the losing Flow PR; keep a single source of truth. *Trade-off: drops the other branch's divergent re-takes.*
2. **Apply R8-B3 immediately** (integrator L3). *Trade-off: Zelenskyy loses one HIMARS decoy; AI build list goes green.*
3. **Retarget PR #6 → `main`**, finish art-director report, write `ROUND8-SYNTHESIS.md`, then spawn fix agents for Sokol/Technical WeaponSets and shell P0. *Trade-off: delays product writes until synthesis — correct per Round 8 dispatch.*
4. **Windows-only:** deploy v2.31 + Liutyi fire watch + Batch-01 listen. *Trade-off: none on Linux; this VM cannot substitute.*
5. **Do not** edit `SkirmishScripts.scb` until a round-trip writer exists. *Trade-off: in-match music and AI attack scripts stay blocked.*

---

## 5. User decisions still pending (from evening report + R8)

| # | Question | Recommendation |
|---|---|---|
| 1 | Retire decoy toggle? | Yes — price inflatables behind a 300cr upgrade |
| 2 | Fix Mountain Guns + Rocky Rampage Zelenskyy slot? | Yes — two map re-patches |
| 3 | Custom engine build? | Defer until shell/AI script gaps need C++ |
| 4 | Commission music vs keep known gap? | Keep gap until SCB writer; Flow/Suno files can stage |
| 5 | Approve standing `UI_SHELL_DESIGNER`? | Yes (R8-UI) |

---

## 6. Definition of "resumed"

A process in this file is resumed only when it has an owner agent (or explicit PO hold),
a falsifiable next step, and — if it writes product files — a lane assignment from
`ORG.md` §2.1. Reporting "we looked at it" is not resume.
