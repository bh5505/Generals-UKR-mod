#!/usr/bin/env python3
"""Smoke-test `opencode acp` with a one-shot initialize + session/new + prompt.

`--check-models` does not launch OpenCode. It proves every harness agent is
pinned to DeepSeek, and it proves that check rejects a broken pin.
"""
from __future__ import annotations

import json
import os
import queue
import subprocess
import sys
import threading
import time

DEEPSEEK = "console-commandcode/deepseek/deepseek-v4.1-flash"
BUILTIN_AGENTS = (
    "build",
    "plan",
    "general",
    "explore",
    "title",
    "summary",
    "compaction",
)


def strip_jsonc(text: str) -> str:
    out: list[str] = []
    i = 0
    n = len(text)
    in_str = False
    escape = False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if escape:
                escape = False
            elif c == "\\":
                escape = True
            elif c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
            out.append(c)
            i += 1
            continue
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            i += 2
            while i < n and text[i] != "\n":
                i += 1
            continue
        if c == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i = min(n, i + 2)
            continue
        out.append(c)
        i += 1
    return "".join(out)


def frontmatter_model(text: str) -> str | None:
    if not text.startswith("---"):
        return None
    end = text.find("\n---", 3)
    if end < 0:
        return None
    for line in text[3:end].splitlines():
        if line.startswith("model:"):
            return line.split(":", 1)[1].strip()
    return None


def validate_pins(config: dict, role_models: dict[str, str | None]) -> list[str]:
    errors: list[str] = []
    root = config.get("model")
    if root != DEEPSEEK:
        errors.append(f"root model is {root!r}")
    agents = config.get("agents")
    if not isinstance(agents, dict):
        errors.append("agents block is missing")
        agents = {}
    for name in BUILTIN_AGENTS:
        spec = agents.get(name)
        got = spec.get("model") if isinstance(spec, dict) else None
        if got != DEEPSEEK:
            errors.append(f"agents.{name} model is {got!r}")
    for name, spec in agents.items():
        if isinstance(spec, dict) and spec.get("model") not in (None, DEEPSEEK):
            errors.append(f"agents.{name} model is {spec.get('model')!r}")
    if not role_models:
        errors.append("no role agents under .opencode/agents")
    for name, model in sorted(role_models.items()):
        if model != DEEPSEEK:
            errors.append(f".opencode/agents/{name}.md model is {model!r}")
    return errors


def _self_test() -> list[str]:
    """Inject broken pins and require each rule to fire. Returns failures."""
    failures: list[str] = []
    good_agents = {name: {"model": DEEPSEEK} for name in BUILTIN_AGENTS}
    free = "opencode/" + "big-pickle"
    other = "console-commandcode/z-ai/" + "glm-5.3-flash"

    cases = {
        "root": validate_pins({"model": free, "agents": good_agents}, {"qa-lead": DEEPSEEK}),
        "builtin": validate_pins(
            {
                "model": DEEPSEEK,
                "agents": {**good_agents, "plan": {"model": other}},
            },
            {"qa-lead": DEEPSEEK},
        ),
        "missing-builtin": validate_pins(
            {"model": DEEPSEEK, "agents": {"explore": {"model": DEEPSEEK}}},
            {"qa-lead": DEEPSEEK},
        ),
        "role": validate_pins(
            {"model": DEEPSEEK, "agents": good_agents},
            {"qa-lead": free},
        ),
        "empty-roles": validate_pins({"model": DEEPSEEK, "agents": good_agents}, {}),
        "clean": validate_pins(
            {"model": DEEPSEEK, "agents": good_agents},
            {"qa-lead": DEEPSEEK},
        ),
    }
    expect_hit = {
        "root": "root model",
        "builtin": "agents.plan",
        "missing-builtin": "agents.build",
        "role": "qa-lead.md",
        "empty-roles": "no role agents",
    }
    for name, needle in expect_hit.items():
        hits = cases[name]
        if not any(needle in item for item in hits):
            failures.append(f"self-test {name} did not report {needle!r}: {hits}")
    if cases["clean"]:
        failures.append(f"self-test clean reported errors: {cases['clean']}")
    return failures


