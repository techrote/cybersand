#!/usr/bin/env python3
"""Print bounded diagnostics; retained files remain the authoritative evidence."""
from pathlib import Path
import json
import re
import sys

root = Path(sys.argv[1] if len(sys.argv) > 1 else "evidence")
for path in sorted(root.rglob("qualification.json")):
    try:
        report = json.loads(path.read_text())
    except (OSError, ValueError):
        continue
    print(path, report.get("status"), "completed=", report.get("completed"))
    for row in report.get("results", []):
        print("  ", row.get("name"), row.get("status"), "exit=", row.get("returncode"),
              "elapsed=", row.get("elapsed_seconds"), row.get("completion_error", ""))
for path in sorted(root.rglob("*.log"))[:100]:
    lines = path.read_text(errors="replace").splitlines()
    hits = [i for i, line in enumerate(lines) if re.search(r"\bERROR:|\bFAIL(?:ED)?\b|error:|Error \d|Assertion|Traceback", line)]
    if not hits:
        continue
    selected = set()
    for i in hits[:30]:
        selected.update(range(max(0, i - 1), min(len(lines), i + 3)))
    print("\n", path, "diagnostic lines; complete original is retained")
    for i in sorted(selected):
        print(f"{i+1}: {lines[i][:600]}")
