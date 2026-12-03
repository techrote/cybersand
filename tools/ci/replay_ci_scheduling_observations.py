#!/usr/bin/env python3
"""Fixed original timing readback; no application execution or performance admission."""
from __future__ import annotations
import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import importlib
import json
import re
from pathlib import Path
import sys
import unittest

SOURCE = "ef21476c230d19fe900cec103e13ecbc981e5f1a"
TREE = "872a12562e6bbe7749a3e180b9ad407815046397"
BASE = "7b991938a2b66e3d82e062873eac654eada02282"
BASE_TREE = "0b031d490a90845bc3b0fa5c71f26d0eb70d3ec3"
RUN, BASE_RUN = 47014910818, 46772438207
PLANS = {"baseline": 15552901575, "prospective": 15674874113}
TIMING = {"baseline_original": 15555257042, "baseline_retry": 15554933605, "prospective": 15677653441}
COUNTS = {"linux": (565, 36), "windows": (533, 34)}
POLICY_FIELDS = ("execution_policy", "aggregate_admission", "aggregate_headroom_seconds",
                 "import_with_cleanup_seconds", "metadata_seconds", "setup_artifact_seconds",
                 "execution_seconds", "job_minutes")
HINTS = ("test_workbench_water_composition_native", "test_architecture_gameplay",
         "test_material_lab_ui", "test_material_lab_world",
         "test_persistent_area_advance_recovery", "test_persistent_area_hot_recovery")
LIMIT = 32 * 1024 * 1024
history = model = None


def require(ok, message):
    if not ok:
        raise ValueError(message)


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def source_identity(kind, attempt):
    return {"commit": SOURCE if kind == "prospective" else BASE,
            "tree": TREE if kind == "prospective" else BASE_TREE,
            "run_id": RUN if kind == "prospective" else BASE_RUN, "run_attempt": attempt}


def original_file(work, artifact, basename, inputs):
    directory = work / str(artifact)
    require(directory.is_dir() and not directory.is_symlink(), "Missing original artifact")
    require(not any(path.is_symlink() for path in directory.rglob("*")), "Original extraction has a symlink")
    paths = sorted(directory.rglob(basename))
    require(len(paths) == 1 and paths[0].is_file(), "Missing or duplicate original " + basename)
    require(paths[0].stat().st_size <= LIMIT, "Original file exceeds replay bound")
    raw = paths[0].read_bytes()
    require(len(raw) <= LIMIT, "Original bytes exceed replay bound")
    inputs[str(artifact) + "/" + str(paths[0].relative_to(directory))] = {"bytes": len(raw), "sha256": sha(raw)}
    return raw


def case_map(plan, expected_identity):
    require(model.validate_plan(plan) == expected_identity, "Original plan identity differs")
    result = {}
    for platform, population in COUNTS.items():
        part = plan[platform]
        require((part["case_count"], part["shard_count"]) == population, "Original case/shard population differs")
        require(all(len(shard["cases"]) <= 16 for shard in part["shards"]), "Sixteen-case capacity differs")
        result[platform] = {case["name"]: case for shard in part["shards"] for case in shard["cases"]}
    return result


def compare_obligations(left, right):
    result = {}
    for platform in ("linux", "windows"):
        def obligations(plan):
            return {case["name"]: {key: value for key, value in case.items() if key != "estimated_seconds"}
                    for shard in plan[platform]["shards"] for case in shard["cases"]}
        lcases, rcases = obligations(left), obligations(right)
        require(lcases == rcases, "Original case/command/display/watchdog obligations differ")
        require(all(key in left[platform] and key in right[platform] for key in POLICY_FIELDS),
                "Original full execution-policy fields are missing")
        policy = {key: left[platform][key] for key in POLICY_FIELDS}
        require(policy == {key: right[platform][key] for key in POLICY_FIELDS}, "Original execution boundaries differ")
        result[platform] = {"cases": len(lcases), "case_obligations_sha256": sha(canonical(lcases)),
                            "full_policy_sha256": sha(canonical(policy)), "equal": True}
    return result


