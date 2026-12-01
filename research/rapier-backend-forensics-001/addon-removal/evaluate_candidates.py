#!/usr/bin/env python3
"""Adjudicate retained addon measurements against pre-execution hypotheses."""
from __future__ import annotations
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def physics(result):
    return {k: v for k, v in result.items() if k not in
            {"godot", "thread_environment", "thread_name_counts"}}


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def measurements(row):
    value = row["result"]
    if "before_remove" in value:
        return {"before": list(map(len, value["before_remove"])),
                "after": list(map(len, value["after_five_more_steps"])),
                "after_body_free": list(map(len, value["after_body_free_and_step"]))}
    if "snapshots" in value:
        return {"before": [len(q["hits"]) for q in value["snapshots"][0]["queries"]],
                "after": [len(q["hits"]) for q in value["snapshots"][-1]["queries"]]}
    return {k: value[k] for k in ["left_final", "right_final", "contact_impulse_peaks",
            "removed_footprint_supports_body", "retained_footprint_supports_body"]}


def query_identity(row):
    config, value = row["parameters"], row["result"]
    if config["case"] == "ghost_collision":
        return None
    if config["case"] == "query_transition":
        count, removed = config["shape_count"], config["remove_index"]
        disabled = config.get("disabled_index", -1)
        before = [[i] if i != disabled else [] for i in range(count)]
        after = [[] if i in (disabled, removed) else [i - int(i > removed)] for i in range(count)]
        if config.get("operation") in ("clear", "remove_all"):
            after = [[] for _ in range(count)]
    else:
        before = [[0], [1], [2], []]
        after = [[0], [1], [], []] if config["mutation"] == "remove" else [[0], [1], [2], [2]]
    snapshots = [value["snapshots"][0], value["snapshots"][-1]]
    actual = [[sorted(h["shape_index"] for h in q["hits"]) for q in s["queries"]] for s in snapshots]
    same_subject = all(h["subject_rid_matches"] for s in snapshots for q in s["queries"] for h in q["hits"])
    return {"matches_declared_child_indices_and_body": actual == [before, after] and same_subject,
            "before": actual[0], "after": actual[1]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    hypotheses_path = HERE / "candidate-hypotheses.json"
    hypotheses = json.loads(hypotheses_path.read_text())
    receipt_path = args.campaign_root / "build-receipt.json"
    receipt = json.loads(receipt_path.read_text())
    expected = hypotheses["expected_topology_correct_by_case"]
    variants = list(expected)
    errors = []
    if receipt.get("variants") != variants or not receipt.get("apparatus_completed"):
        errors.append("The four source-variant apparatus stages did not complete")
    historical_path = HERE / "observations.jsonl"
    historical = {(r["case"], r["workers"], r["attempt"]): r
                  for r in map(json.loads, historical_path.read_text().splitlines())
                  if r["variant"] == "official"}
    result = {"schema": "rapier-addon-candidate-adjudication/v2",
              "evaluator_sha256": sha(Path(__file__)),
              "build_receipt_sha256": sha(receipt_path),
              "hypotheses_sha256": sha(hypotheses_path),
              "historical_official_observations_sha256": sha(historical_path),
              "variants": {}, "cases": {}, "errors": errors,
              "scope": "Finite isolated Linux addon controls; no production migration acceptance"}
    preflight = {v["variant"]: v for v in hypotheses["source_preflight"]["variants"]}
    for variant in variants:
        path = args.campaign_root / variant / "campaign.json"
        campaign = json.loads(path.read_text())
        rows = campaign["rows"]
        actual_keys = [(r["case"], r["workers"], r["attempt"]) for r in rows]
        expected_keys = {(c, t, a) for c in expected[variant] for t in [1, 4] for a in range(3)}
        if len(actual_keys) != 90 or set(actual_keys) != expected_keys:
            errors.append(variant + ": missing, duplicate or unexpected measurements")
        if any(not r.get("execution_ok") or r.get("timed_out") or r.get("diagnostics") for r in rows):
            errors.append(variant + ": apparatus failure")
        if receipt[variant]["changed_source_sha256"] != preflight[variant]["source_sha256"]:
            errors.append(variant + ": compiled source differs from registered candidate")
        if campaign["library_sha256"] != receipt[variant]["library_sha256"]:
            errors.append(variant + ": measured library differs from built library")
        if campaign["godot_sha256"] != receipt["godot_sha256"]:
            errors.append(variant + ": Godot identity mismatch")
        groups = defaultdict(list)
        for row in rows:
            groups[row["case"]].append(row)
        for case, expected_correct in expected[variant].items():
            values = groups[case]
            outcome = all(r.get("topology_correct") is expected_correct for r in values) and len(values) == 6
            repeat_equal = len({canonical(physics(r["result"])) for r in values}) == 1
            if not outcome:
                errors.append(f"{variant}/{case}: registered source hypothesis was falsified")
            if not repeat_equal:
                errors.append(f"{variant}/{case}: finite repeats or pool profiles differ")
            identity = query_identity(values[0]) if values else None
            if expected_correct and identity is not None and not identity["matches_declared_child_indices_and_body"]:
                errors.append(f"{variant}/{case}: positive case has incorrect body or child identity")
            result["cases"].setdefault(case, {})[variant] = {
                "observed_correct_rows": sum(bool(r.get("topology_correct")) for r in values),
                "registered_expected_correct": expected_correct, "hypothesis_matched": outcome,
                "six_physics_observations_equal": repeat_equal,
                "measurements": measurements(values[0]) if values else None,
                "query_identity": identity,
                "query_identity_required_for_positive_case": expected_correct and identity is not None,
            }
        result["variants"][variant] = {"campaign_sha256": sha(path), "rows": len(rows),
            "topology_correct_rows": sum(bool(r.get("topology_correct")) for r in rows),
            "library_sha256": campaign["library_sha256"]}
        if variant == "stock":
            result["stock_matches_prior_official_physics"] = all(
                (r["case"], r["workers"], r["attempt"]) in historical and
                physics(r["result"]) == physics(historical[(r["case"], r["workers"], r["attempt"])]["result"])
                for r in rows) and len(rows) == 90
    if not result.get("stock_matches_prior_official_physics"):
        errors.append("Source-built stock differs from the retained official physics observations")
    result["verdict"] = "HYPOTHESES_MATCHED" if not errors else "REVIEW_OBSERVATIONS"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"verdict": result["verdict"], "errors": errors,
                      "variants": result["variants"],
                      "stock_matches_prior_official_physics": result.get("stock_matches_prior_official_physics")}))
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
