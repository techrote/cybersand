#!/usr/bin/env python3
"""Synthetic reader controls; these fixtures are not application qualification."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import compare_godot_schedule_probe as comparison
import test_godot_schedule_probe as fixture

SOURCE = comparison.probe.REFERENCE
RUN_ID = "49000000000"


class ComparisonTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        fixture.ProbeTests.setUpClass()
        cls.fixture = fixture.ProbeTests()
        cls.lock = comparison.probe.strict_json(subprocess.check_output(
            ["git", "show", SOURCE + ":third_party/godot-runtime.lock.json"], cwd=comparison.probe.ROOT))

    def make_receipt(self, directory, capacity, platform="linux"):
        root = directory / str(capacity)
        root.mkdir()
        report = self.fixture.report(root, capacity)
        report.update(status="passed", errors=[], source_drift=[], platform=platform,
            project_path=r"D:\a\cybersand\cybersand\godot" if platform == "windows" else "/home/runner/work/cybersand/cybersand/godot",
            engine_path=r"D:\a\_temp\godot-windows\Godot_v4.7-stable_win64_console.exe" if platform == "windows"
                        else "/home/runner/work/_temp/probe-godot/Godot_v4.7-stable_linux.x86_64",
            source={"commit": SOURCE, "tree": comparison.source_tree(SOURCE), "tracked_delta_sha256": None,
                    "run_id": RUN_ID, "run_attempt": "1", "job": platform + "-probe", "runner_name_sha256": str(capacity)[0] * 64},
            host={"platform": "Windows" if platform == "windows" else "Linux", "os": platform + " test-fixture", "architecture": "x86_64", "cpu_model": "fixture CPU",
                  "logical_cpu_count": 4, "runner_class": "github-hosted", "runner_environment": "github-hosted",
                  "runner_image": "ubuntu24", "runner_image_version": "fixture-version", "hardware_cohort": "github-hosted"},
            execution_policy={"schema": "fixture-policy"}, production_scheduling={"schema": "fixture-profile"},
            engine={"version": self.lock["godot_version"], "runtime_sha256": "e" * 64,
                    "archive_size": self.lock["editor"]["size"], "archive_sha256": self.lock["editor"]["sha256"]},
            native_reuse={"reference_source": SOURCE, "runtime_rebuilt": False,
                "historical_application_results_are_current_qualification": False,
                "compiled_build_input_count": 299, "definition_input_count": 52,
                "compiled_build_inputs_sha256": "a" * 64, "definition_inputs_sha256": "b" * 64,
                "definition_sha256": "c" * 64, "runtime_reuse": copy.deepcopy(comparison.reference_runtimes(platform))},
            case_count=32, case_and_import_launches=32 + 32 // capacity,
            engine_version_launches=1, engine_launches=33 + 32 // capacity,
            elapsed_seconds=32 + 10 * (32 // capacity) + 3)
        if platform == "windows":
            report["engine"] = {"version": comparison.probe.windows.GODOT_VERSION, "runtime_sha256": "e" * 64,
                                "console_sha256": "f" * 64, "archive_size": 1,
                                "archive_sha512": comparison.probe.windows.GODOT_SHA512}
        cases_by_name = {case.name: case for case in self.fixture.cases}
        cases_by_name["import"] = comparison.probe.runner.Case("import", ("--editor", "--quit"), 1200, 3)
        for group in report["groups"]:
            group["identity"] = copy.deepcopy(report["source"])
            for row in group["results"]:
                row["seconds"] = 10 if row["role"] == "preflight" else 1
                row["command"] = comparison.probe.execution_command(report, cases_by_name[row["name"]])
        path = root / "probe.json"
        self.write(path, report)
        return path, report

    def write(self, path, report):
        path.write_text(json.dumps(report), encoding="utf-8")

    def pair(self, root, platform="linux"):
        before, left = self.make_receipt(root, 16, platform)
        after, right = self.make_receipt(root, 32, platform)
        return before, left, after, right

    def compare(self, before, after, **kwargs):
        return comparison.compare(before, after, kwargs.get("source", SOURCE), kwargs.get("run_id", RUN_ID),
                                  kwargs.get("attempt", 1), kwargs.get("platform", "linux"))

    def test_exact_matched_population_reports_import_and_case_time_separately(self):
        with tempfile.TemporaryDirectory() as directory:
            before, _, after, _ = self.pair(Path(directory))
            report = self.compare(before, after)
            self.assertEqual(report["status"], "comparable")
            self.assertFalse(report["full_regression_qualification"])
            self.assertEqual(report["qualification_status"], "not_evaluated")
            self.assertEqual(report["before"]["metrics"]["engine_launches"], 35)
            self.assertEqual(report["after"]["metrics"]["engine_launches"], 34)
            self.assertEqual(report["observed_change"]["import_process_seconds"]["after_minus_before"], -10)
            self.assertEqual(report["observed_change"]["case_process_seconds"]["after_minus_before"], 0)
            self.assertEqual(report["after"]["metrics"]["other_seconds"], 3)
            self.assertEqual(len(report["per_case_observed_change"]), 32)

    def test_source_run_attempt_platform_and_source_tree_substitutions_rejected(self):
        for field in ("commit", "tree", "tracked_delta_sha256", "run_id", "run_attempt", "job", "runner_name_sha256", "platform", "group"):
            with self.subTest(field=field), tempfile.TemporaryDirectory() as directory:
                before, _, after, right = self.pair(Path(directory))
                if field == "platform": right["platform"] = "windows"
                elif field == "group": right["groups"][0]["identity"]["commit"] = "f" * 40
                else: right["source"][field] = "f" * 40
                self.write(after, right)
                with self.assertRaises(ValueError): self.compare(before, after)

    def test_windows_producer_paths_can_be_validated_on_a_different_host(self):
        with tempfile.TemporaryDirectory() as directory:
            before, _, after, _ = self.pair(Path(directory), "windows")
            report = self.compare(before, after, platform="windows")
            self.assertEqual(report["status"], "comparable")
            self.assertEqual(report["platform"], "windows")

    def test_incompatible_engine_native_cache_or_input_proof_rejected(self):
        for field in ("runtime", "archive", "native", "native_both", "producer", "inputs", "definitions", "policy", "cases", "source_inputs"):
            with self.subTest(field=field), tempfile.TemporaryDirectory() as directory:
                before, left, after, right = self.pair(Path(directory))
                if field == "runtime": right["engine"]["runtime_sha256"] = "f" * 64
                elif field == "archive": right["engine"]["archive_sha256"] = "f" * 64
                elif field in ("native", "native_both"):
                    right["native_reuse"]["runtime_reuse"]["native"]["sha256"] = "f" * 64
                    if field == "native_both":
                        left["native_reuse"] = copy.deepcopy(right["native_reuse"]); self.write(before, left)
                elif field == "producer": right["native_reuse"]["runtime_reuse"]["native"]["producer_source"] = SOURCE
                elif field == "inputs": right["native_reuse"]["compiled_build_inputs_sha256"] = "f" * 64
                elif field == "definitions": right["native_reuse"]["definition_input_count"] = True
                elif field == "policy": right["execution_policy"]["schema"] = "another-policy"
                elif field == "cases": right["case_contracts"].pop()
                else: right["source_inputs_before_sha256"] = right["source_inputs_after_sha256"] = "f" * 64
                self.write(after, right)
                with self.assertRaises(ValueError): self.compare(before, after)

    def test_wrong_hardware_cohort_preserves_measurements_without_performance_claim(self):
        with tempfile.TemporaryDirectory() as directory:
            before, _, after, right = self.pair(Path(directory))
            right["host"]["cpu_model"] = "different CPU"
            self.write(after, right)
            report = self.compare(before, after)
            self.assertEqual(report["status"], "blocked")
            self.assertEqual(report["host_mismatch_fields"], ["cpu_model"])
            self.assertIn("metrics", report["before"])
            self.assertNotIn("observed_change", report)

    def test_failed_receipts_missing_artifacts_and_false_counts_rejected(self):
        for field in ("status", "errors", "drift", "case_count", "engine_count", "engine_version_count", "group_count", "log", "receipt"):
            with self.subTest(field=field), tempfile.TemporaryDirectory() as directory:
                before, _, after, right = self.pair(Path(directory))
                if field == "status": right["status"] = "failed"
                elif field == "errors": right["errors"] = ["an original failure"]
                elif field == "drift": right["source_drift"] = ["original-input.gd"]
                elif field == "case_count": right["case_count"] = True
                elif field == "engine_count": right["engine_launches"] -= 1
                elif field == "engine_version_count": right["engine_version_launches"] = True
                elif field == "group_count": right["groups"].pop()
                elif field == "log": (after.parent / "group-0" / right["groups"][0]["results"][1]["log"]).unlink()
                self.write(after, right)
                if field == "receipt": after.unlink()
                with self.assertRaises((ValueError, OSError)): self.compare(before, after)

    def test_boolean_nonfinite_negative_or_impossible_timing_rejected(self):
        for value in (True, -1, float("nan"), float("inf"), 10**200):
            with self.subTest(value=value), tempfile.TemporaryDirectory() as directory:
                before, _, after, right = self.pair(Path(directory))
                right["groups"][0]["results"][1]["seconds"] = value
                self.write(after, right)
                with self.assertRaises(ValueError): self.compare(before, after)

    def test_expected_identity_is_type_strict(self):
        for arguments in ({"attempt": True}, {"source": "bad"}, {"run_id": 123}, {"platform": "macos"}):
            with self.subTest(arguments=arguments):
                with self.assertRaises(ValueError): self.compare(Path("absent"), Path("absent"), **arguments)

    def test_cli_preserves_blocked_output_and_never_overwrites_prior_evidence(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); output = root / "comparison.json"
            args = ["--before", str(root / "missing-before"), "--after", str(root / "missing-after"),
                    "--source", SOURCE, "--run-id", RUN_ID, "--attempt", "1", "--platform", "linux", "--output", str(output)]
            self.assertEqual(comparison.main(args), 1)
            self.assertEqual(json.loads(output.read_text())["status"], "blocked")
            original = output.read_bytes()
            with self.assertRaises(FileExistsError): comparison.main(args)
            self.assertEqual(output.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
