#!/usr/bin/env python3
"""Adversarial cumulative publication checks; no Godot execution is simulated."""
import argparse
import ast
import copy
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import mainline_runtime_publication as profile
import production_runtime_publication as predecessor
from test_production_runtime_publication import SUCCESS_LOGS as PRODUCTION_LOGS

engine = profile.engine
SUCCESS_LOGS = dict(PRODUCTION_LOGS, **{
    "test_liquid_host_evidence": "LIQUID_HOST_EVIDENCE: 59 assertions, 0 failures\n",
    "test_prepared_admission_diagnostics": "PREPARED_ADMISSION_DIAGNOSTICS: 192 assertions; 0 failures\n",
    "test_native_runtime_file_observation": "NATIVE_RUNTIME_FILE_OBSERVATION: 215 assertions; 0 failures\n",
    "test_native_sha256_paths": "NATIVE_SHA256_PATHS: compression=x86_sha_extensions qualification=accelerated_and_portable lengths=37\nNATIVE_SHA256_PATHS: 75 assertions; 0 failures\n",
    "test_workbench_rectangles_memo": "WORKBENCH_RECTANGLES_MEMO checks=22 failures=0 cold_us=2000 warm_us=10\n",
    "test_liquid_physical_transaction": "LIQUID_PHYSICAL_TRANSACTION: 119 assertions; 0 failures\n",
    "test_hard_surface_incremental_packet": "HARD_SURFACE_INCREMENTAL 100 checks passed\n",
    "test_lcb_inertial_adapter": "LCB_INERTIAL_ADAPTER: 100 assertions; 0 failures; completed=" + json.dumps(dict.fromkeys(profile.INERTIAL_SECTIONS, True)) + "\n",
    "test_lcb_pressure_reference": "LCB_PRESSURE_REFERENCE: 100 assertions; 0 failures; completed=" + json.dumps(engine.PRESSURE_REFERENCE_SECTIONS) + "\n",
})


