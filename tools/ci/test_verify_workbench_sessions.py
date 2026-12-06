#!/usr/bin/env python3
"""Synthetic receipt controls; no deliberately invalid application state."""
import copy
from contextlib import redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

import verify_workbench_sessions as subject

SOURCE, TREE = "a" * 40, "b" * 40


class CampaignTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.folder = Path(self.temporary.name)
        self.spec = {"name": "test_session", "marker": "SESSION_RESULT", "families": ["S06"],
                     "phases": [{"id": phase, "environment": {"SESSION_PHASE": phase}, "receipt_phase": phase}
                                for phase in ("write", "read")]}
        self.manifest = {"cases": [self.spec]}
        self.identity = {"source_commit": SOURCE, "source_tree": TREE, "source_status": [], "allow_worktree": False,
                         "manifest_sha256": subject.sessions.digest(subject.sessions.MANIFEST), "platform": "win32",
                         "tested_inputs": {"godot/tests/test_session.gd": "c" * 64}, "campaign_id": "d" * 32,
                         "engine": {"path": "godot", "sha256": "e" * 64}, "run_id": "local", "run_attempt": "local",
                         "project_path": "/qualified/project/godot",
                         "execution_policy": subject.sessions.regressions.execution_policy.identity()}
        self.document = {"schema_version": 1, "status": "passed", "completed": True, "inputs_unchanged": True,
                         "identity": self.identity, "campaign_id": "d" * 32, "repeats": 1, "graphical": True, "selected_cases": [self.spec],
                         "planned_processes": 2, "results": [], "preflight": self.process("preflight", "import", "Godot\n", False)}
        for phase in self.spec["phases"]:
            completion = {"checks": 3, "failures": [], "phase": phase["id"]}
            directory = "repeat-001/test_session/" + phase["id"]
            process = self.process(directory, "test_session", "SESSION_RESULT " + json.dumps(completion) + "\n", True)
            self.document["results"].append({"case": "test_session", "phase": phase["id"], "repeat": 1,
                                             "families": ["S06"], "executed": True, "status": "passed", "process": process,
                                             "completion": completion, "evidence_directory": directory})
        self.document["summary"] = subject.sessions.summarize(self.document)
        self.add_budget()

    def add_budget(self):
        values = self.identity["execution_policy"]["watchdogs"]
        self.document["parent_budget"] = {
            "identity": {"scope": "local-policy-envelope", "hosted_job_deadline_claimed": False},
            "started_monotonic": 1000.0,
            "execution": {"execution_seconds": values["godot_job_minutes"] * 60 - values["godot_setup_seconds"] - values["aggregate_headroom_seconds"],
                          "terminal_reserve_seconds": values["godot_metadata_seconds"],
                          "admission": "full-case-watchdog-plus-readback-cleanup-and-terminal-reserve"},
        }
        def admission(stage, remaining, readback):
            return {"admitted": True, "stage": stage, "remaining_seconds": remaining,
                    "required_seconds": 1200 + subject.sessions.regressions.execution_policy.godot_process_cleanup_seconds()
                                        + (values["operation_seconds"] if readback else 0) + values["godot_metadata_seconds"],
                    "terminal_reserve_seconds": values["godot_metadata_seconds"]}
        self.document["identity_admission"] = admission("source-and-runtime-identity", 9000.0, False)
        self.document["preflight_admission"] = admission("import", 8999.0, False)
        def interval(value):
            return {"clock": "time.monotonic", "stage": value["stage"],
                    "started_remaining_seconds": value["remaining_seconds"],
                    "completed_remaining_seconds": value["remaining_seconds"] - 1.0}
        self.document["identity_budget_interval"] = interval(self.document["identity_admission"])
        self.document["preflight_budget_interval"] = interval(self.document["preflight_admission"])
        for i, row in enumerate(self.document["results"]):
            row["budget_admission"] = admission(row["evidence_directory"], 8998.0 - i, True)
            row["parent_budget_interval"] = interval(row["budget_admission"])
        self.document["finalization_budget"] = {"remaining_seconds": 8996.0,
                                                 "required_seconds": values["godot_metadata_seconds"]}

    def hosted_budget(self):
        self.identity.update(run_id="123", run_attempt="1")
        context = {"repository": "techrote/cybersand", "run_id": 123, "run_attempt": 1,
                   "source_commit": SOURCE, "job_key": "windows",
                   "runner_name_sha256": hashlib.sha256(b"original-synthetic-runner").hexdigest()}
        self.api = {"total_count": 1, "jobs": [{"id": 789, "name": "Windows sessions", "status": "in_progress",
                    "run_id": 123, "run_attempt": 1, "head_sha": SOURCE,
                    "runner_name": "original-synthetic-runner", "started_at": "2026-12-04T00:00:00Z"}]}
        policy = self.identity["execution_policy"]
        self.receipt = {"schema": "workbench-session-parent-budget-v1", "context": context,
                        "job": {"id": 789, "name": "Windows sessions", "started_at": "2026-12-04T00:00:00Z"},
                        "observation": {"server_utc": "2026-12-04T00:00:10+00:00",
                                        "server_date_header": "Fri, 04 Dec 2026 00:00:10 GMT",
                                        "monotonic_before_request": 1000.0, "response_sha256": ""},
                        "parent_minutes": 180, "clock_margin_seconds": 1.0,
                        "policy": {"sha256": policy["sha256"], "scale": policy["scale"]}}
        self.document["parent_budget"]["execution"]["execution_seconds"] = 10789.0
        self.retain_hosted()

    def retain_hosted(self):
        root = self.folder / "parent-budget"
        root.mkdir(exist_ok=True)
        api_path = root / "api-response.json"
        api_path.write_text(json.dumps(self.api))
        api_hash = subject.sessions.digest(api_path)
        self.receipt["observation"]["response_sha256"] = api_hash
        receipt_path = root / "receipt.json"
        receipt_path.write_text(json.dumps(self.receipt))
        receipt_hash = subject.sessions.digest(receipt_path)
        self.document["parent_budget"]["identity"] = {
            "scope": "current-hosted-job", "receipt": copy.deepcopy(self.receipt), "receipt_sha256": receipt_hash,
            "api_response": {"file": "session-parent-budget.api-response.json", "sha256": api_hash},
            "retained_files": {"receipt": {"file": "parent-budget/receipt.json", "sha256": receipt_hash},
                               "api_response": {"file": "parent-budget/api-response.json", "sha256": api_hash}},
        }

    def process(self, directory, name, text, graphical):
        folder = self.folder / directory
        folder.mkdir(parents=True)
        path = folder / (name + ".log")
        path.write_text(text)
        command = (["godot", "--rendering-method", "gl_compatibility", "--path", self.identity["project_path"],
                    "--script", "res://tests/" + name + ".gd"] if name != "import" else
                   ["godot", "--headless", "--path", self.identity["project_path"], "--editor", "--quit"])
        return {"name": name, "status": "passed", "natural_completion": True, "returncode": 0,
                "diagnostic_error": False, "requires_display": graphical, "seconds": 1.0, "monotonic_seconds": 1.0,
                "execution_policy": self.identity["execution_policy"], "timeout_seconds": 1200.0, "skip_messages": [],
                "command": command,
                "log": path.name, "log_sha256": subject.sessions.digest(path)}

    def contexts(self):
        for row, phase in zip(self.document["results"], self.spec["phases"]):
            profile = self.folder / "repeat-001" / self.spec["name"] / "profile"
            env = subject.sessions.phase_environment(profile, phase, {"cases": [self.spec]}, SOURCE)
            env.update(subject.sessions.capture_environment(self.identity, self.spec, phase, 1))
            context = subject.sessions.phase_context(self.identity, self.spec, phase, 1, profile, self.folder, env)
            context["process"] = row["process"]
            path = self.folder / row["evidence_directory"] / "phase-context.json"
            path.write_text(json.dumps(context))
            row["phase_context"] = {"file": path.name, "sha256": subject.sessions.digest(path)}

    def verify(self, sync_contexts=True, **options):
        if sync_contexts:
            self.contexts()
        (self.folder / "session-results.json").write_text(json.dumps(self.document))
        (self.folder / "identity.json").write_text(json.dumps(self.identity))
        registered = [subject.sessions.regressions.Case(self.spec["name"], (), 1200.0, 1)]
        with mock.patch.object(subject.sessions, "load_manifest", return_value=self.manifest), \
                mock.patch.object(subject.sessions.regressions, "discover_cases", return_value=registered):
            return subject.verify_campaign(self.folder, source_commit=SOURCE, source_tree=TREE,
                                          platform=self.identity["platform"], **options)

    def test_complete_original_logs_and_phase_pair_pass(self):
        self.assertEqual(self.verify(graphical=True)["summary"]["natural_zero_exits"], 2)

    def test_explicit_focused_scope_does_not_weaken_full_registry_default(self):
        other = copy.deepcopy(self.spec)
        other["name"] = "test_other_registered_session"
        self.manifest["cases"].append(other)
        with self.assertRaisesRegex(ValueError, "complete registered matrix"):
            self.verify(graphical=True)
        self.assertEqual(self.verify(graphical=True, expected_cases=(self.spec["name"],))
                         ["summary"]["natural_zero_exits"], 2)
        for expected in ((), (self.spec["name"], self.spec["name"]), ("missing",),
                         (other["name"],), (self.spec["name"], other["name"]), [self.spec["name"]]):
            with self.subTest(expected=expected), self.assertRaises(ValueError):
                self.verify(graphical=True, expected_cases=expected)

    def test_explicit_focus_still_rejects_missing_or_extra_phase_results(self):
        original = copy.deepcopy(self.document["results"])
        for rows in (original[:-1], original + original[-1:]):
            self.document["results"] = rows
            self.document["planned_processes"] = len(rows)
            self.document["summary"] = subject.sessions.summarize(self.document)
            with self.assertRaisesRegex(ValueError, "missing, duplicated or extra processes"):
                self.verify(graphical=True, expected_cases=(self.spec["name"],))

    def test_graphical_capture_context_and_original_images_are_replayed(self):
        name = "test_workbench_engine_lab"
        self.spec["name"] = name
        self.identity["platform"] = sys.platform
        self.identity["engine_lab_capture"] = {"output_directory": str(self.folder.resolve())}
        self.identity["tested_inputs"]["godot/tests/" + name + ".gd"] = self.identity["tested_inputs"].pop("godot/tests/test_session.gd")
        (self.folder / "repeat-001/test_session").rename(self.folder / "repeat-001" / name)
        for row in self.document["results"]:
            row["case"] = row["process"]["name"] = name
            row["evidence_directory"] = row["evidence_directory"].replace("test_session", name)
            row["budget_admission"]["stage"] = row["evidence_directory"]
            row["parent_budget_interval"]["stage"] = row["evidence_directory"]
            row["process"]["command"][-1] = "res://tests/" + name + ".gd"
            path = self.folder / row["evidence_directory"] / "engine-lab.png"
            path.write_bytes(b"synthetic framebuffer identity")
            row["screenshots"] = {path.name: subject.sessions.digest(path)}
        self.document["summary"] = subject.sessions.summarize(self.document)
        self.assertEqual(self.verify(graphical=True)["summary"]["natural_zero_exits"], 2)
        capture = self.identity["engine_lab_capture"]
        for invalid in (None, {}):
            self.identity["engine_lab_capture"] = invalid
            with self.subTest(capture=invalid), self.assertRaisesRegex(ValueError, "capture contract"):
                self.verify(graphical=True)
        self.identity.pop("engine_lab_capture")
        with self.assertRaisesRegex(ValueError, "capture contract"):
            self.verify(graphical=True)
        self.identity["engine_lab_capture"] = capture
        self.contexts()
        row = self.document["results"][0]
        context_path = self.folder / row["evidence_directory"] / "phase-context.json"
        context = json.loads(context_path.read_text())
        context["phase_environment"][subject.sessions.ENGINE_LAB_SCREENSHOT_VARIABLE] = "/another-phase.png"
        context_path.write_text(json.dumps(context))
        row["phase_context"]["sha256"] = subject.sessions.digest(context_path)
        with self.assertRaisesRegex(ValueError, "Phase context"):
            self.verify(sync_contexts=False, graphical=True)
        self.contexts()
        image = self.folder / row["evidence_directory"] / "engine-lab.png"
        image.write_bytes(b"changed framebuffer identity")
        with self.assertRaisesRegex(ValueError, "framebuffer evidence changed"):
            self.verify(graphical=True)
        image.unlink()
        with self.assertRaisesRegex(ValueError, "Missing evidence file"):
            self.verify(graphical=True)

    def test_hosted_parent_originals_replay_without_a_live_runner(self):
        self.hosted_budget()
        result = self.verify(graphical=True)
        self.assertEqual(result["parent_budget"]["execution"]["execution_seconds"], 10789.0)
        self.assertEqual(result["parent_budget"]["identity"]["receipt"]["parent_minutes"], 180)

    def test_budget_evidence_is_mandatory_even_after_all_processes_pass(self):
        original = copy.deepcopy(self.document)
        for field in ("parent_budget", "identity_admission", "preflight_admission", "finalization_budget"):
            self.document = copy.deepcopy(original)
            self.document.pop(field)
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify()
        self.document = copy.deepcopy(original)
        self.document["results"][0].pop("budget_admission")
        with self.assertRaisesRegex(ValueError, "process admission"):
            self.verify()

    def test_child_reserve_is_neither_shortened_restarted_nor_reordered(self):
        original = copy.deepcopy(self.document)
        variants = ({"required_seconds": 1}, {"remaining_seconds": 1}, {"admitted": False},
                    {"remaining_seconds": 9999}, {"stage": "another-phase"},
                    {"terminal_reserve_seconds": 0}, {"remaining_seconds": float("nan")})
        for change in variants:
            self.document = copy.deepcopy(original)
            self.document["results"][0]["budget_admission"].update(change)
            with self.subTest(change=change), self.assertRaisesRegex(ValueError, "Parent-budget admission"):
                self.verify()

    def test_completed_parent_clock_interval_must_consume_its_allowance(self):
        self.document["results"][0]["parent_budget_interval"]["completed_remaining_seconds"] -= 1.0
        with self.assertRaisesRegex(ValueError, "Parent-budget admission"):
            self.verify()

    def test_parent_clock_does_not_infer_a_perf_counter_resolution(self):
        # This 6ms difference reproduces the observed Windows clock mismatch.
        # The common parent clock still consumes its complete recorded interval.
        self.document["results"][0]["process"]["seconds"] = 1.006
        self.document["summary"] = subject.sessions.summarize(self.document)
        self.verify()

    def test_actual_process_receipts_reconcile_every_parent_stage(self):
        # The former synthetic receipts already contained monotonic_seconds,
        # hiding a missing field in the real producer. Execute ordinary Python
        # children through that producer for import and both session phases;
        # this is an apparatus control, never a Godot/application qualification.
        runner = subject.sessions.regressions
        budget = subject.sessions.parent_budget.scheduling.ExecutionBudget()
        self.document["parent_budget"] = {
            "identity": {"scope": "local-policy-envelope", "hosted_job_deadline_claimed": False},
            "started_monotonic": budget.started, "execution": budget.metadata()}
        admission = subject.sessions.admit_process(budget, 1200, self.document, [],
                                                   "source-and-runtime-identity", readback=False)
        self.document["identity_admission"] = admission
        self.document["identity_budget_interval"] = subject.sessions.complete_parent_stage(budget, admission)
        stages = [("import", self.folder / "preflight", False, None)] + [
            (row["evidence_directory"], self.folder / row["evidence_directory"], True, row)
            for row in self.document["results"]]
        command = [sys.executable, "-c", "import time; time.sleep(0.025); print('actual producer timing receipt')"]
        with mock.patch.object(runner, "case_command", return_value=command), redirect_stdout(io.StringIO()):
            for stage, directory, readback, row in stages:
                admission = subject.sessions.admit_process(budget, 1200, self.document, [], stage, readback=readback)
                name = "import" if row is None else row["case"]
                record, failed = runner.run_case("unused", runner.Case(name, (), 1200, 1), directory, "case")
                self.assertFalse(failed)
                self.assertTrue(record["natural_completion"])
                self.assertGreater(record["monotonic_seconds"], 0)
                interval = subject.sessions.complete_parent_stage(budget, admission)
                if row is None:
                    self.document.update(preflight=record, preflight_admission=admission, preflight_budget_interval=interval)
                else:
                    row.update(process=record, budget_admission=admission, parent_budget_interval=interval)
        self.document["finalization_budget"] = {"remaining_seconds": budget.remaining(),
                                                 "required_seconds": budget.terminal_reserve}
        subject.verify_budget(self.folder, self.document)
        original = copy.deepcopy(self.document)
        for location in ("preflight", 0, 1):
            missing = copy.deepcopy(original)
            process = missing["preflight"] if location == "preflight" else missing["results"][location]["process"]
            process.pop("monotonic_seconds")
            # A valid perf_counter wall measurement cannot fill missing custody.
            self.assertIn("seconds", process)
            with self.subTest(missing_clock=location), self.assertRaisesRegex(ValueError, "process admission"):
                subject.verify_budget(self.folder, missing)
        missing = copy.deepcopy(original)
        missing["results"][0].pop("budget_admission")
        with self.assertRaisesRegex(ValueError, "process admission"):
            subject.verify_budget(self.folder, missing)
        shortened = copy.deepcopy(original)
        row = shortened["results"][0]
        row["parent_budget_interval"]["completed_remaining_seconds"] = row["budget_admission"]["remaining_seconds"]
        with self.assertRaisesRegex(ValueError, "completed interval"):
            subject.verify_budget(self.folder, shortened)
        reordered = copy.deepcopy(original)
        row = reordered["results"][1]
        row["budget_admission"]["remaining_seconds"] = reordered["results"][0]["budget_admission"]["remaining_seconds"] + 1.0
        with self.assertRaisesRegex(ValueError, "Parent-budget admission"):
            subject.verify_budget(self.folder, reordered)

    def test_long_actual_child_cannot_claim_zero_parent_consumption(self):
        row = self.document["results"][0]
        row["process"]["monotonic_seconds"] = 10.0
        row["parent_budget_interval"]["completed_remaining_seconds"] = row["budget_admission"]["remaining_seconds"]
        with self.assertRaisesRegex(ValueError, "completed interval"):
            self.verify()

    def test_same_clock_child_measurement_is_mandatory_and_finite(self):
        original = copy.deepcopy(self.document)
        for value in (None, True, float("nan"), -1.0):
            self.document = copy.deepcopy(original)
            self.document["results"][0]["process"]["monotonic_seconds"] = value
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "process admission"):
                self.verify()

    def test_missing_restarted_reordered_or_nonfinite_parent_interval_is_refused(self):
        original = copy.deepcopy(self.document)
        variants = (None, {"clock": "time.perf_counter"}, {"stage": "another-case"},
                    {"started_remaining_seconds": 9999.0}, {"completed_remaining_seconds": 9999.0},
                    {"completed_remaining_seconds": float("nan")}, {"completed_remaining_seconds": True})
        for mutation in variants:
            self.document = copy.deepcopy(original)
            row = self.document["results"][0]
            if mutation is None:
                row.pop("parent_budget_interval")
            else:
                row["parent_budget_interval"].update(mutation)
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.verify()

    def test_final_metadata_reserve_cannot_be_erased_or_restarted(self):
        original = copy.deepcopy(self.document["finalization_budget"])
        for change in ({"required_seconds": 1}, {"remaining_seconds": 1}, {"remaining_seconds": 9999}):
            self.document["finalization_budget"] = {**original, **change}
            with self.subTest(change=change), self.assertRaisesRegex(ValueError, "final evidence reserve"):
                self.verify()

    def test_full_5380_second_largest_case_allowance_is_preserved(self):
        row = self.document["results"][0]
        row["process"]["timeout_seconds"] = 3940.0
        row["budget_admission"]["required_seconds"] = 5380.0
        self.verify()
        row["budget_admission"]["required_seconds"] = 5379.0
        with self.assertRaisesRegex(ValueError, "Parent-budget admission"):
            self.verify()

    def test_hosted_campaign_cannot_claim_an_unbound_local_clock(self):
        self.identity.update(run_id="123", run_attempt="1")
        with self.assertRaisesRegex(ValueError, "fresh local parent clock"):
            self.verify()

    def test_hosted_receipt_cannot_change_source_attempt_parent_or_clock(self):
        self.hosted_budget()
        original = copy.deepcopy(self.receipt)
        variants = [("context", "source_commit", "f" * 40), ("context", "run_attempt", 2),
                    ("context", "repository", "another/repository"),
                    ("observation", "monotonic_before_request", 2000.0),
                    ("observation", "server_date_header", "Fri, 04 Dec 2026 00:00:20 GMT"),
                    ("policy", "sha256", "f" * 64)]
        for section, field, value in variants:
            self.receipt = copy.deepcopy(original)
            self.receipt[section][field] = value
            self.retain_hosted()
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify()
        self.receipt = copy.deepcopy(original)
        self.receipt["parent_minutes"] = 90
        self.retain_hosted()
        with self.assertRaisesRegex(ValueError, "canonical allowance"):
            self.verify()

    def test_incomplete_or_foreign_original_api_jobs_refuse(self):
        self.hosted_budget()
        original = copy.deepcopy(self.api)
        for mutation in ("incomplete", "duplicate", "different_head", "different_attempt", "completed"):
            self.api = copy.deepcopy(original)
            if mutation == "incomplete":
                self.api["total_count"] = 2
            elif mutation == "duplicate":
                self.api["jobs"].append(copy.deepcopy(self.api["jobs"][0])); self.api["total_count"] = 2
            elif mutation == "different_head":
                self.api["jobs"][0]["head_sha"] = "f" * 40
            elif mutation == "different_attempt":
                self.api["jobs"][0]["run_attempt"] = 2
            else:
                self.api["jobs"][0]["status"] = "completed"
            self.retain_hosted()
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.verify()

    def test_missing_or_modified_original_budget_bytes_refuse(self):
        self.hosted_budget()
        path = self.folder / "parent-budget/api-response.json"
        path.write_text(path.read_text() + " ")
        with self.assertRaisesRegex(ValueError, "evidence changed"):
            self.verify()
        path.unlink()
        with self.assertRaisesRegex(ValueError, "Missing evidence file"):
            self.verify()

    def test_missing_or_reordered_phases_fail(self):
        original = copy.deepcopy(self.document)
        for rows in (original["results"][:1], list(reversed(original["results"]))):
            self.document["results"] = rows
            with self.assertRaises(ValueError):
                self.verify()

    def test_successful_footer_never_overrides_unsuccessful_exit(self):
        self.document["results"][1]["process"]["returncode"] = 7
        with self.assertRaisesRegex(ValueError, "naturally"):
            self.verify()

    def test_changed_log_refused(self):
        (self.folder / "repeat-001/test_session/read/test_session.log").write_text("changed\n")
        with self.assertRaisesRegex(ValueError, "output changed"):
            self.verify()

    def test_application_error_refused_even_with_updated_log_hash(self):
        row = self.document["results"][1]
        path = self.folder / row["evidence_directory"] / row["process"]["log"]
        path.write_text(path.read_text() + "ERROR: incomplete request\n")
        row["process"]["log_sha256"] = subject.sessions.digest(path)
        with self.assertRaisesRegex(ValueError, "application error"):
            self.verify()

    def test_contradictory_summary_refused(self):
        self.document["summary"]["natural_zero_exits"] = 1
        with self.assertRaisesRegex(ValueError, "reduction"):
            self.verify()

    def test_mixed_source_and_modified_source_refused(self):
        for value in ("d" * 40, None):
            self.identity["source_commit"] = value
            with self.assertRaisesRegex(ValueError, "source"):
                self.verify()
        self.identity["source_commit"] = SOURCE
        self.identity["source_status"] = ["godot/scripts/shared_workbench.gd"]
        with self.assertRaisesRegex(ValueError, "source"):
            self.verify()

    def test_partial_matrix_refused(self):
        self.document["selected_cases"] = []
        with self.assertRaisesRegex(ValueError, "complete registered matrix"):
            self.verify()

    def test_graphical_claim_requires_actual_display_process(self):
        self.document["results"][0]["process"]["requires_display"] = False
        with self.assertRaisesRegex(ValueError, "Graphical execution"):
            self.verify(graphical=True)

    def test_another_fixture_cannot_supply_the_completion(self):
        self.document["results"][1]["process"]["command"][-1] = "res://tests/test_other.gd"
        with self.assertRaisesRegex(ValueError, "registered fixture"):
            self.verify()

    def test_stored_completion_must_match_original_output(self):
        self.document["results"][1]["completion"]["checks"] = 99
        with self.assertRaisesRegex(ValueError, "completion differs"):
            self.verify()

    def test_graphical_metadata_cannot_override_headless_command(self):
        self.document["results"][0]["process"]["command"].append("--headless")
        with self.assertRaisesRegex(ValueError, "Graphical command"):
            self.verify(graphical=True)

    def test_skip_output_is_not_qualified(self):
        row = self.document["results"][0]
        path = self.folder / row["evidence_directory"] / row["process"]["log"]
        path.write_text(path.read_text() + "SKIP unavailable operation\n")
        row["process"]["log_sha256"] = subject.sessions.digest(path)
        with self.assertRaisesRegex(ValueError, "skipped"):
            self.verify()

    def test_shortened_watchdog_is_not_admitted(self):
        self.document["results"][0]["process"]["timeout_seconds"] = 1
        with self.assertRaisesRegex(ValueError, "watchdog"):
            self.verify()

    def test_another_attempt_or_profile_context_is_refused(self):
        for field, value in (("campaign_id", "f" * 32), ("profile_directory", "another/profile"),
                             ("phase_environment", {"SESSION_PHASE": "different"})):
            self.contexts()
            row = self.document["results"][0]
            path = self.folder / row["evidence_directory"] / "phase-context.json"
            context = json.loads(path.read_text())
            context[field] = value
            path.write_text(json.dumps(context))
            row["phase_context"]["sha256"] = subject.sessions.digest(path)
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "Phase context"):
                self.verify(sync_contexts=False)

    def test_version_command_cannot_replace_import(self):
        self.document["preflight"]["command"] = ["godot", "--version"]
        with self.assertRaisesRegex(ValueError, "Import command"):
            self.verify()

    def test_unbound_or_different_project_cannot_supply_fixture(self):
        command = self.document["results"][0]["process"]["command"]
        command[command.index("--path") + 1] = "/different/project/godot"
        with self.assertRaisesRegex(ValueError, "registered fixture"):
            self.verify()
        del command[command.index("--path"):command.index("--path") + 2]
        with self.assertRaisesRegex(ValueError, "registered fixture"):
            self.verify()


if __name__ == "__main__":
    unittest.main()
