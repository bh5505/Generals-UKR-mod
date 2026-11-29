#!/usr/bin/env python3
"""Smoke-test `opencode acp` with a one-shot initialize + session/new + prompt."""
from __future__ import annotations

import json
import os
import queue
import subprocess
import sys
import threading
import time


def main() -> int:
    cwd = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
    prompt_text = sys.argv[2] if len(sys.argv) > 2 else "Reply with exactly: OPENCODE_ACP_OK"
    proc = subprocess.Popen(
        ["opencode", "--print-logs", "acp"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
        cwd=cwd,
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
                    "value": "opencode/big-pickle",
                },
            }
        )
        try:
            wait_id(3, 20)
        except TimeoutError:
            pass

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
