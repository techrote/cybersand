#!/usr/bin/env python3
"""Adversarial admission, receipt and isolation checks for the new profile."""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import lcb001_shared_contract_runtime_publication as original
import production_runtime_publication as profile

engine = profile.engine
BRANCH = "integration/production-convergence-closeout-001"
WORKFLOW = ".github/workflows/production-runtime-publication.yml"
WAVE = ("native_configuration", "mass_readback", "region_pause", "state_identity", "save_refusal",
        "solver_comparison", "fixtures", "rapier_contact", "needle_contact")
WORKBENCH = ("activation", "parameters", "workers_substeps", "runtime_apply", "regeneration",
             "scenario_change", "pause_resume", "invalid_recovery", "solver_switch", "comparison_scenes",
             "native_validation", "failure_recovery")
SPILL = ("native_admission", "native_conservation", "native_generic_ballistic", "native_body_push_reaction",
         "lab_controls", "workbench_apply", "workbench_generic_ballistic")


def json_line(marker, value):
    return marker + " " + json.dumps(value) + "\n"


SUCCESS_LOGS = {
    "test_coupling_lockstep_semantics": "COUPLING_LOCKSTEP_SEMANTICS ok\n",
    "test_coupling_lockstep_desktop": ("COUPLING_LOCKSTEP_DESKTOP sandbox+actor {}\n"
        "COUPLING_LOCKSTEP_DESKTOP lab {}\nCOUPLING_LOCKSTEP_DESKTOP slow {}\n"
        "COUPLING_LOCKSTEP_DESKTOP_RESULT assertions=100 failures=0\n"),
    "test_simulation_worker_interest_ownership": "SIMULATION_WORKER_INTEREST_OWNERSHIP: 30 assertions; 0 failures\n",
    "test_workbench_owner_deadline": "WORKBENCH_OWNER_DEADLINE: 80 checks, 0 failures\n",
    "test_workbench_physics_publication": json_line("PHYSICS_PUBLICATION_RESULT", {"checks": 150, "failures": []}),
    "test_workbench_native_rendezvous_integration": json_line("PHYSICS_PUBLICATION_RESULT", {"checks": 200, "failures": []}),
    "test_workbench_physics_pacing": json_line("PHYSICS_PACING_RESULT", {"checks": 1000, "failures": [], "phases": 8}),
    "test_workbench_failure_recovery": json_line("WORKBENCH_FAILURE_RECOVERY", {"failures": []}),
    "test_wave_flow": "WAVE_FLOW: 200 assertions; 0 failures; completed=" + json.dumps(dict.fromkeys(WAVE, True)) + "\n",
    "test_workbench_wave": json_line("WORKBENCH_WAVE_RESULT", {"assertions": 100, "failures": 0, "sections": dict.fromkeys(WORKBENCH, True)}),
    "test_workbench_wave_spill": json_line("WORKBENCH_WAVE_SPILL", {"checks": 150, "failures": [], "sections": dict.fromkeys(SPILL, True)}),
    "test_persistent_area_native_bridge": "GEN006_NATIVE_BRIDGE assertions=80 failures=0 native_catchup_ticks=65 native_step_us=100 checkpoint_bytes=1234 final_physical=abcdef\n",
    "test_persistent_area_residency_native": json_line("GEN006_NATIVE_RESIDENCY_RESULT", {"assertions": 100, "failures": []}),
}


