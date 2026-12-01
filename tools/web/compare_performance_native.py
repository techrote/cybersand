#!/usr/bin/env python3
"""Compare source-bound equal-work campaigns; timing remains descriptive.

Different code inputs are expected for an A/B. Corpus, execution scope, work,
and terminal physical/content/state hashes must match for a speed comparison.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import statistics

from run_performance_native import CORPUS, finite_numbers, validate_row


def compare(a: dict, b: dict) -> dict:
    errors = []
    fixtures = {f["id"]: f for f in json.loads(CORPUS.read_text())["fixtures"]}
    for label, campaign in (("baseline", a), ("candidate", b)):
        if campaign.get("schema") != "cybersand-web-performance-campaign-v1" or campaign.get("status") != "complete":
            errors.append(label + " campaign is incomplete or failed")
        if campaign.get("source_unchanged") is not True or not campaign.get("source", {}).get("inputs_sha256"):
            errors.append(label + " lacks stable source identity")
        if not campaign.get("binaries") or campaign.get("parity_failures"):
            errors.append(label + " lacks runtime identity or has parity failures")
        build = campaign.get("build_receipt", {})
        if (build.get("status") != "complete" or build.get("source_unchanged") is not True
                or build.get("source", {}).get("inputs_sha256") != campaign.get("source", {}).get("inputs_sha256")
                or build.get("binaries") != campaign.get("binaries")):
            errors.append(label + " build/source/executable join is incomplete")
        if not finite_numbers(campaign):
            errors.append(label + " contains a non-finite numeric observation")
    if a.get("corpus_sha256") != b.get("corpus_sha256"):
        errors.append("corpus identities differ")

    def groups(campaign: dict) -> dict:
        grouped = {}
        for receipt in campaign.get("rows", []):
            if receipt.get("ok") is not True or receipt.get("errors"):
                errors.append("failed row cannot be silently excluded")
                continue
            key = tuple(receipt.get(k) for k in ("fixture", "requested_workers", "warmup", "ticks"))
            if key[0] not in fixtures:
                errors.append("unknown corpus fixture")
                continue
            row_errors = validate_row(receipt.get("native"), fixtures[key[0]], key[1], key[2], key[3],
                                      campaign.get("build_receipt"))
            if row_errors:
                errors.extend([str(key) + ": " + error for error in row_errors])
                continue
            grouped.setdefault(key, []).append(receipt)
        return grouped

    ga, gb = groups(a), groups(b)
    if not ga or set(ga) != set(gb):
        errors.append("equal-work comparison groups differ or are empty")
    rows = []
    for key in sorted(set(ga) & set(gb)):
        controls, candidates = ga[key], gb[key]
        hashes = {tuple(r["native"].get(k) for k in
                        ("physical_state_hash_version", "physical_state_hash", "state_hash", "content_hash"))
                  for r in controls + candidates}
        parity = len(hashes) == 1 and all(v is not None for h in hashes for v in h)
        if not parity:
            errors.append("terminal physical/state/content mismatch: " + str(key))
        def median(field: str, items: list[dict]) -> float:
            values = [r["native"][field] for r in items]
            return statistics.median(values)
        baseline_rate = median("semantic_native_ticks_per_second", controls)
        candidate_rate = median("semantic_native_ticks_per_second", candidates)
        baseline_ns = statistics.median(r["native"]["native_ns"]["p50"] for r in controls)
        candidate_ns = statistics.median(r["native"]["native_ns"]["p50"] for r in candidates)
        rows.append({"fixture": key[0], "workers": key[1], "warmup": key[2], "ticks": key[3],
                     "baseline_repeats": len(controls), "candidate_repeats": len(candidates),
                     "terminal_parity": parity, "baseline_median_tick_ns": baseline_ns,
                     "candidate_median_tick_ns": candidate_ns,
                     "native_tick_time_ratio": candidate_ns / baseline_ns if baseline_ns > 0 else None,
                     "baseline_semantic_ticks_per_second": baseline_rate,
                     "candidate_semantic_ticks_per_second": candidate_rate,
                     "semantic_throughput_ratio": candidate_rate / baseline_rate if baseline_rate > 0 else None})
    return {"schema": "cybersand-web-performance-comparison-v1", "ok": not errors,
            "errors": errors, "baseline_source": a.get("source"), "candidate_source": b.get("source"),
            "runtime_scopes": [a.get("runtime"), b.get("runtime")], "rows": rows,
            "timing_gate": "descriptive-only",
            "scope": "Identical registered work and exact terminal hashes required. Medians across retained repeats; no tight hosted performance threshold. Different runtimes remain explicit. Source-bound experiment evidence is not owner hardware acceptance."}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("comparison output already exists")
    result = compare(json.loads(args.baseline.read_text()), json.loads(args.candidate.read_text()))
    result["receipt_inputs"] = {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in (args.baseline, args.candidate)}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"ok": result["ok"], "rows": len(result["rows"]), "errors": result["errors"]}))
    return int(not result["ok"])


if __name__ == "__main__":
    raise SystemExit(main())
