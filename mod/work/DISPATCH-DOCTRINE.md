# DISPATCH-DOCTRINE.md — the standing law on how many agents run

**Read this before any work session. It overrides any earlier "recall, do not spawn" habit.**

The project's previous rule was *"recall an IDLE agent instead of spawning a fresh one."*
That rule was written for a good reason (three agents once rediscovered the same `BigPack.ps1`
trap) but it overcorrected into **anti-parallelism**, and combined with a stale roster it made
the fleet collapse to 2-4 agents per cycle. This file replaces it.

---

## 1. The default is EXPAND, not reuse

| Situation | Action |
|---|---|
| A domain has no agent on it right now | **Spawn one. Do not deliberate.** |
| An IDLE agent exists with **exactly** the same domain | Resume it (cheaper, keeps context) |
| An IDLE agent exists with an **adjacent** domain | **Spawn a new one.** Do not overload it. |
| A deliverable needs a follow-up by the same agent | Resume that sessionID |
| You are unsure whether more agents would help | **Spawn. The answer is almost always yes.** |

**Recall is an optimisation. Parallelism is the default.** If a tick of the cycle passes
without a spawn, ask "is there really nothing independent left?" — with 17 org roles and
~40 open work items, the honest answer is never yes.

## 2. Minimum fleet per cycle (the floor, not the ceiling)

A cycle that does not hit these numbers is under-staffed and must say so in its report:

| Scope | Minimum concurrent agents |
|---|---|
| Small fix (one issue, one domain) | 3 — one worker, one adversarial reviewer, one gate owner |
| Normal cycle (a wave of issues) | **12** — one per live org role in `ORG.md` §6 |
| Full-domain push (all of art/audio/AI/text) | **25+** — one per object/asset family, plus leads |

There is no budget reason to be under this floor: every dispatch runs on
`console-commandcode/deepseek/deepseek-v4.1-flash` at $0.06 / $0.24 per Mtok (MODEL POLICY,
`ORG.md` §8). 25 agents is cents, not dollars.

## 3. The org structure is now callable

The 17 roles in `ORG.md` §6 exist as **real agents** under `.opencode/agents/`, each with a
pinned model, its own lane, and its own system prompt. Dispatch them by name:

```
subagent(agent="integrator",  ...)   drains mod\work\queue\
subagent(agent="architect",   ...)   design coherence, cross-cutting calls
subagent(agent="art-director",...)   palette/identity approval
subagent(agent="renderer",    ...)   W3D rasterizer, cameos, icons
subagent(agent="audio-lead",  ...)   EVA, voices, music, SFX
subagent(agent="text-lead",   ...)   CSF, names, tooltips
subagent(agent="gameplay",    ...)   powers, upgrades, balance, AI
subagent(agent="qa-lead",     ...)   gates, captures, regression
subagent(agent="gap-officer", ...)   what are we not thinking about
subagent(agent="release",     ...)   pack, deploy, docs, version tags
```

**A role with no session is not staffed.** If you need a discipline that has no named agent
(geometry, shaders, map scripting), create `.opencode/agents/<name>.md` first, then dispatch
it. Do not run a specialist task on `general` — you lose the lane discipline and the model pin.

## 4. How to fan out without making a mess

Parallelism fails for exactly three reasons. Avoid all three and you can run 40 agents:

1. **Two agents writing the same file.** → Partition by the lanes in `ORG.md` §2.1. Writers
   never share a lane. Art agents never touch INI. Only `integrator` writes `L1`.
2. **Two agents owning one exclusive resource.** → `Generals.exe`, the deploy, the version
   tag, and the `.big` pack are each single-owner. State it in capitals in every brief.
   Everything static-analysis parallelises freely; anything with a mutex does not.
3. **Two agents rediscovering the same trap.** → Put the *disproven* list and the *exact
   reproduction command* in every brief. The expensive part of a fleet is not labour, it is
   duplicated discovery.

## 5. What a brief must contain

A brief that omits any of these produces a confident, useless report:

1. **Lane** — which of `ORG.md` §2.1 you write. Name files, not areas.
2. **Exclusive resources** — what you must NOT touch, in capitals.
3. **Already disproven** — the traps list, with the `ukrmod-ops` §6 citations.
4. **Falsifiable deliverable** — a tool with `-SelfTest`, not a report. *A check that has
   never failed is not a check.*
5. **Definition of Done** — `ORG.md` §5.2: model + manifest merged + Ukrainian text + looked-at
   screenshot + version tag. "Produced" is not "delivered".
6. **Honesty clause** — *"a reliable red is worth more than a tidy story; 'I could not
   determine this' is an acceptable answer."*
7. **The `ukrmod-ops` skill reference**, not a restatement of the rules.

## 6. Roster hygiene (this is what broke it last time)

- **Mark agents `IDLE`/`DONE` the moment they report.** A row still saying `ACTIVE` two days
  after the agent finished tells the next cycle "this is covered" and suppresses spawning.
  This is the single highest-cost roster bug this project has had.
- **Never leave a role marked `ACTIVE` unless you have literally seen it run this cycle.**
- Register the `sessionID` **at spawn time**. You cannot recover it later (see `A-17`).
- One row per role. If a role needs two agents, that is two rows with distinct IDs.

## 7. The orchestrator's own job

The orchestrator is **not** a worker. Its output is *decisions, briefs, and merges*, not files.
If the orchestrator is writing art or debugging INI for a whole turn, the fleet is unstaffed
and the cycle has failed even if the turn was productive.

Budget per cycle: roughly **1 part orchestrating to 10 parts agents working.** If that ratio is
inverted, stop and dispatch.
