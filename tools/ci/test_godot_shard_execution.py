"""Overlapping execution and rerun reuse, with small synthetic children instead of the engine."""

import copy
import io
import json
import os
from contextlib import redirect_stdout
from pathlib import Path
import sys
import tempfile
import time
import unittest
from unittest import mock

import _architecture_campaign_context as architecture_context
import godot_scheduling as scheduling
import godot_shard_resume as resume
import run_godot_regressions as runner

WAIT_FOR_PEER = """
import pathlib, sys, time
mine, peer = map(pathlib.Path, sys.argv[1:])
mine.touch()
end = time.monotonic() + 20
while not peer.exists():
    if time.monotonic() > end: raise SystemExit(3)
    time.sleep(.01)
"""


class Fixture(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        self.programs = {}
        for patch in (mock.patch.object(runner, "case_command", side_effect=lambda _godot, case, *_: self.programs[case.name]),
                      mock.patch.dict(os.environ, {"CYBERSAND_SOURCE_REVISION": "a" * 40})):
            patch.start()
            self.addCleanup(patch.stop)

    def case(self, name, program="print('ok')", *arguments, lanes=1.0, weight=1.0):
        self.programs[name] = [sys.executable, "-c", program, *map(str, arguments)]
        return runner.Case(name, (), 60, weight, lanes=lanes)

    def run_cases(self, cases, *, output=None, lanes=4, attempt="1", previous=None, prepare=None):
        output = output or self.root / ("attempt-" + attempt)
        output.mkdir()
        report = {"identity": {"run_id": "7", "run_attempt": attempt, "source_sha": "a" * 40, "tested_inputs": {"x": "1"}},
                  "assigned_cases": [case.name for case in cases], "completed": False,
                  "results": [{"name": "import", "role": "preflight", "status": "passed"}]}
        text = io.StringIO()
        with redirect_stdout(text):
            reuse = resume.load(previous, output, "linux", report, architecture_context.scheduling_units(cases))
            if reuse:
                reuse.publish(prepare(output) if prepare else {})
            finished = runner.execute_assigned("godot", output, report, output / "timings.json", cases, {},
                scheduling.ExecutionBudget(), reused=reuse.rows if reuse else {}, lanes=lanes)
        report["completed"] = finished
        report["status"] = "passed" if all(row["status"] == "passed" for row in report["results"]) else "failed"
        runner.write_json(output / "timings.json", report)
        return report, output, text.getvalue()


class OverlapTests(Fixture):
    def test_cases_really_overlap_and_results_keep_source_order(self):
        # Each child succeeds only while the other one is running.
        cases = [self.case("test_first", WAIT_FOR_PEER, self.root / "a", self.root / "b"),
                 self.case("test_second", WAIT_FOR_PEER, self.root / "b", self.root / "a", weight=9.0)]
        report, _output, _text = self.run_cases(cases)
        self.assertEqual([row["name"] for row in report["results"]], ["import", "test_first", "test_second"])
        self.assertEqual({row["status"] for row in report["results"]}, {"passed"})
        self.assertTrue(all(row["overlapped"] for row in report["results"][1:]))

    def test_a_case_without_lanes_never_overlaps(self):
        log = "import pathlib,sys,time; p=pathlib.Path(sys.argv[1]); assert not list(p.glob('*.live')); " \
              "m=p/(sys.argv[2]+'.live'); m.touch(); time.sleep(.2); m.unlink()"
        cases = [self.case(f"test_{index}", log, self.root, index, lanes=0.0) for index in range(3)]
        report, _output, _text = self.run_cases(cases)
        self.assertEqual([row["status"] for row in report["results"][1:]], ["passed"] * 3)
        self.assertFalse(any("overlapped" in row for row in report["results"]))

    def test_lane_budget_bounds_the_overlap(self):
        # Three lanes plus two do not fit in four, so the second waits for the first.
        program = "import pathlib,sys,time; p=pathlib.Path(sys.argv[1]); assert not p.exists(); p.touch(); time.sleep(.3); p.unlink()"
        cases = [self.case("test_wide", program, self.root / "busy", lanes=3.0),
                 self.case("test_other", program, self.root / "busy", lanes=2.0)]
        report, _output, _text = self.run_cases(cases)
        self.assertEqual({row["status"] for row in report["results"]}, {"passed"})

    def test_failure_caused_by_overlap_is_decided_alone_and_reported(self):
        flaky = "import pathlib,sys; p=pathlib.Path(sys.argv[1]); first=not p.exists(); p.touch(); print('ERROR: busy' if first else 'ok'); sys.exit(first)"
        cases = [self.case("test_flaky", flaky, self.root / "seen"), self.case("test_good"),
                 self.case("test_broken", "print('ERROR: always'); raise SystemExit(1)")]
        report, output, text = self.run_cases(cases)
        rows = {row["name"]: row for row in report["results"]}
        self.assertEqual(rows["test_flaky"]["status"], "passed")
        self.assertEqual(rows["test_flaky"]["overlapped_attempt"]["first_error"], "ERROR: busy")
        self.assertIn("busy", (output / "test_flaky.overlapped.log").read_text())
        self.assertNotIn("busy", (output / "test_flaky.log").read_text())
        # A real failure fails both ways and is annotated once, as soon as it is decided.
        self.assertEqual((rows["test_broken"]["status"], rows["test_broken"]["returncode"]), ("failed", 1))
        self.assertEqual(text.count("::error title=Godot case failed::test_broken"), 1)
        self.assertNotIn("::error title=Godot case failed::test_flaky", text)
        summary = runner.failure_summary(report, output)
        self.assertIn("passed only when run alone", summary)
        self.assertIn("| test_broken | failed | 1 | ERROR: always |", summary)

    def test_large_logs_stay_in_evidence_but_not_on_the_console(self):
        size = runner.CONSOLE_CHARACTERS * 3
        report, output, text = self.run_cases([self.case("test_loud", f"print('x' * {size})")])
        self.assertGreater((output / "test_loud.log").stat().st_size, size)
        self.assertLess(len(text), runner.CONSOLE_CHARACTERS * 1.1)
        self.assertIn("only in the retained log", text)


class ReuseTests(Fixture):
    def failed_shard(self):
        self.cases = [self.case("test_slow", "import time; print('executed'); time.sleep(.1)"),
                      self.case("test_fixed", "raise SystemExit(1)"), self.case("test_quick", lanes=0.0)]
        return self.run_cases(self.cases)

    def test_rerun_executes_only_what_did_not_pass_and_reader_accepts_it(self):
        _report, previous, _text = self.failed_shard()
        self.programs["test_fixed"] = [sys.executable, "-c", "print('ok')"]
        self.programs["test_slow"] = self.programs["test_quick"] = [sys.executable, "-c", "raise SystemExit(9)"]
        report, output, text = self.run_cases(self.cases, attempt="2", previous=previous)
        self.assertEqual(report["status"], "passed")
        self.assertIn("Reusing 2 passed cases from attempt 1; executing 1", text)
        self.assertEqual(resume.verify("linux", report, output), ["test_slow", "test_quick"])
        self.assertEqual((output / "test_slow.log").read_bytes(), (previous / "test_slow.log").read_bytes())
        self.assertFalse((output / (resume.RETAINED + ".partial")).exists())
        # A third attempt still traces each row to the attempt that executed it.
        third, last, _text = self.run_cases(self.cases, attempt="3", previous=output)
        self.assertEqual([row.get(resume.KEY) for row in third["results"][1:]], [1, 2, 1])
        self.assertEqual(len(resume.verify("linux", third, last)), 3)

    def test_changed_source_assignment_or_attempt_runs_everything(self):
        _report, previous, _text = self.failed_shard()
        original = json.loads((previous / "timings.json").read_text())
        for index, change in enumerate((lambda r: r["identity"].update(source_sha="b" * 40),
                                        lambda r: r["identity"]["tested_inputs"].update(x="2"),
                                        lambda r: r["assigned_cases"].pop(),
                                        lambda r: r["identity"].update(run_id="8"),
                                        lambda r: r["identity"].update(run_attempt="2"),
                                        lambda r: r["identity"].pop("run_attempt"))):
            altered = copy.deepcopy(original)
            change(altered)
            (previous / "timings.json").write_text(json.dumps(altered))
            with self.subTest(index=index):
                report, _output, text = self.run_cases(self.cases, attempt="2", previous=previous,
                                                       output=self.root / f"changed-{index}")
                self.assertIn("Running every assigned case", text)
                self.assertFalse(any(resume.KEY in row for row in report["results"]))

    def test_altered_or_failing_evidence_is_executed_again(self):
        _report, previous, _text = self.failed_shard()
        (previous / "test_slow.log").write_text("edited")
        report, _output, text = self.run_cases(self.cases, attempt="2", previous=previous)
        self.assertIn("Reusing 1 passed cases", text)
        self.assertNotIn(resume.KEY, report["results"][1])

    def test_reader_refuses_forged_reuse(self):
        _report, previous, _text = self.failed_shard()
        report, output, _text = self.run_cases(self.cases, attempt="2", previous=previous)
        rows = lambda value: {row["name"]: row for row in value["results"]}
        for change in (lambda r: rows(r)["test_slow"].update(seconds=0), lambda r: rows(r)["test_slow"].update({resume.KEY: 2}),
                       lambda r: rows(r)["test_slow"].update({resume.KEY: True}), lambda r: rows(r)["test_fixed"].update({resume.KEY: 1}),
                       lambda r: r["identity"].update(source_sha="b" * 40)):
            altered = copy.deepcopy(report)
            change(altered)
            with self.assertRaises(ValueError):
                resume.verify("linux", altered, output)
        (output / resume.RETAINED / "attempt-1.json").unlink()
        with self.assertRaisesRegex(ValueError, "Missing original receipt"):
            resume.verify("linux", report, output)

    def test_linked_cases_move_together_and_stale_files_never_reach_a_rerun_producer(self):
        names = ("test_batch_lab_provider", "test_batch_lab_workbench")
        cases = [self.case(names[0], lanes=0.0), self.case(names[1], "raise SystemExit(1)", lanes=0.0), self.case("test_other")]
        _report, previous, _text = self.run_cases(cases)
        stale = previous / "architecture-context/batch/start.json"
        kept = previous / "architecture-context/other/start.json"
        for path in (stale, kept):
            path.parent.mkdir(parents=True)
            path.write_text("old")

        def prepare(output):
            directory = output / "architecture-context/batch"
            directory.mkdir(parents=True)
            return {names[0]: {"EVIDENCE": str(directory)}}
        report, output, _text = self.run_cases(cases, attempt="2", previous=previous, prepare=prepare)
        self.assertEqual([resume.KEY in row for row in report["results"][1:]], [False, False, True])
        self.assertFalse((output / "architecture-context/batch/start.json").exists())
        self.assertTrue((output / "architecture-context/other/start.json").exists())


class ShaderCacheTests(Fixture):
    def test_compiled_programs_are_shared_but_settings_are_not(self):
        store = self.root / "store"
        program = ("import os,pathlib,sys; b=pathlib.Path(os.environ['APPDATA'])/'Godot' if os.name=='nt' else pathlib.Path(os.environ['XDG_DATA_HOME'])/'godot';"
                   "d=b/'app_userdata'/sys.argv[1]; f=d/'shader_cache/Canvas/a.cache'; s=d/'settings.json';"
                   "print('WARM' if f.exists() else 'COLD', s.exists()); f.parent.mkdir(parents=True,exist_ok=True); f.write_bytes(b'x'); s.write_text('{}')")
        name = "Cyber Sand Reference Sandbox"
        cases = [runner.replace(self.case(f"test_{key}", program, name, lanes=0.0), requires_display=True) for key in ("one", "two")]
        with mock.patch.dict(os.environ, {runner.SHADER_CACHE_VARIABLE: str(store)}):
            _report, output, _text = self.run_cases(cases)
        self.assertEqual([(output / f"test_{key}.log").read_text().strip() for key in ("one", "two")], ["COLD False", "WARM False"])
        _report, output, _text = self.run_cases(cases, output=self.root / "off")
        self.assertEqual((output / "test_two.log").read_text().strip(), "COLD False")


if __name__ == "__main__":
    unittest.main()
