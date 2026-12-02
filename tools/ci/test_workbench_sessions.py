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


class ManifestTests(unittest.TestCase):
    def test_registered_matrix_covers_all_ten_families(self):
        manifest = sessions.load_manifest()
        self.assertEqual(set(manifest["families"]), {family for case in manifest["cases"] for family in case["families"]})
        by_name = {case["name"]: case for case in manifest["cases"]}
        for name in ("test_workbench_canvas", "test_workbench_generator_installed", "test_workbench_session_preferences"):
            self.assertEqual(len(by_name[name]["phases"]), 2)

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


class ProcessTests(unittest.TestCase):
    def process_record(self, **changes):
        return {"status": "passed", "natural_completion": True, "returncode": 0,
                "diagnostic_error": False, "seconds": 1.0, "log": "test_fixture.log", **changes}

    def phase(self, temporary, record, output="RESULT 8 checks, 0 failures", failed=False):
        directory = Path(temporary) / "phase"
        def run(*args, **kwargs):
            (directory / record["log"]).write_text(output)
            return record, failed
        with mock.patch.object(sessions.regressions, "run_case", side_effect=run):
            return sessions.execute_phase(Path("godot"), {"marker": "RESULT"}, {},
                                          sessions.regressions.Case("test_fixture", (), 30, 1), directory, {})

    def test_success_footer_does_not_override_bad_process(self):
        for changes in ({"returncode": 3}, {"natural_completion": False}, {"returncode": None},
                        {"diagnostic_error": True}, {"returncode": False}):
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

    def run_paired_cohort(self, path, repeats, fail_author):
        manifest = {"scope": "unit", "cases": [{"name": "test_fixture", "marker": "RESULT", "families": ["S06"],
                    "phases": [{"id": "author", "environment": {"PHASE": "author"}},
                               {"id": "reopen", "environment": {"PHASE": "reopen"}}]}]}
        calls = []
        def run(godot, case, directory, role, *, env):
            calls.append({"role": role, "profile": env["XDG_DATA_HOME"], "phase": env.get("PHASE")})
            bad = fail_author and env.get("PHASE") == "author"
            record = self.process_record(status="failed" if bad else "passed", returncode=1 if bad else 0)
            (directory / record["log"]).write_text("RESULT 4 checks, 0 failures")
            return record, bad
        identity = {"source_commit": "source", "tested_inputs": {},
                    "native": {"path": "native", "sha256": "hash"},
                    "rapier": {"path": "rapier", "sha256": "hash"}}
        args = argparse.Namespace(output=path, godot=Path("godot"), repeat=repeats, graphical=False,
                                  allow_worktree=False, native_provenance=None)
        with mock.patch.object(sessions.regressions, "discover_cases", return_value=[sessions.regressions.Case("test_fixture", (), 30, 1)]), \
                mock.patch.object(sessions, "identify", return_value=identity), \
                mock.patch.object(sessions.regressions, "run_case", side_effect=run), \
                mock.patch.object(sessions, "source_inputs", return_value={}), \
                mock.patch.object(sessions, "digest", return_value="hash"), contextlib.redirect_stdout(io.StringIO()):
            status = sessions.execute(args, manifest, manifest["cases"])
        return status, json.loads((path / "session-results.json").read_text()), calls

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

    def test_graphical_mode_never_shrinks_original_timeout(self):
        case = sessions.regressions.Case("test_fixture", ("--script", "res://tests/test_fixture.gd"), 9999, 1)
        graphical = sessions.selected_execution_case(case, True)
        self.assertTrue(graphical.requires_display)
        self.assertEqual(graphical.timeout, case.timeout)
        self.assertIs(sessions.selected_execution_case(graphical, False), graphical)


class RuntimeTests(unittest.TestCase):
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
