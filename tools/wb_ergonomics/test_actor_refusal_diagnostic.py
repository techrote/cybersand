"""Pure reader guards; these synthetic rows are not application evidence."""
import contextlib
import io
import json
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch

import actor_refusal_diagnostic as diagnostic
import common
import qualification_maintenance as original


class ReaderGuards(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.source = Path(self.temp.name) / "source"
        self.output = Path(self.temp.name) / "output"
        self.location = self.output / diagnostic.CASE[0]
        self.location.mkdir(parents=True)
        self.script = self.source / "godot/tests" / diagnostic.CASE[1]
        self.script.parent.mkdir(parents=True)
        self.script.write_text("synthetic reader input, never executed\n")
        policy = self.source / "godot/tests/support/ci_execution_policy.json"
        policy.parent.mkdir()
        policy.write_text(json.dumps({"watchdogs": {"operation_seconds": 300}}))
        self.engine = self.source / "synthetic-engine"
        self.engine.write_bytes(b"not an executable; reader-only fixture")
        self.identity = {"source_commit": "a" * 40, "source_tree": "b" * 40}
        self.args = SimpleNamespace(source=self.source, engine=self.engine, output=self.output,
                                    expected_source="a" * 40, expected_tree="b" * 40)
        self.summary = {"checks": 92, "failures": [], "headless": False,
                        "phases": [{"passed": True} for _ in range(5)] + [{
                            "label": "accepted live paint and independent NPC progression", "passed": True,
                            "requested_rapier_ticks": 12, "native_ticks": 11, "rapier_ticks": 12}]}
        self.trace = {"trace": {"capacity": 16384, "dropped": 0, "events": [{"kind": "synthetic"}]}}
        (self.output / "import.log").write_text("reader-only synthetic import\n")
        self.record = {"schema": diagnostic.SCHEMA, "scope": diagnostic.SCOPE, "whole_b_admission": False,
                       "population": [diagnostic.CASE[0]], "source": self.identity,
                       "import_seconds": 300, "process_seconds": 900, "phase_seconds": 300,
                       "runtime": {"synthetic": True},
                       "engine": {"version": common.VERSION, "sha256": common.digest(self.engine)},
                       "import": {"exit_code": 0, "timed_out": False, "log_sha256": common.digest(self.output / "import.log")},
                       "script": "godot/tests/" + diagnostic.CASE[1], "script_sha256": common.digest(self.script),
                       "case_outcome": "natural-pass",
                       "process": {"exit_code": 0, "timed_out": False,
                           "argv": common.engine_flags(self.engine, self.source) + ["--script", "res://tests/" + diagnostic.CASE[1],
                                    "--", "--wb-evidence=" + str(self.location)]}}
        for item in (patch.object(common, "identity", return_value=self.identity),
                     patch.object(common, "runtime", return_value={"synthetic": True}),
                     patch.object(diagnostic, "original_modules", return_value=(common, original))):
            item.start()
            self.addCleanup(item.stop)

    def write(self):
        log = self.location / "process.log"
        log.write_text(diagnostic.CASE[2] + " " + json.dumps(self.summary) + "\nWB_ACTOR_REFUSAL_DIAGNOSTIC " + json.dumps(self.trace) + "\n")
        self.record["process"]["log_sha256"] = common.digest(log)
        common.write_json(self.output / "attempt.json", self.record)

    def replay(self):
        self.write()
        with contextlib.redirect_stdout(io.StringIO()):
            return diagnostic.replay(self.args)

    def test_original_reader_accepts_complete_case_only(self):
        self.assertEqual(self.replay(), 0)
        result = json.loads((self.output / "replay.json").read_bytes())
        self.assertTrue(result["original_case_passed"])
        self.assertFalse(result["whole_b_admission"])

    def test_changed_source_is_refused(self):
        self.args.expected_source = "c" * 40
        self.assertEqual(self.replay(), 1)

    def test_native_stall_footer_remains_a_failure(self):
        self.summary["failures"] = ["coupled cellular owner advanced the requested interval"]
        self.summary["phases"][-1].update(native_ticks=0, rapier_ticks=0, passed=False)
        self.record["process"]["exit_code"] = 1
        self.record["case_outcome"] = "natural-failure"
        self.assertEqual(self.replay(), 1)
        result = json.loads((self.output / "replay.json").read_bytes())
        self.assertTrue(result["raw_result_replayed"])
        self.assertEqual(result["original_summary"], self.summary)
        self.assertEqual(result["diagnostic_receipts"], [self.trace])

    def test_timeout_is_not_a_natural_pass(self):
        self.record["process"]["timed_out"] = True
        self.assertEqual(self.replay(), 1)

    def test_headless_is_not_graphical_evidence(self):
        self.summary["headless"] = True
        self.assertEqual(self.replay(), 1)

    def test_missing_phase_is_refused(self):
        self.summary["phases"].pop()
        self.assertEqual(self.replay(), 1)

    def test_dropped_trace_is_refused(self):
        self.trace["trace"]["dropped"] = 1
        self.assertEqual(self.replay(), 1)

    def test_changed_original_log_is_refused(self):
        self.write()
        (self.location / "process.log").write_text("replaced\n")
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(diagnostic.replay(self.args), 1)


if __name__ == "__main__":
    unittest.main()
