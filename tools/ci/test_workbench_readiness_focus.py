"""Population and refusal controls for the preserved seven-run readiness scope."""
from collections import Counter
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import run_workbench_readiness_focus as subject


class ReadinessPopulation(unittest.TestCase):
    def test_original_six_survive_both_orders_and_lifecycle_is_additional(self):
        for branch in subject.SUCCESSOR_BRANCHES:
            for tracing in (False, True):
                plan, successor = subject.build_plan(branch, tracing)
                self.assertTrue(successor)
                self.assertEqual(Counter(row["fixture"] for row in plan),
                                 {"session": 3, "paint": 3, "lifecycle": 1})
                self.assertEqual(plan[-1]["fixture"], "lifecycle")
                self.assertTrue(all(row["status"] == "not_executed" for row in plan))
                for repeat in range(1, 4):
                    pair = [row["fixture"] for row in plan if row["repeat"] == repeat
                            and row["fixture"] != "lifecycle"]
                    self.assertEqual(pair, ["paint", "session"] if (repeat + int(tracing)) % 2 == 0
                                     else ["session", "paint"])
        baseline, successor = subject.build_plan("research/workbench-request-readiness-baseline-001", False)
        self.assertFalse(successor)
        self.assertEqual(len(baseline), 6)
        predecessor, successor = subject.build_plan("research/windows-application-reliability-003", False)
        self.assertFalse(successor)
        self.assertEqual(len(predecessor), 7)
        with self.assertRaisesRegex(ValueError, "refusing to omit lifecycle"):
            subject.build_plan("main", False)

    def test_tail_runtime_or_external_build_drift_is_not_hidden_by_source_inventory(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            engine = root / "Godot_console.exe"
            actual_engine = root / "Godot.exe"
            native, rapier = root / "native.dll", root / "rapier.dll"
            manifest, custody = root / "build.json", root / "custody.json"
            files = (engine, actual_engine, native, rapier, manifest, custody)
            for path in files:
                path.write_bytes(("synthetic " + path.name).encode())
            with mock.patch.object(subject.sessions.regressions, "runtime_paths", return_value=(native, rapier)):
                before = subject.runtime_inputs(engine, manifest, custody, "win32")
                self.assertEqual(set(before), {str(path.resolve()) for path in files})
                for path in files:
                    original = path.read_bytes()
                    path.write_bytes(original + b"changed after final session")
                    after = subject.runtime_inputs(engine, manifest, custody, "win32")
                    self.assertNotEqual(after, before, path.name)
                    self.assertNotEqual(after[str(path.resolve())], before[str(path.resolve())])
                    path.write_bytes(original)
                self.assertEqual(subject.runtime_inputs(engine, manifest, custody, "win32"), before)

    def test_old_counts_errors_signals_and_duplicate_footers_cannot_pass(self):
        good = "MICROSCENARIO_WORKBENCH_LIFECYCLE: 26 assertions; 0 failures\n"
        passed = {"exit_code": 0, "timed_out": False}
        self.assertEqual(subject.lifecycle_completion(good, passed, 26), {"count": 26, "failures": 0})
        for text in ("", good.replace("26", "15"), good.replace("26", "19"),
                     good.replace("0 failures", "1 failures"), good + good, "ERROR: lifetime\n" + good):
            with self.subTest(text=text), self.assertRaises(ValueError):
                subject.lifecycle_completion(text, passed, 26)
        for result in ({"exit_code": -11}, {"exit_code": 3221225477}, {"exit_code": False},
                       {"exit_code": 0, "timed_out": True}):
            with self.subTest(result=result), self.assertRaises(ValueError):
                subject.lifecycle_completion(good, result, 26)

    def test_candidate_requires_both_manifest_and_complete_custody(self):
        self.assertIsNone(subject.candidate_native(None, None, "a" * 40))
        for paths in ((Path("manifest.json"), None), (None, Path("custody.json"))):
            with self.assertRaisesRegex(ValueError, "complete input custody"):
                subject.candidate_native(*paths, "a" * 40)

    def test_ergonomics_profiles_replace_all_inherited_owner_directories(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            inherited = {key: str(root / "owner" / key) for key in subject.sessions.PROFILE_VARIABLES}
            with mock.patch.dict(subject.os.environ, inherited):
                environment = subject.c.environment(subject.ROOT, root / "profile",
                    source_identity={"source_commit": "a" * 40})
            for key in subject.sessions.PROFILE_VARIABLES:
                self.assertNotEqual(environment[key], inherited[key])
                self.assertTrue(Path(environment[key]).is_relative_to(root / "profile"))
                self.assertTrue(Path(environment[key]).is_dir())
            self.assertFalse((root / "owner").exists())


if __name__ == "__main__":
    unittest.main()