class SourceAdmission(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.git("config", "user.name", "Cumulative custody fixture")
        self.git("config", "user.email", "cumulative-fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        for relative in [engine.REQUEST, engine.EVIDENCE, *("godot/tests/" + name + ".gd" for name in SUCCESS_LOGS)]:
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(dict(engine.REQUEST_VALUE, expected_parent="a" * 40, request_sequence=1)) if relative == engine.REQUEST else "fixture\n", encoding="utf-8")
        self.commit()
        patcher = mock.patch.object(engine, "ROOT", self.root)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch.dict(os.environ, {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + engine.BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + engine.WORKFLOW + "@refs/heads/" + engine.BRANCH,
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

    def test_predecessor_remains_separate_and_all_cases_are_retained(self):
        self.assertEqual(predecessor.engine.BRANCH, "integration/production-convergence-closeout-001")
        self.assertEqual(predecessor.engine.BUNDLE_PREFIX, "production-convergence-runtime")
        self.assertEqual(len(predecessor.engine.CASE_MARKERS), 13)
        self.assertEqual(len(engine.CASE_MARKERS), 22)
        self.assertEqual(list(engine.CASE_MARKERS)[:13], list(predecessor.engine.CASE_MARKERS))
        self.assertIsNot(engine, predecessor.engine)
        self.assertIsNot(engine.runner, predecessor.engine.runner)

    def test_published_observer_closure_is_in_implementation_input_ledger(self):
        source_root = Path(__file__).resolve().parents[2]
        tree = ast.parse((source_root / "tools/mainline_convergence/run_workbench_admission.py").read_text())
        assignments = [node for node in tree.body if isinstance(node, ast.Assign)
                       and any(isinstance(target, ast.Name) and target.id == "DRIVER_INPUTS" for target in node.targets)]
        self.assertEqual(len(assignments), 1)
        driver = set(ast.literal_eval(assignments[0].value))
        self.assertGreaterEqual(len(driver), 22)
        verifier = {"tools/ci/mainline_runtime_publication.py", "tools/ci/production_runtime_publication.py",
                    "tools/ci/lcb001_shared_contract_runtime_publication.py", "tools/ci/check_repository.py",
                    "tools/ci/check_docs.py", "tools/ci/check_swarm_runtime.py",
                    "tools/ci/execution_policy.py", "tools/ci/mainline_convergence_request.py",
                    "tools/docs/engineering_history.py", "tools/docs/retrieval_policy.py",
                    "tools/pubpres003/audit_traces.py", "tools/pubpres003/causal_trace.py",
                    "tools/pubpres_final/runtime_replay.py", "tools/pubpres_final_recovery/retained_runtime.py"}
        self.assertTrue((driver | verifier).issubset(engine.BUILD_EXACT))
        self.assertTrue(all((source_root / relative).is_file() for relative in driver | verifier))

    def test_exact_request_is_required_on_own_branch_only(self):
        engine.require_publication_request(self.source)
        self.assertEqual(engine.context(self.source)["source_commit"], self.source)
        for field, value in (("GITHUB_REF", "refs/heads/main"), ("GITHUB_REF", "refs/heads/" + predecessor.engine.BRANCH),
                             ("GITHUB_EVENT_NAME", "pull_request"), ("GITHUB_SHA", "f" * 40),
                             ("GITHUB_WORKFLOW_REF", "foreign")):
            with self.subTest(field=field, value=value), mock.patch.dict(os.environ, {field: value}), self.assertRaises(RuntimeError):
                engine.context(self.source)

    def test_absent_request_cannot_reach_remote_or_build(self):
        (self.root / engine.REQUEST).unlink()
        with mock.patch.object(engine, "git", wraps=engine.git) as git:
            with self.assertRaisesRegex(RuntimeError, "Missing explicit"):
                engine.check_source(argparse.Namespace(source_sha=self.source))
        self.assertFalse(any(call.args[0] == "ls-remote" for call in git.call_args_list))

    def test_source_bound_request_rejects_drift_and_other_programme(self):
        path = self.root / engine.REQUEST
        path.write_text("{}\n")
        with self.assertRaisesRegex(RuntimeError, "differs from source"):
            engine.require_publication_request(self.source)
        for change in ({"family": "production-convergence-closeout-001"}, {"scope": "headless-smoke"},
                       {"request_sequence": True}, {"request_sequence": 0}, {"extra": 1}):
            path.write_text(json.dumps(dict(engine.REQUEST_VALUE, expected_parent="a" * 40, request_sequence=1) | change))
            self.commit()
            with self.subTest(change=change), self.assertRaisesRegex(RuntimeError, "Invalid.*request"):
                engine.require_publication_request(self.source)

    def test_new_profile_inputs_are_required_and_source_bound(self):
        for relative in engine.BUILD_EXACT | {"godot/native_extension/worker_poll_wait.hpp"}:
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture\n")
        self.commit()
        engine.input_ledgers(self.source)
        for relative in (engine.WORKFLOW, "tools/ci/mainline_runtime_publication.py", "tools/package_mainline_convergence.py",
                         "godot/tests/test_native_sha256_paths.gd", "docs/operations/mainline-convergence-owner.md"):
            path = self.root / relative
            raw = path.read_bytes()
            path.write_bytes(raw + b"drift\n")
            with self.subTest(relative=relative), self.assertRaisesRegex(RuntimeError, "differs from source"):
                engine.input_ledgers(self.source)
            path.write_bytes(raw)

    def pair(self, sequence, qualification_sequence=1):
        parent = self.source
        path = self.root / engine.REQUEST
        path.write_text(json.dumps(profile.checkpoint.publication_request_value(parent, sequence)))
        path = self.root / profile.checkpoint.REQUEST
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(profile.checkpoint.request_value(parent, qualification_sequence)))
        self.commit()
        return parent

    def test_request_only_checkpoint_retains_ancestry_and_sequence(self):
        parent = self.pair(2)
        with mock.patch.dict(os.environ, {"GITHUB_SHA": self.source}), \
             mock.patch.object(profile, "REQUIRED_ANCESTORS", {"fixture_parent": parent}), \
             mock.patch.object(profile, "_check_source") as lease:
            profile.check_source(argparse.Namespace(source_sha=self.source))
        lease.assert_called_once()
        self.assertEqual(profile.request_parent(self.source), parent)

    def test_source_edit_cannot_arm_publication_via_a_retained_request(self):
        (self.root / "source-edit.txt").write_text("new source\n")
        self.commit()
        output = self.root / "github-output"
        with mock.patch.dict(os.environ, {"GITHUB_SHA": self.source, "GITHUB_OUTPUT": str(output)}), \
             mock.patch.object(profile, "_check_source") as lease:
            profile.admit(argparse.Namespace(source_sha=self.source))
            with self.assertRaisesRegex(RuntimeError, "request-only"):
                profile.check_source(argparse.Namespace(source_sha=self.source))
        self.assertEqual(output.read_text(), "armed=false\n")
        lease.assert_not_called()

    def test_skipped_sequence_and_lost_ancestry_cannot_reach_branch_lease(self):
        self.pair(3)
        with mock.patch.dict(os.environ, {"GITHUB_SHA": self.source}), \
             mock.patch.object(profile, "_check_source") as lease, self.assertRaisesRegex(RuntimeError, "sequence"):
            profile.check_source(argparse.Namespace(source_sha=self.source))
        lease.assert_not_called()
        self.pair(4, qualification_sequence=2)
        with mock.patch.dict(os.environ, {"GITHUB_SHA": self.source}), \
             mock.patch.object(profile, "REQUIRED_ANCESTORS", {"missing": "f" * 40}), \
             mock.patch.object(profile, "_check_source") as lease, self.assertRaisesRegex(RuntimeError, "ancestor"):
            profile.check_source(argparse.Namespace(source_sha=self.source))
        lease.assert_not_called()


class CompleteReceipts(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.report = {"scope": engine.EXECUTION_SCOPE, "results": [], "log_sha256": {}}
        for name, content in {"import": "Godot imported fixture\n", **SUCCESS_LOGS}.items():
            self.write_log(name, content)
            self.report["results"].append({"name": name, "status": "passed", "returncode": 0,
                "diagnostic_error": False, "launch_error": None, "skip_messages": [],
                "user_data_isolation": {"policy": "fresh-per-case-v1", "directory": name, "removed_after_exit": True}})

    def write_log(self, name, output):
        raw = output.encode()
        (self.root / (name + ".log")).write_bytes(raw)
        self.report["log_sha256"][name + ".log"] = hashlib.sha256(raw).hexdigest()

    def test_complete_accelerated_and_portable_fallback_receipts(self):
        profile.verify_case_results(self.root, self.report)
        name = "test_native_sha256_paths"
        self.write_log(name, SUCCESS_LOGS[name].replace("x86_sha_extensions", "portable").replace("accelerated_and_portable", "portable_fallback_only"))
        profile.verify_case_results(self.root, self.report)

    def test_missing_failed_duplicate_or_vacuous_admission_case_is_refused(self):
        for name in list(engine.CASE_MARKERS)[13:]:
            for output in ("", SUCCESS_LOGS[name] * 2, SUCCESS_LOGS[name].replace("0 failures", "1 failures").replace("failures=0", "failures=1").replace("100 checks passed", "0 checks passed")):
                with self.subTest(name=name, output=output):
                    self.write_log(name, output)
                    with self.assertRaises(RuntimeError):
                        profile.verify_case_results(self.root, self.report)
                    self.write_log(name, SUCCESS_LOGS[name])

    def test_ordered_full_coverage_cannot_omit_a_retained_case(self):
        for index in (1, 13, 14, 21, len(engine.CASE_MARKERS)):
            report = copy.deepcopy(self.report)
            report["results"].pop(index)
            with self.subTest(index=index), self.assertRaisesRegex(RuntimeError, "Incomplete focused"):
                profile.verify_case_results(self.root, report)

    def test_sha_host_path_claim_and_complete_input_lengths_must_match(self):
        name = "test_native_sha256_paths"
        for output in (SUCCESS_LOGS[name].replace("lengths=37", "lengths=1"),
                       SUCCESS_LOGS[name].replace("qualification=accelerated_and_portable", "qualification=portable_fallback_only"),
                       "NATIVE_SHA256_PATHS: 75 assertions; 0 failures\n"):
            self.write_log(name, output)
            with self.assertRaisesRegex(RuntimeError, "SHA-256 qualification"):
                profile.verify_case_results(self.root, self.report)

    def test_supported_continuation_requires_every_exact_section(self):
        for name in ("test_lcb_inertial_adapter", "test_lcb_pressure_reference"):
            for change in ("false", "1"):
                self.write_log(name, SUCCESS_LOGS[name].replace("true", change, 1))
                with self.subTest(name=name, change=change), self.assertRaises(RuntimeError):
                    profile.verify_case_results(self.root, self.report)
            self.write_log(name, SUCCESS_LOGS[name])

    def test_rehashed_failure_skip_and_cross_case_userdata_are_refused(self):
        name = "test_prepared_admission_diagnostics"
        for extra in ("ERROR: hidden failure\n", "SKIP native unavailable\n"):
            self.write_log(name, SUCCESS_LOGS[name] + extra)
            with self.assertRaises(RuntimeError):
                profile.verify_case_results(self.root, self.report)
        self.write_log(name, SUCCESS_LOGS[name])
        self.report["results"][-1]["user_data_isolation"]["directory"] = "import"
        with self.assertRaisesRegex(RuntimeError, "distinct retired user-data"):
            profile.verify_case_results(self.root, self.report)


if __name__ == "__main__":
    unittest.main()
