#!/usr/bin/env python3
"""Adversarial Wave Fast lip profile checks; the complete shared custody suite also runs."""
import argparse
import copy
import hashlib
import inspect
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest import mock

import lcb001_shared_contract_runtime_publication as historical
import wave_fast_lip_runtime_publication as profile
from test_lcb001_shared_contract_runtime_publication import SUCCESS_LOGS

subject = profile.engine
ROOT = Path(__file__).resolve().parents[2]
BRANCH = "preflight/wave-fast-lip-production-admission-001"
OPTIONS = {"pressure_bulk_transport": True, "pressure_bulk_ballistic_pour": 8,
           "pressure_bulk_inertia": True, "pressure_gas_cadence": 4,
           "pressure_gas_atmosphere_recheck": 8}


def bulk_log(options=None, tick=120):
    return ("PF_BULK_WORKBENCH stage: launched\n"
            "PF_BULK_WORKBENCH stage: applying\n"
            "PF_BULK_WORKBENCH stage: construction " + json.dumps(OPTIONS if options is None else options)
            + "\nPF_BULK_WORKBENCH stage: advanced to tick " + str(tick)
            + "\nPF_BULK_WORKBENCH: 0 failures\n")


def fast_log(**changes):
    config = dict(coast=256, rounds=3, speed=512, budget=1024, capacity=32768, generation=2)
    config.update(changes)
    return ("WAVE_FAST_LIP stage: configuration " + json.dumps(config) + "\n"
            "WAVE_FAST_LIP stage: advanced ticks 120\n"
            "WAVE_FAST_LIP stage: pf generation 3\n"
            "WAVE_FAST_LIP stage: returned generation 4\n"
            "WAVE_FAST_LIP stage: ordinary generation 5\nWAVE_FAST_LIP: 0 failures\n")


def spill_log():
    sections = {k: True for k in ("native_admission", "native_conservation", "native_generic_ballistic",
                                "native_body_push_reaction", "lab_controls", "workbench_apply", "workbench_generic_ballistic")}
    capacity = dict(capacity=32768, peak=128, launched=512, capacity_skips=0, in_flight=4096,
                    quantity="1000000", ticks=120)
    return ("WAVE_FAST_LIP_CAPACITY " + json.dumps(capacity) + "\n"
            "WORKBENCH_WAVE_SPILL " + json.dumps(dict(checks=800, failures=[], sections=sections)) + "\n")


def launcher_log():
    return "GEN006_ORDINARY_WORKBENCH " + json.dumps(dict(checks=116, failures=0,
        native_generation=2, completed_native_ticks=13)) + "\n"


class ProfileTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.git("init", "--quiet")
        self.git("config", "user.name", "PF publisher fixture")
        self.git("config", "user.email", "pf-fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        for relative in (subject.REQUEST, subject.EVIDENCE, *(
                "godot/tests/" + name + ".gd" for name in subject.CASE_MARKERS)):
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(dict(subject.REQUEST_VALUE, request_sequence=1))
                            if relative == subject.REQUEST else "fixture\n", encoding="utf-8")
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "Fixture")
        self.source = self.git("rev-parse", "HEAD").strip()
        patch = mock.patch.object(subject, "ROOT", self.root)
        patch.start()
        self.addCleanup(patch.stop)
        patch = mock.patch.dict(os.environ, {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + subject.WORKFLOW + "@refs/heads/" + BRANCH,
            "GITHUB_SHA": self.source, "GITHUB_RUN_ID": "123456", "GITHUB_RUN_ATTEMPT": "1",
        })
        patch.start()
        self.addCleanup(patch.stop)
        samples = {
            "test_wave_fast_lip_workbench_apply": fast_log(),
            "test_workbench_wave_spill": spill_log(),
            "test_persistent_areas_ordinary_launcher": launcher_log(),
            "test_pf_bulk_workbench_apply": bulk_log(),
            "test_lcb_pressure_optimization": "LCB_PRESSURE_OPTIMIZATION: 4152 assertions; 0 failures; completed="
                + json.dumps(profile.OPTIMIZATION_SECTIONS) + "\n",
            "test_pf_c2048_prepared": "PF_C2048_PREPARED: 18 checks; 0 failures\n",
            "test_liquid_pressure_rapier": "LIQUID_PRESSURE_RAPIER: 3589 assertions; 0 failures\n",
            "test_lcb_pressure_reference": SUCCESS_LOGS["test_lcb_pressure_reference"],
            "test_liquid_solver_policy": SUCCESS_LOGS["test_liquid_solver_policy"],
            "test_microscenario_workbench": "MICROSCENARIO_WORKBENCH: 40 assertions; 0 failures; display=headless\n",
        }
        self.report = {"results": [], "log_sha256": {}}
        for name, output in {"import": "import complete\n", **samples}.items():
            self.log(name, output)
            self.report["results"].append({"name": name, "status": "passed", "returncode": 0,
                "diagnostic_error": False, "launch_error": None, "skip_messages": []})

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True,
                                       stderr=subprocess.PIPE)

    def log(self, name, output):
        path = self.root / (name + ".log")
        path.write_bytes(output.encode())
        self.report["log_sha256"][path.name] = hashlib.sha256(path.read_bytes()).hexdigest()

    def test_private_profile_keeps_shared_engine_and_historical_profiles_unchanged(self):
        self.assertIsNot(subject, historical)
        self.assertEqual(subject.BRANCH, BRANCH)
        self.assertEqual(historical.BRANCH, "codex/lcb001-shared-contract")
        self.assertNotIn("test_pf_bulk_workbench_apply", historical.CASE_MARKERS)
        for name in ("context", "require_publication_request", "check_source", "check_index",
                     "input_ledgers", "runtime_identity", "record_build", "execute", "stage"):
            self.assertEqual(inspect.getsource(getattr(subject, name)),
                             inspect.getsource(getattr(historical, name)))

    def test_exact_source_context_and_request(self):
        self.assertEqual(subject.context(self.source)["source_commit"], self.source)
        subject.require_publication_request(self.source)

    def test_other_repo_branch_event_workflow_and_source_refuse(self):
        for key, value in {
            "GITHUB_REPOSITORY": "someone/else", "GITHUB_REF": "refs/heads/main",
            "GITHUB_EVENT_NAME": "pull_request", "GITHUB_SHA": "f" * 40,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + historical.WORKFLOW + "@refs/heads/" + BRANCH,
        }.items():
            with self.subTest(key=key), mock.patch.dict(os.environ, {key: value}):
                with self.assertRaises(RuntimeError): subject.context(self.source)

    def test_absent_request_refuses_before_remote_or_build(self):
        (self.root / subject.REQUEST).unlink()
        with mock.patch.object(subject, "git", wraps=subject.git) as git:
            with self.assertRaisesRegex(RuntimeError, "Missing explicit"):
                subject.check_source(argparse.Namespace(source_sha=self.source))
            self.assertFalse(any(call.args[0] == "ls-remote" for call in git.call_args_list))

    def test_request_cannot_borrow_previous_scope_or_invalid_sequence(self):
        for request in (dict(historical.REQUEST_VALUE, request_sequence=1),
                        dict(subject.REQUEST_VALUE, request_sequence=0),
                        dict(subject.REQUEST_VALUE, request_sequence=True)):
            (self.root / subject.REQUEST).write_text(json.dumps(request), encoding="utf-8")
            self.git("add", ".")
            self.git("commit", "--quiet", "-m", "Invalid scope fixture")
            with self.assertRaisesRegex(RuntimeError, "Invalid shared-contract publish request"):
                subject.require_publication_request(self.git("rev-parse", "HEAD").strip())

    def test_ten_complete_retained_controls_pass(self):
        self.assertEqual(len(subject.CASE_MARKERS), 10)
        subject.verify_case_results(self.root, self.report)

    def test_wave_configuration_and_progress_refuse_false_green(self):
        for output in (fast_log(coast=255), fast_log(capacity=4096), fast_log(rounds=True),
                       fast_log().replace("advanced ticks 120", "advanced ticks 119"),
                       fast_log().replace("returned generation 4", "returned generation 3"),
                       "WAVE_FAST_LIP: 0 failures\n", fast_log() + fast_log()):
            self.log("test_wave_fast_lip_workbench_apply", output)
            with self.assertRaises((RuntimeError, ValueError)):
                subject.verify_case_results(self.root, self.report)
        self.log("test_wave_fast_lip_workbench_apply", fast_log())
        self.log("test_workbench_wave_spill", spill_log().replace('"launched": 512', '"launched": 0'))
        with self.assertRaises(RuntimeError):
            subject.verify_case_results(self.root, self.report)
        self.log("test_workbench_wave_spill", spill_log())
        self.log("test_persistent_areas_ordinary_launcher", launcher_log().replace('"completed_native_ticks": 13', '"completed_native_ticks": 0'))
        with self.assertRaises(RuntimeError):
            subject.verify_case_results(self.root, self.report)

    def test_missing_failed_or_duplicate_case_refuses(self):
        for change in ("missing", "failed", "duplicate"):
            report = copy.deepcopy(self.report)
            if change == "missing": report["results"].pop()
            if change == "failed": report["results"][-1]["status"] = "failed"
            if change == "duplicate": report["results"].append(report["results"][-1])
            with self.subTest(change=change), self.assertRaises(RuntimeError):
                subject.verify_case_results(self.root, report)

    def test_all_optimization_sections_must_be_actual_true(self):
        expected = profile.OPTIMIZATION_SECTIONS
        variants = [{k: v for k, v in expected.items() if k != omitted} for omitted in expected]
        variants += [dict(expected, **{k: v}) for k in expected for v in (False, 1, "true")]
        for sections in variants:
            self.log("test_lcb_pressure_optimization", "LCB_PRESSURE_OPTIMIZATION: 4152 assertions; 0 failures; completed="
                     + json.dumps(sections) + "\n")
            with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)

    def test_bulk_summary_alone_or_incomplete_progress_refuses(self):
        for output in ("PF_BULK_WORKBENCH: 0 failures\n", bulk_log(tick=119),
                       bulk_log().replace("stage: applying", "stage: absent")):
            self.log("test_pf_bulk_workbench_apply", output)
            with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)

    def test_bulk_native_readback_must_match_selected_configuration(self):
        variants = [{k: v for k, v in OPTIONS.items() if k != omitted} for omitted in OPTIONS]
        variants += [dict(OPTIONS, pressure_bulk_transport=1), dict(OPTIONS, pressure_bulk_ballistic_pour=0),
                     dict(OPTIONS, pressure_bulk_inertia=False), dict(OPTIONS, pressure_gas_cadence=1)]
        for options in variants:
            self.log("test_pf_bulk_workbench_apply", bulk_log(options))
            with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)

    def test_errors_skips_digest_drift_and_zero_work_refuse(self):
        for suffix in ("SKIP missing native arm\n", "ERROR: native fault\n", "skipped work\n"):
            self.log("test_pf_bulk_workbench_apply", bulk_log() + suffix)
            with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)
        self.log("test_pf_bulk_workbench_apply", bulk_log())
        (self.root / "test_pf_bulk_workbench_apply.log").write_text("changed", encoding="utf-8")
        with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)
        self.log("test_pf_bulk_workbench_apply", bulk_log())
        self.log("test_pf_c2048_prepared", "PF_C2048_PREPARED: 0 checks; 0 failures\n")
        with self.assertRaises(RuntimeError): subject.verify_case_results(self.root, self.report)

    def test_all_current_case_flags_and_watchdogs_are_preserved(self):
        discovered = {case.name: case for case in subject.runner.discover_cases()}
        cases = subject.focused_cases(discovered)
        self.assertEqual([case.name for case in cases], ["import", *subject.CASE_MARKERS])
        self.assertEqual(cases[0].timeout, subject.runner.execution_policy.watchdog_seconds("godot_import_seconds"))
        for case in cases[1:]: self.assertIs(case, discovered[case.name])

    def test_source_sensitive_audits_and_profile_inputs_are_frozen(self):
        for path in (subject.WORKFLOW, subject.REQUEST, subject.EVIDENCE,
                     "docs/audits/2026-12-04-pf-production-reconciliation-001.md",
                     "tools/ci/wave_fast_lip_runtime_publication.py",
                     "tools/ci/test_wave_fast_lip_runtime_publication.py"):
            self.assertIn(path, subject.BUILD_EXACT)
        self.assertNotIn(historical.WORKFLOW, subject.BUILD_EXACT)
        self.assertNotIn(historical.REQUEST, subject.BUILD_EXACT)

    def test_native_zero_missing_failed_or_duplicate_work_refuses(self):
        name = "PF renaissance warm fixed-point gas and approximate gas modes"
        valid = "[pass] " + name + "\n1 tests passed\n"
        log, receipt = self.root / "native.log", self.root / "native.json"
        log.write_text(valid, encoding="utf-8")
        profile.verify_native(log, receipt, self.source, "PF renaissance")
        for output in ("0 tests passed\n", valid + "[fail] other\n", valid + "skipped work\n",
                       "[pass] PF renaissance unrelated\n1 tests passed\n",
                       "[pass] " + name + "\n[pass] " + name + "\n2 tests passed\n"):
            log.write_text(output, encoding="utf-8")
            with self.assertRaises(RuntimeError): profile.verify_native(log, receipt, self.source, "PF renaissance")

    def test_workflow_retains_attempt_custody_and_atomic_append(self):
        workflow = (ROOT / subject.WORKFLOW).read_text(encoding="utf-8")
        self.assertIn("branches: [" + BRANCH + "]", workflow)
        self.assertIn('refs/heads/' + BRANCH + ':$GITHUB_SHA', workflow)
        self.assertIn('test "$(git rev-list --parents -n 1 HEAD)" = "$(git rev-parse HEAD) $GITHUB_SHA"', workflow)
        self.assertIn("needs: [linux, windows-execution, native-wave, matched-drainage]", workflow)
        self.assertIn("${{ needs.windows-build.outputs.artifact_attempt }}", workflow)
        self.assertIn("${{ needs.windows-execution.outputs.artifact_attempt }}", workflow)
        self.assertIn("${{ needs.linux.outputs.artifact_attempt }}", workflow)
        self.assertNotIn("overwrite: true", workflow)
        self.assertNotIn("refs/heads/main", workflow)

    def test_admission_preserves_pinned_companion_documentation_context(self):
        official = (ROOT / ".github/workflows/documentation.yml").read_text(encoding="utf-8")
        workflow = (ROOT / subject.WORKFLOW).read_text(encoding="utf-8")
        admission = workflow.split("\n  admission:\n", 1)[1].split("\n  native-pressure:\n", 1)[0]
        companion = "6a58311982941b75f46e22109a0829e5acb83c7e"
        self.assertIn("ref: " + companion, official)
        self.assertIn("ref: " + companion, admission)
        self.assertIn("working-directory: workspace/source", admission)
        self.assertIn("path: workspace\n", admission)
        self.assertIn("path: workspace/source\n", admission)
        self.assertIn("check_docs.py --json build/wave-fast-lip-preflight/documentation.json", admission)
        self.assertIn("path: workspace/source/build/wave-fast-lip-preflight/", admission)
        self.assertIn(".github/workflows/documentation.yml", subject.BUILD_EXACT)

    def test_windows_source_inventory_keeps_complete_makefile_population(self):
        makefile = (ROOT / "Makefile").read_text(encoding="utf-8")
        sources = re.search(r"(?m)^TEST_SOURCES\s*:?=\s*(.+)$", makefile).group(1).split()
        for path in (".github/workflows/pf-gas-exact-windows-native.yml", "build_windows_msvc.bat"):
            contents = (ROOT / path).read_text(encoding="utf-8")
            command = next(line for line in contents.splitlines()
                           if line.strip().startswith("cl ") and "native\\tests\\test_world.cpp" in line)
            built = [part.replace("\\", "/") for part in command.split()
                     if part.startswith("native\\tests\\")]
            with self.subTest(path=path):
                self.assertEqual(set(built), set(sources))
                self.assertEqual(len(built), len(sources))


if __name__ == "__main__":
    unittest.main()
