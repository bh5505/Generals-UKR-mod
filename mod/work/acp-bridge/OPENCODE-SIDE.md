# OpenCode ACP side — how to drain the Cursor bridge

You are an OpenCode agent on the Generals-UKR-mod checkout. Cursor Project
Ukraine cannot see your ACP session. Coordination is this directory.

## Every turn

1. Load `ukrmod-ops` / `AGENTS.md` and your role file under `.opencode/agents/`.
2. Heartbeat:

```text
powershell.exe -NoProfile -File tools/AcpBridge.ps1 -Action heartbeat -Agent <sessionId> -Role <your-role>
```

3. Claim the oldest matching job:

```text
powershell.exe -NoProfile -File tools/AcpBridge.ps1 -Action claim -Agent <sessionId> -Role <your-role>
```

4. Do the work in the brief. Obey lane ownership. Do not launch Generals.exe
   unless you are `qa-lead`.
5. Complete or fail:

```text
powershell.exe -NoProfile -File tools/AcpBridge.ps1 -Action complete -Id <id> -Summary "..." -Artifacts "path1; path2"
powershell.exe -NoProfile -File tools/AcpBridge.ps1 -Action fail -Id <id> -Reason "..."
```

## Do not

- Invent a second queue. Do not write Cursor handoffs into `mod/work/queue/`
  unless they are **integrator INI manifests** (that directory has a different job).
- Report "done" for produced-but-not-delivered work (`AGENTS.md` §4).