class Repository(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.git("config", "user.name", "Production publisher fixture")
        self.git("config", "user.email", "production-fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        paths = [engine.REQUEST, engine.EVIDENCE, *("godot/tests/" + name + ".gd" for name in SUCCESS_LOGS)]
        for relative in paths:
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            value = json.dumps(dict(engine.REQUEST_VALUE, request_sequence=1)) if relative == engine.REQUEST else "fixture"
            path.write_text(value + "\n", encoding="utf-8", newline="\n")
        self.commit()
        patcher = mock.patch.object(engine, "ROOT", self.root)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch.dict(os.environ, {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + WORKFLOW + "@refs/heads/" + BRANCH,
            "GITHUB_SHA": self.source, "GITHUB_RUN_ID": "1234", "GITHUB_RUN_ATTEMPT": "1",
        })
        patcher.start()
        self.addCleanup(patcher.stop)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], stderr=subprocess.PIPE)

    def commit(self):
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "Fixture")
        self.source = self.git("rev-parse", "HEAD").decode().strip()

    def test_new_profile_preserves_original_programme(self):
        self.assertEqual(original.BRANCH, "codex/lcb001-shared-contract")
        self.assertEqual(original.REQUEST, "tools/ci/lcb001_shared_contract_publish_request.json")
        self.assertIs(original.runner.run_case, profile._runner.run_case)
        self.assertIsNot(engine.runner, original.runner)
        self.assertEqual(engine.BRANCH, BRANCH)
        self.assertEqual(engine.WORKFLOW, WORKFLOW)
        self.assertNotIn(original.REQUEST, engine.BUILD_EXACT)
        self.assertIn(engine.REQUEST, engine.BUILD_EXACT)

    def test_exact_feature_push_only(self):
        self.assertEqual(engine.context(self.source)["source_commit"], self.source)
        for key, value in {"GITHUB_REPOSITORY": "elsewhere/cybersand", "GITHUB_EVENT_NAME": "pull_request",
                           "GITHUB_REF": "refs/heads/main", "GITHUB_WORKFLOW_REF": "foreign",
                           "GITHUB_SHA": "f" * 40, "GITHUB_RUN_ATTEMPT": "0"}.items():
            with self.subTest(key=key), mock.patch.dict(os.environ, {key: value}), self.assertRaises(RuntimeError):
                engine.context(self.source)

    def test_absent_request_refuses_before_remote_access(self):
        (self.root / engine.REQUEST).unlink()
        with mock.patch.object(engine, "git", wraps=engine.git) as git:
            with self.assertRaisesRegex(RuntimeError, "Missing explicit"):
                engine.check_source(argparse.Namespace(source_sha=self.source))
        self.assertFalse(any(call.args[0] == "ls-remote" for call in git.call_args_list))

    def test_request_is_source_bound_and_foreign_or_extra_fields_refused(self):
        engine.require_publication_request(self.source)
        path = self.root / engine.REQUEST
        path.write_text("{}\n", encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError, "differs from source"):
            engine.require_publication_request(self.source)
        for delta in ({"intent": "build-only"}, {"family": "previous-programme"}, {"extra": True},
                      {"request_sequence": True}, {"request_sequence": 0}):
            path.write_text(json.dumps(dict(engine.REQUEST_VALUE, request_sequence=1) | delta) + "\n", encoding="utf-8")
            self.commit()
            with self.subTest(delta=delta), self.assertRaisesRegex(RuntimeError, "Invalid.*request"):
                engine.require_publication_request(self.source)

    def test_new_native_helper_and_profile_inputs_are_source_bound(self):
        for relative in engine.BUILD_EXACT | {"godot/native_extension/worker_poll_wait.hpp"}:
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture\n")
        self.commit()
        ledger = engine.input_ledgers(self.source)
        self.assertEqual(set(ledger["source_inputs"]), {"godot/native_extension/worker_poll_wait.hpp"})
        for relative in ("godot/native_extension/worker_poll_wait.hpp", engine.WORKFLOW,
                         "tools/ci/production_runtime_publication.py", "godot/tests/test_workbench_owner_deadline.gd"):
            path = self.root / relative
            old = path.read_bytes()
            path.write_bytes(old + b"drift\n")
            with self.subTest(path=relative), self.assertRaisesRegex(RuntimeError, "differs from source"):
                engine.input_ledgers(self.source)
            path.write_bytes(old)


