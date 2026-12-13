"""Adversarial custody, instrumentation and complete-population controls."""
from __future__ import annotations
import importlib.util
import json
import subprocess
import sys
import unittest
from unittest import mock

import native_columns as proof


class ColumnProof(unittest.TestCase):
    def environment(self):
        return {"GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
                "GITHUB_REF": "refs/heads/" + proof.INTEGRATION_BRANCH, "GITHUB_SHA": "a" * 40}

    def manifest(self, mode):
        flags = proof.expected_flags(mode)
        return {"status": "passed", "source_commit": "a" * 40, "harness_commit": "a" * 40,
                "targets": [proof.TARGET], "mode": mode, "target_platform": "linux",
                "source_worktree_status": "", "flags": flags,
                "commands": [["g++-13", *flags, "-c", str(i)] for i in range(7)],
                "source_inputs": {"harness:" + proof.FIXTURE: proof.SOURCE_PINS[proof.FIXTURE]}}

    def rows(self):
        # Arbitrary values provide a parser/control witness, never a scientific
        # oracle. Actual baseline/candidate/literal raw traces are replayed too.
        rows = []
        for size, wet, stage, tick, selected in proof.expected_sequence():
            row = {key: 0 for key in proof.FIELDS}
            row.update(size=size, wet=wet, stage=stage, tick=tick, selected_cores=list(selected))
            rows.append(row)
        return rows

    def raw(self, rows):
        return ("\n".join(json.dumps(row) for row in rows) + "\n").encode()

    def test_actual_provider_route_and_manual_source_join(self):
        env = self.environment()
        proof.validate_route("a" * 40, env)
        env.update(GITHUB_EVENT_NAME="workflow_dispatch", GITHUB_REF="refs/heads/" + proof.PRINCIPAL_BRANCH)
        proof.validate_route("a" * 40, env)

    def test_forged_source_branch_event_and_repository_refused(self):
        for key, value in (("GITHUB_SHA", "b" * 40), ("GITHUB_REF", "refs/heads/main"),
                           ("GITHUB_EVENT_NAME", "pull_request"), ("GITHUB_REPOSITORY", "other/repo")):
            env = self.environment(); env[key] = value
            with self.subTest(key=key), self.assertRaises(RuntimeError):
                proof.validate_route("a" * 40, env)
        with self.assertRaises(RuntimeError):
            proof.validate_route("abcdef", self.environment())

    def test_metadata_gets_only_remaining_snapshot_deadline(self):
        with mock.patch.object(proof.time, "monotonic", return_value=100.0):
            with self.assertRaises(RuntimeError): proof.remaining(100.0)
            with mock.patch.object(proof.subprocess, "check_output", return_value=b"source\n") as run:
                self.assertEqual(proof.git(110.0, "rev-parse", "HEAD"), "source")
                self.assertEqual(run.call_args.kwargs["timeout"], 10.0)
        with mock.patch.object(proof.time, "monotonic", side_effect=(100.0, 111.0)):
            with mock.patch.object(proof.subprocess, "check_output", return_value=b"late\n"):
                with self.assertRaises(RuntimeError): proof.git(110.0, "rev-parse", "HEAD")

    def test_each_original_build_mode_and_instrumentation(self):
        for mode in ("normal", "column-literal", "asan", "tsan"):
            proof.validate_build(self.manifest(mode), "a" * 40, mode)

    def test_production_sanitizers_must_not_run_literal_path(self):
        for mode in ("asan", "tsan"):
            m = self.manifest(mode); m["flags"] = [*m["flags"], "-DCYBERSAND_WAVE_VERIFY_NOWET"]
            with self.subTest(mode=mode), self.assertRaises(RuntimeError):
                proof.validate_build(m, "a" * 40, mode)

    def test_missing_sanitizer_or_hidden_compiler_flag_refused(self):
        for mode in ("asan", "tsan"):
            m = self.manifest(mode)
            m["flags"] = [flag for flag in m["flags"] if not flag.startswith("-fsanitize=")]
            with self.subTest(mode=mode), self.assertRaises(RuntimeError):
                proof.validate_build(m, "a" * 40, mode)
        m = self.manifest("normal"); m["commands"][3] = ["g++-13", "-ffast-math", *m["commands"][3][1:]]
        with self.assertRaises(RuntimeError): proof.validate_build(m, "a" * 40, "normal")

    def test_missing_core_wrong_fixture_identity_and_dirty_build_refused(self):
        for key, value in (("commands", self.manifest("normal")["commands"][:-1]),
                           ("source_commit", "b" * 40), ("harness_commit", "b" * 40),
                           ("source_worktree_status", " M native/src/world.cpp"),
                           ("targets", ["test_wave_spill"]), ("status", "failed")):
            m = self.manifest("normal"); m[key] = value
            with self.subTest(key=key), self.assertRaises(RuntimeError):
                proof.validate_build(m, "a" * 40, "normal")
        m = self.manifest("normal"); m["source_inputs"]["harness:" + proof.FIXTURE] = "0" * 64
        with self.assertRaises(RuntimeError): proof.validate_build(m, "a" * 40, "normal")

    def test_population_parser_has_no_scientific_golden_override(self):
        rows = self.rows()
        self.assertEqual(len(proof.population(self.raw(rows), b"", 0)), 1264)
        rows[500]["physical"] = 2 ** 64 - 1
        self.assertEqual(proof.population(self.raw(rows), b"", 0)[500]["physical"], 2 ** 64 - 1)

    def test_timeout_failure_and_sanitizer_stderr_refused(self):
        raw = self.raw(self.rows())
        for code in (1, 124, 137):
            with self.subTest(code=code), self.assertRaises(RuntimeError): proof.population(raw, b"", code)
        with self.assertRaises(RuntimeError): proof.population(raw, b"ThreadSanitizer warning\n", 0)

    def test_early_external_kill_is_not_a_watchdog_timeout(self):
        early = proof.termination(137, 202.8, 3600)
        self.assertFalse(early["timed_out"])
        self.assertFalse(early["natural_completion"])
        self.assertEqual(early["termination"], "external_kill_or_signal")
        for code, elapsed in ((124, 600.0), (137, 610.0)):
            actual = proof.termination(code, elapsed, 600)
            self.assertTrue(actual["timed_out"])
            self.assertFalse(actual["natural_completion"])
        self.assertTrue(proof.termination(0, 100.0, 600)["natural_completion"])
        for code in (1, -9):
            actual = proof.termination(code, 100.0, 600)
            self.assertFalse(actual["timed_out"])
            self.assertFalse(actual["natural_completion"])

    def test_missing_extra_or_reordered_rows_refused(self):
        rows = self.rows()
        for bad in (rows[:-1], rows + rows[:1], [rows[1], rows[0], *rows[2:]]):
            with self.assertRaises(RuntimeError): proof.population(self.raw(bad), b"", 0)

    def test_wrong_original_ticks_or_partial_selection_refused(self):
        for field, value in (("tick", 999), ("selected_cores", [0, 0, 0, 0]), ("stage", "made-up")):
            rows = self.rows(); rows[42][field] = value
            with self.subTest(field=field), self.assertRaises(RuntimeError): proof.population(self.raw(rows), b"", 0)

    def test_bool_float_extra_missing_and_negative_fields_refused(self):
        for field, value in (("tick", True), ("physical", 0.0), ("state", -1),
                             ("water", -1), ("selected_cores", [True, 0, 0, 0])):
            rows = self.rows(); rows[0][field] = value
            with self.subTest(field=field), self.assertRaises(RuntimeError): proof.population(self.raw(rows), b"", 0)
        for change in ("extra", "missing"):
            rows = self.rows()
            if change == "extra": rows[0]["invented"] = 1
            else: del rows[0]["physical"]
            with self.assertRaises(RuntimeError): proof.population(self.raw(rows), b"", 0)

    def test_duplicate_and_nonfinite_json_fields_refused(self):
        raw = self.raw(self.rows())
        with self.assertRaises(RuntimeError): proof.population(raw.replace(b'"tick": 0', b'"tick": 0, "tick": 1', 1), b"", 0)
        with self.assertRaises(RuntimeError): proof.population(raw.replace(b'"tick": 0', b'"tick": NaN', 1), b"", 0)

    def test_literal_mode_keeps_all_existing_modes_and_one_explicit_macro(self):
        path = proof.ROOT / "tools/simulation_qualification/build.py"
        spec = importlib.util.spec_from_file_location("column_source_builder", path)
        builder = importlib.util.module_from_spec(spec); spec.loader.exec_module(builder)
        self.assertEqual(builder.verification_defines("column-literal"), ["CYBERSAND_WAVE_VERIFY_NOWET"])
        self.assertEqual(builder.verification_defines("normal"), [])
        self.assertNotIn("CYBERSAND_WAVE_VERIFY_NOWET", builder.verification_defines("asan"))
        self.assertNotIn("CYBERSAND_WAVE_VERIFY_NOWET", builder.verification_defines("tsan"))
        self.assertIn("CYBERSAND_WAVE_VERIFY_NOWET", builder.verification_defines("verify"))
        self.assertIn(proof.TARGET, builder.TARGETS)
        result = subprocess.run([sys.executable, str(path), "--mode", "column-literal", "--out", "/unused",
                                 "--targets", "test_wave_spill"], capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn(b"column-literal is restricted", result.stderr)


if __name__ == "__main__":
    unittest.main()