def rows_from_bytes(raw, artifact):
    entries, errors = history.parse_jsonl(raw, {"kind": "retained-original", "artifact_id": artifact})
    require(not errors, "Original telemetry has malformed JSONL")
    require(len(entries) == sum(bool(line.strip()) for line in raw.splitlines()),
            "Original telemetry has unexpected schema or exceeded a bound")
    require(entries, "Original telemetry is empty")
    return entries


def classify(entries, *, kind, allowed_attempts, expected_cases, complete_attempt=None, require_success=False):
    cases, negatives, phases, identities, deltas, comparison_issues = {}, [], {}, Counter(), Counter(), Counter()
    for entry in entries:
        row = entry["record"]
        identity = model.identity(row.get("source"))
        require(identity["run_attempt"] in allowed_attempts
                and identity == source_identity(kind, identity["run_attempt"]),
                "Original observation has wrong source/tree/run/attempt")
        identities[str(identity["run_attempt"])] += 1
        delta = row["source"].get("tracked_delta_sha256")
        require(delta is None or isinstance(delta, str) and re.fullmatch(r"[0-9a-f]{64}", delta),
                "Original tracked-delta identity is malformed")
        deltas[delta or "none-recorded"] += 1
        comparison_issues.update(history.comparison_issues(row))
        platform = row.get("host", {}).get("platform", "").lower()
        require(platform in expected_cases, "Original observation has unsupported platform")
        phase = row.get("phase")
        require(isinstance(phase, str) and phase, "Original observation phase is missing")
        elapsed = model.seconds(row.get("wall_seconds"), "original process time", zero=True)
        group = phases.setdefault(platform + "/" + phase,
                                  {"observations": 0, "wall_seconds": 0.0, "results": Counter()})
        group["observations"] += 1
        group["wall_seconds"] += elapsed
        group["results"][str(row.get("result"))] += 1
        if phase != "case":
            continue
        name = row.get("fixture")
        require(name in expected_cases[platform], "Original case is absent from intended plan")
        key = (platform, name, identity["run_attempt"])
        require(key not in cases, "Duplicate original case in one telemetry packet")
        model.seconds(elapsed, "original case time")
        passed = (row.get("result") == "passed" and row.get("natural_completion") is True
                  and row.get("watchdog_reached") is False)
        cases[key] = {**entry, "passed": passed, "record_sha256": sha(canonical(row))}
        if not passed:
            negatives.append({**entry, "case_key": list(key)})
    if complete_attempt is not None:
        for platform in expected_cases:
            got = {name for p, name, attempt in cases if p == platform and attempt == complete_attempt}
            require(got == set(expected_cases[platform]), "Missing original complete-attempt case coverage")
        require(all(attempt == complete_attempt for _, _, attempt in cases),
                "Original complete attempt contains another producer attempt")
    if require_success:
        require(not negatives, "Failed original execution cannot become a successful timing population")
    return {"cases": cases, "negative_observations": negatives, "phases": phases,
            "source_attempt_observation_counts": dict(identities), "tracked_delta_observation_counts": dict(deltas),
            "upstream_comparability_issue_counts": dict(comparison_issues)}


def retained_aliases(original, retry, expected_retry_keys=None):
    aliases, new = [], []
    for key, value in retry["cases"].items():
        previous = original["cases"].get(key)
        if previous is None:
            require(key[2] == 2, "Retry introduces an unregistered original-attempt case")
            new.append({"case_key": list(key), "record_sha256": value["record_sha256"],
                        "passed": value["passed"], "origin": value["origin"]})
        else:
            require(previous["record_sha256"] == value["record_sha256"],
                    "Retained aliases contradict original observation bytes")
            aliases.append({"case_key": list(key), "record_sha256": value["record_sha256"],
                            "original_origin": previous["origin"], "retained_origin": value["origin"]})
    if expected_retry_keys is not None:
        require({tuple(item["case_key"]) for item in new} == expected_retry_keys,
                "Partial retry case population differs from original failed shard")
        require(all(item["passed"] for item in new),
                "Successful retry metadata contradicts an original failed retry case")
    return {"retained_alias_count": len(aliases), "retained_aliases": aliases,
            "actual_retry_case_count": len(new), "actual_retry_cases": new}


