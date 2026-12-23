"""Adverse controls for mandatory Linux source and original-artifact coverage."""

import json
from pathlib import Path, PurePosixPath
import tempfile
import unittest
from unittest.mock import patch
import copy

import execution_policy
import run_godot_regressions as runner
import verify_linux_godot_shards as subject
import verify_godot_shard_command as command_proof
from test_godot_regression_sharding import art_durability_output


class PersistentCommandTests(unittest.TestCase):
    def test_shard_reconstructs_registered_launcher_and_private_profile(self):
        with tempfile.TemporaryDirectory() as temporary:
            original = Path(temporary)
            name = "test_persistent_area_ramcache"
            profile = "profile-dvcjse8f"
            (original / (name + "-artifacts") / profile).mkdir(parents=True)
            case = runner.Case(name, ("--script", "res://test.gd"), 120, 1)
            for platform, project, shard in (
                    ("linux", "/source/godot", "/source/build/godot-regressions/shard-10/"),
                    ("win32", r"D:\a\source\godot", "D:\\a\\source\\build\\godot-regressions\\windows-10\\")):
                with self.subTest(platform=platform):
                    sep = "/" if platform == "linux" else "\\"
                    artifacts = shard + name + "-artifacts"
                    profile_path = artifacts + sep + profile
                    flags = ["--", "--persistent-start-paused", "--persistent-test-mode=write",
                             "--persistent-test-workers=1", "--persistent-profile=" + profile_path,
                             "--persistent-evidence=" + artifacts,
                             "--ramcache-hot-samples=2", "--ramcache-warm-samples=2"]
                    expected = command_proof.shard_case_command("godot", case, platform, project, 10, original)
                    self.assertEqual(expected[-len(flags):], flags)
                    self.assertEqual(expected[expected.index("--path") + 1], project)
                    for bad in [profile_path.replace(profile, "profile-deadbeef"),
                                profile_path.replace("10", "11"), artifacts + sep + ".." + sep + profile]:
                        self.assertNotIn("--persistent-profile=" + bad, expected)
                    reflow_name = "test_workbench_persistent_reflow"
                    reflow_artifacts = shard + reflow_name + "-artifacts"
                    (original / (reflow_name + "-artifacts") / profile).mkdir(parents=True, exist_ok=True)
                    reflow = runner.Case(reflow_name, ("--script", "res://reflow.gd"), 120, 1, True)
                    self.assertEqual(command_proof.shard_case_command("godot", reflow, platform,
                        project, 10, original)[-4:], ["--", "--persistent-start-paused",
                        "--persistent-profile=" + reflow_artifacts + sep + profile, "--wb-evidence=" + reflow_artifacts])
                    launcher = runner.Case("test_persistent_areas_ordinary_launcher", ("--script", "res://launcher.gd"), 120, 1)
                    self.assertEqual(command_proof.shard_case_command("godot", launcher, platform,
                        project, 10, original)[-2:], ["--", "--workbench"])
            (original / (name + "-artifacts") / "profile-deadbeef").mkdir()
            with self.assertRaisesRegex(ValueError, "profile"):
                command_proof.shard_case_command("godot", case, "linux", "/source/godot", 10, original)


class LinuxCoverageTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.cases = [runner.Case("unit", ("--script", "res://unit.gd"), 1200, 1),
                      runner.Case("pixels_render", ("--script", "res://pixels.gd"), 1200, 1, True)]
        self.options = {"cases": self.cases, "source": "a" * 40, "tree": "b" * 40,
            "runtime": {"cybersand_runtime": {"path": "native.so", "sha256": "c" * 64},
                        "rapier_runtime": {"path": "rapier.so", "sha256": "d" * 64}},
            "tested_inputs": {"tools/material_catalogue/lab.py": "e" * 64,
                              "materials/catalogue/catalogue.json": "f" * 64},
            "run_id": "123", "attempt": "1", "shard_count": 2, "godot_version": "4.7.control"}
        self.reports = []
        shards, _ = runner.build_shard_plan(self.cases, 2)
        for index, cases in enumerate(shards):
            directory = self.root / str(index)
            directory.mkdir()
            identity = {"source_sha": self.options["source"], "source_tree": self.options["tree"],
                "execution_policy": execution_policy.identity(), "shard_index": index,
                "shard_count": 2, "run_id": "123", "run_attempt": "1",
                "tested_inputs": self.options["tested_inputs"],
                "godot_version": "4.7.control", **self.options["runtime"]}
            report = {"identity": identity, "status": "passed", "completed": True,
                "source_drift": [],
                "assigned_cases": [case.name for case in cases], "results": []}
            for offset, case in enumerate([runner.Case("import", ("--editor", "--quit"), 1200, 1), *cases]):
                log = directory / (case.name + ".log")
                log.write_text("controlled assertions passed\n", encoding="utf-8")
                report["results"].append({"name": case.name, "role": "preflight" if offset == 0 else "case",
                    "timeout_seconds": case.timeout, "requires_display": case.requires_display,
                    "execution_policy": execution_policy.identity(), "status": "passed", "returncode": 0,
                    "natural_completion": True, "log": log.name, "log_sha256": subject.digest(log),
                    "command": runner.case_command("/controlled/Godot", case, "linux")})
            path = directory / "timings.json"
            path.write_text(json.dumps(report), encoding="utf-8")
            self.reports.append(path)

    def change(self, callback, index=0):
        path = self.reports[index]
        value = json.loads(path.read_text())
        callback(value)
        path.write_text(json.dumps(value))

    def verify(self):
        return subject.verify(self.root, **self.options)

    def test_contradictory_duplicate_exit_and_nonfinite_receipt_are_rejected(self):
        path = self.reports[0]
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

    def test_selected_mixed_attempt_reports_keep_strict_source_and_artifact_binding(self):
        receipt = {"shards": {}}
        for index, path in enumerate(self.reports):
            attempt = "1" if index == 0 else "2"
            name = f"linux-godot-shard-{index}-123-{attempt}"
            self.change(lambda report: report["identity"].update(run_attempt=attempt), index)
            destination = self.root / name
            path.parent.rename(destination)
            self.reports[index] = destination / path.name
            receipt["shards"][str(index)] = {"name": name, "producer_attempt": attempt}
        self.options.update(attempt="2", custody=receipt)
        self.assertEqual(self.verify()["case_count"], 2)
        self.change(lambda report: report["identity"].update(run_attempt="2"), 0)
        with self.assertRaisesRegex(ValueError, "run_attempt"):
            self.verify()
        self.change(lambda report: report["identity"].update(run_attempt="1", source_sha="f" * 40), 0)
        with self.assertRaisesRegex(ValueError, "source_sha"):
            self.verify()

    def test_stock_submission_exact_linux_receipt_command_and_watchdog(self):
        name = "test_workbench_presentation_submission"
        case = runner.Case(name, ("--script", "res://tests/" + name + ".gd"), 1200, 1, True)
        options = {**self.options, "cases": [case], "shard_count": 1}
        report = json.loads(self.reports[0].read_text())
        report["identity"]["shard_index"] = 0; report["identity"]["shard_count"] = 1
        report["assigned_cases"] = [name]
        report["results"] = report["results"][:2]
        with tempfile.TemporaryDirectory() as temporary, patch.object(runner, "ROOT", PurePosixPath("/source")):
            root = Path(temporary)
            for index, item in enumerate([runner.Case("import", ("--editor", "--quit"), 1200, 1), case]):
                row = report["results"][index]; log = root / (item.name + ".log")
                log.write_text("controlled assertions passed\n")
                row.update(name=item.name, requires_display=item.requires_display,
                    timeout_seconds=item.timeout, log=log.name, log_sha256=subject.digest(log),
                    command=runner.case_command("/controlled/Godot", item, "linux"))
            row["command"].extend(["--", "--stock-held-limb-placement",
                "--submission-evidence=/source/build/godot-regressions/shard-0/" + name + "-artifacts/receipt.json"])
            path = root / "timings.json"; path.write_text(json.dumps(report))
            self.assertEqual(subject.verify(root, **options)["case_count"], 1)
            original = copy.deepcopy(report)
            for mutation in ("missing", "mode", "foreign_root", "shard", "filename", "extra", "timeout"):
                report = copy.deepcopy(original); row = report["results"][1]
                if mutation == "missing": del row["command"][-3:]
                if mutation == "mode": row["command"][-2] = "--atomic-held-limb-placement"
                if mutation == "foreign_root": row["command"][-1] = row["command"][-1].replace("/source/", "/foreign/")
                if mutation == "shard": row["command"][-1] = row["command"][-1].replace("shard-0", "shard-1")
                if mutation == "filename": row["command"][-1] = row["command"][-1].replace("receipt.json", "other.json")
                if mutation == "extra": row["command"].append("--headless")
                if mutation == "timeout": row["timeout_seconds"] += 1
                path.write_text(json.dumps(report))
                with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "command|watchdog"):
                    subject.verify(root, **options)

    def test_art_negative_diagnostics_are_rechecked_from_original_logs(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            case = runner.Case("test_art_history_durability", ("--script", "res://tests/test_art_history_durability.gd"), 1200, 1)
            options = {**self.options, "cases": [case], "shard_count": 1}
            identity = {"source_sha": options["source"], "source_tree": options["tree"],
                "execution_policy": execution_policy.identity(), "shard_index": 0, "shard_count": 1,
                "run_id": "123", "run_attempt": "1", "tested_inputs": options["tested_inputs"],
                "godot_version": "4.7.control", **options["runtime"]}
            report = {"identity": identity, "status": "passed", "completed": True, "source_drift": [],
                "assigned_cases": [case.name], "results": []}
            for offset, item in enumerate([runner.Case("import", ("--editor", "--quit"), 1200, 1), case]):
                log = root / (item.name + ".log")
                log.write_text("import completed\n" if offset == 0 else art_durability_output())
                report["results"].append({"name": item.name, "role": "preflight" if offset == 0 else "case",
                    "timeout_seconds": item.timeout, "requires_display": False, "diagnostic_error": False,
                    "execution_policy": execution_policy.identity(), "status": "passed", "returncode": 0,
                    "natural_completion": True, "log": log.name, "log_sha256": subject.digest(log),
                    "command": runner.case_command("/controlled/Godot", item, "linux")})
            path = root / "timings.json"
            path.write_text(json.dumps(report))
            self.assertEqual(subject.verify(root, **options)["case_count"], 1)
            original = art_durability_output()
            for data in ("ERROR: unexpected native failure\n" + original,
                         "SCRIPT ERROR: failure\n" + original,
                         original.replace("controlled assertion 1 true", "controlled assertion 1 false"),
                         original.replace("ERROR: ConfigFile parse error", "ConfigFile parse error"),
                         original.replace('"checks": 345', '"checks": 344')):
                with self.subTest(data=data[:60]):
                    log = root / (case.name + ".log")
                    log.write_text(data)
                    # Even forged passed/diagnostic_error=false receipts with
                    # recomputed seals cannot replace independent raw-log checks.
                    report["results"][1]["log_sha256"] = subject.digest(log)
                    path.write_text(json.dumps(report))
                    with self.assertRaisesRegex(ValueError, "error or skipped"):
                        subject.verify(root, **options)

    def test_complete_source_matched_originals_pass(self):
        self.assertEqual(self.verify()["case_count"], 2)
        self.assertEqual(self.verify()["source_inputs_verified"], 2)

    def test_missing_or_changed_authoring_inventory_is_rejected(self):
        for value in (None, {}, {"tools/material_catalogue/lab.py": "0" * 64,
                               "materials/catalogue/catalogue.json": "f" * 64}):
            with self.subTest(value=value):
                self.change(lambda report: report["identity"].update(tested_inputs=value))
                with self.assertRaisesRegex(ValueError, "tested_inputs identity"):
                    self.verify()

    def test_missing_or_changed_terminal_custody_is_rejected(self):
        for value in (None, ["tools/material_catalogue/lab.py"]):
            with self.subTest(value=value):
                self.change(lambda report: report.update(source_drift=value))
                with self.assertRaisesRegex(ValueError, "source inputs changed"):
                    self.verify()

    def test_missing_or_duplicate_shard_fails(self):
        self.change(lambda report: report["identity"].update(shard_index=0), index=1)
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            self.verify()
        self.reports[1].unlink()
        with self.assertRaisesRegex(ValueError, "count"):
            self.verify()

    def test_changed_source_attempt_runtime_or_policy_fails(self):
        for key, value in (("source_sha", "f" * 40), ("source_tree", "f" * 40),
                           ("run_attempt", "2"), ("cybersand_runtime", {}), ("execution_policy", {})):
            path = self.reports[0]
            original = path.read_bytes()
            self.change(lambda report: report["identity"].update({key: value}))
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "identity"):
                self.verify()
            path.write_bytes(original)

    def test_natural_completion_is_required_even_after_zero_exit(self):
        self.change(lambda report: report["results"][1].update(natural_completion=False))
        with self.assertRaisesRegex(ValueError, "naturally"):
            self.verify()

    def test_late_failure_or_missing_case_cannot_be_hidden(self):
        self.change(lambda report: report["results"][1].update(returncode=19))
        with self.assertRaisesRegex(ValueError, "naturally"):
            self.verify()
        self.change(lambda report: report["results"].pop())
        with self.assertRaisesRegex(ValueError, "results missing"):
            self.verify()

    def test_changed_original_log_or_forged_error_status_fails(self):
        path = self.reports[0]
        report = json.loads(path.read_text())
        log = path.parent / report["results"][1]["log"]
        log.write_text("ERROR: late assertion\n")
        with self.assertRaisesRegex(ValueError, "log changed"):
            self.verify()
        self.change(lambda report: report["results"][1].update(log_sha256=subject.digest(log)))
        with self.assertRaisesRegex(ValueError, "error or skipped"):
            self.verify()

    def test_counted_skipped_cells_pass_but_a_skipped_check_does_not(self):
        path = self.reports[0]
        report = json.loads(path.read_text())
        log = path.parent / report["results"][1]["log"]
        for text, accepted in (('TILE { "written": 8180, "skipped": 12 }\n', True), ("display check skipped\n", False),
                               ('{"rendered": "skipped: headless"}\n', False), ('{"tests": 9, "skipped": 3}\n', False),
                               ("first line\n  SKIP no display\n", False)):
            log.write_text(text)
            self.change(lambda report: report["results"][1].update(log_sha256=subject.digest(log)))
            with self.subTest(text=text):
                if accepted:
                    self.assertEqual(self.verify()["case_count"], 2)
                else:
                    with self.assertRaisesRegex(ValueError, "error or skipped"):
                        self.verify()

    def test_original_render_cannot_be_replaced_with_headless(self):
        self.change(lambda report: report["results"][1].update(command=["Godot", "--headless"]), index=1)
        with self.assertRaisesRegex(ValueError, "command differs"):
            self.verify()

    def test_original_import_command_is_required(self):
        self.change(lambda report: report["results"][0].update(command=["Godot", "--headless"]))
        with self.assertRaisesRegex(ValueError, "command differs"):
            self.verify()

    def test_missing_play_independent_readback_is_rejected(self):
        # A real PLAY name activates its source-selected raw evidence reader.
        from unittest import mock
        with mock.patch.object(runner, "case_readback_contract", return_value=runner.LIFE010_READBACK):
            with self.assertRaisesRegex(ValueError, "PLAY readback"):
                self.verify()

    def test_path_escape_is_not_an_original_artifact(self):
        self.change(lambda report: report["results"][1].update(log="../foreign.log"))
        with self.assertRaisesRegex(ValueError, "escapes"):
            self.verify()


if __name__ == "__main__":
    unittest.main()