def check_models(repo: str) -> int:
    self_test = _self_test()
    config_path = os.path.join(repo, "opencode.jsonc")
    with open(config_path, encoding="utf-8") as fh:
        config = json.loads(strip_jsonc(fh.read()))
    role_dir = os.path.join(repo, ".opencode", "agents")
    role_models: dict[str, str | None] = {}
    for name in sorted(os.listdir(role_dir)):
        if not name.endswith(".md"):
            continue
        with open(os.path.join(role_dir, name), encoding="utf-8") as fh:
            role_models[name[:-3]] = frontmatter_model(fh.read())
    repo_errors = validate_pins(config, role_models)

    policy_path = os.path.join(repo, "mod", "work", "ORG.md")
    with open(policy_path, encoding="utf-8") as fh:
        policy = fh.read()
    section = policy.split("## 8. MODEL POLICY", 1)[-1].split("\n## ", 1)[0]
    if DEEPSEEK not in section:
        repo_errors.append("ORG.md §8 does not name the DeepSeek model")
    for banned in ("big-pickle", "glm-", "qwen"):
        if banned in section.lower():
            repo_errors.append(f"ORG.md §8 still names {banned}")

    wrapper = os.path.join(repo, "tools", "opencode-acp.sh")
    with open(wrapper, encoding="utf-8") as fh:
        wrapper_text = fh.read()
    if "OPENCODE_DISABLE_FREE_MODELS=1" not in wrapper_text:
        repo_errors.append("tools/opencode-acp.sh does not disable free models")

    smoke_path = os.path.join(repo, "tools", "SmokeOpenCodeAcp.py")
    with open(smoke_path, encoding="utf-8") as fh:
        smoke_text = fh.read()
    if '"value": DEEPSEEK' not in smoke_text:
        repo_errors.append("ACP smoke session does not select DEEPSEEK")

    out = {
        "self_test": "PASS" if not self_test else "FAIL",
        "self_test_failures": self_test,
        "repo": "PASS" if not repo_errors else "FAIL",
        "repo_errors": repo_errors,
        "root_model": config.get("model"),
        "builtin_agents": list(BUILTIN_AGENTS),
        "role_agents": role_models,
    }
    print(json.dumps(out, indent=2))
    return 0 if not self_test and not repo_errors else 1


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "--check-models":
        repo = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
        return check_models(repo)

    cwd = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
    prompt_text = sys.argv[2] if len(sys.argv) > 2 else "Reply with exactly: OPENCODE_ACP_OK"
    env = os.environ.copy()
    env["OPENCODE_DISABLE_FREE_MODELS"] = "1"
    proc = subprocess.Popen(
        ["opencode", "--print-logs", "acp"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
        cwd=cwd,
        env=env,
    )
    err: list[str] = []
    messages: queue.Queue[dict | BaseException | None] = queue.Queue()

    def read_stderr() -> None:
        assert proc.stderr is not None
        for line in proc.stderr:
            err.append(line.rstrip())

    def read_stdout() -> None:
        assert proc.stdout is not None
        try:
            for line in proc.stdout:
                line = line.strip()
                if not line:
                    continue
                try:
                    messages.put(json.loads(line))
                except json.JSONDecodeError as exc:
                    messages.put(
                        ValueError(
                            f"invalid ACP JSON from opencode stdout: {line!r}"
                        ).with_traceback(exc.__traceback__)
                    )
                    return
        finally:
            messages.put(None)

    threading.Thread(target=read_stderr, daemon=True).start()
    threading.Thread(target=read_stdout, daemon=True).start()

    def send(obj: dict) -> None:
        assert proc.stdin is not None
        proc.stdin.write(json.dumps(obj) + "\n")
        proc.stdin.flush()

    def next_msg(timeout: float) -> dict | None:
        try:
            item = messages.get(timeout=timeout)
        except queue.Empty:
            raise TimeoutError("timed out waiting for ACP message") from None
        if isinstance(item, BaseException):
            raise item
        return item

    def wait_id(want: int, timeout: float = 60.0) -> dict:
        end = time.time() + timeout
        while time.time() < end:
            msg = next_msg(max(0.1, end - time.time()))
            if msg is None:
                raise RuntimeError("opencode closed stdout before response")
            if msg.get("id") == want:
                return msg
        raise TimeoutError(f"timed out waiting for response id={want}")

    try:
        send(
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {
                    "protocolVersion": 1,
                    "clientCapabilities": {
                        "fs": {"readTextFile": False, "writeTextFile": False},
                        "terminal": False,
                    },
                    "clientInfo": {"name": "smoke-opencode-acp", "version": "0.1.0"},
                },
            }
        )
        init = wait_id(1, 30)
        if "error" in init:
            raise RuntimeError(init["error"])

        send(
            {
                "jsonrpc": "2.0",
                "id": 2,
                "method": "session/new",
                "params": {"cwd": cwd, "mcpServers": []},
            }
        )
        sess = wait_id(2, 30)
        if "error" in sess:
            raise RuntimeError(sess["error"])
        session_id = sess["result"]["sessionId"]

        send(
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "session/set_config_option",
                "params": {
                    "sessionId": session_id,
                    "configId": "model",
                    "value": DEEPSEEK,
                },
            }
        )
        set_model = wait_id(3, 30)
        if "error" in set_model:
            raise RuntimeError(set_model["error"])

        send(
            {
                "jsonrpc": "2.0",
                "id": 4,
                "method": "session/prompt",
                "params": {
                    "sessionId": session_id,
                    "prompt": [{"type": "text", "text": prompt_text}],
                },
            }
        )

        end = time.time() + 120
        chunks: list[str] = []
        prompt_result = None
        while time.time() < end:
            msg = next_msg(max(0.1, end - time.time()))
            if msg is None:
                break
            if msg.get("method") == "session/request_permission":
                send(
                    {
                        "jsonrpc": "2.0",
                        "id": msg["id"],
                        "result": {
                            "outcome": {"outcome": "selected", "optionId": "allow-once"}
                        },
                    }
                )
                continue
            if msg.get("method") == "session/update":
                update = msg.get("params", {}).get("update", {})
                if update.get("sessionUpdate") == "agent_message_chunk":
                    text = update.get("content", {}).get("text")
                    if text:
                        chunks.append(text)
                continue
            if msg.get("id") == 4:
                prompt_result = msg
                break

        reply = "".join(chunks)
        out = {
            "ok": prompt_result is not None and "error" not in (prompt_result or {}),
            "sessionId": session_id,
            "reply": reply,
            "stopReason": (prompt_result or {}).get("result", {}).get("stopReason"),
            "stderr_tail": err[-20:],
        }
        print(json.dumps(out, indent=2))
        return 0 if out["ok"] else 1
    finally:
        try:
            if proc.stdin:
                proc.stdin.close()
            proc.terminate()
            proc.wait(timeout=5)
        except Exception:
            proc.kill()


if __name__ == "__main__":
    raise SystemExit(main())
