"""Sensitivity controls for advisory scheduling, not game or hosted speed tests."""
import copy
from datetime import datetime, timedelta, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import ci_schedule_model as subject


def timestamp(seconds):
    return (datetime(2026, 1, 1, tzinfo=timezone.utc) + timedelta(seconds=seconds)).isoformat()


def fixture():
    source = {"commit": "a" * 40, "tree": "b" * 40, "run_id": "101", "run_attempt": "1"}
    plan = {}
    for platform in subject.PLATFORMS:
        shards = [{"index": i, "cases": [{"name": f"case_{i}", "estimated_seconds": 4,
                   "timeout_seconds": 1200, "flags": ["--script", f"case_{i}.gd"], "requires_display": False}]}
                  for i in range(2)]
        plan[platform] = {"schema": "godot-hosted-job-plan-v2", "platform": platform, "source": copy.deepcopy(source),
                          "shard_count": 2, "case_count": 2, "matrix": {"shard": [0, 1]}, "shards": shards}
    jobs = []
    def job(name, start, end, conclusion="success"):
        jobs.append({"id": len(jobs) + 1, "run_id": 101, "run_attempt": 1, "status": "completed",
                     "head_sha": "c" * 40,
                     "conclusion": conclusion, "name": name, "created_at": timestamp(start),
                     "started_at": timestamp(start), "completed_at": timestamp(end)})
    job("complete execution budgets", 0, 2)
    job("linux build x86_64", 0, 3)
    job("windows x86_64", 0, 5)
    job("linux regression shard 0", 4, 14)
    job("linux regression shard 1", 5, 25)
    job("windows headless regression shard 0", 6, 36)
    job("windows headless regression shard 1", 7, 47)
    job("linux x86_64", 26, 28)
    job("windows sharded execution coverage", 48, 50)
    rows = [{"phase": "case", "host": {"platform": p.title()}, "source": copy.deepcopy(source),
             "fixture": f"case_{i}", "result": "passed", "natural_completion": True,
             "watchdog_reached": False, "wall_seconds": i + 1}
            for p in subject.PLATFORMS for i in range(2)]
    run = {"id": 101, "head_sha": "c" * 40, "run_started_at": timestamp(0),
           "run_attempt": 1, "status": "completed", "conclusion": "success"}
    return run, [{"total_count": len(jobs), "jobs": jobs}], plan, rows


