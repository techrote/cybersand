#!/usr/bin/env python3
"""Compare already authenticated, source-scoped botanical cost analyses."""
import csv
import hashlib
import itertools
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FOLDERS = (
    "run46806734938-a7927aad",
    "run46809919736-edb56fd8",
    "run46812216516-e098bbf6",
)


def main():
    inputs, analyses, summaries = [], [], []
    for name in FOLDERS:
        raw = (ROOT / name / "analysis.json").read_bytes()
        analysis = json.loads(raw)
        analyses.append(analysis)
        archive = json.loads((ROOT / name / "archive-identity.json").read_bytes())
        inputs.append({"path": name + "/analysis.json",
                       "sha256": hashlib.sha256(raw).hexdigest(),
                       "artifact_sha256": archive["sha256"],
                       "artifact_bytes": archive["bytes"],
                       "source_commit": analysis["source_commit"]})
        windows = {w["path"]: w for w in analysis["windows"]}
        forest = windows["scale/w4/botanical-forest-8192x1024"]
        summaries.append({
            "source_commit": analysis["source_commit"],
            "run_id": name.split("-")[0][3:],
            "status": analysis["original_campaign_status"],
            "runtime_windows": len(windows),
            "complete_windows": sum(w["complete"] for w in windows.values()),
            "incomplete_windows": sum(not w["complete"] for w in windows.values()),
            "required_w1_extent_family_complete": sum(w["complete"] for w in analysis["extent_coverage"]),
            "required_w1_extent_family_total": len(analysis["extent_coverage"]),
            "forest4096_w1_observed_ticks": windows["scale/w1/botanical-forest-4096x1024"]["observed_ticks"],
            "forest8192_w1_observed_ticks": windows["scale/w1/botanical-forest-8192x1024"]["observed_ticks"],
            "forest8192_w2_complete": windows["scale/w2/botanical-forest-8192x1024"]["complete"],
            "forest8192_w4_complete": forest["complete"],
            "forest8192_w4_active_tps": forest["active_window"]["ticks_per_second"],
            "forest8192_w4_active_p95_ms": forest["active_window"]["p95_ms"],
            "forest8192_w4_rest_p95_ms": forest["rest_window"]["p95_ms"],
            "forest8192_w4_rest_max_ms": forest["rest_window"]["max_ms"],
            "forest8192_w4_final_rest_ticks": forest["final_consecutive_rest_ticks"],
            "forest8192_w4_flora": forest["final_snapshot"]["flora_cells"],
            "forest8192_w4_content_hash": forest["final_snapshot"]["content_hash"],
        })
    pairs = []
    for left, right in itertools.combinations(analyses, 2):
        a = {w["path"]: w for w in left["windows"]}
        b = {w["path"]: w for w in right["windows"]}
        checks = []
        for path in sorted(a.keys() & b.keys()):
            x, y = a[path], b[path]
            if not (x["complete"] and y["complete"]):
                continue
            checks.append({"path": path,
                           "equal_recipe": x["recipe_sha256"] == y["recipe_sha256"],
                           "equal_final_content": x["final_snapshot"]["content_hash"] == y["final_snapshot"]["content_hash"],
                           "equal_planned_and_observed_ticks": x["planned_ticks"] == y["planned_ticks"] == x["observed_ticks"] == y["observed_ticks"]})
        pairs.append({"left_source": left["source_commit"],
                      "right_source": right["source_commit"],
                      "jointly_complete_windows": len(checks),
                      "all_equal_recipe_content_window": all(all(c[k] for k in ("equal_recipe", "equal_final_content", "equal_planned_and_observed_ticks")) for c in checks),
                      "checks": checks})
    output = {"schema": "megaflora002.cross-source-costs.v1", "inputs": inputs,
              "runs": summaries, "complete_window_comparisons": pairs,
              "interpretation": {
                  "timing_pooled": False,
                  "cross_run_timing_difference_attributed_to_code": False,
                  "registered_95_percent_gate_evaluated": False,
                  "incomplete_windows_omitted_from_campaign_status": False,
                  "note": "Separate hosted executions; uncontrolled host scheduling. Complete content comparison does not promote partial windows or qualify the failed full campaign."}}
    (ROOT / "cross-source-comparison.json").write_text(json.dumps(output, indent=2, sort_keys=True) + "\n")
    with (ROOT / "cross-source-comparison.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(summaries[0]))
        writer.writeheader()
        writer.writerows(summaries)
    print(json.dumps({"runs": summaries, "jointly_complete_equal": [
        {"windows": p["jointly_complete_windows"], "equal": p["all_equal_recipe_content_window"]} for p in pairs]}, indent=2))


if __name__ == "__main__":
    main()
