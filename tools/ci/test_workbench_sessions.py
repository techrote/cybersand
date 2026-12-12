#!/usr/bin/env python3
"""Receipt, profile and dependency controls for ordinary session qualification."""
from __future__ import annotations

import argparse
import contextlib
import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import run_workbench_sessions as sessions


class CompletionTests(unittest.TestCase):
    def test_original_text_formats(self):
        for tail in ("41 assertions, 0 failures", "18 checks, 0 failures", "checks=28 failures=0"):
            with self.subTest(tail=tail):
                self.assertGreater(sessions.completion("RESULT " + tail, "RESULT")["checks"], 0)

    def test_json_assertions_and_phase(self):
        receipt = {"assertions": 7, "failures": [], "phase": "read", "completed": True}
        self.assertEqual(sessions.completion("RESULT " + json.dumps(receipt), "RESULT", expected_phase="read"), receipt)

    def test_missing_duplicate_and_contradictory_completions(self):
        for output in ("", "RESULT_BAD 2 checks, 0 failures", "RESULT 2 checks, 0 failures\nRESULT 2 checks, 0 failures",
                       "RESULT 2 checks, 0 failures\nRESULT 2 checks, 1 failures"):
            with self.subTest(output=output), self.assertRaises(ValueError):
                sessions.completion(output, "RESULT")

    def test_malformed_or_unsuccessful_receipt(self):
        receipts = [
            {"checks": 0, "failures": []}, {"checks": True, "failures": []},
            {"checks": 1.0, "failures": []}, {"checks": 1, "failures": False},
            {"checks": 1, "failures": ["uncompleted operation"]}, {"checks": 1},
            {"checks": 1, "failures": [], "completed": False},
        ]
        for receipt in receipts:
            with self.subTest(receipt=receipt), self.assertRaises(ValueError):
                sessions.completion("RESULT " + json.dumps(receipt), "RESULT")

    def test_wrong_phase_is_not_reopen_evidence(self):
        with self.assertRaisesRegex(ValueError, "phase"):
            sessions.completion('RESULT {"checks":8,"failures":[],"phase":"write"}', "RESULT", expected_phase="read")

    def test_declared_source_must_match_the_executed_source(self):
        for source in ("other-source", "", None, 123):
            with self.subTest(source=source), self.assertRaisesRegex(ValueError, "source"):
                sessions.completion("RESULT " + json.dumps({"checks": 8, "failures": [], "source": source}),
                                    "RESULT", expected_source="source")
        receipt = {"checks": 8, "failures": [], "source": "source"}
        self.assertEqual(sessions.completion("RESULT " + json.dumps(receipt), "RESULT",
                                             expected_source="source"), receipt)
        # Earlier registered fixtures keep their original text completion.
        self.assertEqual(sessions.completion("RESULT 8 checks, 0 failures", "RESULT",
                                             expected_source="source")["checks"], 8)


