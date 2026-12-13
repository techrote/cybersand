#!/usr/bin/env python3
"""Audit new campaign custody and append evidence to immutable historical rows.

The #835 index is a console/archival index, not complete old configurations.
Same-case matches are therefore evidence pointers, never retrospective PASSes.
Selected-versus-candidate comparisons additionally require identical current
configuration, fixture files, engine and native library before reporting change.
"""
from __future__ import annotations

import argparse
from collections import Counter
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import compare_rapier_adversarial_closure as frozen


def campaign(path, role):
    identity = frozen.load(path / "identity.json")
    plan = frozen.load(path / "plan.json")
    adapters = {row["adapter"] for row in plan}
    if len(adapters) != 1:
        raise ValueError("Campaign mixes adapters: " + str(path))
    platform = str(identity["platform"]).split("-", 1)[0].lower()
    if platform not in ("linux", "windows"):
        raise ValueError("Unregistered platform: " + platform)
    adapter = next(iter(adapters))
    info, rows = frozen.read_campaign(path, platform, adapter, identity["lab_source"], identity["target_source"])
    results = frozen.load(path / "campaign.json")["results"]
    for row, result in zip(rows, results):
        row.update(role=role, platform=platform, adapter=adapter, campaign=str(path),
                   configuration=result["configuration"], identity_sha256=info["identity_sha256"])
    return dict(info, role=role, path=str(path), platform=platform, adapter=adapter,
                identity=identity), rows


def key(row):
    return row["platform"], row["adapter"], row["case"], row["bodies"], row["repetition"]


def source_projection(identity):
    # Backend byte differences are intentional. Everything else that executes
    # the fixture must remain identical for this causal mechanical comparison.
    native = {k: v for k, v in identity["runtimes"].items() if "cybersand_native" in k}
    inputs = {k: v for k, v in identity["project_inputs"].items()
              if not (k.startswith("addons/godot-rapier2d/bin/") and k.endswith((".so", ".dll")))}
    return {"engine": identity["godot_sha256"], "version": identity["godot_version"],
            "lab_files": identity["lab_files"], "project_inputs": inputs,
            "native": native, "policy": identity["policy_sha256"]}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--selected", type=Path, action="append", default=[])
    parser.add_argument("--candidate", type=Path, action="append", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    if args.output.exists():
        parser.error("Preserve previous report; choose a fresh output")
    history = frozen.load(frozen.LEDGER)
    old = frozen.historical_rows(history)
    campaigns, fresh = [], []
    for role, paths in (("selected", args.selected), ("candidate", args.candidate)):
        for path in paths:
            info, rows = campaign(path.resolve(), role)
            campaigns.append(info)
            fresh.extend(rows)
    by_path = {row["path"]: row for row in campaigns}
    selected = {}
    for row in fresh:
        if row["role"] == "selected":
            if key(row) in selected:
                raise ValueError("Ambiguous selected counterpart: " + str(key(row)))
            selected[key(row)] = row
    comparisons = []
    for current in [r for r in fresh if r["role"] == "candidate"]:
        previous = selected.get(key(current))
        if previous is None:
            continue
        same_configuration = previous["configuration"] == current["configuration"]
        same_executable_sources = source_projection(by_path[previous["campaign"]]["identity"]) == source_projection(by_path[current["campaign"]]["identity"])
        comparisons.append({"key": key(current), "selected_label": previous["label"], "candidate_label": current["label"],
                            "selected_campaign": previous["campaign"], "candidate_campaign": current["campaign"],
                            "same_configuration": same_configuration, "same_executable_sources_except_backend": same_executable_sources,
                            "comparison_admitted": same_configuration and same_executable_sources,
                            "selected_disposition": previous["disposition"], "candidate_disposition": current["disposition"],
                            "selected_failures": previous["failed_check_codes"], "candidate_failures": current["failed_check_codes"]})
    historical = []
    for row in old:
        matches = [r for r in fresh if r["role"] == "candidate" and r["platform"] == row["os"]
                   and r["adapter"] == row["adapter"] and r["case"] == row["case_id"] and r["bodies"] == row["bodies"]]
        historical.append({"original": row, "original_verdict_preserved": True,
                           "evidence_scope": "same platform/adapter/case/population; original configuration equality not established",
                           "fresh_evidence": [{k: r[k] for k in ("campaign", "label", "disposition", "failed_check_codes", "identity_sha256")} for r in matches],
                           "status": "FRESH_COUNTERPART_AVAILABLE" if matches else "ORIGINAL_SCOPE_NOT_REEXECUTED"})
    report = {"schema": "cybersand.rapier-production.historical-evidence.v1", "custody_valid": True,
              "historical_index_sha256": frozen.sha(frozen.LEDGER), "historical_source_run": history["source_run"],
              "historical_totals": history["totals"], "historical_executions": sum(history["totals"].values()),
              "historical_nonpassing_rows": len(old), "historical_rows": historical,
              "historical_verdicts_changed": False, "owner_physical_acceptance": False,
              "campaigns": campaigns, "current_comparisons": comparisons,
              "fresh_counts_by_role": {role: dict(Counter(r["disposition"] for r in fresh if r["role"] == role)) for role in ("selected", "candidate")},
              "independently_recomputed_motion_checks": sum(info["recomputed_motion_checks"] for info in campaigns),
              "scope": "Custody and matched mechanical counterpart evidence; no platform extrapolation or historical verdict replacement"}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as stream:
        json.dump(report, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")
    print(json.dumps({k: report[k] for k in ("custody_valid", "historical_executions", "historical_nonpassing_rows", "fresh_counts_by_role", "independently_recomputed_motion_checks")}, sort_keys=True))
    print("Matched comparisons admitted:", sum(row["comparison_admitted"] for row in comparisons), "of", len(comparisons))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
