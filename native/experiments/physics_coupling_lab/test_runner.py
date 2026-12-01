#!/usr/bin/env python3
"""Evidence-reader regressions; stdlib only, no native compiler required.

The subprocess fixtures stand in for already-completed native processes. The
actual runner parses their JSONL, checks completeness, compares repeats, writes
its receipt and returns its process status. No production or lane source is
modified, and all fixture outputs are confined to temporary directories.

Run from any directory:
    python3 path/to/physics_coupling_lab/test_runner.py -v
"""
from __future__ import annotations

import contextlib
import copy
import importlib.util
import io
import json
import math
from pathlib import Path
import tempfile
import unittest
from unittest import mock


SPEC = importlib.util.spec_from_file_location(
    "physics_coupling_lab_runner_under_test", Path(__file__).with_name("run.py"))
assert SPEC is not None and SPEC.loader is not None
RUNNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(RUNNER)


def summary(dialect: str = "type") -> dict:
    if dialect == "type":
        return {"type": "summary", "lane": "fixture", "pass": True, "checks": 7}
    return {"kind": "summary", "lane": "fixture", "passed": True, "assertions": 7}


def jsonl(rows: list[dict]) -> str:
    return "".join(json.dumps(row, allow_nan=False) + "\n" for row in rows)


class RunnerFixture(unittest.TestCase):
    def execute(self, outputs: list[str], *, sanitize: bool = False,
                exit_codes: list[int] | None = None) -> tuple[int, dict, list[dict]]:
        """Run the real CLI reader against controlled process transcripts."""
        executions: list[dict] = []
        exit_codes = exit_codes or [0] * len(outputs)
        self.assertEqual(len(outputs), len(exit_codes))
        compiler = "/fixture/cxx"
        with tempfile.TemporaryDirectory(prefix="coupling-reader-test-") as directory:
            root = Path(directory)
            out = root / "receipt"
            command_line = [str(RUNNER.__file__), "--lanes", "reactive", "--out", str(out),
                            "--build", str(root / "build"), "--repeat", str(len(outputs)),
                            "--jobs", "1"]
            if sanitize:
                command_line.append("--sanitize")

            def process(command: list[str], log: Path, timeout: float,
                        env: dict[str, str] | None = None) -> dict:
                if command[0] == compiler:
                    # main() hashes the linked artifact before executing it.
                    Path(command[-1]).write_bytes(b"reader fixture: not a native executable\n")
                    stdout, code = "", 0
                else:
                    index = len(executions)
                    self.assertLess(index, len(outputs), "unexpected extra specimen execution")
                    stdout, code = outputs[index], exit_codes[index]
                    executions.append({"command": command[:], "env": dict(env or {})})
                log.write_text(stdout)
                return {"command": command, "exit_code": code, "timed_out": False,
                        "elapsed_s": 0.001, "stdout": stdout, "stderr": "",
                        "log_sha256": RUNNER.digest(log)}

            # Only compilation/process launching and repository labels are
            # substituted. JSON parsing, source inventory, semantic comparison,
            # completeness, artifact hashing and receipt writing remain real.
            with mock.patch.object(RUNNER, "CORE", []), \
                    mock.patch.object(RUNNER, "core_inputs", return_value=[]), \
                    mock.patch.object(RUNNER.shutil, "which", return_value=compiler), \
                    mock.patch.object(RUNNER.subprocess, "check_output", return_value="fixture C++20 compiler\n"), \
                    mock.patch.object(RUNNER, "git", return_value="reader-test-fixture"), \
                    mock.patch.object(RUNNER, "run_process", side_effect=process), \
                    mock.patch.object(RUNNER.sys, "argv", command_line), \
                    contextlib.redirect_stdout(io.StringIO()), \
                    contextlib.redirect_stderr(io.StringIO()):
                status = RUNNER.main()
            receipt = json.loads((out / "receipt.json").read_text())
        self.assertEqual(len(executions), len(outputs))
        return status, receipt, executions


