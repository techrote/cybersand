#!/usr/bin/env python3
"""Reread the final mixed largest-forest population without changing its gate.

Complete groups retain the original qualification. Censored groups use the
unchanged strict prefix function. The original all-censored v1 reader is kept
unchanged and its refusal of this mixed population is retained separately.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
CASE = "botanical-forest-8192x1024"
ARCHIVE_SHA = "4e54b2fa9ff3861387051a6c56f4b4bb1af99e494aef0f6c464f7d318dc41254"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--timing", type=Path, required=True)
    parser.add_argument("--v1-refusal", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root = args.repository.resolve(strict=True)
    assert not args.output.exists(), "choose a new immutable review output"
    helpers = {}
    for name in ("compare.py", "timing.py", "review.py", "censored_review.py"):
        path = "tools/megaflora_performance/" + name
        raw = (root / path).read_bytes()
        assert raw == subprocess.check_output(["git", "show", SOURCE + ":" + path], cwd=root)
        helpers[path] = sha(raw)
    sys.path.insert(0, str(root / "tools/megaflora_performance"))
    import compare
    import censored_review
    import review
    import timing

    archive = args.archive.read_bytes()
    receipt = json.loads((args.archive.parent / "download-receipt.json").read_text())
    assert len(archive) == 34208062 and sha(archive) == ARCHIVE_SHA
    assert receipt["artifact"]["id"] == 15707154768
    assert receipt["artifact"]["workflow_run"]["head_sha"] == SOURCE
    assert receipt["artifact"]["workflow_run"]["id"] == 47066389080
    with zipfile.ZipFile(args.archive) as z:
        names = [n for n in z.namelist() if not n.endswith("/")]
        assert len(names) == len(set(names)) == len(receipt["members"]) == 190
        assert set(names) == set(receipt["members"])
        for name in names:
            raw = z.read(name)
            expected = receipt["members"][name]
            assert len(raw) == expected["bytes"] and sha(raw) == expected["sha256"]
            assert raw == (args.timing.parent / name).read_bytes()
        assert z.read("report.json") == args.timing.read_bytes()

    refusal = args.v1_refusal.read_bytes()
    assert b"ValueError: censored comparison: original refusal was changed" in refusal
    checked = review.review(args.timing.resolve(strict=True), root, SOURCE)
    original = json.loads(args.timing.read_text())
    assert original["status"] == "failed"
    assert original["cases"] == [CASE] and original["workers"] == [1, 2, 4, 6]
    assert original["abba_blocks"] == 1 and original["native_budget_seconds"] == 600
    assert checked["source_inputs"]["control"]["commit"] == CONTROL
    assert [g["qualified_comparison"] for g in checked["groups"]] == [False, False, True, True]
    groups = []
    for group in checked["groups"]:
        observations = []
        for item in group["runs"]:
            summary = item["result"]["summary"]
            assert (summary["case"], summary["width"], summary["height"], summary["planned_ticks"],
                    summary["native_budget_seconds"], summary["configured_workers"]) == (
                        CASE, 8192, 1024, 32768, 600, group["workers"])
            directory = args.timing.parent / "runs" / f"{CASE}-w{group['workers']}" / f"{item['sequence']}-{item['role']}" / CASE
            rows = censored_review.rows_from_text(timing.text(directory / "ticks.csv"), summary)
            observations.append({
                "role": item["role"], "sequence": item["sequence"], "summary": summary,
                "returncode": item["process"]["returncode"], "rows": rows,
                "recipe_sha256": compare.digest(directory / "seed-recipe.rects"),
                "semantic_census": item["result"]["semantic_census"],
                "original_process": item["process"], "result": item["result"],
            })
        complete = group["qualified_comparison"]
        prefixes = []
        if complete:
            work = [censored_review.semantic_work(r["rows"]) for r in observations]
            assert all(w == work[0] for w in work[1:])
            for item in observations:
                assert item["returncode"] == 0 and item["summary"]["completed_window"] is True
                assert len(item["rows"]) == 32768 and item["summary"]["native_seconds"] <= 600
                assert item["summary"]["final_flora"] == 812661
                assert item["summary"]["content_hash"] == "417c0de03731a2d1"
        else:
            prefixes = [censored_review.compare_prefix(a, b)
                        for a in observations if a["role"] == "control"
                        for b in observations if b["role"] == "candidate"]
            assert len(prefixes) == 4 and group["speedups"] == {}
        groups.append({
            "requested_workers": group["workers"],
            "original_complete_group_qualification": complete,
            "qualified_full_window_speedups": group["speedups"] if complete else None,
            "exact_censored_prefix_pairs": prefixes,
            "observations": [{
                "role": item["role"], "sequence": item["sequence"],
                "returncode": item["returncode"],
                "completed_ticks": len(item["rows"]),
                "complete_original_window": item["summary"]["completed_window"],
                "native_seconds_from_integer_rows": sum(int(r["native_ns"]) for r in item["rows"]) / 1e9,
                "observed_workers": sorted({int(r["observed_workers"]) for r in item["rows"]}),
                "recipe_sha256": item["recipe_sha256"],
                "complete_work_sha256": sha(json.dumps(censored_review.semantic_work(item["rows"]), sort_keys=True).encode()),
                "original_process": item["original_process"],
                "original_all_window": item["result"]["all"],
                "original_final_census": item["semantic_census"][-1],
            } for item in observations],
        })
    result = {
        "schema": "cybersand.material-closure-003.independent-largest-mixed-timing.v1",
        "status": "reviewed-original-requirement-still-failed",
        "requirement": "matched-botanical-forest-8192x1024",
        "original_disposition": "failed", "final_executed_disposition": "failed",
        "source_commit": SOURCE, "control_commit": CONTROL,
        "run_id": 47066389080, "run_attempt": 1, "job_id": 144114772613,
        "artifact_id": 15707154768, "artifact_bytes": len(archive), "artifact_sha256": ARCHIVE_SHA,
        "raw_report_sha256": sha(args.timing.read_bytes()), "raw_members_verified": 190,
        "hardware": checked["hardware"], "frozen_review_helpers": helpers,
        "native_source_and_build_custody_verified": True,
        "original_raw_reductions_reexecuted": True,
        "complete_candidates": 8, "complete_controls": 4, "censored_controls": 4,
        "complete_original_worker_groups": [4, 6], "incomplete_original_worker_groups": [1, 2],
        "qualified_full_population_speedup": None,
        "strict_all_censored_v1_refusal_sha256": sha(refusal),
        "strict_all_censored_v1_modified": False,
        "strict_v1_scope": "The original v1 supplement requires all controls censored; its refusal is correct for this mixed final population",
        "groups": groups, "worker_census_parity": checked["worker_parity"],
        "historical_amd_failure_replaced": False, "admission_changed": False,
        "execution_repeated": False, "owner_adjudication_required": True,
        "physical_owner_acceptance": False,
        "scope": "Original full timed population on fresh Intel 6975P-C: complete four/six-worker ratios and exact one/two-worker censored evidence stay separate; no pooling, extrapolation or full-population pass",
    }
    compare.write(args.output, result)
    print(json.dumps({k: result[k] for k in ("status", "complete_candidates", "complete_controls", "censored_controls", "complete_original_worker_groups", "incomplete_original_worker_groups")}))


if __name__ == "__main__":
    main()
