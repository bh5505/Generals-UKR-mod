# ACP bridge (Cursor Project Ukraine <-> OpenCode)

This directory is the **shared work queue** between:

- **Cursor Project Ukraine** workers (this self-hosted Windows checkout)
- **OpenCode ACP** agents started via the harness already in-repo
  (`tools/opencode-acp.sh`, `.vscode/settings.json` ACP Client entry,
  `tools/SmokeOpenCodeAcp.py`)

It is **not** the integrator merge queue (`mod\work\queue\`). That queue is
INI manifests for `integrator`. This bridge is cross-runtime handoff.

## Layout

| Path | Owner writes | Meaning |
|---|---|---|
| `inbox/` | Cursor (or Project coordinator via worker) | Jobs waiting to be claimed |
| `claimed/` | OpenCode agent (atomic claim) | Job in progress |
| `done/` | OpenCode agent | Finished; Cursor reads results |
| `failed/` | OpenCode agent | Failed with reason |
| `status/index.json` | `tools\AcpBridge.ps1 -Action status` | Snapshot for quick polling |
| `status/heartbeat.json` | OpenCode side (`-Action heartbeat`) | Liveness of an ACP worker |
| `examples/` | tracked | Sample job shape |

## Job file

Markdown with a short YAML frontmatter block. Filename = `{id}.md`.
See `examples/SAMPLE-JOB.md`. Required keys: `id`, `status`, `from`, `to_role`,
`lane`, `created`, `updated`.

Status values: `queued` | `claimed` | `done` | `failed`.

## Commands (Windows / Cursor workers)

```powershell
# one-time dirs
powershell -NoProfile -File tools\AcpBridge.ps1 -Action init

# assign work to an OpenCode role
powershell -NoProfile -File tools\AcpBridge.ps1 -Action enqueue `
  -Id UKR-ACP-0042 -Title "Audit ArmsDealer slots" `
  -Role integrator -Lane L1 -BodyFile .\brief.md

# OpenCode agent claims next matching job (atomic rename). Optional -Id pins one job.
powershell -NoProfile -File tools\AcpBridge.ps1 -Action claim `
  -Agent "opencode-session-abc" -Role integrator
powershell -NoProfile -File tools\AcpBridge.ps1 -Action claim `
  -Agent "opencode-session-abc" -Role integrator -Id UKR-ACP-0042

# finish
powershell -NoProfile -File tools\AcpBridge.ps1 -Action complete `
  -Id UKR-ACP-0042 -Summary "Manifest written; gates green" `
  -Artifacts "mod\work\queue\P1-ARMSDEALER-SLOTS.md"

# or fail
powershell -NoProfile -File tools\AcpBridge.ps1 -Action fail `
  -Id UKR-ACP-0042 -Reason "Blocked: needs qa-lead lease"

# list / rebuild index
powershell -NoProfile -File tools\AcpBridge.ps1 -Action list
powershell -NoProfile -File tools\AcpBridge.ps1 -Action status

# no live OpenCode required
powershell -NoProfile -File tools\AcpBridge.ps1 -Action smoke
```

WSL OpenCode shells can call the same script via:

```bash
powershell.exe -NoProfile -File /mnt/c/generals-ukr/tools/AcpBridge.ps1 -Action list
```

## How the Ukraine coordinator assigns work

1. Decide the OpenCode **role** (`.opencode/agents/<role>.md`) and **lane**
   (`ORG.md` §2.1).
2. Write a brief (lanes, exclusive resources, disproven traps — see
   `DISPATCH-DOCTRINE.md` §5).
3. `-Action enqueue` into this bridge.
4. Tell the human (or an ACP Client session) to run an OpenCode agent that
   `-Action claim`s for that role — or paste the inbox path into an ACP prompt:
   "Claim and do the oldest matching job in `mod/work/acp-bridge/inbox` for role X
   using `tools/AcpBridge.ps1`."
5. Cursor workers poll `-Action list` / `status/index.json` until the job is
   under `done/` or `failed/`, then read the result section of the job file.

## Starting / monitoring OpenCode ACP on this PC

Harness (already on `main`):

| Piece | Role |
|---|---|
| `tools/InstallOpenCode.sh` | Install OpenCode 2.x into `~/.opencode/bin` (WSL/Linux) |
| `tools/opencode-acp.sh` | ACP stdio entry; maps Console service-account secrets |
| `tools/opencode-acp.ps1` | Windows launcher: prefers WSL, else Git Bash |
| `tools/SmokeOpenCodeAcp.py` | One-shot ACP initialize/session/prompt smoke |
| `.vscode/settings.json` | `acp.agents.OpenCode` for extension `formulahendry.acp-client` |

Cursor built-in Agent chat is **not** an ACP client. Use the ACP Client
extension panel, or run `opencode acp` under WSL after install.

Generals QA stays on the interactive Windows desktop; WSL is shell-only
(Project preference).

## Claim atomicity

`-Action claim` uses `System.IO.File.Move` from `inbox\` to `claimed\` with
no overwrite. On Windows that fails if another claim won the race. Only one
agent gets the job.