def load_summary(plan, population, attempt):
    result = {}
    for platform in ("linux", "windows"):
        values = {name: value for (p, name, a), value in population["cases"].items() if p == platform and a == attempt}
        shards = []
        for shard in plan[platform]["shards"]:
            selected = [values[case["name"]] for case in shard["cases"]]
            shards.append({"index": shard["index"], "cases": len(selected),
                "all_original_process_seconds": sum(value["record"]["wall_seconds"] for value in selected),
                "successful_process_seconds": sum(value["record"]["wall_seconds"] for value in selected if value["passed"]),
                "failed_or_incomplete_cases": [value["record"]["fixture"] for value in selected if not value["passed"]]})
        successful = [value["record"]["wall_seconds"] for value in values.values() if value["passed"]]
        result[platform] = {"cases": len(values), "successful_cases": len(successful),
            "failed_or_incomplete_cases": sorted(name for name, value in values.items() if not value["passed"]),
            "all_original_case_seconds": sum(value["record"]["wall_seconds"] for value in values.values()),
            "successful_case_seconds": sum(successful), "shards": shards,
            "largest_all_original_case_load_seconds": max(row["all_original_process_seconds"] for row in shards),
            "largest_successful_cases": [{"name": name, "seconds": value["record"]["wall_seconds"]}
                for name, value in sorted(values.items(), key=lambda pair: (-pair[1]["record"]["wall_seconds"], pair[0]))
                if value["passed"]][:10]}
    return result


def paired_successes(original, prospective):
    result = {}
    for platform in ("linux", "windows"):
        rows, excluded = [], []
        for (p, name, attempt), before in original["cases"].items():
            if p != platform or attempt != 1:
                continue
            after = prospective["cases"][(platform, name, 1)]
            if not before["passed"] or not after["passed"]:
                excluded.append(name)
                continue
            left, right = before["record"], after["record"]
            rows.append({"name": name, "baseline_seconds": left["wall_seconds"], "prospective_seconds": right["wall_seconds"],
                         "ratio": right["wall_seconds"] / left["wall_seconds"],
                         "fixture_sha256_equal": left.get("fixture_sha256") == right.get("fixture_sha256"),
                         "configuration_equal": left.get("configuration") == right.get("configuration"),
                         "baseline_comparability_issues": history.comparison_issues(left),
                         "prospective_comparability_issues": history.comparison_issues(right),
                         "hardware_cohort_equal": left.get("host", {}).get("hardware_cohort") ==
                                                  right.get("host", {}).get("hardware_cohort")})
        result[platform] = {"successful_named_pairs": len(rows), "excluded_negative_cases": sorted(excluded),
            "ratio_distribution": model.metrics.distribution([row["ratio"] for row in rows]),
            "registered_hint_observations": [row for row in rows if row["name"] in HINTS],
            "pairs": sorted(rows, key=lambda row: row["name"]), "causal_speedup": False, "hint_retuning_performed": False}
    return result


