"""Original M5 input custody controls, independent of scientific acceptance."""
from collections import Counter
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import m5_original_context as subject
import run_godot_regressions as runner


class OriginalPopulationTests(unittest.TestCase):
    def test_complete_population_and_original_execution_parameters_survive_discovery(self):
        rows = subject.population()
        self.assertEqual(len(rows), 405)
        self.assertEqual(len({fixture["case_id"] for fixture, _ in rows}), 405)
        self.assertEqual({fixture["native_intervals"] for fixture, _ in rows}, {120})
        self.assertEqual({fixture["segments_per_interval"] for fixture, _ in rows}, {1, 2, 4, 8, 16})
        self.assertEqual({fixture["native_workers"] for fixture, _ in rows}, {1, 2, 4, 6})
        self.assertTrue(all(hashlib.sha256(subject.canonical(f)).hexdigest() == d for f, d in rows))
        for platform in ("linux", "win32"):
            cases = [case for case in runner.discover_cases(platform=platform)
                     if subject.registered(case.name)]
            self.assertEqual(Counter(subject.route(case.name)[0] for case in cases),
                             {"full": 405, "compact": 405, "debris": 405})
            self.assertEqual(len({case.name for case in cases}), 1215)
            for case in cases:
                lane, _ = subject.route(case.name)
                self.assertEqual(case.timeout, 240)
                self.assertIn("res://tests/" + subject.STEMS[lane] + ".gd", case.flags)
                self.assertEqual(case.flags[-2:], ("--", "--rapier-production-owned"))
        for bad in ("test_object_shard_original_exact_full", "test_object_shard_original_exact_full_case0000",
                    "test_object_shard_original_exact_full_case0406", "test_object_shard_original_exact_full_case0001-extra"):
            self.assertFalse(subject.registered(bad))

    def test_context_uses_distinct_complete_immutable_input_and_refuses_reuse(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            contexts = []
            for index in (0, 404):
                name = subject.STEMS["compact"] + f"_case{index + 1:04d}"
                env = {}
                before = subject.begin(name, env, output)
                fixture, digest = subject.population()[index]
                self.assertEqual(json.loads(Path(env[subject.INPUT_VARIABLE]).read_text()),
                                 {**fixture, "fixture_sha256": digest})
                self.assertEqual(before["case_id"], fixture["case_id"])
                self.assertEqual(before["denominator"], 405)
                self.assertEqual(before["native_intervals"], 120)
                self.assertEqual(before["segments_per_interval"], fixture["segments_per_interval"])
                contexts.append(before)
                with self.assertRaisesRegex(ValueError, "already exists"):
                    subject.begin(name, env, output)
            self.assertNotEqual(contexts[0]["input_path"], contexts[1]["input_path"])
            self.assertNotEqual(contexts[0]["execution_input_sha256"], contexts[1]["execution_input_sha256"])

    def test_terminal_rejects_wrong_identity_failed_assertions_and_wrong_representation(self):
        for lane, stem in subject.STEMS.items():
            name = stem + "_case0001"
            fixture, digest = subject.population()[0]
            record = {"case_id": fixture["case_id"], "fixture_sha256": digest,
                      "representation": "native_debris" if lane == "debris" else lane}
            terminal = {"checks": 1, "failures": [], "record": record}
            changes = (("case_id", "substituted-case"), ("fixture_sha256", "0" * 64),
                       ("representation", "different-law"))
            for key, value in changes:
                bad = deepcopy(terminal)
                bad["record"][key] = value
                with self.subTest(lane=lane, key=key), self.assertRaisesRegex(ValueError, "identity mismatch"):
                    subject.reduce_terminal(name, bad)
            for key, value in (("checks", 0), ("checks", True), ("failures", ["failure"])):
                bad = deepcopy(terminal)
                bad[key] = value
                with self.subTest(lane=lane, key=key), self.assertRaisesRegex(ValueError, "checks failed"):
                    subject.reduce_terminal(name, bad)

    def test_raw_custody_rejects_missing_duplicate_malformed_drift_and_incomplete_process(self):
        name = subject.STEMS["full"] + "_case0001"
        marker = subject.MARKERS["full"]
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            before = subject.begin(name, {}, output)
            path = output / "case.log"
            process = {"returncode": 0, "natural_completion": True, "log": path.name, "skip_messages": []}
            def run(raw, state=process, context=before):
                path.write_text(raw)
                state = {**state, "log_sha256": subject.sha(path)}
                return subject.capture(name, state, output, runner.ROOT, context)
            scientific = {"qualification": "SCIENTIFIC_FAILURE_RETAINED", "original_matched_execution": "NOT_RUN"}
            with mock.patch.object(subject, "reduce_terminal", return_value=scientific):
                actual = run(marker + "{}\n")
                self.assertTrue(actual["apparatus_complete"])
                self.assertEqual(actual["scientific_reduction"], scientific)
                self.assertEqual(actual["exact_original_matched_execution"], "NOT_RUN")
                for raw in ("no terminal\n", marker + "{}\n" + marker + "{}\n", marker + "{\n",
                            marker + '{"checks":1,"checks":1}\n', marker + '{"value":NaN}\n'):
                    with self.subTest(raw=raw), self.assertRaises(ValueError):
                        run(raw)
                for key, value in (("returncode", 1), ("returncode", False), ("natural_completion", False),
                                   ("skip_messages", ["SKIP: missing runtime"])):
                    with self.subTest(key=key), self.assertRaisesRegex(ValueError, "complete normally"):
                        run(marker + "{}\n", {**process, key: value})
                with self.assertRaisesRegex(ValueError, "source changed"):
                    run(marker + "{}\n", context={**before, "script_sha256": "0" * 64})
                Path(before["input_path"]).write_text("{}")
                with self.assertRaisesRegex(ValueError, "input changed"):
                    run(marker + "{}\n")


if __name__ == "__main__":
    unittest.main()