class InputTests(unittest.TestCase):
    def setUp(self):
        self.run, self.pages, self.plan, self.rows = fixture()

    def test_original_sources_and_complete_counts_preserved(self):
        result = subject.workload(self.run, self.pages, self.plan, 1)
        self.assertEqual(result["identity"]["commit"], "a" * 40)
        self.assertEqual(result["api_head_sha"], "c" * 40)
        self.assertEqual(len(result["tasks"]), 4)
        self.assertEqual(result["actual_platforms"]["windows"]["runner_seconds"], 70)
        self.assertEqual(result["actual_platforms"]["linux"]["post_shard_coverage_tail_seconds"], 3)

    def test_incomplete_paginated_inventory_and_duplicate_jobs_rejected(self):
        for change in ("missing", "duplicate", "total"):
            pages = copy.deepcopy(self.pages)
            if change == "missing":
                pages[0]["jobs"].pop()
            elif change == "duplicate":
                pages[0]["jobs"][3] = pages[0]["jobs"][4]
            else:
                pages[0]["total_count"] += 100
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.workload(self.run, pages, self.plan, 1)

    def test_original_attempt_status_and_api_source_required(self):
        for patch in ({"run_attempt": 2}, {"conclusion": "failure"}, {"status": "in_progress"},
                      {"head_sha": None}, {"head_sha": "short"}):
            run = copy.deepcopy(self.run)
            run.update(patch)
            with self.subTest(patch=patch), self.assertRaisesRegex(ValueError, "original attempt metadata"):
                subject.workload(run, self.pages, self.plan, 1)

    def test_job_api_source_cannot_be_mixed_or_missing(self):
        for value in (None, "d" * 40):
            pages = copy.deepcopy(self.pages)
            pages[0]["jobs"][3]["head_sha"] = value
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "Job API source"):
                subject.workload(self.run, pages, self.plan, 1)

    def test_complete_pages_are_order_independent(self):
        jobs = self.pages[0]["jobs"]
        split = [{"total_count": len(jobs), "jobs": jobs[:5]}, {"total_count": len(jobs), "jobs": jobs[5:]}]
        self.assertEqual(subject.workload(self.run, split[::-1], self.plan, 1),
                         subject.workload(self.run, self.pages, self.plan, 1))

    def test_failed_skipped_incomplete_or_wrong_attempt_shard_refused(self):
        for patch in ({"conclusion": "failure"}, {"conclusion": "skipped"}, {"status": "in_progress"},
                      {"run_attempt": 2}, {"run_id": 102}, {"name": "linux regression shard 99"}):
            pages = copy.deepcopy(self.pages)
            pages[0]["jobs"][3].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                subject.workload(self.run, pages, self.plan, 1)

    def test_prerequisite_and_reducer_chronology_refuses_retry_aliases(self):
        for index, patch in [(3, {"started_at": timestamp(1)}), (7, {"started_at": timestamp(20)}),
                             (3, {"completed_at": timestamp(3)}), (3, {"started_at": None})]:
            pages = copy.deepcopy(self.pages)
            pages[0]["jobs"][index].update(patch)
            with self.subTest(index=index, patch=patch), self.assertRaises(ValueError):
                subject.workload(self.run, pages, self.plan, 1)
        self.run["run_started_at"] = timestamp(100)
        with self.assertRaisesRegex(ValueError, "Attempt start"):
            subject.workload(self.run, self.pages, self.plan, 1)

    def test_source_tree_platform_attempt_and_commands_fail_closed(self):
        for mutate in (
            lambda p: p["windows"]["source"].update(tree="d" * 40),
            lambda p: p["windows"]["source"].update(run_attempt="2"),
            lambda p: p["linux"]["matrix"].update(shard=[0, 0]),
            lambda p: p["linux"]["shards"][0]["cases"][0].update(flags="--script"),
            lambda p: p["linux"]["shards"][0]["cases"][0].update(requires_display=0),
            lambda p: p["linux"]["shards"][0]["cases"][0].update(name="case_1"),
            lambda p: p["linux"].update(case_count=3),
            lambda p: p["linux"]["shards"][0]["cases"][0].update(timeout_seconds=float("nan")),
        ):
            plan = copy.deepcopy(self.plan)
            mutate(plan)
            with self.assertRaises(ValueError):
                subject.validate_plan(plan)

    def test_complete_case_balance_never_reassigns_cases(self):
        balance = subject.case_balance(self.plan, self.rows)
        self.assertEqual(balance["linux"]["case_count"], 2)
        self.assertEqual(balance["linux"]["observed_shard_case_seconds"]["total"], 3)
        self.assertFalse(balance["windows"]["case_assignment_changed"])
        self.assertTrue(balance["windows"]["lower_bound_ignores_setup_and_indivisible_dependency_units"])

    def test_missing_duplicate_unexpected_and_failed_case_timings_refused(self):
        variants = [self.rows[:-1], self.rows + [self.rows[0]]]
        for patch in ({"fixture": "unexpected"}, {"result": "failed"}, {"natural_completion": False},
                      {"watchdog_reached": True}, {"wall_seconds": float("inf")}, {"wall_seconds": True}):
            rows = copy.deepcopy(self.rows)
            rows[0].update(patch)
            variants.append(rows)
        rows = copy.deepcopy(self.rows)
        rows[0]["source"]["commit"] = "d" * 40
        variants.append(rows)
        for rows in variants:
            with self.assertRaises(ValueError):
                subject.case_balance(self.plan, rows)


class SimulationTests(unittest.TestCase):
    def setUp(self):
        run, pages, plan, _ = fixture()
        self.work = subject.workload(run, pages, plan, 1)

    def test_both_caps_and_shared_budget_enforced(self):
        result = subject.simulate(self.work["tasks"], caps={"linux": 1, "windows": 1}, slots=2)
        self.assertEqual(result["finish_from_attempt_start_seconds"], 75)
        self.assertEqual(result["runner_seconds_fixed"], 100)
        self.assertEqual(result["peak_regression_jobs"], 2)
        for platform in subject.PLATFORMS:
            rows = [r for r in result["schedule"] if r["platform"] == platform]
            self.assertLessEqual(rows[0]["end_seconds"], rows[1]["start_seconds"])

    def test_reserved_capacity_changes_queue_not_runner_work(self):
        wide = subject.simulate(self.work["tasks"], caps={"linux": 2, "windows": 2}, slots=4)
        tight = subject.simulate(self.work["tasks"], caps={"linux": 2, "windows": 2}, slots=4, reserved=3)
        self.assertEqual(wide["runner_seconds_fixed"], tight["runner_seconds_fixed"])
        self.assertEqual(tight["peak_regression_jobs"], 1)
        self.assertGreater(tight["finish_from_attempt_start_seconds"], wide["finish_from_attempt_start_seconds"])
        self.assertLessEqual(tight["occupancy_fraction"], 1)

    def test_completion_at_same_instant_reuses_slot(self):
        tasks = copy.deepcopy(self.work["tasks"])
        for t in tasks:
            t.update(ready_seconds=0, observed_start_seconds=0, duration_seconds=10)
        result = subject.simulate(tasks, caps={"linux": 1, "windows": 1}, slots=2)
        self.assertEqual(sorted(r["start_seconds"] for r in result["schedule"]), [0, 0, 10, 10])
        self.assertEqual(result["finish_from_attempt_start_seconds"], 20)

    def test_delayed_platform_never_starts_early(self):
        tasks = copy.deepcopy(self.work["tasks"])
        for t in tasks:
            if t["platform"] == "windows":
                t["ready_seconds"] = 500
        result = subject.simulate(tasks, caps={"linux": 2, "windows": 2}, slots=40)
        self.assertEqual(result["platforms"]["windows"]["first_start_seconds"], 500)

    def test_dispatch_order_sensitivity_preserves_every_job(self):
        observations = []
        for order in ("observed", "index", "longest-first"):
            result = subject.simulate(self.work["tasks"], caps={"linux": 2, "windows": 2}, slots=2, order=order)
            self.assertEqual(sorted(r["id"] for r in result["schedule"]), sorted(t["id"] for t in self.work["tasks"]))
            observations.append(result["runner_seconds_fixed"])
        self.assertEqual(len(set(observations)), 1)

    def test_invalid_caps_capacity_duration_and_duplicate_task_rejected(self):
        for value in (0, -1, True, 1.5, float("inf")):
            with self.subTest(value=value), self.assertRaises(ValueError):
                subject.simulate(self.work["tasks"], caps={"linux": value, "windows": 1}, slots=40)
        for reserved in (-1, 40, True, 1.5):
            with self.assertRaises(ValueError):
                subject.simulate(self.work["tasks"], caps={"linux": 1, "windows": 1}, slots=40, reserved=reserved)
        for value in (0, -1, True, float("nan")):
            tasks = copy.deepcopy(self.work["tasks"])
            tasks[0]["duration_seconds"] = value
            with self.assertRaises(ValueError):
                subject.simulate(tasks, caps={"linux": 1, "windows": 1}, slots=2)
        with self.assertRaises(ValueError):
            subject.simulate(self.work["tasks"] + [self.work["tasks"][0]], caps={"linux": 1, "windows": 1}, slots=2)

    def test_report_explicitly_models_and_does_not_grant_qualification(self):
        result = subject.model_report(self.work, [{"linux": 1, "windows": 1}, {"linux": 2, "windows": 2}],
                                      slots=40, reserved=6, order="observed")
        self.assertEqual(result["status"], "modelled-not-qualification")
        self.assertEqual(result["models"][0]["change_from_first_model_seconds"], 0)
        self.assertGreater(result["models"][1]["change_from_first_model_seconds"], 0)
        self.assertTrue(any("not measured hosted speedups" in v for v in result["limitations"]))


