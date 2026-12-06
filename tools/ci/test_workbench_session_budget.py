"""Synthetic parent clocks and ordinary unstarted-work receipts; no Godot launches."""
from __future__ import annotations

import contextlib
import copy
import io
import json
import hashlib
import os
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import run_workbench_sessions as sessions
import test_workbench_sessions as session_controls
import workbench_session_budget as subject

ENVIRONMENT = {
    "GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": "techrote/cybersand",
    "GITHUB_RUN_ID": "47025000305", "GITHUB_RUN_ATTEMPT": "1",
    "GITHUB_SHA": "c" * 40, "GITHUB_JOB": "linux", "RUNNER_NAME": "synthetic-current-runner",
}


def jobs():
    return {"total_count": 1, "jobs": [{
        "id": 143975615124, "run_id": int(ENVIRONMENT["GITHUB_RUN_ID"]), "run_attempt": 1,
        "head_sha": ENVIRONMENT["GITHUB_SHA"], "status": "in_progress",
        "runner_name": ENVIRONMENT["RUNNER_NAME"], "started_at": "2026-12-03T12:00:00Z",
        "name": "Linux ordinary sessions with Compatibility rendering"}]}


def receipt():
    return subject.observation(jobs(), "Thu, 03 Dec 2026 12:20:00 GMT", 1000.0, 180,
                               environment=ENVIRONMENT, response_sha256="a" * 64)