class ManifestTests(unittest.TestCase):
    def test_registered_matrix_covers_all_ten_families(self):
        manifest = sessions.load_manifest()
        self.assertEqual(set(manifest["families"]), {family for case in manifest["cases"] for family in case["families"]})
        by_name = {case["name"]: case for case in manifest["cases"]}
        for name in ("test_workbench_canvas", "test_workbench_generator_installed"):
            self.assertEqual(len(by_name[name]["phases"]), 2)
        self.assertEqual([phase["id"] for phase in by_name["test_workbench_session_preferences"]["phases"]],
                         ["unit", "write", "read"])

    def test_unknown_selection_and_empty_intersection_refuse(self):
        manifest = sessions.load_manifest()
        for names, families in ((["not_a_fixture"], None), (None, ["S11"]), (["test_feature_worker_preference"], ["S06"])):
            with self.subTest(names=names, families=families), self.assertRaises(ValueError):
                sessions.select_cases(manifest, names, families)

    def test_duplicate_fixture_and_phase_are_rejected(self):
        for duplicate_case in (True, False):
            document = sessions.load_manifest()
            if duplicate_case:
                document["cases"].append(copy.deepcopy(document["cases"][0]))
            else:
                document["cases"][0]["phases"].append(copy.deepcopy(document["cases"][0]["phases"][0]))
            with tempfile.TemporaryDirectory() as temporary:
                path = Path(temporary) / "manifest.json"
                path.write_text(json.dumps(document))
                with self.assertRaisesRegex(ValueError, "duplicate"):
                    sessions.load_manifest(path)

    def test_inherited_reopen_does_not_contaminate_author(self):
        manifest = sessions.load_manifest()
        spec = next(case for case in manifest["cases"] if case["name"] == "test_workbench_canvas")
        with mock.patch.dict(sessions.os.environ, {"CYBERSAND_WORKBENCH_REOPEN": "1", "WB_GENERATOR_REOPEN": "1"}):
            author = sessions.phase_environment(Path("profile"), spec["phases"][0], manifest, "source")
            reader = sessions.phase_environment(Path("profile"), spec["phases"][1], manifest, "source")
        self.assertEqual(author["CYBERSAND_WORKBENCH_REOPEN"], "0")
        self.assertNotIn("WB_GENERATOR_REOPEN", author)
        self.assertEqual(reader["CYBERSAND_WORKBENCH_REOPEN"], "1")
        self.assertTrue(all(author[name] == reader[name] for name in sessions.PROFILE_VARIABLES))