class DeterminismTests(RunnerFixture):
    # Audited against the actual four C++ lanes, not a suffix/prefix heuristic.
    TIMINGS_BY_LANE = {
        "contract": ("us_p50", "us_p95", "us_max"),
        "granular": ("median_us", "p95_us", "coupling_us", "coupling_mean_us", "world_tick_mean_us"),
        "fluids": ("p50_us_batch", "p95_us_batch", "p50_us_body"),
        "reactive": ("median_us", "p95_us"),
        "process": ("elapsed_s",),
    }

    def test_actual_timing_keys_only_may_differ(self) -> None:
        for lane, keys in self.TIMINGS_BY_LANE.items():
            for key in keys:
                with self.subTest(lane=lane, key=key):
                    a = [{"kind": "benchmark", "lane": lane, "probes_total": 64, key: 1.0}]
                    b = [{"kind": "benchmark", "lane": lane, "probes_total": 64, key: 999.0}]
                    self.assertEqual(RUNNER.semantic_rows(a), RUNNER.semantic_rows(b))
                    self.assertEqual(RUNNER.semantic_rows(a),
                                     [{"kind": "benchmark", "lane": lane, "probes_total": 64}])

    def test_benchmark_work_and_results_are_not_discarded(self) -> None:
        original = {"kind": "benchmark", "lane": "reactive", "bodies": 64,
                    "probes_total": 81920, "affected_cells_total": 81920,
                    "impulse_sink_x": -1920.805518, "median_us": 66.468}
        for key, value in (("bodies", 0), ("probes_total", 0),
                           ("affected_cells_total", 0), ("impulse_sink_x", 12345)):
            with self.subTest(key=key):
                changed = dict(original, **{key: value})
                self.assertNotEqual(RUNNER.semantic_rows([original]), RUNNER.semantic_rows([changed]))
                status, receipt, _ = self.execute([
                    jsonl([original, summary("kind")]), jsonl([changed, summary("kind")])])
                self.assertEqual(status, 1)
                self.assertFalse(receipt["pass"])
                self.assertFalse(receipt["lanes"]["reactive"]["same_host_semantics_equal"])

    def test_timing_only_changes_pass_the_actual_reader(self) -> None:
        a = [{"type": "benchmark", "benchmark": "fluid-four-sites", "bodies": 64,
              "p50_us_batch": 96.953, "p95_us_batch": 152.705, "p50_us_body": 1.514890625,
              "max_cell_queries_per_body": 128}, summary()]
        b = copy.deepcopy(a)
        for key in self.TIMINGS_BY_LANE["fluids"]:
            b[0][key] *= 7
        status, receipt, _ = self.execute([jsonl(a), jsonl(b)])
        self.assertEqual(status, 0)
        self.assertTrue(receipt["pass"])
        self.assertTrue(receipt["lanes"]["reactive"]["same_host_semantics_equal"])
        # The evidence itself retains original measurements; only the comparison
        # projection removes them.
        runs = receipt["lanes"]["reactive"]["runs"]
        self.assertEqual(runs[0]["rows"], a)
        self.assertEqual(runs[1]["rows"], b)

    def test_unknown_time_like_names_and_nested_results_remain_semantic(self) -> None:
        a = [{"type": "specimen", "unknown_us": 1, "ns_impulse": 2,
              "timing_scope": "native reads", "payload": [{"median_us": 1, "residual": 0}]}]
        before = copy.deepcopy(a)
        cleaned = RUNNER.semantic_rows(a)
        self.assertEqual(a, before, "semantic projection mutated retained evidence")
        self.assertEqual(cleaned, [{"type": "specimen", "unknown_us": 1, "ns_impulse": 2,
                                   "timing_scope": "native reads", "payload": [{"residual": 0}]}])
        for key in ("unknown_us", "ns_impulse", "timing_scope"):
            b = copy.deepcopy(a)
            b[0][key] = "changed"
            self.assertNotEqual(cleaned, RUNNER.semantic_rows(b))
        b = copy.deepcopy(a)
        b[0]["payload"][0]["residual"] = 1
        self.assertNotEqual(cleaned, RUNNER.semantic_rows(b))


