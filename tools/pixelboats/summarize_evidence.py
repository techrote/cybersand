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
              "elapsed=", row.get("seconds", row.get("elapsed_seconds")), row.get("completion_error", ""))
        completion = row.get("completion", {})
        keys = ("checks","failures","semantic_steps","semantic_ticks","physical_ticks","canvases",
                "saved_native_tick","saved_physical_tick","native_tick","physical_tick","saved_extent",
                "principal_world","far_edge_paint_acknowledged","restored_far_edge_confirmed",
                "furthest_x","semantic_steps_per_second","render_fps","initial_memory","final_memory")
        if completion:
            print("    receipt:", json.dumps({key:completion[key] for key in keys if key in completion}, sort_keys=True))
        for trial in completion.get("trials", []):
            keys = ("trial","cadence_ticks","steps","physical_steps","mean_progress_speed","steady_progress_speed",
                    "steady_vx_p10","steady_vx_p50","steady_vx_p90","steady_mean_propulsor_wetness")
            print("    cruise:", json.dumps({key:trial[key] for key in keys if key in trial}, sort_keys=True))
for path in sorted(root.rglob("*.log"))[:100]:
    lines = path.read_text(errors="replace").splitlines()
    hits = [i for i, line in enumerate(lines) if re.search(r"\bERROR:|\bFAIL(?:ED)?\b|error:|Error \d|Assertion|Traceback", line)]
    completions = [line for line in lines if re.search(r"\bPASS\b|\bpassed\b|checks=|assertions=|semantic_steps=|semantic_ticks=", line)]
    if completions:
        print("\n", path, "bounded completion excerpts; original remains authoritative")
        for line in completions[-12:]: print(line[:1000])
    if not hits:
        continue
    selected = set()
    for i in hits[:30]:
        selected.update(range(max(0, i - 1), min(len(lines), i + 3)))
    print("\n", path, "diagnostic lines; complete original is retained")
    for i in sorted(selected):
        print(f"{i+1}: {lines[i][:600]}")
