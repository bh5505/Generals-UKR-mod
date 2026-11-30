#!/usr/bin/env python3
"""Retarget Ukraine structure Draw Model= lines onto cameo-matched UKR*NW W3Ds.

Prefix rules (construction fence models *_A4* / *_A6* are left alone):
  UkrCmdHQ*                        -> UKRCCNW
  UKROC_FLAG* / OCFlagGLA*         -> UKRCCXFLAG  (small flag Draw, not a second CC)
  UKRBARRACKS* / UKRBARRKSEG*      -> UKRBNW
  UKRA1ARM* / UKRA2ARM* / UKRA3ARM* (not A4/A6/A7) -> UKRARNW
  UKRS1SUPPLY* / UKRS1SUPPEG*      -> UKRSUPNW
  UKRP1PAL* (not A4/A6)            -> UKRPALNW
  UKRB1MKT* (not A4/A6)            -> UKRBMNW
  UKRT1* (not A4/A6)               -> UKRTUNNW
  UKRG1* (not A4/A6)               -> UKRIGLNW
  UKRH1SCUD*                       -> UKRHIMNW
  UKRR1PAT* (not A4/A6)            -> UKRPATNW
  UKRF1AIR* (not A2-A6/A8/A9/AB) primary/damage -> UKRAIRNW
    (retarget UKRF1AIR, _D/_E/_S/_DS/_ES and _A7 family)

Also strips the UKRCCXCHAPEL TEST ONLY Draw block, and drops Animation /
HideSubObject / ShowSubObject lines that follow a retargeted Model= inside
the same ConditionState.
"""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OBJ = ROOT / "mod/uk/Data/INI/Object"

CONSTRUCTION_RE = re.compile(r"_A[46](_|$)", re.I)


def map_model(name: str) -> str | None:
    u = name.upper()
    if u in ("NONE", "UKRCCXCHAPEL"):
        return None
    # Keep the Officers-Club flag Draw as a small flag model, not a second CC.
    if u.startswith("UKROC_FLAG") or u == "OCFLAGGLA" or u.startswith("OCFLAGGLA_"):
        return "UKRCCXFLAG"
    if u.startswith("UKRCMDHQ"):
        return "UKRCCNW"
    if u.startswith("UKRBARRACKS") or u.startswith("UKRBARRKSEG"):
        return "UKRBNW"
    if CONSTRUCTION_RE.search(u):
        return None
    if u.startswith("UKRA1ARM") or u.startswith("UKRA2ARM") or u.startswith("UKRA3ARM"):
        # keep A7 scaffolding / death FX donors on old art for now
        if re.search(r"_A7(_|$)", u):
            return None
        return "UKRARNW"
    if u.startswith("UKRS1SUPPLY") or u.startswith("UKRS1SUPPEG"):
        return "UKRSUPNW"
    if u.startswith("UKRP1PAL"):
        return "UKRPALNW"
    if u.startswith("UKRB1MKT"):
        return "UKRBMNW"
    if u.startswith("UKRT1"):
        return "UKRTUNNW"
    if u.startswith("UKRG1"):
        return "UKRIGLNW"
    if u.startswith("UKRH1SCUD"):
        return "UKRHIMNW"
    if u.startswith("UKRR1PAT"):
        return "UKRPATNW"
    if u.startswith("UKRF1AIR"):
        # construction / taxiway extras A2-A6,A8,A9,AB stay; primary + A7 + damage go NW
        if re.search(r"_A([2-6]|8|9|B)(_|$)", u):
            return None
        return "UKRAIRNW"
    return None


MODEL_RE = re.compile(r"^(\s*Model)(\s*=\s*)(\S+)(\s*)$", re.I)
ANIM_RE = re.compile(r"^\s*Animation(Mode)?\s*=", re.I)
HIDE_RE = re.compile(r"^\s*HideSubObject\s*=", re.I)
SHOW_RE = re.compile(r"^\s*ShowSubObject\s*=", re.I)


def strip_chapel_test(text: str) -> str:
    return re.sub(
        r"\r?\n\s*; ============ TEST ONLY \(UKRCCXCHAPEL.*?; ============ END TEST BLOCK ============\s*",
        "\n",
        text,
        flags=re.S,
    )


def retarget_file(path: Path) -> tuple[int, int]:
    original = path.read_text(encoding="utf-8", errors="replace")
    text = strip_chapel_test(original)
    chapel = 0 if text == original else 1
    lines = text.splitlines(keepends=True)
    out: list[str] = []
    changes = 0
    i = 0
    while i < len(lines):
        line = lines[i]
        m = MODEL_RE.match(line.rstrip("\r\n"))
        if m:
            old = m.group(3)
            new = map_model(old)
            if new:
                out.append(f"{m.group(1)}{m.group(2)}{new}\n")
                changes += 1
                i += 1
                while i < len(lines):
                    nxt = lines[i]
                    if ANIM_RE.match(nxt) or HIDE_RE.match(nxt) or SHOW_RE.match(nxt):
                        i += 1
                        continue
                    break
                continue
        out.append(line if line.endswith("\n") else line + "\n")
        i += 1

    # Preserve final newline style: ensure file ends with single newline
    new_text = "".join(out)
    if not new_text.endswith("\n"):
        new_text += "\n"
    if new_text != original:
        # Faction INIs are CRLF in this repo (Windows Generals tooling).
        payload = new_text.replace("\r\n", "\n").replace("\r", "\n").replace("\n", "\r\n")
        path.write_bytes(payload.encode("utf-8"))
    return changes, chapel


def main() -> int:
    total_m = total_c = touched = 0
    for p in sorted(OBJ.glob("Ukr-*.ini")):
        m, c = retarget_file(p)
        if m or c:
            touched += 1
            total_m += m
            total_c += c
            print(f"{p.name}: Model edits={m} chapel_strip={c}")
    print(f"DONE files={touched} model_edits={total_m} chapel_strips={total_c}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