class Receipts(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.report = {"scope": engine.EXECUTION_SCOPE, "results": [], "log_sha256": {}}
        for name, value in {"import": "Clean import\n", **SUCCESS_LOGS}.items():
            self.report["results"].append({"name": name, "status": "passed", "returncode": 0,
                                           "diagnostic_error": False, "launch_error": None, "skip_messages": [],
                                           "user_data_isolation": {"policy": "fresh-per-case-v1", "directory": name,
                                                                   "removed_after_exit": True}})
            self.write_log(name, value)

    def write_log(self, name, text):
        path = self.root / (name + ".log")
        path.write_text(text, encoding="utf-8", newline="\n")
        self.report["log_sha256"][path.name] = hashlib.sha256(path.read_bytes()).hexdigest()

    def test_exact_case_coverage_and_order(self):
        self.assertEqual(list(engine.CASE_MARKERS), list(SUCCESS_LOGS))
        profile.verify_case_results(self.root, self.report)
        for name in SUCCESS_LOGS:
            report = copy.deepcopy(self.report)
            report["results"] = [item for item in report["results"] if item["name"] != name]
            with self.subTest(omitted=name), self.assertRaisesRegex(RuntimeError, "Incomplete focused case coverage"):
                profile.verify_case_results(self.root, report)

    def test_errors_skips_duplicate_or_modified_logs_fail(self):
        name = "test_coupling_lockstep_semantics"
        for suffix in ("ERROR: failed\n", "SKIP unsupported\n", SUCCESS_LOGS[name]):
            self.write_log(name, SUCCESS_LOGS[name] + suffix)
            with self.subTest(suffix=suffix), self.assertRaises(RuntimeError):
                profile.verify_case_results(self.root, self.report)
        self.write_log(name, SUCCESS_LOGS[name])
        (self.root / (name + ".log")).write_text("changed", encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError, "digest mismatch"):
            profile.verify_case_results(self.root, self.report)

    def test_failed_vacuous_or_incomplete_json_is_refused(self):
        name = "test_workbench_wave"
        original_value = json.loads(SUCCESS_LOGS[name].split(" ", 1)[1])
        for delta in ({"failures": ["failed"]}, {"failures": False}, {"assertions": 0},
                      {"assertions": True}, {"sections": dict.fromkeys(WORKBENCH, 1)},
                      {"sections": {key: True for key in WORKBENCH[:-1]}}):
            self.write_log(name, json_line("WORKBENCH_WAVE_RESULT", original_value | delta))
            with self.subTest(delta=delta), self.assertRaises(RuntimeError):
                profile.verify_case_results(self.root, self.report)


    def test_real_cli_child_receipt_does_not_replace_complete_parent(self):
        name = "test_coupling_lockstep_desktop"
        parent = SUCCESS_LOGS[name]
        child = "COUPLING_LOCKSTEP_DESKTOP_RESULT assertions=9 failures=0\n"
        combined = parent.replace("COUPLING_LOCKSTEP_DESKTOP_RESULT", child + "COUPLING_LOCKSTEP_DESKTOP_RESULT")
        self.write_log(name, combined)
        profile.verify_case_results(self.root, self.report)
        for output in (child, parent.replace("assertions=100", "assertions=9"), parent + parent,
                       combined.replace("assertions=9 failures=0", "assertions=9 failures=1"),
                       combined.replace("COUPLING_LOCKSTEP_DESKTOP lab {}\n", ""),
                       parent.replace("assertions=100", "assertions=63")):
            self.write_log(name, output)
            with self.subTest(output=output), self.assertRaises(RuntimeError):
                profile.verify_case_results(self.root, self.report)

    def test_every_child_has_fresh_userdata_and_unchanged_process_environment(self):
        observed = []
        environment = dict(os.environ)
        def child(godot, case, output, role, *, env):
            roots = {env[key] for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")}
            self.assertEqual(len(roots), 1)
            path = Path(roots.pop())
            self.assertTrue(path.is_dir())
            self.assertEqual(list(path.iterdir()), [])
            (path / "owner-preference").write_text("contamination", encoding="utf-8")
            self.assertEqual(env["OWNER_EXISTING_SETTING"], "preserved")
            observed.append(path)
            return {"status": "passed"}, False
        case = engine.runner.Case("fixture", (), 10, 1)
        with mock.patch.object(profile._runner, "run_case", side_effect=child):
            for _ in range(2):
                profile.isolated_run_case("godot", case, self.root, "case", env={"OWNER_EXISTING_SETTING": "preserved"})
        self.assertNotEqual(observed[0], observed[1])
        self.assertTrue(all(not path.exists() for path in observed))
        self.assertEqual(dict(os.environ), environment)

    def test_shared_userdata_cannot_qualify(self):
        self.report["results"][1]["user_data_isolation"]["directory"] = "import"
        with self.assertRaisesRegex(RuntimeError, "distinct retired user-data"):
            profile.verify_case_results(self.root, self.report)



class AttemptReceipts(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.directory = Path(directory.name)
        self.run = "https://github.com/techrote/cybersand/actions/runs/1234"
        self.manifest = {"platform": "windows", "workflow_run": self.run, "workflow_attempt": "1",
                         "validation_output": "production-convergence-runtime-windows-1234-1/validation.json"}
        self.report = {"workflow_run": self.run, "workflow_attempt": "1"}

    def test_new_report_and_manifest_name_the_immutable_producer_artifact(self):
        with mock.patch.dict(os.environ, {"GITHUB_RUN_ID": "1234", "GITHUB_RUN_ATTEMPT": "2"}):
            report = self.directory / "validation.json"
            engine.write_json(report, {"platform": "windows", "schema_version": 1, "results": []})
            actual = json.loads(report.read_text())
            self.assertEqual(actual["workflow_run"], self.run)
            self.assertEqual(actual["workflow_attempt"], "2")
            manifest = self.directory / "runtime-provenance.json"
            engine.write_json(manifest, dict(self.manifest, status="validated-development-runtime",
                                            workflow_attempt="2", validation_output="legacy-without-attempt"))
            self.assertEqual(json.loads(manifest.read_text())["validation_output"],
                             "production-convergence-runtime-windows-1234-2/validation.json")

    def test_retained_successful_producer_is_accepted_on_downstream_rerun(self):
        with mock.patch.dict(os.environ, {"GITHUB_RUN_ATTEMPT": "3"}):
            profile.verify_attempt_provenance(self.manifest, self.report, "windows")

    def test_wrong_run_attempt_platform_or_legacy_artifact_is_refused(self):
        for value in ("production-convergence-runtime-windows-1234/validation.json",
                      "production-convergence-runtime-windows-1234-2/validation.json",
                      "production-convergence-runtime-windows-9999-1/validation.json",
                      "production-convergence-runtime-linux-1234-1/validation.json"):
            with self.subTest(value=value), self.assertRaisesRegex(RuntimeError, "producer attempt"):
                profile.verify_attempt_provenance(dict(self.manifest, validation_output=value), self.report, "windows")
        for key, value in (("workflow_run", self.run + "0"), ("workflow_attempt", "2")):
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "receipt producer"):
                profile.verify_attempt_provenance(self.manifest, dict(self.report, **{key: value}), "windows")

    def test_serialization_rejects_a_changed_producer(self):
        with mock.patch.dict(os.environ, {"GITHUB_RUN_ID": "1234", "GITHUB_RUN_ATTEMPT": "2"}):
            with self.assertRaisesRegex(RuntimeError, "Execution producer changed"):
                engine.write_json(self.directory / "validation.json",
                                  {"platform": "windows", "workflow_run": self.run, "workflow_attempt": "1"})


if __name__ == "__main__":
    unittest.main()
