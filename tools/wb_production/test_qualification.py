"""Failure-retention and dependency checks for cumulative orchestration."""
from contextlib import ExitStack
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import qualification as q


class CumulativeQualificationTests(unittest.TestCase):
    def exercise(self, failed=(), wrong_source=()):
        with tempfile.TemporaryDirectory() as temp, ExitStack() as stack:
            root = Path(temp)
            args = SimpleNamespace(action="source", expected_source="a" * 40,
                                   engine=root / "actual engine.exe", console=root / "console engine.exe",
                                   archive=root / "engine.zip", baseline=None, output=root / "evidence")
            who = {"source_commit": "a" * 40, "source_tree": "b" * 40}
            stack.enter_context(patch.object(q.custody, "identity", return_value=who))
            stack.enter_context(patch.object(q.custody, "runtime", return_value={"retained": True}))
            stack.enter_context(patch.object(q.custody, "platform", return_value="windows"))
            invoked = []

            def execute(command, log, **kwargs):
                name = log.stem
                invoked.append(name)
                source = "c" * 40 if name in wrong_source else who["source_commit"]
                receipt = {"source_commit": source, "source_tree": who["source_tree"],
                           "source": {"commit": source, "tree": who["source_tree"], "clean": True},
                           "status": "passed", "passed": True, "completed": True, "cases": [1]}
                relative = next(item[2] for item in q.plan(args, args.output) if item[0] == name)
                destination = args.output / relative
                destination.parent.mkdir()
                destination.write_text(json.dumps(receipt))
                log.write_text("Original component output\n")
                return {"exit_code": 1 if name in failed else 0, "timed_out": False,
                        "log_sha256": q.custody.digest(log)}

            stack.enter_context(patch.object(q, "execute", side_effect=execute))
            result = q.run(args)
            record = json.loads((args.output / "cumulative-qualification.json").read_text())
            return result, record, invoked

    def test_complete_population_retains_each_receipt(self):
        result, record, invoked = self.exercise()
        self.assertEqual(result, 0)
        self.assertTrue(record["passed"])
        self.assertEqual(invoked, ["persistence", "ergonomics", "creative-headless", "creative-displayed"])
        self.assertTrue(all(row["receipt_sha256"] for row in record["components"]))

    def test_persistence_failure_keeps_other_independent_results(self):
        result, record, invoked = self.exercise(failed=("persistence",))
        self.assertEqual(result, 1)
        self.assertEqual(len(invoked), 4)
        self.assertEqual([row["passed"] for row in record["components"]], [False, True, True, True])

    def test_missing_catalogue_blocks_only_dependent_displayed_lane(self):
        result, record, invoked = self.exercise(failed=("creative-headless",))
        self.assertEqual(result, 1)
        self.assertEqual(invoked, ["persistence", "ergonomics", "creative-headless"])
        self.assertEqual(record["components"][-1]["status"], "blocked")

    def test_successful_process_cannot_supply_another_sources_receipt(self):
        result, record, _ = self.exercise(wrong_source=("ergonomics",))
        self.assertEqual(result, 1)
        self.assertFalse(record["components"][1]["passed"])
        self.assertIn("source identity differs", record["components"][1]["reason"])

    def test_installed_plan_preserves_actual_engine_for_pid_bound_cases(self):
        args = SimpleNamespace(action="extracted", expected_source="a" * 40,
                               engine=Path("actual.exe"), console=Path("console.exe"), baseline=None)
        plan = q.plan(args, Path("external evidence"))
        self.assertIn(args.engine, plan[1][1])
        self.assertNotIn(args.console, plan[1][1])
        self.assertTrue(all("--package-root" in item[1] for item in plan[:2]))
        self.assertTrue(all("--package" in item[1] for item in plan[2:]))


if __name__ == "__main__":
    unittest.main()
