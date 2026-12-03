#!/usr/bin/env python3
"""Independent arithmetic and hostile inventory controls for retained retries."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import ci_retry_metrics as metrics


def run(attempt=1, conclusion="success"):
    return {"id": 10, "head_sha": "a" * 40, "status": "completed", "conclusion": conclusion,
            "run_attempt": attempt, "created_at": "2026-12-01T00:00:00Z",
            "run_started_at": f"2026-12-01T00:{(attempt - 1) * 10:02}:00Z",
            "event": "push", "head_branch": "main", "path": ".github/workflows/example.yml"}


def job(number, name, start, end, attempt=1, conclusion="success"):
    return {"id": number, "name": name, "run_id": 10, "run_attempt": attempt,
            "head_sha": "a" * 40, "status": "completed", "conclusion": conclusion,
            "created_at": start, "started_at": start, "completed_at": end,
            "runner_name": "synthetic-host-identity", "labels": ["ubuntu-24.04"],
            "steps": [{"number": 1, "name": "Execute", "conclusion": conclusion,
                       "started_at": start, "completed_at": end}]}


def fixture():
    # A takes 60s. B first fails after 30s, then takes 40s on retry. The retained
    # representation of A consumes no new time: actual total is 130s, not 190s.
    a = job(1, "A", "2026-12-01T00:01:00Z", "2026-12-01T00:02:00Z")
    b = job(2, "B", "2026-12-01T00:01:00Z", "2026-12-01T00:01:30Z", conclusion="failure")
    retained = {**copy.deepcopy(a), "id": 3, "run_attempt": 2, "created_at": "2026-12-01T00:10:01Z"}
    retry = job(4, "B", "2026-12-01T00:10:10Z", "2026-12-01T00:10:50Z", attempt=2)
    return {"schema": metrics.INPUT_SCHEMA, "repository": "techrote/cybersand", "required_jobs": ["A", "B"],
            "attempts": [{"run": run(1, "failure"), "job_pages": [{"total_count": 2, "jobs": [a, b]}]},
                         {"run": run(2), "job_pages": [{"total_count": 2, "jobs": [retained, retry]}]}]}


class RetryTests(unittest.TestCase):
    def test_failed_step_outside_job_does_not_invent_first_failure_time(self):
        data = fixture()
        data["attempts"][0]["job_pages"][0]["jobs"][1]["steps"][0]["completed_at"] = "2026-12-01T00:15:00Z"
        result = metrics.summarize(data)
        self.assertEqual(result["actual_runner_seconds"], 130)
        self.assertEqual(result["event_to_last_observed_completion_seconds"], 650)
        self.assertIsNone(result["event_to_first_failed_step_seconds"])
        self.assertEqual(result["failed_step_clock_status"], "unavailable-invalid-step-envelope")
        self.assertEqual(result["clock_limitations"][0]["job_id"], 2)
        self.assertEqual(result["qualification"], "not-established-by-metadata")

    def test_skipped_execution_contradiction_refuses_cost_accounting(self):
        data = fixture()
        page = data["attempts"][1]["job_pages"][0]
        row = job(5, "contradictory-skip", "2026-12-01T00:10:00Z", "2026-12-01T00:11:00Z", attempt=2, conclusion="skipped")
        row["steps"][0]["conclusion"] = "success"
        page["jobs"].append(row)
        page["total_count"] += 1
        with self.assertRaisesRegex(ValueError, "Skipped job contradicts"):
            metrics.summarize(data)

    def test_actual_cost_not_retained_representation(self):
        result = metrics.summarize(fixture())
        self.assertEqual(result["actual_runner_seconds"], 130)
        self.assertEqual(result["actual_executions"], 3)
        self.assertEqual(result["duplicated_representation_seconds"], 60)
        self.assertEqual(result["attempts"][1]["new_runner_seconds"], 40)
        self.assertEqual(result["attempts"][0]["original_conclusion"], "failure")
        self.assertEqual(result["original_non_success_executions"][0]["producer_job_id"], 2)
        self.assertEqual(result["event_to_first_failed_step_seconds"], 90)
        self.assertEqual(result["event_to_required_metadata_seconds"], 650)
        self.assertEqual(result["qualification"], "not-established-by-metadata")
        self.assertEqual(result["actual_peak_active_jobs"], 2)

    def test_attempt_endpoint_rewrites_creation_clock(self):
        data = fixture()
        data["attempts"][1]["run"]["created_at"] = "2026-12-01T00:10:02Z"
        result = metrics.summarize(data)
        self.assertEqual(result["event_to_required_metadata_seconds"], 650)
        self.assertEqual(result["event_clock_status"], "consistent-api-observation")
        self.assertIsNone(result["attempts"][1]["api_creation_to_start_seconds"])
        self.assertEqual(result["clock_limitations"][0]["attempt"], 2)

    def test_original_api_origin_anomaly_preserves_cost_not_event_intervals(self):
        # Original /runs/44967549040/attempts/1 reports 2026-11-22
        # created_at 00:37:47Z after run_started_at 00:37:46Z. Reproduce
        # that exact one-second ordering with this synthetic cost fixture.
        data = fixture()
        data["attempts"][0]["run"]["created_at"] = "2026-12-01T00:00:01Z"
        result = metrics.summarize(data)
        self.assertEqual(result["actual_runner_seconds"], 130)
        self.assertEqual(result["actual_executions"], 3)
        self.assertEqual(result["duplicated_representation_seconds"], 60)
        self.assertEqual(result["original_non_success_executions"][0]["producer_job_id"], 2)
        self.assertEqual(result["required_metadata_status"], "reported-success")
        self.assertEqual(result["qualification"], "not-established-by-metadata")
        self.assertEqual(result["event_clock_status"], "unavailable-api-origin-after-start")
        self.assertEqual(result["clock_limitations"][0]["code"], "api-attempt-creation-after-start")
        for field in ("event_to_first_failed_step_seconds", "event_to_last_observed_completion_seconds",
                      "event_to_required_metadata_seconds"):
            self.assertIsNone(result[field])

    def test_origin_anomaly_does_not_relax_other_admission(self):
        for field, value in (("head_sha", "b" * 40), ("run_attempt", 3),
                             ("run_started_at", None), ("created_at", "invalid")):
            with self.subTest(field=field):
                data = fixture()
                data["attempts"][0]["run"]["created_at"] = "2026-12-01T00:00:01Z"
                data["attempts"][1]["run"][field] = value
                with self.assertRaises(ValueError):
                    metrics.summarize(data)

    def test_negative_failed_step_event_interval_unavailable(self):
        data = fixture()
        data["attempts"][0]["job_pages"][0]["jobs"][1]["steps"][0]["completed_at"] = "2026-11-30T23:59:59Z"
        result = metrics.summarize(data)
        self.assertIsNone(result["event_to_first_failed_step_seconds"])
        self.assertEqual(result["actual_runner_seconds"], 130)

    def test_failed_retry_preserves_both_original_failures(self):
        data = fixture()
        data["attempts"][1]["run"]["conclusion"] = "failure"
        retry = data["attempts"][1]["job_pages"][0]["jobs"][1]
        retry["conclusion"] = retry["steps"][0]["conclusion"] = "failure"
        result = metrics.summarize(data)
        self.assertEqual(result["required_metadata_status"], "incomplete-or-blocked")
        self.assertIsNone(result["event_to_required_metadata_seconds"])
        self.assertEqual(len(result["original_non_success_executions"]), 2)

    def test_skipped_alias_has_no_cost_or_execution_clock(self):
        data = fixture()
        page = data["attempts"][1]["job_pages"][0]
        page["jobs"].append(job(5, "unused", "2026-12-01T00:10:00Z", "2026-12-01T00:00:00Z", attempt=2, conclusion="skipped"))
        page["total_count"] += 1
        self.assertEqual(metrics.summarize(data)["actual_runner_seconds"], 130)

    def test_incomplete_attempt_history_refused(self):
        data = fixture()
        data["attempts"] = data["attempts"][1:]
        with self.assertRaisesRegex(ValueError, "nonconsecutive"):
            metrics.summarize(data)

    def test_truncated_and_duplicate_pages_refused(self):
        for mutation in ("missing", "duplicate"):
            data = fixture()
            page = data["attempts"][0]["job_pages"][0]
            if mutation == "missing":
                page["jobs"].pop()
            else:
                page["jobs"][1] = copy.deepcopy(page["jobs"][0])
            with self.assertRaises(ValueError):
                metrics.summarize(data)

    def test_identity_mismatch_refused(self):
        for field, value in (("head_sha", "b" * 40), ("id", 11), ("event", "pull_request"),
                             ("path", "other.yml"), ("run_attempt", 3), ("head_branch", "other")):
            with self.subTest(field=field):
                data = fixture()
                data["attempts"][1]["run"][field] = value
                with self.assertRaises(ValueError):
                    metrics.summarize(data)

    def test_contradictory_retained_producer_refused(self):
        for field, value in (("conclusion", "failure"), ("runner_name", "other-host"),
                             ("head_sha", "b" * 40), ("labels", ["windows-2025"])):
            with self.subTest(field=field):
                data = fixture()
                data["attempts"][1]["job_pages"][0]["jobs"][0][field] = value
                with self.assertRaises(ValueError):
                    metrics.summarize(data)

    def test_contradictory_retained_step_refused(self):
        data = fixture()
        data["attempts"][1]["job_pages"][0]["jobs"][0]["steps"][0]["conclusion"] = "failure"
        with self.assertRaisesRegex(ValueError, "retained step"):
            metrics.summarize(data)

    def test_unresolved_old_execution_cannot_masquerade_as_new(self):
        data = fixture()
        data["attempts"][1]["job_pages"][0]["jobs"][0]["name"] = "unknown-old-job"
        with self.assertRaisesRegex(ValueError, "predates"):
            metrics.summarize(data)

    def test_same_job_id_cannot_cover_different_execution(self):
        data = fixture()
        data["attempts"][1]["job_pages"][0]["jobs"][1]["id"] = 2
        with self.assertRaisesRegex(ValueError, "Job ID reused"):
            metrics.summarize(data)

    def test_old_execution_cannot_replace_newer_result(self):
        data = fixture()
        third = copy.deepcopy(data["attempts"][0])
        third["run"] = run(3)
        for item in third["job_pages"][0]["jobs"]:
            item["run_attempt"] = 3
            item["id"] += 10
        data["attempts"].append(third)
        with self.assertRaisesRegex(ValueError, "Older execution"):
            metrics.summarize(data)

    def test_unregistered_or_missing_required_inventory_cannot_pass(self):
        for required in ([], ["not-present"]):
            data = fixture()
            data["required_jobs"] = required
            result = metrics.summarize(data)
            self.assertEqual(result["required_metadata_status"], "incomplete-or-blocked")
            self.assertIsNone(result["event_to_required_metadata_seconds"])

    def test_missing_producer_and_unfinished_work_refused(self):
        for field, value in (("runner_name", None), ("completed_at", None), ("status", "in_progress")):
            data = fixture()
            data["attempts"][0]["job_pages"][0]["jobs"][0][field] = value
            with self.assertRaises(ValueError):
                metrics.summarize(data)

    def test_cli_hashes_exact_input_and_rejects_duplicate_keys(self):
        import hashlib
        with tempfile.TemporaryDirectory() as directory:
            source, output = Path(directory) / "history.json", Path(directory) / "report.json"
            source.write_text(json.dumps(fixture()), encoding="utf-8")
            with mock.patch("sys.argv", ["retry", "--history", str(source), "--output", str(output)]), mock.patch("builtins.print"):
                self.assertEqual(metrics.main(), 0)
                self.assertEqual(json.loads(output.read_text())["input_sha256"], hashlib.sha256(source.read_bytes()).hexdigest())
                source.write_text('{"schema":"one","schema":"two"}', encoding="utf-8")
                self.assertEqual(metrics.main(), 1)


if __name__ == "__main__":
    unittest.main()