class CommandTests(unittest.TestCase):
    def test_hashes_describe_the_same_single_read_snapshot_that_is_modelled(self):
        # Independent review reproduced a collector replacement between hashing
        # and parsing: original Linux cost 30s, replacement 29s. A report must
        # neither use replacement bytes nor bind their results to the old hash.
        run, pages, plan, rows = fixture()
        changed = copy.deepcopy(pages)
        changed[0]["jobs"][3]["completed_at"] = timestamp(13)
        original_page = json.dumps(pages).encode()
        replacement_page = json.dumps(changed).encode()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            buffers = {root / "run.json": json.dumps(run).encode(),
                       root / "pages.json": original_page,
                       root / "plan.json": json.dumps(plan).encode(),
                       root / "rows.jsonl": "\n".join(json.dumps(r) for r in rows).encode()}
            for path, data in buffers.items():
                path.write_bytes(data)
            counts = {path: 0 for path in buffers}
            def replacing_read(path):
                counts[path] += 1
                if path.name == "pages.json" and counts[path] > 1:
                    return replacement_page
                return buffers[path]
            output = root / "out.json"
            command = ["model", "--run", str(root / "run.json"), "--job-pages", str(root / "pages.json"),
                       "--plan", str(root / "plan.json"), "--attempt", "1", "--telemetry",
                       str(root / "rows.jsonl"), "--output", str(output)]
            with mock.patch.object(Path, "read_bytes", replacing_read), mock.patch.object(sys, "argv", command), mock.patch("builtins.print"):
                self.assertEqual(subject.main(), 0)
            result = json.loads(output.read_text())
            self.assertTrue(all(count == 1 for count in counts.values()))
            self.assertEqual(result["actual_observations"]["linux"]["runner_seconds"], 30)
            self.assertEqual(result["input_file_sha256"],
                             {str(path): hashlib.sha256(data).hexdigest() for path, data in buffers.items()})

    def test_cli_complete_input_hashes_and_failed_negative_output(self):
        run, pages, plan, rows = fixture()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name, value in (("run", run), ("pages", pages), ("plan", plan)):
                (root / (name + ".json")).write_text(json.dumps(value))
            (root / "rows.jsonl").write_text("\n".join(json.dumps(r) for r in rows))
            command = [sys.executable, str(Path(subject.__file__)), "--run", str(root / "run.json"),
                       "--job-pages", str(root / "pages.json"), "--plan", str(root / "plan.json"),
                       "--attempt", "1", "--telemetry", str(root / "rows.jsonl"), "--output", str(root / "out.json")]
            result = subprocess.run(command, capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            data = json.loads((root / "out.json").read_text())
            self.assertEqual(len(data["input_file_sha256"]), 4)
            self.assertEqual(len(data["models"]), 4)
            result = subprocess.run(command + ["--caps", "${{ dynamic }}"], capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 2)
            data = json.loads((root / "out.json").read_text())
            self.assertEqual(data["status"], "invalid-input")
            self.assertNotIn("models", data)


if __name__ == "__main__":
    unittest.main()
