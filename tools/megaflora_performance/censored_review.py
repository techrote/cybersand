#!/usr/bin/env python3
"""Supplement an authenticated failed botanical comparison with censored evidence.

The registered 600-native-second result is never promoted. Equal completed
prefixes and lower bounds are separate observations, not full-window speedups.
The original independent reviewer authenticates source, builds and raw ledgers
before this module computes any supplementary timing quantity.
"""
from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import compare
import review
import timing

CASE = "botanical-forest-8192x1024"
TICKS = 32768
BUDGET_SECONDS = 600
WORKERS = (1, 2, 4, 6)
NONWORK = {"native_ns", "observed_workers"}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError("censored comparison: " + message)


def rows_from_text(text: str, summary: dict) -> list[dict]:
    """Refuse gaps, duplicates, malformed durations and summary/ledger drift."""
    reader = csv.DictReader(text.splitlines())
    fields = reader.fieldnames
    require(fields is not None and len(fields) == len(set(fields)), "duplicate or absent columns")
    require({"tick", "native_ns", "observed_workers", "visited_cells", "active_blocks_after", "scheduled_cores"}.issubset(fields),
            "required work columns are absent")
    rows = list(reader)
    require(bool(rows), "no completed prefix")
    for expected, row in enumerate(rows, 1):
        require(set(row) == set(fields), "row shape differs")
        require(all(isinstance(value, str) and value.isascii() and value.isdecimal()
                    for value in row.values()), "work values must be unsigned decimal integers")
        require(int(row["tick"]) == expected, "tick gap, duplicate or reordering")
        require(int(row["observed_workers"]) <= summary["configured_workers"], "worker observation exceeds request")
    require(len(rows) == summary["completed_ticks"], "completed tick count differs")
    total = sum(int(row["native_ns"]) for row in rows)
    require(total > 0, "zero-duration prefix")
    require(abs(total - summary["native_seconds"] * 1e9) <= 1,
            "native duration differs from original summary")
    return rows


def semantic_work(rows: list[dict]) -> list[dict]:
    return [{key: value for key, value in row.items() if key not in NONWORK} for row in rows]


def compare_prefix(control: dict, candidate: dict) -> dict:
    """Compare one censored control with one complete candidate at equal ticks."""
    cs, ns = control["summary"], candidate["summary"]
    for key in ("case", "width", "height", "planned_ticks", "native_budget_seconds", "configured_workers"):
        require(cs[key] == ns[key], "different conditions: " + key)
    require(control["returncode"] == 2 and cs["completed_window"] is False,
            "control is not an original native-budget stop")
    require(cs["completed_ticks"] < cs["planned_ticks"] and cs["native_seconds"] >= BUDGET_SECONDS,
            "control stop is not right-censored by its native budget")
    require(candidate["returncode"] == 0 and ns["completed_window"] is True
            and ns["completed_ticks"] == ns["planned_ticks"] and ns["native_seconds"] <= BUDGET_SECONDS,
            "candidate did not complete within its original budget")
    count = len(control["rows"])
    require(count == cs["completed_ticks"] and count <= len(candidate["rows"]), "prefix coverage differs")
    require(control["recipe_sha256"] == candidate["recipe_sha256"], "authored recipes differ")
    prefix = candidate["rows"][:count]
    require(semantic_work(control["rows"]) == semantic_work(prefix), "completed-prefix work differs")
    cw, nw = timing.window(control["rows"]), timing.window(prefix)
    require(nw["native_seconds"] > 0, "candidate prefix has no duration")
    # Continuation must add non-negative measured time to a control that already
    # spent this much. No extrapolation of its prefix rate is permitted. Use >=,
    # not strict >: the clock could in principle round remaining ticks to zero.
    lower_bound = cw["native_seconds"] / ns["native_seconds"]
    common = {int(row["tick"]): row for row in candidate["semantic_census"]}
    shared = [row for row in control["semantic_census"] if int(row["tick"]) in common]
    require(bool(shared) and all(row == common[int(row["tick"])] for row in shared),
            "shared census differs or is absent")
    return {
        "control_sequence": control["sequence"], "candidate_sequence": candidate["sequence"],
        "common_completed_ticks": count, "equal_authored_recipe": True,
        "all_prefix_work_columns_equal": True,
        "shared_census_ticks": [row["tick"] for row in shared], "shared_census_equal": True,
        "control_prefix": cw, "candidate_same_prefix": nw,
        "same_prefix_throughput_ratio": cw["native_seconds"] / nw["native_seconds"],
        "conditional_full_window_ratio_lower_bound": lower_bound,
        "bound_relation": ">=",
        "bound_condition": "If this exact interrupted control process were continued without resetting its accumulated native timer",
        "bound_does_not_establish": ["actual control completion", "complete matched speedup", "unobserved rest performance"],
        "qualified_full_window_speedup": None,
    }


