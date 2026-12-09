"""Original-evidence admission, independent-lane retention and owned cleanup."""
from contextlib import ExitStack
import copy
import csv
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from types import SimpleNamespace

import qualification as q
import qualification_maintenance as ergonomics
import run_creative_workflow_003 as creative
import report_creative_workflow_003 as creative_evidence

WHO = {"source_commit": "a" * 40, "source_tree": "b" * 40}


def receipt(name, *, cases=None):
    return {**WHO, "source": {"commit": WHO["source_commit"], "tree": WHO["source_tree"],
                              "clean": True, "kind": "source"},
            "status": "passed", "passed": True, "completed": True,
            "cases": [{"name": name}] if cases is None else cases,
            "platform": "windows", "host": "win32", "scope": "source", "installed_package": False,
            "graphical": name == "creative-displayed"}


class CumulativeQualificationTests(unittest.TestCase):
    def exercise(self, failed=(), wrong_source=(), uncertain=()):
        # Isolate scheduling here; original readers are exercised separately.
        with tempfile.TemporaryDirectory() as temp, ExitStack() as stack:
            root = Path(temp)
            args = SimpleNamespace(action="source", expected_source=WHO["source_commit"],
                                   engine=root / "actual engine.exe", console=root / "console engine.exe",
                                   archive=root / "engine.zip", baseline=None, output=root / "evidence")
            args.engine.write_bytes(b"actual fixture engine")
            args.console.write_bytes(b"console fixture engine")
            runtime = {"retained": {"artifact": "runtime.dll", "sha256": "d" * 64}}
            stack.enter_context(patch.object(q.custody, "identity", return_value=WHO))
            stack.enter_context(patch.object(q.custody, "runtime", return_value=runtime))
            stack.enter_context(patch.object(q.custody, "platform", return_value="windows"))
            stack.enter_context(patch.object(creative, "source_identity", return_value=receipt("x")["source"]))
            stack.enter_context(patch.object(q, "verify_persistence"))
            stack.enter_context(patch.object(ergonomics, "verify",
                side_effect=lambda source, engine, directory, **kw: json.loads((directory / "qualification.json").read_text())))
            stack.enter_context(patch.object(creative_evidence, "read_summary",
                side_effect=lambda path, *unused: ({"case_count": len(json.loads(path.read_text())["cases"]),
                                                    "summary_sha256": q.custody.digest(path)}, [])))
            stack.enter_context(patch.object(creative, "validate_cross_proof"))
            invoked = []

            def execute(command, log, **kwargs):
                name = log.stem
                invoked.append(name)
                value = receipt(name)
                if name in wrong_source:
                    value["source_commit"] = value["source"]["commit"] = "c" * 40
                value["runtime"] = ({"engine_sha256": q.custody.digest(args.console),
                                     "payloads": {"runtime.dll": "d" * 64}}
                                    if name.startswith("creative-") else runtime)
                relative = next(item[2] for item in q.plan(args, args.output) if item[0] == name)
                destination = args.output / relative
                destination.parent.mkdir()
                destination.write_text(json.dumps(value))
                log.write_text("Original component output\n")
                return {"exit_code": 1 if name in failed else 0, "timed_out": False,
                        "cleanup_confirmed": name not in uncertain, "log_sha256": q.custody.digest(log)}

            stack.enter_context(patch.object(q, "execute", side_effect=execute))
            result = q.run(args)
            record = json.loads((args.output / "cumulative-qualification.json").read_text())
            return result, record, invoked

    def test_complete_population_retains_each_receipt(self):
        result, record, invoked = self.exercise()
        self.assertEqual(result, 0)
        self.assertTrue(record["passed"])
        self.assertEqual(invoked, ["persistence", "ergonomics", "creative-headless", "creative-displayed"])
        self.assertTrue(all(row["receipt_sha256"] and row["original_evidence_replayed"] for row in record["components"]))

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

    def test_uncertain_cleanup_blocks_all_subsequent_lanes(self):
        result, record, invoked = self.exercise(failed=("persistence",), uncertain=("persistence",))
        self.assertEqual(result, 1)
        self.assertEqual(invoked, ["persistence"])
        self.assertTrue(all(row["status"] == "blocked" and "cleanup" in row["reason"]
                            for row in record["components"][1:]))

    def test_installed_plan_preserves_actual_engine_for_pid_bound_cases(self):
        args = SimpleNamespace(action="extracted", expected_source=WHO["source_commit"],
                               engine=Path("actual.exe"), console=Path("console.exe"), baseline=None)
        plan = q.plan(args, Path("external evidence"))
        self.assertIn(args.engine, plan[1][1])
        self.assertNotIn(args.console, plan[1][1])
        self.assertTrue(all("--package-root" in item[1] for item in plan[:2]))
        self.assertTrue(all("--package" in item[1] for item in plan[2:]))


class ReceiptAdmissionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.engine = self.root / "engine.exe"
        self.engine.write_bytes(b"engine")
        self.options = {"directory": self.root, "engine": self.engine, "console": self.engine,
                        "platform": "windows", "installed": False, "runtime": {}}

    def admit(self, name, value, **options):
        q.completed_receipt(name, value, WHO, **(self.options | options))

    def test_passing_flags_with_empty_cases_are_refused_for_every_lane(self):
        for name in ("persistence", "ergonomics", "creative-headless", "creative-displayed"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "no executed population"):
                self.admit(name, receipt(name, cases=[]))

    def test_wrong_source_rejected_before_evidence_replay(self):
        for name in ("persistence", "ergonomics", "creative-headless", "creative-displayed"):
            value = receipt(name)
            value["source_commit"] = value["source"]["commit"] = "c" * 40
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "source identity differs"):
                self.admit(name, value)

    def test_source_receipts_cannot_qualify_an_extracted_package(self):
        for name in ("persistence", "ergonomics", "creative-headless", "creative-displayed"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "scope differs"):
                self.admit(name, receipt(name), installed=True)

    def test_other_platform_cannot_supply_a_passing_lane(self):
        for name in ("persistence", "ergonomics", "creative-headless", "creative-displayed"):
            value = receipt(name)
            value["platform"], value["host"] = "linux", "linux"
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "platform.*differs"):
                self.admit(name, value)

    def test_original_ergonomics_verifier_rejects_a_dropped_case(self):
        value = receipt("ergonomics", cases=[{"name": row[0]} for row in ergonomics.CASES[:-1]])
        value.update(schema=ergonomics.SCHEMA, mission=ergonomics.MISSION,
                     engine={"version": q.custody.VERSION, "sha256": q.custody.digest(self.engine)},
                     runtime={}, population=[row[0] for row in ergonomics.CASES])
        (self.root / "qualification.json").write_text(json.dumps(value))
        with patch.object(q.custody, "identity", return_value=WHO), patch.object(q.custody, "runtime", return_value={}):
            with self.assertRaisesRegex(ValueError, "Changed population"):
                self.admit("ergonomics", value)

    def test_original_creative_reader_rejects_missing_and_reordered_cases(self):
        for name, population in (("creative-headless", creative.HEADLESS),
                                  ("creative-displayed", creative.DISPLAYED)):
            value = receipt(name, cases=[{"name": item} for item in population[:-1]])
            value.update(schema=creative.SCHEMA, prerequisites=[])
            if name == "creative-displayed":
                value["prerequisites"] = [{"case": "test_native_module_catalogue_native",
                    "source_commit": WHO["source_commit"], "source_tree": WHO["source_tree"],
                    "platform": "windows", "summary_sha256": "d" * 64,
                    "library_sha256": "e" * 64, "report_sha256": "f" * 64}]
            for cases in (value["cases"], [{"name": item} for item in reversed(population)]):
                value["cases"] = cases
                (self.root / "summary.json").write_text(json.dumps(value))
                with self.subTest(name=name), self.assertRaisesRegex(ValueError, "missing, duplicated or reordered"):
                    self.admit(name, value)

    def test_creative_displayed_requires_the_exact_headless_cross_proof(self):
        headless_dir = self.root / "creative-headless"
        displayed_dir = self.root / "creative-displayed"
        headless_dir.mkdir()
        displayed_dir.mkdir()
        value = receipt("creative-displayed")
        value["runtime"] = {"engine_sha256": q.custody.digest(self.engine), "payloads": {}}
        (headless_dir / "summary.json").write_text(json.dumps(receipt("creative-headless")))
        with patch.object(creative_evidence, "read_summary", return_value=({"case_count": 1, "summary_sha256": "d" * 64}, [])), \
             patch.object(creative, "validate_cross_proof", side_effect=ValueError("wrong original catalogue")) as proof:
            with self.assertRaisesRegex(ValueError, "wrong original catalogue"):
                self.admit("creative-displayed", value, directory=displayed_dir)
            proof.assert_called_once()


class PersistenceOriginalEvidenceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.value = {"cases": []}
        for index, (name, marker) in enumerate(q.PERSISTENCE_REGRESSIONS):
            footer = (marker + " 10 checks, 0 failures\n" if marker == "WORKBENCH_CANVAS" else
                      marker + " checks=10 failures=0 reopened=" + ("true" if name.endswith("-reopen") else "false") + "\n")
            path = self.root / (name + ".log")
            path.write_text(footer)
            self.value["cases"].append({"name": name, "status": "passed", "natural_completion": True,
                "returncode": 0, "log": path.name, "log_sha256": q.custody.digest(path), "pid": index + 1})

    def test_nine_complete_original_processes_are_required(self):
        q.verify_persistence_regressions(self.value, self.root)
        for cases in (self.value["cases"][:-1], list(reversed(self.value["cases"])), []):
            with self.subTest(count=len(cases)), self.assertRaisesRegex(ValueError, "population changed"):
                q.verify_persistence_regressions({"cases": cases}, self.root)

    def test_positive_footer_does_not_replace_normal_process_completion(self):
        for field, changed in (("natural_completion", False), ("returncode", -9), ("timeout_kind", "watchdog")):
            value = copy.deepcopy(self.value)
            value["cases"][0][field] = changed
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "complete naturally"):
                q.verify_persistence_regressions(value, self.root)

    def test_original_log_digest_and_assertions_are_independently_checked(self):
        row = self.value["cases"][0]
        path = self.root / row["log"]
        path.write_text("WORKBENCH_MATERIAL_BASELINE checks=0 failures=0\n")
        with self.assertRaisesRegex(ValueError, "log changed"):
            q.verify_persistence_regressions(self.value, self.root)
        row["log_sha256"] = q.custody.digest(path)
        with self.assertRaisesRegex(ValueError, "complete assertion footer"):
            q.verify_persistence_regressions(self.value, self.root)

    def test_reopen_phase_cannot_be_replaced_by_another_writer(self):
        row = next(item for item in self.value["cases"] if item["name"] == "test_paint_editor_history-reopen")
        path = self.root / row["log"]
        path.write_text("PAINT_EDITOR_HISTORY checks=10 failures=0 reopened=false\n")
        row["log_sha256"] = q.custody.digest(path)
        with self.assertRaisesRegex(ValueError, "another reopen phase"):
            q.verify_persistence_regressions(self.value, self.root)

    def test_save_child_payload_is_reparsed_from_its_original(self):
        payload = {"error": "", "readable": True, "material": 14}
        path = self.root / "child.log"
        path.write_text("WORKBENCH_SAVE_RESULT " + json.dumps(payload) + "\n")
        row = payload | {"exit_code": 0, "log": path.name, "log_sha256": q.custody.digest(path)}
        q.verify_matrix_logs(self.root, row)
        row["material"] = 2
        with self.assertRaisesRegex(ValueError, "disagrees"):
            q.verify_matrix_logs(self.root, row)
        path.unlink()
        with self.assertRaisesRegex(ValueError, "Missing original"):
            q.verify_matrix_logs(self.root, row)


class ProcessOwnershipTests(unittest.TestCase):
    def test_timeout_retires_owned_parent_and_child(self):
        with tempfile.TemporaryDirectory(prefix="owned component tree ") as temp:
            root = Path(temp)
            marker = root / "child.json"
            code = ("import subprocess,sys,time,json; from pathlib import Path; "
                    "child=subprocess.Popen([sys.executable,'-c','import time; time.sleep(30)']); "
                    "Path(" + repr(str(marker)) + ").write_text(json.dumps({'pid':child.pid})); time.sleep(30)")
            # Windows cold Python startup needs room before exercising the
            # timeout. This is only the disposable host fixture's watchdog.
            result = q.execute([sys.executable, "-c", code], root / "process.log",
                               timeout=5 if os.name == "nt" else 1)
            self.assertTrue(marker.exists(), "Disposable child must actually start before timeout")
            self.assertTrue(result["timed_out"])
            child = json.loads(marker.read_text())["pid"]
            child_retired = False
            try:
                self.assertTrue(result["cleanup_confirmed"], result)
                self.assertTrue(result["termination"]["confirmed"], result)
                if os.name == "nt":
                    # Do not infer the child's retirement from taskkill's exit
                    # status or the parent's wait; inspect this owned PID.
                    listing = subprocess.run(["tasklist", "/FI", f"PID eq {child}", "/FO", "CSV", "/NH"],
                        capture_output=True, text=True, check=True, timeout=15)
                    child_retired = not any(len(row) > 1 and row[1] == str(child)
                                            for row in csv.reader(listing.stdout.splitlines()))
                else:
                    child_retired = not q.group_has_live_processes(result["pid"])
                self.assertTrue(child_retired, "Owned child remained alive after timeout cleanup")
            finally:
                # A regression in the cleanup under test must not leak its child.
                if not child_retired:
                    try:
                        if os.name == "nt":
                            subprocess.run(["taskkill", "/PID", str(child), "/T", "/F"],
                                           capture_output=True, check=False, timeout=15)
                        else:
                            os.kill(child, signal.SIGTERM)
                    except (OSError, subprocess.TimeoutExpired):
                        pass


if __name__ == "__main__":
    unittest.main()