class ContextTests(unittest.TestCase):
    def prepare(self, root):
        identity = {"campaign_id": "first-attempt", "source_commit": "source", "source_tree": "tree",
                    "tested_inputs": {"godot/tests/test_fixture.gd": "fixture-hash"},
                    "engine": {"sha256": "engine-hash"}, "manifest_sha256": "manifest-hash",
                    "run_id": "run", "run_attempt": "2"}
        spec = {"name": "test_fixture"}
        phase = {"id": "reopen", "environment": {"PHASE": "reopen"}}
        profile = root / "repeat-002/test_fixture/profile"
        environment = {**{name: str(profile.resolve()) for name in sessions.PROFILE_VARIABLES},
                       "PHASE": "reopen", "CYBERSAND_SOURCE_REVISION": "source",
                       "UNRELATED_PRIVATE_VALUE": "never copied"}
        return identity, spec, phase, profile, environment

    def test_context_binds_registered_phase_profile_fixture_and_attempt(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            identity, spec, phase, profile, environment = self.prepare(output)
            context = sessions.phase_context(identity, spec, phase, 2, profile, output, environment)
        self.assertEqual(context["phase_environment"], {"PHASE": "reopen"})
        self.assertEqual(context["profile_directory"], "repeat-002/test_fixture/profile")
        self.assertEqual((context["repeat"], context["case"], context["phase"]), (2, "test_fixture", "reopen"))
        self.assertEqual(context["fixture"], {"path": "godot/tests/test_fixture.gd", "sha256": "fixture-hash"})
        self.assertEqual((context["campaign_id"], context["run_attempt"]), ("first-attempt", "2"))
        self.assertNotIn("never copied", json.dumps(context))

    def test_wrong_phase_profile_or_source_is_refused_before_execution(self):
        for key, value in (("PHASE", "author"), ("XDG_DATA_HOME", "/another-profile"),
                           ("CYBERSAND_SOURCE_REVISION", "another-source")):
            with self.subTest(key=key), tempfile.TemporaryDirectory() as temporary:
                output = Path(temporary)
                identity, spec, phase, profile, environment = self.prepare(output)
                environment[key] = value
                with self.assertRaises(ValueError):
                    sessions.phase_context(identity, spec, phase, 2, profile, output, environment)

    def test_graphical_capture_is_unique_and_bound_to_phase_profile_and_source(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary).resolve()
            identity, _, _, _, _ = self.prepare(output)
            identity.update(platform=sessions.sys.platform, engine_lab_capture={"output_directory": str(output)})
            spec = {"name": "test_workbench_engine_lab"}
            phase = {"id": "exercise", "environment": {}}
            identity["tested_inputs"] = {"godot/tests/test_workbench_engine_lab.gd": "fixture-hash"}
            destinations = []
            for repeat in (1, 2):
                profile = output / f"repeat-{repeat:03d}" / spec["name"] / "profile"
                with mock.patch.dict(sessions.os.environ, {sessions.ENGINE_LAB_SCREENSHOT_VARIABLE: "unrelated.png"}):
                    environment = sessions.phase_environment(profile, phase, {"cases": [spec | {"phases": [phase]}]}, "source")
                self.assertNotIn(sessions.ENGINE_LAB_SCREENSHOT_VARIABLE, environment)
                environment.update(sessions.capture_environment(identity, spec, phase, repeat))
                context = sessions.phase_context(identity, spec, phase, repeat, profile, output, environment)
                destination = str(profile.parent / "exercise" / "engine-lab.png")
                self.assertEqual(context["phase_environment"], {sessions.ENGINE_LAB_SCREENSHOT_VARIABLE: destination})
                self.assertEqual(context["profile_directory"], f"repeat-{repeat:03d}/test_workbench_engine_lab/profile")
                self.assertEqual(context["source_commit"], "source")
                self.assertEqual(context["fixture"]["sha256"], "fixture-hash")
                destinations.append(destination)
                environment[sessions.ENGINE_LAB_SCREENSHOT_VARIABLE] = str(output / "other.png")
                with self.assertRaisesRegex(ValueError, "Phase environment"):
                    sessions.phase_context(identity, spec, phase, repeat, profile, output, environment)
            self.assertNotEqual(*destinations)
            self.assertEqual(sessions.capture_environment(identity, {"name": "test_other"}, phase, 1), {})
            identity["engine_lab_capture"] = None
            self.assertEqual(sessions.capture_environment(identity, spec, phase, 1), {})

    def test_windows_capture_path_is_replayed_without_the_original_host(self):
        identity = {"platform": "win32", "engine_lab_capture": {"output_directory": r"D:\a\evidence"}}
        environment = sessions.capture_environment(identity, {"name": "test_workbench_engine_lab"}, {"id": "exercise"}, 3)
        self.assertEqual(environment[sessions.ENGINE_LAB_SCREENSHOT_VARIABLE],
                         r"D:\a\evidence\repeat-003\test_workbench_engine_lab\exercise\engine-lab.png")


class ProcessTests(unittest.TestCase):
    def process_record(self, **changes):
        return {"status": "passed", "natural_completion": True, "returncode": 0,
                "diagnostic_error": False, "seconds": 1.0, "log": "test_fixture.log", **changes}

    def phase(self, temporary, record, output="RESULT 8 checks, 0 failures", failed=False):
        directory = Path(temporary) / "phase"
        def run(*args, **kwargs):
            (directory / record["log"]).write_text(output)
            record["log_sha256"] = sessions.digest(directory / record["log"])
            return record, failed
        with mock.patch.object(sessions.regressions, "run_case", side_effect=run):
            return sessions.execute_phase(Path("godot"), {"marker": "RESULT"}, {},
                                          sessions.regressions.Case("test_fixture", (), 30, 1), directory, {},
                                          context={"source_commit": "source", "phase": "exercise"})

    def test_success_footer_does_not_override_bad_process(self):
        for changes in ({"returncode": 3}, {"natural_completion": False}, {"returncode": None},
                        {"diagnostic_error": True}, {"returncode": False},
                        {"timeout_kind": "watchdog"}, {"launch_error": "missing executable"},
                        {"skip_messages": ["SKIP incomplete operation"]}):
            with self.subTest(changes=changes), tempfile.TemporaryDirectory() as temporary:
                result = self.phase(temporary, self.process_record(**changes))
                self.assertEqual(result["status"], "failed")
                self.assertNotIn("completion", result)

    def test_missing_footer_refuses_zero_exit(self):
        with tempfile.TemporaryDirectory() as temporary:
            result = self.phase(temporary, self.process_record(), "started only")
            self.assertEqual(result["status"], "failed")

    def test_complete_success_retains_assertions(self):
        with tempfile.TemporaryDirectory() as temporary:
            result = self.phase(temporary, self.process_record())
            self.assertEqual(result["status"], "passed")
            self.assertEqual(result["completion"]["checks"], 8)

    def test_phase_context_retains_original_process_log_and_its_hash(self):
        with tempfile.TemporaryDirectory() as temporary:
            original_output = 'RESULT {"checks":8,"failures":[],"source":"source"}'
            result = self.phase(temporary, self.process_record(), original_output)
            directory = Path(temporary) / "phase"
            context_path = directory / result["phase_context"]["file"]
            context = json.loads(context_path.read_text())
            self.assertEqual(sessions.digest(context_path), result["phase_context"]["sha256"])
            self.assertEqual(context["process"], result["process"])
            self.assertEqual(context["source_commit"], "source")
            self.assertEqual((directory / result["process"]["log"]).read_text(), original_output)
            self.assertEqual(sessions.digest(directory / result["process"]["log"]),
                             context["process"]["log_sha256"])

    def test_wrong_source_footer_fails_even_after_natural_zero_exit(self):
        with tempfile.TemporaryDirectory() as temporary:
            result = self.phase(temporary, self.process_record(),
                                'RESULT {"checks":8,"failures":[],"source":"other-source"}')
            self.assertEqual(result["status"], "failed")
            self.assertIn("source", result["reason"])

    def test_nonempty_evidence_directory_is_preserved(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary)
            original = path / "original.txt"
            original.write_text("retained first attempt")
            with self.assertRaisesRegex(ValueError, "not empty"):
                sessions.execute(argparse.Namespace(output=path), {}, [])
            self.assertEqual(original.read_text(), "retained first attempt")

    def test_missing_phase_cannot_be_complete(self):
        row = {"case": "test_x", "phase": "write", "executed": True,
               "status": "passed", "process": self.process_record()}
        self.assertFalse(sessions.summarize({"planned_processes": 2, "results": [row]})["complete_and_passed"])

    def run_paired_cohort(self, path, repeats, fail_author, import_changes=None, *,
                          budget=None, on_process=None, case_timeout=30, parent_budget_failed=False):
        manifest = {"scope": "unit", "cases": [{"name": "test_fixture", "marker": "RESULT", "families": ["S06"],
                    "phases": [{"id": "author", "environment": {"PHASE": "author"}},
                               {"id": "reopen", "environment": {"PHASE": "reopen"}}]}]}
        calls = []
        def run(godot, case, directory, role, *, env):
            calls.append({"role": role, "profile": env["XDG_DATA_HOME"], "phase": env.get("PHASE"),
                          "timeout": case.timeout})
            bad = fail_author and env.get("PHASE") == "author"
            record = self.process_record(status="failed" if bad else "passed", returncode=1 if bad else 0)
            if role == "preflight":
                record.update(import_changes or {})
            (directory / record["log"]).write_text("RESULT 4 checks, 0 failures")
            if on_process is not None:
                on_process(role, env.get("PHASE"))
            return record, bad
        inputs = {"godot/tests/test_fixture.gd": "hash"}
        identity = {"source_commit": "source", "source_tree": "tree", "tested_inputs": inputs,
                    "platform": "linux", "manifest_sha256": "hash", "run_id": "local", "run_attempt": "local",
                    "engine": {"path": str(Path("godot").resolve()), "sha256": "hash",
                               "files": {str(Path("godot").resolve()): "hash"}},
                    "native": {"path": "native", "sha256": "hash"},
                    "rapier": {"path": "rapier", "sha256": "hash"}}
        args = argparse.Namespace(output=path, godot=Path("godot"), repeat=repeats, graphical=False,
                                  allow_worktree=False, native_provenance=None,
                                  parent_budget_failed=parent_budget_failed)
        budget = budget or sessions.parent_budget.scheduling.ExecutionBudget(6000)
        with mock.patch.object(sessions.regressions, "discover_cases", return_value=[sessions.regressions.Case("test_fixture", (), case_timeout, 1)]), \
                mock.patch.object(sessions.parent_budget, "load_budget", return_value=(budget, {"scope": "synthetic-test"})), \
                mock.patch.object(sessions, "identify", return_value=identity), \
                mock.patch.object(sessions.regressions, "run_case", side_effect=run), \
                mock.patch.object(sessions, "source_inputs", return_value=inputs), \
                mock.patch.object(sessions, "digest", return_value="hash"), contextlib.redirect_stdout(io.StringIO()):
            status = sessions.execute(args, manifest, manifest["cases"])
        return status, json.loads((path / "session-results.json").read_text()), calls

    def test_incomplete_import_cannot_admit_any_session_process(self):
        with tempfile.TemporaryDirectory() as temporary, contextlib.redirect_stderr(io.StringIO()):
            status, report, calls = self.run_paired_cohort(Path(temporary), 1, False,
                                                          {"natural_completion": False})
        self.assertEqual(status, 1)
        self.assertFalse(report["completed"])
        self.assertEqual(report["results"], [])
        self.assertEqual(len(calls), 1)

    def test_failed_author_blocks_reopen_without_counting_a_process(self):
        with tempfile.TemporaryDirectory() as temporary:
            status, report, calls = self.run_paired_cohort(Path(temporary), 1, True)
        self.assertEqual(status, 1)
        self.assertEqual([row["status"] for row in report["results"]], ["failed", "blocked"])
        self.assertEqual(report["summary"]["executed_processes"], 1)
        self.assertEqual(report["summary"]["planned_processes"], 2)
        self.assertEqual(len(calls), 2)

    def test_repeats_isolate_profiles_but_paired_phases_share_them(self):
        with tempfile.TemporaryDirectory() as temporary:
            status, report, calls = self.run_paired_cohort(Path(temporary), 2, False)
        self.assertEqual(status, 0)
        self.assertEqual(report["summary"]["executed_processes"], 4)
        phases = [call for call in calls if call["role"] == "case"]
        self.assertEqual(phases[0]["profile"], phases[1]["profile"])
        self.assertEqual(phases[2]["profile"], phases[3]["profile"])
        self.assertNotEqual(phases[0]["profile"], phases[2]["profile"])

    def test_completed_attempts_get_distinct_campaign_identities(self):
        with tempfile.TemporaryDirectory() as temporary:
            first_status, first, _ = self.run_paired_cohort(Path(temporary) / "first", 1, False)
            second_status, second, _ = self.run_paired_cohort(Path(temporary) / "second", 1, False)
            self.assertEqual((first_status, second_status), (0, 0))
            self.assertNotEqual(first["campaign_id"], second["campaign_id"])
            for report, folder in ((first, "first"), (second, "second")):
                self.assertEqual(report["campaign_id"], report["identity"]["campaign_id"])
                row = report["results"][0]
                context = json.loads((Path(temporary) / folder / row["evidence_directory"] /
                                      row["phase_context"]["file"]).read_text())
                self.assertEqual(context["campaign_id"], report["campaign_id"])

    def test_graphical_mode_never_shrinks_original_timeout(self):
        case = sessions.regressions.Case("test_fixture", ("--script", "res://tests/test_fixture.gd"), 9999, 1)
        graphical = sessions.selected_execution_case(case, True)
        self.assertTrue(graphical.requires_display)
        self.assertEqual(graphical.timeout, case.timeout)
        self.assertIs(sessions.selected_execution_case(graphical, False), graphical)


class RuntimeTests(unittest.TestCase):
    def test_engine_and_console_companion_are_bound_and_rechecked(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            command = root / "Godot_win64_console.exe"
            companion = root / "Godot_win64.exe"
            native, rapier = root / "native.dll", root / "rapier.dll"
            for path in (command, companion, native, rapier):
                path.write_bytes(path.name.encode())
            identity = {"tested_inputs": {}, "platform": "win32",
                        "engine": {"path": str(command), "sha256": sessions.digest(command),
                                   "files": sessions.engine_files(command, "win32")},
                        "native": {"path": native.name, "sha256": sessions.digest(native)},
                        "rapier": {"path": rapier.name, "sha256": sessions.digest(rapier)}}
            # Windows temporary roots can use a DOS short-name alias. The
            # identity deliberately records resolved names for both binaries.
            self.assertEqual(set(identity["engine"]["files"]),
                             {str(command.resolve()), str(companion.resolve())})
            with mock.patch.object(sessions, "ROOT", root), \
                    mock.patch.object(sessions, "source_inputs", return_value={}):
                self.assertTrue(sessions.inputs_unchanged(identity))
                companion.write_bytes(b"different engine")
                self.assertFalse(sessions.inputs_unchanged(identity))

    def test_selected_engine_change_is_not_hidden_by_unchanged_extensions(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            engine, native, rapier = root / "godot", root / "native.so", root / "rapier.so"
            for path in (engine, native, rapier):
                path.write_bytes(path.name.encode())
            identity = {"tested_inputs": {}, "platform": "linux",
                        "engine": {"path": str(engine), "sha256": sessions.digest(engine),
                                   "files": sessions.engine_files(engine, "linux")},
                        "native": {"path": native.name, "sha256": sessions.digest(native)},
                        "rapier": {"path": rapier.name, "sha256": sessions.digest(rapier)}}
            with mock.patch.object(sessions, "ROOT", root), \
                    mock.patch.object(sessions, "source_inputs", return_value={}):
                self.assertTrue(sessions.inputs_unchanged(identity))
                engine.write_bytes(b"different engine")
                self.assertFalse(sessions.inputs_unchanged(identity))

    def test_console_entry_point_without_its_actual_engine_is_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            command = Path(temporary) / "Godot_win64_console.exe"
            command.write_bytes(b"console fixture")
            with self.assertRaises(FileNotFoundError):
                sessions.engine_files(command, "win32")

    def test_wrong_runtime_bytes_and_wrong_source_are_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            binary = root / "native.so"
            binary.write_bytes(b"\x7fELFfixture-library")
            provenance = root / "runtime.json"
            document = {"sha256": hashlib.sha256(binary.read_bytes()).hexdigest(),
                        "size": binary.stat().st_size, "source_inputs": {"native.cpp": "expected"}}
            provenance.write_text(json.dumps(document))
            with mock.patch.object(sessions.native_candidate_identity, "source", return_value=("commit", "tree", {"native.cpp": "different"})):
                with self.assertRaisesRegex(ValueError, "source inputs differ"):
                    sessions.verify_runtime(root, binary, provenance, native=True)
            binary.write_bytes(b"\x7fELFwrong-library")
            with self.assertRaisesRegex(ValueError, "wrong runtime bytes"):
                sessions.verify_runtime(root, binary, provenance, native=True)

    def test_lfs_pointer_is_not_a_library_even_with_matching_manifest(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            binary = root / "native.so"
            binary.write_bytes(b"version https://git-lfs.github.com/spec/v1\n")
            provenance = root / "runtime.json"
            provenance.write_text(json.dumps({"sha256": hashlib.sha256(binary.read_bytes()).hexdigest(),
                                             "size": binary.stat().st_size, "source_inputs": {"file": "hash"}}))
            with self.assertRaisesRegex(ValueError, "materialized"):
                sessions.verify_runtime(root, binary, provenance, native=True)


if __name__ == "__main__":
    unittest.main()