def supplement(path: Path, repository: Path, candidate: str) -> dict:
    checked = review.review(path, repository, candidate)
    original = json.loads(path.read_text())
    require(original["status"] == "failed", "expected original failed campaign")
    require(original["cases"] == [CASE] and original["workers"] == list(WORKERS), "original population differs")
    require(original["native_budget_seconds"] == BUDGET_SECONDS and original["abba_blocks"] == 1,
            "original budget or ABBA population differs")
    groups = []
    for group in checked["groups"]:
        require(group["qualified_comparison"] is False and group["speedups"] == {}, "original refusal was changed")
        observations = []
        for item in group["runs"]:
            summary = item["result"]["summary"]
            require(summary["case"] == CASE and summary["width"] == 8192 and summary["height"] == 1024
                    and summary["planned_ticks"] == TICKS and summary["native_budget_seconds"] == BUDGET_SECONDS,
                    "original scientific window differs")
            directory = path.parent / "runs" / f"{CASE}-w{group['workers']}" / f"{item['sequence']}-{item['role']}" / CASE
            inventory = json.loads((directory / "raw-inventory.json").read_text())
            require(sum(row["path"] == "ticks.csv" for row in inventory) == 1, "tick inventory is not unique and complete")
            observations.append({
                "role": item["role"], "sequence": item["sequence"], "summary": summary,
                "returncode": item["process"]["returncode"],
                "rows": rows_from_text(timing.text(directory / "ticks.csv"), summary),
                "recipe_sha256": compare.digest(directory / "seed-recipe.rects"),
                "semantic_census": item["result"]["semantic_census"],
            })
        pairs = [compare_prefix(control, other) for control in observations if control["role"] == "control"
                 for other in observations if other["role"] == "candidate"]
        require(len(pairs) == 4, "complete original two-by-two observation population is absent")
        groups.append({"case": CASE, "configured_workers": group["workers"], "pairs": pairs,
                       "original_disposition": "failed", "qualified_full_window_speedup": None})
    return {
        "schema": "cybersand.material-closure-003.censored-supplement.v1", "status": "supplement-complete",
        "original_report_sha256": compare.digest(path), "original_candidate": candidate,
        "original_control": checked["source_inputs"]["control"]["commit"],
        "native_source_and_build_custody_verified": True, "raw_ledgers_reduced_independently": True,
        "original_hardware": checked["hardware"], "groups": groups,
        "original_disposition": "failed", "admission_changed": False, "execution_repeated": False,
        "owner_adjudication_required": True, "physical_owner_acceptance": False,
        "interpretation": "Every prefix ratio compares equal semantic intervals. Each conditional lower bound uses accumulated censored control time divided by complete candidate time, without extrapolating missing control ticks. Neither changes the original failed matched requirement.",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timing", type=Path, required=True)
    parser.add_argument("--repository", type=Path, default=compare.ROOT)
    parser.add_argument("--candidate", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "output must be new")
    result = supplement(args.timing.resolve(strict=True), args.repository.resolve(strict=True), args.candidate)
    compare.write(args.output, result)
    print(json.dumps({"status": result["status"], "original_disposition": result["original_disposition"],
                      "pair_count": sum(len(group["pairs"]) for group in result["groups"]),
                      "admission_changed": False}))


if __name__ == "__main__":
    main()
