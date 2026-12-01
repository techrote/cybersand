#!/usr/bin/env python3
"""Adverse controls for report admission, independent of physics behavior."""
import copy
from pathlib import Path
import tempfile
import sys
import unittest
import qualify
import runtime

class ValidatorTests(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.catalog = {"flat": {"id": "flat", "ticks": 12, "settle_ticks": 180}}
        self.report = {"schema":"cybersand-track-lab-v1", "architecture":"wheels",
            "suite":"full", "source_sha":self.source, "backend":"Rapier2D", "failures":[],
            "results":[{"case":"flat", "scenario":{"ticks":12}, "fault":"",
                "outcome":"incomplete", "completed_ticks":12, "body_nodes_surviving":0,
                "trace":[{"tick":1},{"tick":7},{"tick":12}], "trace_stride_ticks":6,
                "trace_sha256":"b"*64}]}
        self.terminal = {"cases":1,"failures":[]}

    def validate(self, report=None):
        return qualify.validate_campaign(report or self.report, self.terminal,
                                          "wheels", self.catalog, self.source)

    def test_child_module_path_is_removed_without_losing_other_environment(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            result = runtime.run([sys.executable, "-c",
                "import os; assert not any(k.casefold() == 'psmodulepath' for k in os.environ); "
                "assert os.environ['TRACK_LAB_ENV_KEEP'] == 'present'; print('CHILD_ENV_PASS')"],
                cwd=root, log=root/"child.log", seconds=10,
                env={"pSmOdUlEpAtH":"incompatible module path", "TRACK_LAB_ENV_KEEP":"present"},
                drop_env=("PSModulePath",))
            self.assertEqual(result["exit_code"], 0)
            self.assertEqual(result["dropped_environment_names"], ["PSModulePath"])

    def test_only_configured_exact_crlf_checkout_is_admitted(self):
        source = b"first\nsecond\n"
        checkout = b"first\r\nsecond\r\n"
        self.assertEqual(runtime.admit_source_bytes(source, source, "crlf"), "byte-exact")
        self.assertEqual(runtime.admit_source_bytes(checkout, source, "crlf"), "git-attribute-crlf-checkout")
        for data, eol in [(checkout, "lf"), (checkout + b"changed", "crlf"),
                          (b"first\r\nsecond\n", "crlf")]:
            with self.assertRaises(RuntimeError):
                runtime.admit_source_bytes(data, source, eol)

    def test_incomplete_traversal_remains_evidence(self):
        self.assertEqual(self.validate()["outcomes"], {"incomplete":1})

    def test_grade_behavior_misses_are_retained_but_faults_and_missing_coverage_fail(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            hashes = {}
            for relative in qualify.FULL_GRADE_SOURCES:
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("fixture\n", encoding="utf-8")
                hashes[relative] = runtime.sha256(path)
            schedule = [{"name": name, "ticks": ticks, "left": drive, "right": drive, "brake": brake}
                        for name, ticks, drive, brake in qualify.FULL_GRADE_PHASES]
            phases, tick = [], 0
            for contract in schedule:
                phases.append({"name": contract["name"], "command": {key: contract[key] for key in
                    ["left", "right", "brake"]}, "start_tick": tick, "end_tick": tick + contract["ticks"],
                    "requested_ticks": contract["ticks"], "completed_ticks": contract["ticks"],
                    "finite": True, "fixture_faults": [], "tail_window_ticks": 60})
                tick += contract["ticks"]
            report = {"specimen": "matched_full_grade_control", "checks": 61, "failures": [],
                "source_sha": self.source, "backend": "Rapier2D", "grade": 0.1,
                "ticks_per_architecture": 1260, "behavior_gates_ci": False, "phases": schedule,
                "source_files_sha256": hashes, "observations": [{"architecture": architecture,
                    "completed_ticks": 1260, "body_nodes_surviving": 0, "joint_nodes_surviving": 0,
                    "phases": copy.deepcopy(phases), "behavior": {"held_within_half_cell": False}}
                    for architecture in qualify.ARCHITECTURES]}
            def validate(candidate):
                return qualify.validate_focused("full-grade-control", candidate,
                    {"checks": 61, "failures": []}, root, self.source)
            self.assertEqual(validate(report)["ticks"], 6300)
            mutations = []
            bad = copy.deepcopy(report); bad["observations"].pop(); mutations.append(bad)
            bad = copy.deepcopy(report); bad["source_sha"] = "b" * 40; mutations.append(bad)
            bad = copy.deepcopy(report); bad["source_files_sha256"][qualify.FULL_GRADE_SOURCES[0]] = "bad"; mutations.append(bad)
            bad = copy.deepcopy(report); bad["observations"][0]["joint_nodes_surviving"] = 1; mutations.append(bad)
            bad = copy.deepcopy(report); bad["observations"][0]["phases"][1]["fixture_faults"] = ["bounded_motion_exceeded"]; mutations.append(bad)
            bad = copy.deepcopy(report); bad["observations"][0]["phases"][2]["command"]["brake"] = 1; mutations.append(bad)
            bad = copy.deepcopy(report); bad["observations"][0]["phases"][3]["completed_ticks"] -= 1; mutations.append(bad)
            for index, bad in enumerate(mutations):
                with self.subTest(index=index), self.assertRaises(RuntimeError):
                    validate(bad)

    def test_missing_and_duplicate_coverage_fail(self):
        for rows in [[], self.report["results"] * 2]:
            report = copy.deepcopy(self.report)
            report["results"] = rows
            with self.assertRaises(RuntimeError):
                self.validate(report)

    def test_fault_truncation_and_leak_fail(self):
        for key,value in [("fault","solver"),("outcome","admission_error"),
                          ("completed_ticks",11),("body_nodes_surviving",1),
                          ("trace",[]),("trace_sha256","")]:
            report = copy.deepcopy(self.report)
            report["results"][0][key] = value
            with self.subTest(key=key),self.assertRaises(RuntimeError):
                self.validate(report)

    def test_wrong_source_backend_and_failure_fail(self):
        for key,value in [("source_sha","c"*40),("backend","GodotPhysics2D"),
                          ("failures",["actual failure"])]:
            report = copy.deepcopy(self.report)
            report[key] = value
            with self.subTest(key=key),self.assertRaises(RuntimeError):
                self.validate(report)

    def test_nonfinite_json_refused(self):
        for text in ['{"x":NaN}','{"x":Infinity}','{"x":1e999}']:
            with self.subTest(text=text),self.assertRaises(ValueError):
                qualify.finite_json(text)

    def test_logged_errors_are_not_hidden_by_exit_zero(self):
        for line in ["SCRIPT ERROR: bad", "ERROR: extension failed",
                     "WARNING: ObjectDB instances leaked at exit", "\x1b[31mERROR: colored failure"]:
            self.assertTrue(runtime.ERRORS.search(line))
        self.assertFalse(runtime.ERRORS.search('TRACK_LAB_CASE {"outcome":"incomplete"}'))

    def test_corrupt_or_duplicate_terminal_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"log"
            for text in ["","DONE {}\nDONE {}\n","DONE {bad}\n"]:
                path.write_text(text,encoding="utf-8")
                with self.assertRaises((RuntimeError,ValueError)):
                    qualify.marker(path,"DONE")

    def test_declared_bootstrap_is_hashed_but_import_cache_is_not(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for relative, content in runtime.BOOTSTRAP.items():
                path = root/relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content, encoding="utf-8")
            manifest = {"files_sha256":runtime.project_hashes(root)}
            self.assertEqual(set(manifest["files_sha256"]), set(runtime.BOOTSTRAP))
            (root/".godot/global_script_class_cache.cfg").write_text("generated",encoding="utf-8")
            runtime.verify_stage(root,manifest)
            (root/".godot/extension_list.cfg").write_text("changed",encoding="utf-8")
            with self.assertRaises(RuntimeError):
                runtime.verify_stage(root,manifest)

    def test_source_drift_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root/"project.godot"
            path.write_text("config_version=5\n",encoding="utf-8")
            manifest = {"files_sha256":runtime.project_hashes(root)}
            runtime.verify_stage(root,manifest)
            path.write_text("corrupt\n",encoding="utf-8")
            with self.assertRaises(RuntimeError):
                runtime.verify_stage(root,manifest)

if __name__ == "__main__":
    unittest.main()