class Controls(unittest.TestCase):
    def population(self, attempt=1, failed=False):
        result = []
        for platform in ("linux", "windows"):
            row = {"schema": history.execution_telemetry.SCHEMA, "phase": "case", "fixture": "case",
                   "source": source_identity("baseline", attempt), "host": {"platform": platform},
                   "wall_seconds": 2.0, "result": "passed", "natural_completion": True, "watchdog_reached": False}
            if failed and platform == "windows":
                row.update(result="failed", natural_completion=False)
            result.append({"record": row, "origin": {"artifact_id": 1, "line": len(result) + 1}})
        return result

    def classify(self, entries, **kwargs):
        return classify(entries, kind="baseline", allowed_attempts={1, 2},
                        expected_cases={"linux": {"case": {}}, "windows": {"case": {}}}, **kwargs)

    def test_complete_positive(self):
        got = self.classify(self.population(), complete_attempt=1, require_success=True)
        self.assertEqual(len(got["cases"]), 2)

    def test_original_failure_remains_negative(self):
        got = self.classify(self.population(failed=True), complete_attempt=1)
        self.assertEqual(len(got["negative_observations"]), 1)
        self.assertFalse(got["cases"][("windows", "case", 1)]["passed"])
        with self.assertRaises(ValueError):
            self.classify(self.population(failed=True), complete_attempt=1, require_success=True)

    def test_wrong_source_and_boolean_attempt_refuse(self):
        for field, value in (("commit", "0" * 40), ("tree", "0" * 40), ("run_id", 9), ("run_attempt", True)):
            rows = self.population()
            rows[0]["record"]["source"][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.classify(rows, complete_attempt=1)

    def test_tracked_runtime_delta_is_retained_without_clean_source_claim(self):
        rows = self.population()
        rows[0]["record"]["source"]["tracked_delta_sha256"] = "d" * 64
        result = self.classify(rows, complete_attempt=1)
        self.assertEqual(result["tracked_delta_observation_counts"]["d" * 64], 1)
        self.assertEqual(result["upstream_comparability_issue_counts"]["uncommitted_source_delta"], 1)
        rows[0]["record"]["source"]["tracked_delta_sha256"] = "malformed"
        with self.assertRaises(ValueError):
            self.classify(rows, complete_attempt=1)

    def test_missing_duplicate_and_unexpected_case_refuse(self):
        rows = self.population()
        populations = [rows[:1], rows + [deepcopy(rows[0])]]
        wrong = deepcopy(rows)
        wrong[0]["record"]["fixture"] = "unexpected"
        populations.append(wrong)
        for entries in populations:
            with self.assertRaises(ValueError):
                self.classify(entries, complete_attempt=1)

    def test_nonfinite_or_nonpositive_case_duration_refuses(self):
        for value in (float("nan"), float("inf"), -1, 0, True):
            rows = self.population()
            rows[0]["record"]["wall_seconds"] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.classify(rows, complete_attempt=1)

    def test_retained_aliases_are_not_new_execution(self):
        original = self.classify(self.population(), complete_attempt=1)
        retry = self.classify(self.population() + self.population(attempt=2))
        got = retained_aliases(original, retry)
        self.assertEqual((got["retained_alias_count"], got["actual_retry_case_count"]), (2, 2))
        changed = self.population()
        changed[0]["record"]["wall_seconds"] = 3.0
        with self.assertRaises(ValueError):
            retained_aliases(original, self.classify(changed))

    def test_registered_partial_retry_coverage_refuses_missing_or_failed_case(self):
        original = self.classify(self.population(), complete_attempt=1)
        expected = {("linux", "case", 2), ("windows", "case", 2)}
        retry = self.classify(self.population(attempt=2))
        self.assertEqual(retained_aliases(original, retry, expected)["actual_retry_case_count"], 2)
        for rows in (self.population(attempt=2)[:1], self.population(attempt=2, failed=True)):
            with self.assertRaises(ValueError):
                retained_aliases(original, self.classify(rows), expected)

    def test_strict_json_and_foreign_schema_refuse(self):
        for raw in (b'{"schema":"foreign"}\n', b'{"result":"failed","result":"passed"}\n',
                    b'{"wall_seconds":NaN}\n'):
            with self.assertRaises(ValueError):
                rows_from_bytes(raw, 1)

    def test_original_case_and_watchdog_changes_refuse(self):
        def plan():
            return {p: {"shards": [{"cases": [{"name": "case", "flags": [], "requires_display": False,
                                               "timeout_seconds": 600, "estimated_seconds": 15}]}],
                        **{key: 1 for key in POLICY_FIELDS}} for p in ("linux", "windows")}
        left, right = plan(), plan()
        self.assertTrue(compare_obligations(left, right)["linux"]["equal"])
        right["linux"]["shards"][0]["cases"][0]["estimated_seconds"] = 750
        compare_obligations(left, right)
        right["linux"]["shards"][0]["cases"][0]["timeout_seconds"] = 601
        with self.assertRaises(ValueError):
            compare_obligations(left, right)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--work-root", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    source = args.source_dir.resolve()
    sys.dont_write_bytecode = True
    sys.path[:0] = [str(source / "tools/ci")]
    global history, model
    history, model = importlib.import_module("performance_history"), importlib.import_module("ci_schedule_model")
    require(all(Path(module.__file__).resolve().is_relative_to(source) for module in (history, model)),
            "Wrong frozen reader imported")
    verifier = importlib.import_module("verify_native_shards")
    identity = verifier.source_identity(source)
    require(identity["source_sha"] == SOURCE and identity["source_tree"] == TREE,
            "Original observation reader is not frozen candidate")
    if args.self_test:
        result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(Controls))
        return int(not result.wasSuccessful())
    require(args.work_root is not None and args.output is not None, "Original work root and output required")
    work, output = args.work_root.resolve(), args.output.resolve()
    require(work.is_dir() and not work.is_relative_to(source) and not output.is_relative_to(source),
            "Originals and derived report must remain outside frozen source")
    report = {"schema": "ci-renaissance-original-scheduling-replay-v1", "status": "failed",
              "qualification": "advisory-original-observation-replay", "fresh_execution": False,
              "performance_admission": "PERFORMANCE HOLD", "verifier_source": SOURCE, "verifier_tree": TREE,
              "inputs": {}, "errors": []}
    try:
        plans = {name: history.strict_json(original_file(work, artifact, "execution-plan.json", report["inputs"]))
                 for name, artifact in PLANS.items()}
        baseline_cases = case_map(plans["baseline"], source_identity("baseline", 1))
        prospective_cases = case_map(plans["prospective"], source_identity("prospective", 1))
        report["obligations"] = compare_obligations(plans["baseline"], plans["prospective"])
        populations = {}
        for name, artifact in TIMING.items():
            entries = rows_from_bytes(original_file(work, artifact, "current.jsonl", report["inputs"]), artifact)
            prospective = name == "prospective"
            populations[name] = classify(entries, kind="prospective" if prospective else "baseline",
                allowed_attempts={1} if name != "baseline_retry" else {1, 2},
                expected_cases=prospective_cases if prospective else baseline_cases,
                complete_attempt=None if name == "baseline_retry" else 1, require_success=prospective)
        report["original_baseline"] = load_summary(plans["baseline"], populations["baseline_original"], 1)
        report["prospective"] = load_summary(plans["prospective"], populations["prospective"], 1)
        report["prospective_case_balance"] = model.case_balance(
            plans["prospective"], [value["record"] for value in populations["prospective"]["cases"].values()])
        # The registered baseline retried only the original Windows shard 6.
        # All original failed observations stay in baseline_original; a retry
        # must contain that complete source-derived shard, never a subset.
        retry_shard = next(shard for shard in plans["baseline"]["windows"]["shards"] if shard["index"] == 6)
        expected_retry_keys = {("windows", case["name"], 2) for case in retry_shard["cases"]}
        report["retained_aliases"] = retained_aliases(populations["baseline_original"],
                                                     populations["baseline_retry"], expected_retry_keys)
        report["successful_named_comparisons"] = paired_successes(populations["baseline_original"], populations["prospective"])
        report["populations"] = {name: {key: value for key, value in population.items() if key != "cases"}
                                 for name, population in populations.items()}
        require(verifier.source_identity(source) == identity, "Frozen source changed during readback")
        report["status"] = "complete-observation-replay"
    except Exception as error:
        report["errors"].append({"type": type(error).__name__, "message": str(error)})
    report["limitations"] = ["Original baseline Windows failure and retry remain separate.",
        "Matched names run on different hosted workers; this is not a controlled causal comparison.",
        "Phase durations can overlap; their sum is not runner consumption.",
        "Tracked runtime-staging deltas and all upstream comparability issues are retained; this reader grants no clean-source or benchmark admission.",
        "Six registered hints were not retuned after prospective execution.",
        "Independent original coverage and runtime custody remain separate mandatory qualifications."]
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(report, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")
    summary = {key: report[key] for key in ("schema", "status", "qualification", "fresh_execution", "performance_admission", "errors")}
    for key in ("original_baseline", "prospective"):
        if key in report:
            summary[key] = {platform: {field: value for field, value in row.items() if field != "shards"}
                            for platform, row in report[key].items()}
    if "retained_aliases" in report:
        summary["retained_alias_count"] = report["retained_aliases"]["retained_alias_count"]
        summary["actual_retry_case_count"] = report["retained_aliases"]["actual_retry_case_count"]
    print(json.dumps(summary, indent=2, sort_keys=True, allow_nan=False))
    return int(report["status"] != "complete-observation-replay")


if __name__ == "__main__":
    raise SystemExit(main())