class ParentRetentionTests(unittest.TestCase):
    def original(self, folder):
        path = folder / "observation.json"
        path.write_bytes(b'{"receipt":"original bytes"}\n')
        api = path.with_suffix(".api-response.json")
        api.write_bytes(b'{"jobs":[],"total_count":0}\n')
        identity = {"scope": "current-hosted-job", "receipt_sha256": sessions.digest(path),
                    "api_response": {"file": api.name, "sha256": sessions.digest(api)}}
        return path, api, identity

    def test_portable_parent_retention_copies_original_bytes_without_relabeling(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            receipt_path, api_path, identity = self.original(root)
            result = sessions.retain_parent_budget(receipt_path, identity, root / "campaign")
            self.assertEqual((root / "campaign/parent-budget/receipt.json").read_bytes(), receipt_path.read_bytes())
            self.assertEqual((root / "campaign/parent-budget/api-response.json").read_bytes(), api_path.read_bytes())
            self.assertEqual(result["receipt_sha256"], identity["receipt_sha256"])
            self.assertEqual(set(result["retained_files"]), {"receipt", "api_response"})
            self.assertNotIn("retained_files", identity)
            with self.assertRaises(FileExistsError):
                sessions.retain_parent_budget(receipt_path, identity, root / "campaign")

    def test_changed_original_cannot_be_retained_under_old_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            receipt_path, api_path, identity = self.original(root)
            api_path.write_bytes(b'{"different":"bytes"}\n')
            with self.assertRaisesRegex(ValueError, "changed before retention"):
                sessions.retain_parent_budget(receipt_path, identity, root / "campaign")
            self.assertFalse((root / "campaign/parent-budget/api-response.json").exists())

    def test_local_envelope_does_not_invent_hosted_originals(self):
        identity = {"scope": "local-policy-envelope", "hosted_job_deadline_claimed": False}
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "campaign"
            self.assertEqual(sessions.retain_parent_budget(None, identity, root), identity)
            self.assertFalse(root.exists())


class ParentObservationTests(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.dict(os.environ, {"CYBERSAND_CI_WATCHDOG_SCALE": "", "GITHUB_ACTIONS": "true"})
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_job_age_network_and_interstep_time_are_consumed_without_restart(self):
        original = receipt()
        with mock.patch.object(subject.time, "monotonic", return_value=1100.0):
            first = subject.from_observation(original, environment=ENVIRONMENT)
            self.assertEqual(first.remaining(), 9499.0)
        with mock.patch.object(subject.time, "monotonic", return_value=1200.0):
            second = subject.from_observation(original, environment=ENVIRONMENT)
            self.assertEqual(second.remaining(), 9399.0)
        self.assertEqual(first.started, second.started)
        self.assertEqual(first.seconds, second.seconds)

    def test_missing_ambiguous_or_wrong_job_cannot_supply_a_parent(self):
        variants = []
        missing = jobs()
        missing.update(total_count=0, jobs=[])
        variants.append(missing)
        ambiguous = jobs()
        ambiguous["jobs"].append(copy.deepcopy(ambiguous["jobs"][0]))
        ambiguous["total_count"] = 2
        variants.append(ambiguous)
        truncated = jobs()
        truncated["total_count"] = 101
        variants.append(truncated)
        for changes in ({"run_attempt": 2}, {"run_id": 2}, {"head_sha": "0" * 40},
                        {"status": "completed"}, {"runner_name": "another-runner"}):
            changed = jobs()
            changed["jobs"][0].update(changes)
            variants.append(changed)
        for payload in variants:
            with self.subTest(payload=payload), self.assertRaises(ValueError):
                subject.observation(payload, "Thu, 03 Dec 2026 12:20:00 GMT", 1000.0, 180,
                                    environment=ENVIRONMENT, response_sha256="a" * 64)

    def test_foreign_receipt_policy_and_clock_refuse_execution(self):
        changes = [
            ("context", "source_commit", "0" * 40), ("context", "run_attempt", 2),
            ("context", "job_key", "windows"), ("context", "runner_name_sha256", "0" * 64),
            ("policy", "sha256", "0" * 64), ("observation", "monotonic_before_request", 1101.0),
            ("observation", "monotonic_before_request", float("nan")),
            ("observation", "server_utc", "2026-12-03T11:59:59+00:00"),
        ]
        for section, field, value in changes:
            changed = receipt()
            changed[section][field] = value
            with self.subTest(field=field), mock.patch.object(subject.time, "monotonic", return_value=1100.0), \
                    self.assertRaises(ValueError):
                subject.from_observation(changed, environment=ENVIRONMENT)
        with mock.patch.object(subject.time, "monotonic", return_value=10600.0), self.assertRaisesRegex(ValueError, "expired"):
            subject.from_observation(receipt(), environment=ENVIRONMENT)

    def test_private_or_scaled_parent_cannot_misstate_workflow_bound(self):
        for minutes in (90, True, 181, 361):
            with self.subTest(minutes=minutes), self.assertRaises(ValueError):
                subject.observation(jobs(), "Thu, 03 Dec 2026 12:20:00 GMT", 1000.0, minutes,
                                    environment=ENVIRONMENT, response_sha256="a" * 64)
        with mock.patch.dict(os.environ, {"CYBERSAND_CI_WATCHDOG_SCALE": "3"}), self.assertRaises(ValueError):
            subject.canonical_parent_minutes()

    def test_hosted_missing_receipt_never_falls_back_to_fresh_local_clock(self):
        with self.assertRaisesRegex(ValueError, "--parent-budget"):
            subject.load_budget(None)
        with mock.patch.dict(os.environ, {"GITHUB_ACTIONS": "false"}):
            budget, identity = subject.load_budget(None)
            self.assertEqual(budget.seconds, 16800)
            self.assertFalse(identity["hosted_job_deadline_claimed"])

    def test_collection_is_exact_attempt_bounded_and_does_not_record_credentials(self):
        raw = json.dumps(jobs()).encode()
        response = mock.MagicMock()
        response.__enter__.return_value = response
        response.headers = {"Date": "Thu, 03 Dec 2026 12:20:00 GMT"}
        response.read.return_value = raw
        opener = mock.Mock()
        opener.open.return_value = response
        with mock.patch.dict(os.environ, {**ENVIRONMENT, "GITHUB_TOKEN": "synthetic-test-token"}), \
                mock.patch.object(subject.time, "monotonic", return_value=1000.0), \
                mock.patch.object(subject.urllib.request, "build_opener", return_value=opener):
            document, original = subject.collect(180)
        request = opener.open.call_args.args[0]
        self.assertTrue(request.full_url.endswith("/runs/47025000305/attempts/1/jobs?per_page=100"))
        self.assertEqual(opener.open.call_args.kwargs["timeout"], 60)
        response.read.assert_called_once_with(subject.MAX_API_BYTES + 1)
        self.assertNotIn("synthetic-test-token", json.dumps(document))
        self.assertEqual(original, raw)
        self.assertIsNone(subject.NoRedirect().redirect_request(None, None, 302, "", {}, "https://example.invalid"))

    def test_original_api_bytes_and_receipt_fields_must_replay_together(self):
        raw = json.dumps(jobs()).encode()
        document = subject.observation(
            jobs(), "Thu, 03 Dec 2026 12:20:00 GMT", 1000.0, 180,
            environment=ENVIRONMENT, response_sha256=hashlib.sha256(raw).hexdigest())
        with tempfile.TemporaryDirectory() as temporary, \
                mock.patch.dict(os.environ, ENVIRONMENT), \
                mock.patch.object(subject.time, "monotonic", return_value=1100.0):
            path = Path(temporary) / "parent.json"
            api_path = path.with_suffix(".api-response.json")
            path.write_text(json.dumps(document))
            api_path.write_bytes(raw)
            budget, identity = subject.load_budget(path)
            self.assertEqual(budget.remaining(), 9499.0)
            self.assertEqual(identity["api_response"]["sha256"], hashlib.sha256(raw).hexdigest())
            api_path.write_bytes(raw + b" ")
            with self.assertRaisesRegex(ValueError, "does not match"):
                subject.load_budget(path)
            api_path.write_bytes(raw)
            changed = copy.deepcopy(document)
            changed["job"]["name"] = "contradictory job label"
            path.write_text(json.dumps(changed))
            with self.assertRaisesRegex(ValueError, "contradict"):
                subject.load_budget(path)
            del document["observation"]["server_date_header"]
            path.write_text(json.dumps(document))
            with self.assertRaises(ValueError):
                subject.load_budget(path)

    def test_receipt_read_is_bounded_and_original_attempt_cannot_be_overwritten(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "parent.json"
            path.write_bytes(b"x" * (subject.MAX_RECEIPT_BYTES + 1))
            with self.assertRaisesRegex(ValueError, "bound"):
                subject.load_budget(path)
            before = path.read_bytes()
            with mock.patch.object(subject, "collect") as collect, \
                    mock.patch("sys.argv", ["budget", "--parent-minutes", "180", "--output", str(path)]), \
                    contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                subject.main()
            collect.assert_not_called()
            self.assertEqual(path.read_bytes(), before)


class AdmissionTests(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.dict(os.environ, {"CYBERSAND_CI_WATCHDOG_SCALE": ""})
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_actual_registered_child_allowances_preserve_complete_cleanup_and_metadata(self):
        self.assertEqual(subject.scheduling.case_allowance(3940), 4480)
        self.assertEqual(subject.scheduling.case_allowance(1200), 1740)
        self.assertEqual(subject.scheduling.case_allowance(1200, readback=False), 1440)
        with mock.patch.object(subject.time, "monotonic", return_value=1000):
            for seconds, expected in ((5380, True), (5379.999, False)):
                budget = subject.scheduling.ExecutionBudget(seconds, started=1000)
                admission = budget.admission(3940)
                self.assertEqual(admission["admitted"], expected)
                self.assertEqual(admission["required_seconds"], 5380)
                self.assertEqual(admission["terminal_reserve_seconds"], 900)

    def run_cohort(self, budget, *, repeats=1, on_process=None, case_timeout=30):
        with tempfile.TemporaryDirectory() as temporary, contextlib.redirect_stderr(io.StringIO()):
            return session_controls.ProcessTests().run_paired_cohort(
                Path(temporary), repeats, False, budget=budget, on_process=on_process,
                case_timeout=case_timeout)

    def test_refusal_before_identity_or_import_retains_all_unstarted_phases(self):
        with mock.patch.object(subject.time, "monotonic", return_value=1000):
            status, report, calls = self.run_cohort(subject.scheduling.ExecutionBudget(2339, started=1000))
        self.assertEqual(status, 1)
        self.assertEqual(calls, [])
        self.assertEqual([row["status"] for row in report["results"]], ["incomplete", "incomplete"])
        self.assertEqual(report["summary"]["executed_processes"], 0)
        self.assertFalse(report["summary"]["complete_and_passed"])
        self.assertFalse(report["completed"])

    def test_failed_collector_records_all_planned_rows_without_engine_or_budget_admission(self):
        budget = mock.Mock(spec=subject.scheduling.ExecutionBudget)
        budget.metadata.side_effect = AssertionError("failed collector must not use a receipt")
        budget.admission.side_effect = AssertionError("failed collector must not admit any child")
        with tempfile.TemporaryDirectory() as temporary, contextlib.redirect_stderr(io.StringIO()):
            status, report, calls = session_controls.ProcessTests().run_paired_cohort(
                Path(temporary), 3, False, budget=budget, parent_budget_failed=True)
        self.assertEqual(status, 1)
        self.assertEqual(calls, [])
        self.assertEqual(report["incomplete_reason"], "parent_observation_step_failed")
        self.assertEqual(report["summary"]["planned_processes"], 6)
        self.assertEqual(report["summary"]["recorded_phases"], 6)
        self.assertEqual(report["summary"]["executed_processes"], 0)
        self.assertTrue(all(row["status"] == "incomplete" for row in report["results"]))
        self.assertFalse(report["completed"])
        self.assertFalse(report["summary"]["complete_and_passed"])

    def test_private_ninety_minutes_cannot_admit_long_case_after_setup(self):
        with mock.patch.object(subject.time, "monotonic", return_value=1100):
            status, report, calls = self.run_cohort(
                subject.scheduling.ExecutionBudget(5400, started=1000), case_timeout=3940)
        self.assertEqual(status, 1)
        self.assertEqual([call["role"] for call in calls], ["preflight"])
        self.assertEqual(report["aggregate_admission"]["required_seconds"], 5380)
        self.assertEqual(report["summary"]["executed_processes"], 0)

    def test_canonical_parent_does_not_shorten_any_registered_child(self):
        with mock.patch.object(subject.time, "monotonic", return_value=1100):
            status, report, calls = self.run_cohort(
                subject.scheduling.ExecutionBudget(10800, started=1000), case_timeout=3940)
        self.assertEqual(status, 0)
        self.assertTrue(report["completed"])
        self.assertEqual([call["timeout"] for call in calls], [1200, 3940, 3940])

    def test_late_refusal_preserves_original_author_and_leaves_all_later_phases_unstarted(self):
        clock = [1000.0]
        def advance(role, phase):
            clock[0] = 1200.0 if role == "preflight" else 2100.0
        with mock.patch.object(subject.time, "monotonic", side_effect=lambda: clock[0]):
            status, report, calls = self.run_cohort(
                subject.scheduling.ExecutionBudget(2400, started=1000), repeats=2, on_process=advance)
        self.assertEqual(status, 1)
        self.assertEqual([call["role"] for call in calls], ["preflight", "case"])
        self.assertEqual([row["status"] for row in report["results"]],
                         ["passed", "incomplete", "incomplete", "incomplete"])
        self.assertEqual(report["summary"]["executed_processes"], 1)
        self.assertEqual(report["summary"]["planned_processes"], 4)
        self.assertFalse(report["completed"])

    def test_lost_finalization_reserve_does_not_qualify_completed_child_footers(self):
        # Four admission/completion pairs precede finalization. This synthetic clock
        # jump tests accounting refusal, not a claim about application timing.
        with mock.patch.object(subject.time, "monotonic", side_effect=[0] * 8 + [5200]):
            status, report, calls = self.run_cohort(subject.scheduling.ExecutionBudget(6000, started=0))
        self.assertEqual(status, 1)
        self.assertEqual(len(calls), 3)
        self.assertEqual(report["summary"]["executed_processes"], 2)
        self.assertEqual(report["incomplete_reason"], "aggregate_metadata_reserve_exhausted")
        self.assertFalse(report["completed"])
        self.assertFalse(report["summary"]["complete_and_passed"])


if __name__ == "__main__":
    unittest.main()
