#!/usr/bin/env python3
"""Adversarial checks: artifacts must match a separately derived source contract."""
import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import execution_policy
import verify_windows_godot_shards as subject
from test_godot_regression_sharding import art_durability_output

SOURCE = "a" * 40


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def case(name: str, display: bool = False) -> dict:
    return {"name": name, "flags": ["--script", f"res://tests/{name}.gd"],
            "timeout_seconds": execution_policy.watchdog_seconds("ordinary_case_seconds"),
            "estimated_seconds": 5.0, "requires_display": display}


def fixture_contract() -> tuple[dict, bytes]:
    manifest = {"schema_version": 1, "source_commit": "b" * 40,
                "build_commit": "c" * 40, "sha256": "d" * 64, "size": 1234,
                "source_inputs": {"native/src/world.cpp": "e" * 64}}
    raw = (json.dumps(manifest) + "\n").encode()
    expected = {
        "execution_policy": execution_policy.identity(),
        "source_tree": "f" * 40, "all_discovered_case_count": 4,
        "applicable_case_count": 3, "applicable_cases": ["alpha", "beta", "gamma"],
        "out_of_scope_graphical_cases": ["visual_render"],
        "plans": [[case("alpha"), case("gamma")], [case("beta")]],
        "runtime_source_commit": manifest["source_commit"],
        "runtime_build_commit": manifest["build_commit"],
        "runtime_provenance": {"path": "godot/addons/cybersand_native/runtime-provenance.json",
                               "sha256": digest(raw)},
        "native_source_inputs": manifest["source_inputs"],
        "cybersand_runtime": {"path": "native.dll", "sha256": "d" * 64, "size": 1234},
        "rapier_runtime": {"path": "rapier.dll", "sha256": "1" * 64, "size": 2345},
        "godot_version": "4.7.test-fixture", "godot_archive_sha512": "2" * 128,
        "tested_input_paths": ["godot/tests/alpha.gd", "native/src/world.cpp"],
        "tested_input_sha256": {p: ["5" * 64] for p in ("godot/tests/alpha.gd", "native/src/world.cpp")},
    }
    return expected, raw


def make_fixture(root: Path, expected: dict, manifest: bytes) -> None:
    for shard, plan in enumerate(expected["plans"]):
        directory = root / f"shard-{shard}"
        directory.mkdir()
        (directory / "runtime-provenance.json").write_bytes(manifest)
        report = {k: copy.deepcopy(v) for k, v in expected.items()
                  if k not in ("plans", "tested_input_paths", "tested_input_sha256",
                               "godot_archive_sha512", "execution_policy")}
        report.update({
            "source_commit": SOURCE, "run_id": "123", "run_attempt": "1",
            "shard_count": 2, "shard_index": shard, "status": "passed", "completed": True,
            "errors": [], "source_drift": [], "assigned_cases": [c["name"] for c in plan],
            "case_plan": plan, "executed_case_count": len(plan), "results": [], "log_sha256": {},
            "godot_identity": {"version": expected["godot_version"],
                "archive_sha512": expected["godot_archive_sha512"], "archive_size": 3456,
                "console_sha256": "3" * 64, "runtime_sha256": "4" * 64},
            "tested_inputs": {p: "5" * 64 for p in expected["tested_input_paths"]},
        })
        preflight = {"name": "import", "timeout_seconds": execution_policy.watchdog_seconds("godot_import_seconds"),
                     "requires_display": False,
                     "flags": ["--editor", "--quit"]}
        for role, item in [("preflight", preflight), *[("case", c) for c in plan]]:
            source_case = subject.runner.Case(item["name"], tuple(item["flags"]), item["timeout_seconds"], 5, item["requires_display"])
            command = subject.runner.case_command(r"C:\tools\Godot_v4.7-stable_win64_console.exe", source_case, "win32")
            command[command.index("--path") + 1] = r"C:\source\godot"
            name = item["name"]; log = name + ".log"; data = (name + " passed\n").encode()
            (directory / log).write_bytes(data)
            report["results"].append({"role": role, "name": name, "status": "passed",
                "log": log, "log_sha256": digest(data), "returncode": 0, "skip_messages": [],
                "execution_policy": execution_policy.identity(), "natural_completion": True,
                "requires_display": item["requires_display"], "timeout_seconds": item["timeout_seconds"],
                "command": command})
            report["log_sha256"][log] = digest(data)
        (directory / "windows-execution.json").write_text(json.dumps(report), encoding="utf-8")


class WindowsCoverageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.expected, self.manifest = fixture_contract()
        make_fixture(self.root, self.expected, self.manifest)

    def verify(self):
        return subject.verify(self.root, SOURCE, "123", "1", 2, expected=self.expected)

    def test_contradictory_duplicate_exit_and_nonfinite_receipt_are_rejected(self):
        path = self.root / "shard-0/windows-execution.json"
        raw = path.read_text()
        mutations = (raw.replace('"returncode": 0', '"returncode": 19, "returncode": 0', 1),
                     raw[:-1] + ', "untrusted_metric": NaN}',
                     raw[:-1] + ', "untrusted_metric": 1e999}')
        for changed in mutations:
            with self.subTest(receipt=changed[-80:]):
                path.write_text(changed)
                with self.assertRaises(ValueError):
                    self.verify()
        path.write_text(raw)
        self.assertEqual(self.verify()["status"], "passed")

    def run_cli(self):
        output = self.root / "coverage.json"
        with mock.patch.object(subject, "source_contract", return_value=self.expected), \
                mock.patch("sys.stdout", new=io.StringIO()), mock.patch("sys.stderr", new=io.StringIO()):
            result = subject.main(["--root", str(self.root), "--source-sha", SOURCE, "--run-id", "123",
                                   "--attempt", "1", "--shard-count", "2", "--output", str(output)])
        return result, json.loads(output.read_text())

    def test_cli_success_retains_independent_original_coverage(self):
        originals = {str(path): path.read_bytes() for path in self.root.rglob("*") if path.is_file()}
        code, report = self.run_cli()
        self.assertEqual(code, 0)
        self.assertEqual(report["status"], "passed")
        self.assertEqual(report["unique_case_count"], 3)
        self.assertTrue(all(Path(path).read_bytes() == data for path, data in originals.items()))

    def test_cli_false_pass_footer_with_nonzero_exit_keeps_failed_receipt(self):
        self.mutate(0, lambda r: r["results"][1].update(returncode=19))
        code, report = self.run_cli()
        self.assertEqual(code, 1)
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["stage"], "coverage_verification")
        self.assertEqual(report["failure_class"], "coverage_verification_failure")
        self.assertEqual(report["source_sha"], SOURCE)
        self.assertEqual(report["run_id"], "123")
        self.assertEqual(report["attempt"], "1")
        self.assertNotIn("unique_case_count", report)

    def test_cli_missing_candidate_writes_failure_and_interruption_remains_incomplete(self):
        output = self.root / "coverage.json"
        argv = ["--root", str(self.root), "--source-sha", SOURCE, "--run-id", "123", "--attempt", "1",
                "--shard-count", "2", "--output", str(output), "--native-candidate", str(self.root / "absent")]
        with mock.patch.object(subject, "source_contract", side_effect=FileNotFoundError("candidate-provenance.json")), \
                mock.patch("sys.stdout", new=io.StringIO()), mock.patch("sys.stderr", new=io.StringIO()):
            self.assertEqual(subject.main(argv), 1)
        report = json.loads(output.read_text())
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["stage"], "source_admission")
        self.assertEqual(report["failure_class"], "missing_evidence")
        self.assertIn("candidate-provenance.json", report["error"])
        with mock.patch.object(subject, "source_contract", return_value=self.expected), \
                mock.patch.object(subject, "verify", side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt):
                subject.main(argv)
        interrupted = json.loads(output.read_text())
        self.assertEqual(interrupted["status"], "incomplete")
        self.assertEqual(interrupted["stage"], "coverage_verification")
        self.assertNotIn("failure_class", interrupted)

    def failed_custody_cli(self, raw):
        custody = self.root / "custody.json"
        custody.write_bytes(raw)
        output = self.root / "coverage.json"
        with mock.patch.object(subject, "source_contract") as source, \
                mock.patch.object(subject, "verify") as coverage, \
                mock.patch("sys.stdout", new=io.StringIO()), mock.patch("sys.stderr", new=io.StringIO()):
            code = subject.main(["--root", str(self.root), "--source-sha", SOURCE, "--run-id", "123",
                "--attempt", "1", "--shard-count", "2", "--output", str(output),
                "--custody", str(custody), "--execution-plan", str(self.root / "absent-plan.json"),
                "--native-candidate", str(self.root / "absent-native")])
        source.assert_not_called()
        coverage.assert_not_called()
        self.assertEqual(custody.read_bytes(), raw)
        self.assertEqual(code, 1)
        return json.loads(output.read_text())

    @staticmethod
    def failed_custody():
        return {"schema": "godot-artifact-custody-v1", "status": "failed", "source_sha": SOURCE,
                "run_id": "123", "consumer_attempt": "1", "platform": "windows", "shard_count": 2,
                "stage": "artifact_selection", "failure_class": "producer_execution_not_successful",
                "error": "CustodyError: Latest execution not successful: windows regression shard 0"}

    def test_cli_primary_custody_failure_precedes_missing_runtime_and_preserves_original_hash(self):
        failure = self.failed_custody()
        raw = (json.dumps(failure, indent=4) + "\n").encode()
        report = self.failed_custody_cli(raw)
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["stage"], "artifact_selection")
        self.assertEqual(report["failure_class"], "upstream_custody_failure")
        self.assertEqual(report["custody_failure"], {**failure, "receipt_sha256": digest(raw)})
        self.assertNotIn("unique_case_count", report)

    def test_cli_foreign_or_malformed_failure_receipt_is_never_admitted_as_primary_evidence(self):
        mutations = [("source_sha", "b" * 40), ("run_id", "456"), ("consumer_attempt", "2"),
                     ("platform", "linux"), ("shard_count", 3), ("shard_count", 2.0),
                     ("schema", "other"), ("stage", "application_failure"),
                     ("failure_class", 19), ("failure_class", ""), ("error", None), ("error", ""), ("error", "  "),
                     ("status", "incomplete")]
        for field, value in mutations:
            with self.subTest(field=field, value=value):
                failure = self.failed_custody()
                failure[field] = value
                report = self.failed_custody_cli(json.dumps(failure).encode())
                self.assertEqual(report["status"], "failed")
                self.assertEqual(report["stage"], "artifact_selection")
                self.assertEqual(report["failure_class"], "invalid_evidence")
                self.assertNotIn("custody_failure", report)
        raw = json.dumps(self.failed_custody()).encode()
        for broken in (b"{", raw.replace(b'"status": "failed"', b'"status": "resolved", "status": "failed"'),
                       raw[:-1] + b', "metric": NaN}'):
            with self.subTest(raw=broken[-80:]):
                report = self.failed_custody_cli(broken)
                self.assertEqual(report["status"], "failed")
                self.assertNotIn("custody_failure", report)

    def test_failed_custody_requires_valid_request_identity_as_well_as_matching_fields(self):
        path = self.root / "custody.json"
        options = {"platform": "windows", "source": SOURCE, "run_id": "123", "attempt": "1", "shard_count": 2}
        for key, value in (("source", "bad"), ("run_id", "0"), ("attempt", "0"), ("shard_count", 0),
                           ("shard_count", 257), ("shard_count", True), ("platform", "other")):
            with self.subTest(key=key, value=value):
                request = {**options, key: value}
                failure = self.failed_custody()
                failure[{"source": "source_sha", "attempt": "consumer_attempt"}.get(key, key)] = value
                path.write_text(json.dumps(failure))
                with self.assertRaisesRegex(subject.godot_attempt_custody.CustodyError,
                                            "Invalid coverage custody request identity") as raised:
                    subject.godot_attempt_custody.verify_plan(path, self.root / "absent-plan.json", **request)
                self.assertIsNone(raised.exception.custody_failure)

    def test_cli_success_still_requires_plan_source_and_full_coverage_in_order(self):
        calls = []
        original_verify = subject.verify
        def plan(*args, **kwargs):
            calls.append("plan")
            return None
        def source(*args, **kwargs):
            calls.append("source")
            return self.expected
        def coverage(*args, **kwargs):
            calls.append("coverage")
            return original_verify(*args, **kwargs)
        output = self.root / "coverage.json"
        # The plan/source adapters are isolated here; actual coverage still
        # independently checks every fixture command, return code and log hash.
        with mock.patch.object(subject.godot_attempt_custody, "verify_plan", side_effect=plan), \
                mock.patch.object(subject, "source_contract", side_effect=source), \
                mock.patch.object(subject, "verify", side_effect=coverage), \
                mock.patch("sys.stdout", new=io.StringIO()):
            code = subject.main(["--root", str(self.root), "--source-sha", SOURCE, "--run-id", "123",
                "--attempt", "1", "--shard-count", "2", "--output", str(output),
                "--custody", str(self.root / "resolved.json"), "--execution-plan", str(self.root / "plan.json")])
        self.assertEqual(code, 0)
        self.assertEqual(calls, ["plan", "source", "coverage"])
        report = json.loads(output.read_text())
        self.assertEqual(report["status"], "passed")
        self.assertEqual(report["unique_case_count"], 3)
        self.assertEqual(report["raw_logs_verified"], 5)

    def test_selected_mixed_attempt_reports_reject_wrong_attempt_and_source(self):
        receipt = {"shards": {}}
        for index in range(2):
            attempt = "1" if index == 0 else "2"
            name = f"windows-godot-headless-{index}-123-{attempt}"
            original = self.root / f"shard-{index}"
            original.rename(self.root / name)
            path = self.root / name / "windows-execution.json"
            value = json.loads(path.read_text())
            value["run_attempt"] = attempt
            path.write_text(json.dumps(value))
            receipt["shards"][str(index)] = {"name": name, "producer_attempt": attempt}
        def verify():
            return subject.verify(self.root, SOURCE, "123", "2", 2, expected=self.expected, custody=receipt)
        self.assertEqual(verify()["unique_case_count"], 3)
        path = self.root / "windows-godot-headless-0-123-1" / "windows-execution.json"
        value = json.loads(path.read_text())
        value["run_attempt"] = "2"
        path.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "wrong run/attempt"):
            verify()
        value.update(run_attempt="1", source_commit="b" * 40)
        path.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "wrong source"):
            verify()

    def mutate(self, shard, change):
        path = self.root / f"shard-{shard}" / "windows-execution.json"
        data = json.loads(path.read_text(encoding="utf-8")); change(data)
        path.write_text(json.dumps(data), encoding="utf-8")

    def test_art_negative_diagnostics_are_rechecked_from_original_logs(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            expected, manifest = fixture_contract()
            name = "test_art_history_durability"
            expected["applicable_cases"][0] = name
            expected["plans"][0][0] = case(name)
            make_fixture(root, expected, manifest)
            path = root / "shard-0/windows-execution.json"
            report = json.loads(path.read_text())
            row = next(row for row in report["results"] if row["name"] == name)
            log = path.parent / row["log"]
            original = art_durability_output()
            def replace_log(text):
                log.write_text(text)
                value = digest(log.read_bytes())
                row.update(log_sha256=value, diagnostic_error=False)
                report["log_sha256"][row["log"]] = value
                path.write_text(json.dumps(report))
            replace_log(original)
            self.assertEqual(subject.verify(root, SOURCE, "123", "1", 2, expected=expected)["unique_case_count"], 3)
            for data in ("ERROR: unexpected native failure\n" + original,
                         "SCRIPT ERROR: failure\n" + original,
                         original.replace("controlled assertion 1 true", "controlled assertion 1 false"),
                         original.replace("ERROR: ConfigFile parse error", "ConfigFile parse error"),
                         original.replace('"checks": 345', '"checks": 344')):
                with self.subTest(data=data[:60]):
                    replace_log(data)
                    with self.assertRaisesRegex(ValueError, "error or skipped"):
                        subject.verify(root, SOURCE, "123", "1", 2, expected=expected)

    def test_complete_source_matched_shards(self):
        result = self.verify()
        self.assertEqual(result["status"], "passed")
        self.assertEqual(result["unique_case_count"], 3)
        self.assertEqual(result["raw_logs_verified"], 5)
        self.assertEqual(result["source_tree"], self.expected["source_tree"])
        self.assertEqual(result["execution_policy"], execution_policy.identity())
        self.assertEqual(result["source_inputs_verified"], 2)

    def test_registered_graphics_require_original_angle_command_and_display_bit(self):
        expected, manifest = fixture_contract()
        expected["plans"][0][0] = case("test_architecture_gameplay", display=True)
        expected["applicable_cases"][0] = "test_architecture_gameplay"
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            make_fixture(root, expected, manifest)
            report_path = root / "shard-0/windows-execution.json"
            original = report_path.read_text()
            self.assertEqual(subject.verify(root, SOURCE, "123", "1", 2, expected=expected)["status"], "passed")
            def missing_angle(row):
                offset = row["command"].index("--rendering-driver")
                del row["command"][offset:offset + 2]
            def missing_path(row):
                row["command"][row["command"].index("--path")] = "--wrong-path"
            def duplicate_path(row):
                row["command"] += ["--path", r"C:\source\godot"]
            for mutation in (lambda row: row.update(requires_display=False), missing_angle, missing_path, duplicate_path,
                             lambda row: row["command"].append("--headless"),
                             lambda row: row["command"].__setitem__(-1, "res://tests/other.gd")):
                report = json.loads(original)
                mutation(report["results"][1])
                report_path.write_text(json.dumps(report))
                with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "command or watchdog"):
                    subject.verify(root, SOURCE, "123", "1", 2, expected=expected)

    def test_stock_submission_requires_exact_source_shard_receipt_command(self):
        expected, manifest = fixture_contract()
        name = "test_workbench_presentation_submission"
        expected["plans"][0][0] = case(name, display=True)
        expected["applicable_cases"][0] = name
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            make_fixture(root, expected, manifest)
            path = root / "shard-0/windows-execution.json"
            report = json.loads(path.read_text())
            row = report["results"][1]
            row["command"].extend(["--", "--stock-held-limb-placement",
                "--submission-evidence=C:\\source\\build\\godot-regressions\\windows-0\\" + name + "-artifacts\\receipt.json"])
            path.write_text(json.dumps(report))
            self.assertEqual(subject.verify(root, SOURCE, "123", "1", 2, expected=expected)["status"], "passed")
            original = copy.deepcopy(report)
            for mutation in ("missing", "mode", "foreign_root", "shard", "filename", "extra", "timeout"):
                report = copy.deepcopy(original); row = report["results"][1]
                if mutation == "missing": del row["command"][-3:]
                if mutation == "mode": row["command"][-2] = "--atomic-held-limb-placement"
                if mutation == "foreign_root": row["command"][-1] = row["command"][-1].replace("C:\\source", "C:\\foreign")
                if mutation == "shard": row["command"][-1] = row["command"][-1].replace("windows-0", "windows-1")
                if mutation == "filename": row["command"][-1] = row["command"][-1].replace("receipt.json", "other.json")
                if mutation == "extra": row["command"].append("--headless")
                if mutation == "timeout": row["timeout_seconds"] += 1
                path.write_text(json.dumps(report))
                with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "command or watchdog"):
                    subject.verify(root, SOURCE, "123", "1", 2, expected=expected)

    def test_coordinated_omission_cannot_redefine_source_inventory(self):
        def omit(report):
            report["applicable_cases"].remove("gamma")
            report["applicable_case_count"] -= 1
            report["all_discovered_case_count"] -= 1
            if "gamma" in report["assigned_cases"]:
                report["assigned_cases"].remove("gamma")
                report["case_plan"] = [r for r in report["case_plan"] if r["name"] != "gamma"]
                report["results"] = [r for r in report["results"] if r["name"] != "gamma"]
                report["log_sha256"].pop("gamma.log"); report["executed_case_count"] -= 1
        self.mutate(0, omit); self.mutate(1, omit)
        with self.assertRaisesRegex(ValueError, "source-derived"):
            self.verify()

    def test_both_empty_runtime_identities_are_not_authority(self):
        for index in (0, 1):
            self.mutate(index, lambda r: r.update(runtime_provenance=None, native_source_inputs=None,
                                                 cybersand_runtime=None, rapier_runtime=None))
        with self.assertRaisesRegex(ValueError, "source-derived"):
            self.verify()

    def test_missing_runtime_manifest(self):
        (self.root / "shard-0/runtime-provenance.json").unlink()
        with self.assertRaisesRegex(ValueError, "original runtime manifest"):
            self.verify()

    def test_tampered_manifest_with_unchanged_report(self):
        (self.root / "shard-0/runtime-provenance.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "original runtime manifest"):
            self.verify()

    def test_two_consistently_resealed_manifest_edits_are_refused(self):
        for index in (0, 1):
            (self.root / f"shard-{index}/runtime-provenance.json").write_text("{}")
            self.mutate(index, lambda r: r["runtime_provenance"].update(sha256=digest(b"{}")))
        with self.assertRaisesRegex(ValueError, "source-derived runtime_provenance"):
            self.verify()

    def test_shared_false_source_tree(self):
        for index in (0, 1): self.mutate(index, lambda r: r.update(source_tree="9" * 40))
        with self.assertRaisesRegex(ValueError, "source-derived source_tree"):
            self.verify()

    def test_missing_shard(self):
        (self.root / "shard-1/windows-execution.json").unlink()
        with self.assertRaisesRegex(ValueError, "expected 2"):
            self.verify()

    def test_duplicate_shard_index(self):
        self.mutate(1, lambda r: r.update(shard_index=0))
        with self.assertRaisesRegex(ValueError, "invalid shard"):
            self.verify()

    def test_wrong_source(self):
        self.mutate(1, lambda r: r.update(source_commit="8" * 40))
        with self.assertRaisesRegex(ValueError, "wrong source"):
            self.verify()

    def test_changed_native_runtime(self):
        self.mutate(1, lambda r: r["cybersand_runtime"].update(sha256="8" * 64))
        with self.assertRaisesRegex(ValueError, "source-derived cybersand_runtime"):
            self.verify()

    def test_duplicate_case_with_correct_log_seal(self):
        # Re-seal the new log correctly: refusal must be the source plan check,
        # not accidentally the byte-hash check as in the former negative test.
        (self.root / "shard-1/alpha.log").write_bytes(b"alpha passed\n")
        def duplicate(r):
            r["assigned_cases"] = ["alpha"]; r["case_plan"] = [case("alpha")]
            row = r["results"][1]; row.update(name="alpha", log="alpha.log")
            row["command"][-1] = "res://tests/alpha.gd"
            r["log_sha256"].pop("beta.log"); r["log_sha256"]["alpha.log"] = digest(b"alpha passed\n")
        self.mutate(1, duplicate)
        with self.assertRaisesRegex(ValueError, "source-derived shard plan"):
            self.verify()

    def test_corrupted_log(self):
        (self.root / "shard-0/alpha.log").write_bytes(b"tampered")
        with self.assertRaisesRegex(ValueError, "modified or missing original raw log"):
            self.verify()

    def test_case_watchdog_change(self):
        self.mutate(0, lambda r: r["results"][1].update(timeout_seconds=99999))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_import_deadline_is_source_derived(self):
        self.mutate(0, lambda r: r["results"][0].update(timeout_seconds=1))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_import_must_execute_import(self):
        self.mutate(0, lambda r: r["results"][0].update(command=["Godot_console.exe", "--version"]))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_extra_command_flag_is_not_source_equivalent(self):
        self.mutate(0, lambda r: r["results"][1]["command"].insert(4, "--quit"))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_case_cannot_execute_another_host_project(self):
        self.mutate(0, lambda r: r["results"][1]["command"].__setitem__(3, r"C:\foreign\godot"))
        with self.assertRaisesRegex(ValueError, "command roots"):
            self.verify()

    def test_unknown_executable_is_not_the_pinned_console_wrapper(self):
        self.mutate(0, lambda r: r["results"][1]["command"].__setitem__(0, r"C:\tools\python.exe"))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_each_import_and_case_requires_natural_completion(self):
        for offset in (0, 1):
            for value in (False, None, 1):
                with self.subTest(offset=offset, value=value):
                    self.mutate(0, lambda r: r["results"][offset].update(natural_completion=value))
                    with self.assertRaisesRegex(ValueError, "nonpassing execution detail"):
                        self.verify()
                    self.mutate(0, lambda r: r["results"][offset].update(natural_completion=True))

    def test_each_import_and_case_requires_exact_policy(self):
        for offset in (0, 1):
            for value in (None, {"schema_version": 1, "scale": 0.1}):
                with self.subTest(offset=offset, value=value):
                    self.mutate(0, lambda r: r["results"][offset].update(execution_policy=value))
                    with self.assertRaisesRegex(ValueError, "execution policy"):
                        self.verify()
                    self.mutate(0, lambda r: r["results"][offset].update(execution_policy=execution_policy.identity()))

    def test_boolean_policy_scale_is_not_numeric_one(self):
        self.mutate(0, lambda r: r["results"][1]["execution_policy"].update(scale=True))
        with self.assertRaisesRegex(ValueError, "execution policy"):
            self.verify()

    def test_source_contract_cannot_supply_another_policy(self):
        self.expected["execution_policy"]["watchdogs"]["operation_seconds"] = 1
        with self.assertRaisesRegex(ValueError, "coverage source execution policy"):
            self.verify()

    def test_source_hash_value_must_match_commit_not_just_syntax(self):
        for index in (0, 1):
            self.mutate(index, lambda r: r["tested_inputs"].update({"native/src/world.cpp": "9" * 64}))
        with self.assertRaisesRegex(ValueError, "source input inventory"):
            self.verify()

    def test_row_log_hash_must_match_original_inventory(self):
        self.mutate(0, lambda r: r["results"][1].update(log_sha256="9" * 64))
        with self.assertRaisesRegex(ValueError, "row log seal"):
            self.verify()

    def test_resealed_error_or_skipped_raw_log_is_not_success(self):
        for data in (b"ERROR: actual failure\n", b"SKIP missing runtime\n"):
            with self.subTest(data=data):
                (self.root / "shard-0/alpha.log").write_bytes(data)
                def reseal(report):
                    report["log_sha256"]["alpha.log"] = digest(data)
                    report["results"][1]["log_sha256"] = digest(data)
                self.mutate(0, reseal)
                with self.assertRaisesRegex(ValueError, "error or skipped check"):
                    self.verify()

    def test_counted_skipped_cells_are_a_result(self):
        data = b'TILE { "written": 8180, "skipped": 12 }\n'
        (self.root / "shard-0/alpha.log").write_bytes(data)
        def reseal(report):
            report["log_sha256"]["alpha.log"] = digest(data)
            report["results"][1]["log_sha256"] = digest(data)
        self.mutate(0, reseal)
        self.verify()

    def test_wrong_command(self):
        self.mutate(0, lambda r: r["results"][1]["command"].__setitem__(-1, "res://other.gd"))
        with self.assertRaisesRegex(ValueError, "command or watchdog"):
            self.verify()

    def test_skipped_case(self):
        self.mutate(0, lambda r: r["results"][1].update(status="skipped"))
        with self.assertRaisesRegex(ValueError, "missing, duplicated, unexecuted or failed"):
            self.verify()

    def test_forged_pass_with_nonzero_exit(self):
        self.mutate(0, lambda r: r["results"][1].update(returncode=1))
        with self.assertRaisesRegex(ValueError, "nonpassing execution detail"):
            self.verify()

    def test_wrong_attempt(self):
        self.mutate(0, lambda r: r.update(run_attempt="2"))
        with self.assertRaisesRegex(ValueError, "wrong run/attempt"):
            self.verify()

    def test_godot_pin_change(self):
        for index in (0, 1):
            self.mutate(index, lambda r: r["godot_identity"].update(archive_sha512="0" * 128))
        with self.assertRaisesRegex(ValueError, "pinned Godot"):
            self.verify()

    def test_removed_source_input(self):
        for index in (0, 1):
            self.mutate(index, lambda r: r["tested_inputs"].pop("native/src/world.cpp"))
        with self.assertRaisesRegex(ValueError, "source input inventory"):
            self.verify()

    def test_symlinked_log_is_refused(self):
        path = self.root / "shard-0/alpha.log"; data = path.read_bytes(); path.unlink()
        outside = self.root / "outside.log"; outside.write_bytes(data)
        try:
            path.symlink_to(outside)
        except OSError:
            # Windows hosts without symlink rights still check path traversal.
            self.mutate(0, lambda r: r["log_sha256"].update({"../outside.log": digest(data)}))
        with self.assertRaises(ValueError):
            self.verify()

    def test_profile_timeout_is_not_misclassified_as_default_budget(self):
        # Preserve the source planner's profile-specific deadline, not a
        # blanket ordinary-case assertion that would silently shorten scope.
        timeout = execution_policy.complex_process_seconds()
        self.expected["plans"][0][0]["timeout_seconds"] = timeout
        self.mutate(0, lambda r: (r["case_plan"][0].update(timeout_seconds=timeout),
                                 r["results"][1].update(timeout_seconds=timeout)))
        self.assertEqual(self.verify()["status"], "passed")


class SourceContractTests(unittest.TestCase):
    """Real temporary Git checkout; discovery/runtime providers are explicit fixtures."""
    def setUp(self):
        import subprocess
        import types
        from unittest import mock
        import run_windows_godot_regressions as actual_windows
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        def git(root, *args):
            return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.PIPE)
        self.git = git
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)
        git(self.root, "config", "user.name", "fixture"); git(self.root, "config", "user.email", "fixture@example.invalid")
        native = "godot/addons/cybersand_native/bin/native.dll"
        rapier = "godot/addons/godot-rapier2d/bin/rapier.dll"
        provenance = "godot/addons/cybersand_native/runtime-provenance.json"
        self.native = native; self.provenance = provenance
        files = {"native/src/world.cpp": b"frozen\n", "godot/tests/test_one.gd": b"extends Node\n",
                 "godot/tests/test_two.gd": b"extends Node\n",
                 "tools/material_catalogue/lab.py": b"candidate_compiler = 1\n",
                 "materials/catalogue/catalogue.json": b'{"registry_size": 132}\n',
                 ".gitattributes": b"* text=auto\n*.gd text eol=lf\n*.py text eol=lf\n*.json text eol=lf\n*.ps1 text eol=crlf\n*.dll filter=lfs -text\n",
                 "godot/notes.txt": b"first\nsecond\n", "godot/control.ps1": b"Write-Output 1\n",
                 "godot/raw.bin": b"\0first\nsecond\n"}
        for path, hashchar, size in ((native, "d", 1234), (rapier, "1", 2345)):
            files[path] = (f"version https://git-lfs.github.com/spec/v1\noid sha256:{hashchar * 64}\nsize {size}\n").encode()
        manifest = {"schema_version": 1, "artifact": native, "source_commit": "b" * 40,
                    "build_commit": "c" * 40, "sha256": "d" * 64, "size": 1234,
                    "source_inputs": {"native/src/world.cpp": digest(files["native/src/world.cpp"])}}
        files[provenance] = json.dumps(manifest).encode()
        for relative, content in files.items():
            path = self.root / relative; path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(content)
        git(self.root, "add", "."); git(self.root, "commit", "-qm", "fixture source")
        self.sha = git(self.root, "rev-parse", "HEAD").decode().strip()
        records = [types.SimpleNamespace(**{**case(name),
                    "timeout": execution_policy.watchdog_seconds("ordinary_case_seconds"), "weight": 5.0})
                   for name in ("test_one", "test_two")]
        self.runner = types.SimpleNamespace(
            discover_cases=mock.Mock(return_value=records),
            build_shard_plan=mock.Mock(return_value=([[records[0]], [records[1]]], [5.0, 5.0])),
            case_dict=lambda c: case(c.name))
        self.windows = types.SimpleNamespace(
            git=git, INPUT_SCOPES=actual_windows.INPUT_SCOPES, PROVENANCE=provenance,
            NATIVE=native, RAPIER=rapier, RAPIER_SHA256="1" * 64,
            GODOT_VERSION="4.7.fixture", GODOT_SHA512="2" * 128,
            RAPIER_IMPORT_DESCRIPTORS=actual_windows.RAPIER_IMPORT_DESCRIPTORS,
            metadata_budget=actual_windows.metadata_budget, metadata_remaining=actual_windows.metadata_remaining,
            native_input_paths=lambda root: {"native/src/world.cpp"})
        patch = mock.patch.dict("sys.modules", {"run_godot_regressions": self.runner,
                    "run_windows_godot_regressions": self.windows})
        patch.start(); self.addCleanup(patch.stop)

    def contract(self):
        return subject.source_contract(self.root, self.sha, 2)

    def test_exact_checkout_derives_inventory_and_lfs_without_binary(self):
        expected = self.contract()
        self.assertEqual(expected["applicable_cases"], ["test_one", "test_two"])
        self.assertEqual(expected["source_tree"], self.git(self.root, "rev-parse", "HEAD^{tree}").decode().strip())
        self.assertEqual(expected["cybersand_runtime"]["sha256"], "d" * 64)
        self.assertIn("native/src/world.cpp", expected["tested_input_paths"])
        self.assertEqual(expected["tested_input_sha256"][self.native], ["d" * 64])
        self.assertEqual(expected["execution_policy"], execution_policy.identity())
        self.runner.discover_cases.assert_called_once_with(self.root, platform="windows")

    def test_authoring_inputs_derive_from_exact_source_and_dirty_edits_fail(self):
        import subprocess
        expected = self.contract()
        for relative in ("tools/material_catalogue/lab.py", "materials/catalogue/catalogue.json"):
            with self.subTest(path=relative):
                path = self.root / relative
                original = path.read_bytes()
                self.assertIn(relative, expected["tested_input_paths"])
                self.assertEqual(expected["tested_input_sha256"][relative], [digest(original)])
                path.write_bytes(original + b"changed\n")
                with self.assertRaises(subprocess.CalledProcessError):
                    self.contract()
                path.write_bytes(original)

    def test_source_built_candidate_has_independent_runtime_identity(self):
        from unittest import mock
        import native_candidate_identity as identity
        directory = self.root / "candidate"
        directory.mkdir()
        binary = directory / Path(self.native).name
        binary.write_bytes(b"MZsource-built-fixture")
        with mock.patch.object(identity, "NATIVE", self.native):
            candidate = identity.create(self.root, directory)
            expected = subject.source_contract(self.root, self.sha, 2, directory)
            self.assertEqual(expected["cybersand_runtime"]["sha256"], digest(binary.read_bytes()))
            self.assertEqual(expected["runtime_source_commit"], self.sha)
            self.assertEqual(expected["tested_input_sha256"][self.native], [candidate["sha256"]])
            binary.write_bytes(b"MZdifferent")
            with self.assertRaises(ValueError): subject.source_contract(self.root, self.sha, 2, directory)

    def test_source_hashes_respect_declared_checkout_bytes(self):
        hashes = self.contract()["tested_input_sha256"]
        self.assertEqual(hashes["godot/tests/test_one.gd"], [digest(b"extends Node\n")])
        self.assertEqual(set(hashes["godot/notes.txt"]), {digest(b"first\nsecond\n"), digest(b"first\r\nsecond\r\n")})
        self.assertEqual(hashes["godot/control.ps1"], [digest(b"Write-Output 1\r\n")])
        self.assertEqual(hashes["godot/raw.bin"], [digest(b"\0first\nsecond\n")])

    def test_lfs_metadata_cannot_claim_pointer_as_executed_runtime(self):
        hashes = self.contract()["tested_input_sha256"]
        self.assertNotIn(digest((self.root / self.native).read_bytes()), hashes[self.native])

    def test_unrelated_lfs_inputs_may_remain_unmaterialized(self):
        path = self.root / "godot/retained-other.dll"
        pointer = b"version https://git-lfs.github.com/spec/v1\noid sha256:" + b"6" * 64 + b"\nsize 789\n"
        path.write_bytes(pointer)
        self.git(self.root, "add", "."); self.git(self.root, "commit", "-qm", "other platform runtime")
        self.sha = self.git(self.root, "rev-parse", "HEAD").decode().strip()
        self.assertEqual(set(self.contract()["tested_input_sha256"]["godot/retained-other.dll"]),
                         {digest(pointer), "6" * 64})

    def test_attributes_come_from_commit_not_changed_worktree(self):
        (self.root / ".gitattributes").write_bytes(b"* -text\n*.dll filter=lfs -text\n")
        hashes = self.contract()["tested_input_sha256"]
        self.assertEqual(hashes["godot/control.ps1"], [digest(b"Write-Output 1\r\n")])

    def test_wrong_checkout_sha(self):
        with self.assertRaisesRegex(ValueError, "coverage checkout"):
            subject.source_contract(self.root, "0" * 40, 2)

    def test_dirty_source_is_rejected(self):
        import subprocess
        (self.root / "native/src/world.cpp").write_text("changed\n")
        with self.assertRaises(subprocess.CalledProcessError):
            self.contract()

    def test_committed_stale_manifest_is_rejected(self):
        (self.root / "native/src/world.cpp").write_text("changed\n")
        self.git(self.root, "add", "."); self.git(self.root, "commit", "-qm", "stale source")
        self.sha = self.git(self.root, "rev-parse", "HEAD").decode().strip()
        with self.assertRaisesRegex(ValueError, "manifest is stale"):
            self.contract()

    def test_mismatched_committed_lfs_pointer_is_rejected(self):
        path = self.root / self.native
        # LFS pointers are binary-attributed LF bytes even on Windows. Alter only
        # the intended digest so this exercises identity, not newline rejection.
        path.write_bytes(path.read_bytes().replace(b"d" * 64, b"9" * 64))
        self.git(self.root, "add", "."); self.git(self.root, "commit", "-qm", "mismatched pointer")
        self.sha = self.git(self.root, "rev-parse", "HEAD").decode().strip()
        with self.assertRaisesRegex(ValueError, "pointer differs"):
            self.contract()

    def test_empty_source_discovery_is_not_passed(self):
        self.runner.discover_cases.return_value = []
        with self.assertRaisesRegex(ValueError, "no applicable"):
            self.contract()


if __name__ == "__main__":
    unittest.main()
