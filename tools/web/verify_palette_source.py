#!/usr/bin/env python3
"""Compare Detailed shader tokens against an explicit retained Git baseline.

This is a narrow preprocessor/source proof, not a GPU or visual qualification.
Unsupported directives fail closed. Native OpenGL and the accepted ANGLE
bounded-crossfade path are compared separately; Efficient is deliberately a
different, labelled appearance choice.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SHADER = "godot/shaders/material_palette.gdshader"


def active_source(source: str, defines: set[str]) -> str:
    active = True
    stack: list[tuple[bool, bool, bool]] = []
    output: list[str] = []
    for line in source.splitlines():
        stripped = line.strip()
        if not stripped.startswith("#"):
            if active:
                output.append(line)
            continue
        parts = stripped[1:].split()
        directive = parts[0] if parts else ""
        if directive in ("ifdef", "ifndef") and len(parts) == 2:
            condition = parts[1] in defines
            if directive == "ifndef":
                condition = not condition
            stack.append((active, condition, False))
            active = active and condition
        elif directive == "else" and len(parts) == 1 and stack:
            parent, condition, had_else = stack[-1]
            if had_else:
                raise ValueError("Repeated #else")
            stack[-1] = (parent, condition, True)
            active = parent and not condition
        elif directive == "endif" and len(parts) == 1 and stack:
            parent, _, _ = stack.pop()
            active = parent
        else:
            raise ValueError(f"Unsupported or unmatched directive: {stripped}")
    if stack:
        raise ValueError("Unclosed preprocessor condition")
    return "\n".join(output)


def tokens(source: str) -> list[str]:
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    source = re.sub(r"//[^\n]*", "", source)
    # Retain token boundaries, including compound operators and numeric forms.
    return re.findall(r"[A-Za-z_]\w*|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|"
                      r"==|!=|<=|>=|&&|\|\||\+\+|--|\+=|-=|\*=|/=|<<|>>|\S", source)


def digest(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", required=True, help="Retained Git commit containing the accepted shader")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    before = subprocess.check_output(["git", "show", f"{args.baseline}:{SHADER}"], cwd=ROOT).decode()
    after = (ROOT / SHADER).read_text()
    modes = []
    for name, defines in (("native-opengl-detailed", set()),
                          ("angle-bounded-detailed", {"CYBER_BOUNDED_CROSSFADE"})):
        left = tokens(active_source(before, defines))
        right = tokens(active_source(after, defines))
        modes.append({"mode": name, "equivalent": left == right,
                      "baseline_tokens": len(left), "current_tokens": len(right),
                      "baseline_token_sha256": digest(json.dumps(left)),
                      "current_token_sha256": digest(json.dumps(right))})
    report = {"schema": "cybersand-palette-detailed-source-equivalence-v1",
              "scope": "Active source tokens only; not compiler output, GPU pixels or owner acceptance",
              "baseline": args.baseline, "shader": SHADER,
              "baseline_lf_sha256": digest(before.replace("\r\n", "\n")),
              "current_lf_sha256": digest(after.replace("\r\n", "\n")),
              "modes": modes, "passed": all(row["equivalent"] for row in modes)}
    encoded = json.dumps(report, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(encoded)
    print(encoded, end="")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
