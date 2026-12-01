"""Adverse reader controls, not engine execution or graphical qualification."""
from copy import deepcopy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import execution_policy as policy
import play_execution_contract as subject
import verify_play_input011 as input011
import verify_play_life010 as life010
import verify_play_life011 as life011


def godot_identity():
    expected = policy.identity()
    return {"ok": True, "path": "res://tests/support/ci_execution_policy.json",
            **{key: expected[key] for key in ("schema_version", "sha256", "scale")},
            "watchdogs": {key: expected["watchdogs"][key] for key in subject.GODOT_KEYS}}


class PolicyIdentityControls(unittest.TestCase):
    def test_python_identity_cannot_choose_larger_budget(self):
        self.assertTrue(subject.policy_matches(policy.identity()))
        for change in (
            lambda value: value["watchdogs"].update(operation_seconds=900),
            lambda value: value.update(sha256="0" * 64),
            lambda value: value.update(scale=True),
            lambda value: value.update(schema_version=True),
            lambda value: value.update(scale=2),
            lambda value: value.update(path="elsewhere.json"),
        ):
            value = policy.identity()
            change(value)
            with self.subTest(value=value):
                self.assertFalse(subject.policy_matches(value))

    def test_scale_is_chosen_by_execution_environment_not_receipt(self):
        original = policy.identity()
        with mock.patch.dict(os.environ, {policy.SCALE_ENV: str(original["scale"] * 2)}):
            self.assertFalse(subject.policy_matches(original))
            self.assertTrue(subject.policy_matches(policy.identity()))

    def test_godot_identity_requires_exact_registered_fields(self):
        def verify(value):
            return subject.verify_log_policy(subject.MARKER + json.dumps(value), "1" * 40)
        with mock.patch.object(subject, "verify_source_policy", return_value=policy.identity()):
            verify(godot_identity())
            for change in (
                lambda value: value.update(ok=False),
                lambda value: value.update(path=subject.POLICY_PATH),
                lambda value: value.update(sha256="0" * 64),
                lambda value: value.update(scale=True),
                lambda value: value.update(schema_version=True),
                lambda value: value["watchdogs"].update(operation_seconds=15),
                lambda value: value["watchdogs"].update(main_ack_seconds=900),
                lambda value: value["watchdogs"].pop("terminate_grace_seconds"),
            ):
                value = godot_identity()
                change(value)
                with self.subTest(value=value), self.assertRaisesRegex(ValueError, "log_mismatch"):
                    verify(value)

    def test_missing_duplicate_or_malformed_marker_is_not_evidence(self):
        marker = subject.MARKER + json.dumps(godot_identity())
        with mock.patch.object(subject, "verify_source_policy", return_value=policy.identity()):
            for log in ("", marker + "\n" + marker, subject.MARKER + "{"):
                with self.subTest(log=log), self.assertRaises(ValueError):
                    subject.verify_log_policy(log, "1" * 40)

    def test_source_policy_is_read_from_exact_git_revision(self):
        # A real local Git object proves a changed checkout cannot relabel old
        # source evidence. This does not require engine/runtime materialization.
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / subject.POLICY_PATH
            path.parent.mkdir(parents=True)
            path.write_bytes(policy.POLICY_PATH.read_bytes())
            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
            git("init", "-q")
            git("add", ".")
            git("-c", "user.name=Verifier test", "-c", "user.email=test@example.invalid",
                "commit", "-qm", "Synthetic policy identity fixture")
            original = git("rev-parse", "HEAD")
            path.write_bytes(path.read_bytes() + b"\n")
            git("add", ".")
            git("-c", "user.name=Verifier test", "-c", "user.email=test@example.invalid",
                "commit", "-qm", "Different policy bytes")
            changed = git("rev-parse", "HEAD")
            with mock.patch.object(subject, "ROOT", root):
                self.assertEqual(subject.verify_source_policy(original), policy.identity())
                with self.assertRaisesRegex(ValueError, "source_mismatch"):
                    subject.verify_source_policy(changed)
                with self.assertRaisesRegex(ValueError, "source_identity"):
                    subject.verify_source_policy("HEAD")