class CompletenessTests(RunnerFixture):
    def test_valid_summary_is_accepted_in_both_dialects(self) -> None:
        for dialect in ("type", "kind"):
            with self.subTest(dialect=dialect):
                rows = [summary(dialect)]
                self.assertTrue(RUNNER.complete_rows(rows))
                status, receipt, _ = self.execute([jsonl(rows)])
                self.assertEqual(status, 0)
                self.assertTrue(receipt["pass"])
                self.assertIsNone(receipt["lanes"]["reactive"]["same_host_semantics_equal"],
                                  "one execution cannot establish replay equality")

    def test_incomplete_zero_negative_or_failed_summaries_refuse(self) -> None:
        for dialect, flag, count in (("type", "pass", "checks"),
                                     ("kind", "passed", "assertions")):
            good = summary(dialect)
            absent_flag = {k: v for k, v in good.items() if k != flag}
            absent_count = {k: v for k, v in good.items() if k != count}
            variants = {
                "empty": [], "no-summary": [{dialect: "specimen", "value": 1}],
                "missing-result": [absent_flag], "missing-count": [absent_count],
                "zero-count": [dict(good, **{count: 0})],
                "negative-count": [dict(good, **{count: -1})],
                "failed-summary": [dict(good, **{flag: False})],
                "nonboolean-pass": [dict(good, **{flag: 1})],
            }
            for name, rows in variants.items():
                with self.subTest(dialect=dialect, variant=name):
                    self.assertFalse(RUNNER.complete_rows(rows))
                    status, receipt, _ = self.execute([jsonl(rows)])
                    self.assertEqual(status, 1)
                    self.assertFalse(receipt["pass"])

    def test_duplicate_summaries_refuse_same_and_mixed_dialects(self) -> None:
        for left in ("type", "kind"):
            for right in ("type", "kind"):
                with self.subTest(left=left, right=right):
                    rows = [summary(left), summary(right)]
                    self.assertFalse(RUNNER.complete_rows(rows))
                    status, receipt, _ = self.execute([jsonl(rows)])
                    self.assertEqual(status, 1)
                    self.assertFalse(receipt["pass"])

    def test_success_summary_cannot_hide_a_failed_case_of_either_dialect(self) -> None:
        for dialect in ("type", "kind"):
            for failed in ({"type": "case", "pass": False}, {"kind": "case", "passed": False}):
                with self.subTest(summary_dialect=dialect, failed_case=failed):
                    rows = [failed, summary(dialect)]
                    self.assertFalse(RUNNER.complete_rows(rows))
                    status, receipt, _ = self.execute([jsonl(rows)])
                    self.assertEqual(status, 1)
                    self.assertFalse(receipt["pass"])

    def test_success_json_does_not_override_failed_process_exit(self) -> None:
        status, receipt, _ = self.execute([jsonl([summary()])], exit_codes=[1])
        self.assertEqual(status, 1)
        self.assertFalse(receipt["pass"])
        self.assertEqual(receipt["lanes"]["reactive"]["runs"][0]["exit_code"], 1)


class NonfiniteAndSanitizerTests(RunnerFixture):
    def test_nonfinite_json_is_rejected_even_beside_success_summary(self) -> None:
        for token in ("NaN", "Infinity", "-Infinity"):
            for position in (f'"value":{token}', f'"payload":[0,{{"value":{token}}}]'):
                with self.subTest(token=token, position=position):
                    bad_line = '{"kind":"specimen",' + position + '}\n'
                    with self.assertRaises(ValueError):
                        json.loads(bad_line, parse_constant=RUNNER.reject_nonfinite)
                    status, receipt, _ = self.execute([bad_line + jsonl([summary("kind")])])
                    self.assertEqual(status, 1)
                    self.assertFalse(receipt["pass"])
                    run = receipt["lanes"]["reactive"]["runs"][0]
                    self.assertEqual(run["unparsed_stdout"], [bad_line.rstrip("\n")])
                    self.assertEqual(run["rows"], [summary("kind")])

    def test_nan_string_is_valid_text_and_is_preserved(self) -> None:
        rows = [{"kind": "specimen", "label": "NaN", "value": 0.125}, summary("kind")]
        status, receipt, _ = self.execute([jsonl(rows)])
        self.assertEqual(status, 0)
        self.assertTrue(receipt["pass"])
        self.assertEqual(receipt["lanes"]["reactive"]["runs"][0]["rows"], rows)

    def test_nonfinite_receipt_does_not_replace_existing_valid_evidence(self) -> None:
        with tempfile.TemporaryDirectory(prefix="coupling-json-test-") as directory:
            path = Path(directory) / "receipt.json"
            RUNNER.json_write(path, {"pass": False, "reason": "retained original"})
            before = path.read_bytes()
            for value in (math.nan, math.inf, -math.inf):
                with self.subTest(value=value), self.assertRaises(ValueError):
                    RUNNER.json_write(path, {"pass": True, "value": value})
                self.assertEqual(path.read_bytes(), before)

    def test_sanitizer_mode_enforces_and_records_fail_fast_runtime(self) -> None:
        with mock.patch.dict(RUNNER.os.environ, {"UBSAN_OPTIONS": "halt_on_error=0"}):
            status, receipt, executions = self.execute([jsonl([summary()])], sanitize=True)
        self.assertEqual(status, 0)
        self.assertTrue(receipt["sanitizers"])
        self.assertIn("-fno-sanitize-recover=all", receipt["compiler"]["flags"])
        options = receipt["sanitizer_runtime_options"]
        self.assertEqual(options["UBSAN_OPTIONS"], "halt_on_error=1:print_stacktrace=1")
        self.assertEqual(executions[0]["env"]["UBSAN_OPTIONS"], options["UBSAN_OPTIONS"])
        self.assertEqual(executions[0]["env"]["ASAN_OPTIONS"], options["ASAN_OPTIONS"])


if __name__ == "__main__":
    unittest.main()