class ProcessControls(unittest.TestCase):
    def receipt(self, family):
        name = "test_play_" + family + "_acrobat"
        return {"name": name, "status": "passed", "returncode": 0,
                "timeout_seconds": policy.case_seconds(name), "seconds": 181,
                "requires_display": False, "execution_policy": policy.identity(),
                "natural_completion": True, "timed_out": False,
                "command": ["godot", "--headless", "--path", "/fixture/godot", "--script",
                            "res://tests/" + name + ".gd"]}

    def check(self, family, receipt):
        if family == "life011":
            life011.check_process(receipt, "test_play_life011_acrobat")
        else:
            {"life010": life010, "input011": input011}[family].check_process(receipt, "acrobat")

    def test_slow_natural_success_is_accepted_for_all_three_readers(self):
        for family in ("life010", "life011", "input011"):
            with self.subTest(family=family):
                self.check(family, self.receipt(family))

    def test_crash_timeout_partial_capture_or_receipt_override_cannot_pass(self):
        for family in ("life010", "life011", "input011"):
            original = self.receipt(family)
            for key, value in (
                ("returncode", -1073741819), ("returncode", True), ("status", "failed"),
                ("timed_out", True), ("timeout_kind", "wall"), ("natural_completion", False),
                ("capture_error", "missing output"), ("timeout_diagnostic_error", "capture failed"),
                ("skip_messages", ["SKIP"]), ("execution_policy", {}),
                ("timeout_seconds", 180), ("timeout_seconds", original["timeout_seconds"] + 1),
                ("seconds", original["timeout_seconds"] + .01),
                ("seconds", float("nan")), ("seconds", float("inf")), ("seconds", True),
                ("command", ["godot", "--quit"]),
            ):
                with self.subTest(family=family, field=key), self.assertRaises((ValueError, IndexError)):
                    self.check(family, original | {key: value})

    def test_local_receipt_requires_policy_and_natural_completion(self):
        original = self.receipt("life010")
        local = {key: original[key] for key in (
            "command", "timeout_seconds", "returncode", "timed_out", "execution_policy", "natural_completion")}
        local["elapsed_seconds"] = 181
        life010.check_process(local, "acrobat", True)
        for key in ("execution_policy", "natural_completion"):
            altered = deepcopy(local)
            altered.pop(key)
            with self.assertRaisesRegex(ValueError, "local_process_schema"):
                life010.check_process(altered, "acrobat", True)


class BusyPhaseReadbackControls(unittest.TestCase):
    """Run the actual reader against synthetic records; no engine is executed."""

    def receipt(self, tasks=2, start=1):
        return {
            "failures": 0, "native_phase_jobs_held": 2, "native_phase_tasks": tasks,
            "main_callbacks_during_hold": 1, "physics_callbacks_during_hold": 1,
            "input_callbacks_during_hold": 2, "rapier_steps_during_hold": 1,
            "workers_joined": 1, "retries": 0,
            "production_stop_fence_observed": True, "native_adapter_destroyed": True,
            "setp_rapier_retired_before_worker_stop": True,
            "test_only_controlled_native_phase_hold": True,
            "rendered_fps_measured": False, "physical_gamepad_qualified": False,
            "human_feel_qualified": False,
            "gate_receipt": dict(zip((
                "dispatch_started_sequence", "first_arrival_sequence", "stop_sequence",
                "release_sequence", "drained_sequence", "dispatch_return_sequence"),
                range(start, start + 6)), timed_out=False, completed=tasks, expected_tasks=tasks),
        }

    def run_reader(self, row, success):
        reader = Path(__file__).with_name("readback_play_busy001b.py")
        with tempfile.TemporaryDirectory(prefix="busy-reader-control-") as temporary:
            root = Path(temporary)
            payload, log, output = root / "synthetic-input", root / "control.log", root / "receipt.json"
            payload.write_bytes(b"reader control only; not native runtime evidence")
            log.write_text("PLAY_BUSY001B_RESULT " + json.dumps(row) + "\n", encoding="utf-8")
            command = [sys.executable, str(reader), "--log", str(log), "--source-sha", "1" * 40,
                       "--runtime", str(payload), "--rapier", str(payload),
                       "--godot-version", "synthetic-reader-control", "--platform", "synthetic",
                       "--instrumentation-patch", str(payload), "--source-inputs", str(payload),
                       "--instrumented-source", str(payload), "--output", str(output)]
            result = subprocess.run(command, capture_output=True, text=True, timeout=30, check=False)
            self.assertEqual(result.returncode, 0 if success else 1, result.stdout + result.stderr)
            report = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(report["status"], "passed" if success else "failed")
            self.assertEqual(report["result"], row)
            return report

    def test_consistent_task_counts_and_positive_sequence_pass(self):
        for tasks, start in ((2, 1), (8, 11)):
            with self.subTest(tasks=tasks, start=start):
                self.assertEqual(self.run_reader(self.receipt(tasks, start), True)["errors"], [])

    def test_zero_or_inconsistent_gate_tasks_cannot_prove_phase_drain(self):
        for tasks in (0, 3):
            with self.subTest(gate_tasks=tasks):
                row = self.receipt()
                row["gate_receipt"].update(expected_tasks=tasks, completed=tasks)
                report = self.run_reader(row, False)
                self.assertIn("gate task count differs from the reported native phase", report["errors"])

    def test_absent_or_nonpositive_dispatch_start_cannot_prove_ordering(self):
        for start in (None, 0, -1):
            with self.subTest(start=start):
                row = self.receipt()
                if start is None:
                    del row["gate_receipt"]["dispatch_started_sequence"]
                else:
                    row["gate_receipt"]["dispatch_started_sequence"] = start
                report = self.run_reader(row, False)
                self.assertTrue(any("invalid phase/stop ordering" in error for error in report["errors"]))


if __name__ == "__main__":
    unittest.main()
