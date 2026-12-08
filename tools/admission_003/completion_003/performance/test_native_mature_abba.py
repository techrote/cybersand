from __future__ import annotations

import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from types import SimpleNamespace

SPEC = importlib.util.spec_from_file_location("native_mature_abba", Path(__file__).with_name("native_mature_abba.py"))
m = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(m)


def producers(target="windows"):
    common = {"native/other.cpp": "unchanged"}
    return {arm: {"compiled_inputs": {**common, **{path: pins[index] for path, pins in m.NATIVE_CHANGES.items()}},
                  "native_sha256": m.BASE_NATIVE[target] if arm == "G" else "a" * 64,
                  "rapier_sha256": "r", "toolchain_sha256": "t"}
            for index, arm in enumerate(("G", "N"))}


class ProducerTests(unittest.TestCase):
    def context(self, arm="N", target="windows"):
        run = {"id": m.RUNS[arm], "run_attempt": 1, "head_sha": m.SOURCES[arm], "head_branch": m.BRANCHES[arm],
               "event": "push" if arm == "G" else "workflow_dispatch", "path": m.PRODUCER_WORKFLOW,
               "status": "in_progress", "conclusion": None}
        job = {"id": m.JOBS[arm][target], "run_id": m.RUNS[arm], "run_attempt": 1, "head_sha": m.SOURCES[arm],
               "name": m.JOB_NAMES[target], "status": "completed", "conclusion": "success"}
        return run, job

    def test_actual_successful_producer_does_not_relabel_failed_campaign(self):
        run, job = self.context("G")
        run.update(status="completed", conclusion="failure")
        m.validate_producer("G", "windows", run, job)
        self.assertEqual(run["conclusion"], "failure")
        m.validate_producer("N", "windows", *self.context())
        for arm in ("G", "N"):
            m.validate_producer(arm, "linux", *self.context(arm, "linux"))

    def test_wrong_source_attempt_job_or_original_route_refused(self):
        run, job = self.context()
        for target, key, value in ((run, "head_sha", m.BASE), (run, "run_attempt", 2),
                                  (run, "event", "push"), (run, "path", ".github/workflows/gdextension.yml"),
                                  (run, "head_branch", "main"), (job, "id", 1),
                                  (job, "head_sha", m.BASE), (job, "conclusion", "failure"),
                                  (job, "status", "in_progress"), (job, "name", "native-build (windows)")):
            with self.subTest(key=key, value=value):
                old = target[key]
                target[key] = value
                with self.assertRaises(ValueError):
                    m.validate_producer("N", "windows", run, job)
                target[key] = old

    def test_exact_two_native_inputs_and_independent_binary(self):
        for target in ("linux", "windows"):
            self.assertEqual(m.compare_producers(producers(target), target), sorted(m.NATIVE_CHANGES))

    def test_unreviewed_input_missing_inventory_and_native_alias_refused(self):
        for mutation in ("extra", "missing", "wrong_hash", "native_alias", "rapier", "toolchain"):
            rows = producers()
            if mutation == "extra":
                rows["N"]["compiled_inputs"]["native/other.cpp"] = "different"
            elif mutation == "missing":
                del rows["N"]["compiled_inputs"]["native/other.cpp"]
            elif mutation == "wrong_hash":
                rows["N"]["compiled_inputs"]["native/src/world.cpp"] = "0" * 64
            elif mutation == "native_alias":
                rows["N"]["native_sha256"] = rows["G"]["native_sha256"]
            else:
                rows["N"][mutation + "_sha256"] = "different"
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                m.compare_producers(rows, "windows")

    def test_complete_pagination_not_first_page(self):
        values = [{"total_count": 101, "artifacts": [{"id": i} for i in range(100)]},
                  {"total_count": 101, "artifacts": [{"id": 100}]}]
        client = SimpleNamespace(json=lambda endpoint: values.pop(0))
        self.assertEqual(len(m.pages(client, "/example", "artifacts")), 101)

    def test_truncation_duplicates_and_changing_inventory_refused(self):
        for values in (
                [{"total_count": 2, "artifacts": [{"id": 1}]}],
                [{"total_count": 2, "artifacts": [{"id": 1}, {"id": 1}]}],
                [{"total_count": 101, "artifacts": [{"id": i} for i in range(100)]},
                 {"total_count": 102, "artifacts": [{"id": 100}]}]):
            client = SimpleNamespace(json=lambda endpoint: values.pop(0))
            with self.assertRaises(ValueError):
                m.pages(client, "/example", "artifacts")


class ReadbackTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.directory = self.root / "01-test_megaflora_performance_app"
        self.directory.mkdir()
        self.controls = {path: "fixture" for path in m.CONTROL_FILES}
        self.producer = {"native_sha256": m.BASE_NATIVE["windows"]}

    def fixture(self, target="windows"):
        self.target = target
        self.producer = {"native_sha256": m.BASE_NATIVE[target]}
        self.ready = {"source": m.BASE, "rendering_driver": "opengl3_angle" if target == "windows" else "opengl3",
                      "video_adapter": "Actual test renderer", "root_hdr_2d": True}
        self.terminal = {"ok": True, "failures": [], "native_backend": True, "checks": 1885,
                         "source_identity": {"source_sha": m.BASE, "native_sha256": self.producer["native_sha256"],
                                             "expected_native_sha256": self.producer["native_sha256"],
                                             "performance_app_sha256": "fixture", "performance_fixture_sha256": "fixture"},
                         "performance": {"natural_shutdown": True, "mature_census": {"167": 50},
                                         "recovered_census": {"167": 50}, "response_steps": 128}}
        self.row = {"case": {"name": "test_megaflora_performance_app", "requires_display": True,
                             "timeout_seconds": 1200.0, "flags": ["--script", "res://tests/test_megaflora_performance_app.gd"]},
                    "process": {"timeout_seconds": 1200.0, "seconds": 900.0, "returncode": 0,
                                "natural_completion": True, "status": "passed", "log": "case.log"},
                    "failed": False, "installed_world": self.ready, "profile_roots": {},
                    "original_mature_terminal": {"terminal_ok": True}}
        for key in m.PROFILE_KEYS:
            self.row["profile_roots"][key] = ("C:\\fresh\\" if target == "windows" else "/fresh/") + key
        self.scoped = {"source": {"commit": m.BASE, "tree": m.TREES["G"]}, "source_drift": False,
                       "group": "mature", "material_domain_requested": "default", "static_region_cache_requested": "off",
                       "static_region_trace_requested": False, "status": "passed", "engine": {"version": "4.7"},
                       "cases": [{"case": {"name": "import"}}, self.row], "errors": []}
        self.write()

    def write(self, terminal=True):
        lines = ["WORKBENCH_LAUNCH_READY " + json.dumps(self.ready)]
        if terminal:
            lines.append("MEGAFLORA_PERFORMANCE_APP_RESULT " + json.dumps(self.terminal))
        (self.directory / "case.log").write_text("\n".join(lines) + "\n")
        self.row["log_sha256"] = m.sha(self.directory / "case.log")
        m.save(self.root / "scoped-candidate.json", self.scoped)

    def result(self):
        return m.summarize_arm(self.root, "G", self.target, self.producer, self.controls)

    def test_both_platforms_require_exact_natural_terminal(self):
        for target in ("linux", "windows"):
            self.fixture(target)
            if target == "linux":
                del self.row["original_mature_terminal"]
                self.write()
            self.assertEqual(self.result()["status"], "passed")

    def test_original_failure_and_late_terminal_remain_failed(self):
        self.fixture()
        self.row["process"].update(status="timeout", seconds=1200.04, returncode=1, natural_completion=False)
        self.row["failed"] = True
        self.scoped["status"] = "failed"
        self.write()
        result = self.result()
        self.assertEqual(result["status"], "failed")
        self.assertLess(result["margin_seconds"], 0)
        self.assertEqual(result["checks"], 1885)

    def test_missing_natural_terminal_refused(self):
        self.fixture()
        self.write(terminal=False)
        with self.assertRaises(ValueError):
            self.result()

    def test_empty_censuses_and_nonpositive_damage_population_refused(self):
        for key, value in (("mature_census", {}), ("recovered_census", {}), ("response_steps", 0),
                           ("response_steps", True), ("natural_shutdown", False)):
            self.fixture()
            self.terminal["performance"][key] = value
            self.write()
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.result()

    def test_native_source_and_fixture_identity_refused(self):
        for key in ("source_sha", "native_sha256", "expected_native_sha256",
                    "performance_app_sha256", "performance_fixture_sha256"):
            self.fixture()
            self.terminal["source_identity"][key] = "wrong"
            self.write()
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.result()

    def test_original_deadline_workload_and_source_refused(self):
        for change in ("timeout", "flags", "headless", "source", "drift", "domain", "region", "population"):
            self.fixture()
            if change == "timeout":
                self.row["process"]["timeout_seconds"] = 1201.0
            elif change == "flags":
                self.row["case"]["flags"] = ["--script", "diagnostic.gd"]
            elif change == "headless":
                self.row["case"]["requires_display"] = False
            elif change == "source":
                self.scoped["source"]["commit"] = m.CANDIDATE
            elif change == "drift":
                self.scoped["source_drift"] = True
            elif change == "domain":
                self.scoped["material_domain_requested"] = "on"
            elif change == "region":
                self.scoped["static_region_cache_requested"] = "on"
            else:
                self.scoped["cases"].append(copy.deepcopy(self.row))
            self.write()
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.result()

    def test_missing_adapter_or_actual_hdr_refused(self):
        for key, value in (("video_adapter", ""), ("root_hdr_2d", False), ("rendering_driver", "vulkan")):
            self.fixture()
            self.ready[key] = value
            self.write()
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.result()

    def test_raw_log_and_serialized_readiness_must_match(self):
        self.fixture()
        (self.directory / "case.log").write_text("changed")
        with self.assertRaises(ValueError):
            self.result()
        self.fixture()
        self.row["installed_world"] = {**self.ready, "extra": "not in raw"}
        self.write()
        with self.assertRaises(ValueError):
            self.result()

    def test_all_28_profiles_are_fresh_on_both_platforms(self):
        for target in ("linux", "windows"):
            self.fixture(target)
            original = self.result()
            results = [copy.deepcopy(original) for _ in range(4)]
            for index, row in enumerate(results):
                row["profile_roots"] = {key: path + str(index) for key, path in row["profile_roots"].items()}
            m.comparable(results, target)
            results[1]["profile_roots"] = results[0]["profile_roots"]
            with self.assertRaises(ValueError):
                m.comparable(results, target)

    def test_mixed_adapter_engine_or_missing_profile_refused(self):
        self.fixture()
        original = self.result()
        for change in ("video_adapter", "engine", "profile"):
            results = [copy.deepcopy(original) for _ in range(4)]
            for index, row in enumerate(results):
                row["profile_roots"] = {key: path + str(index) for key, path in row["profile_roots"].items()}
            if change == "profile":
                results[1]["profile_roots"].pop("TEMP")
            else:
                results[1][change] = "different"
            with self.subTest(change=change), self.assertRaises(ValueError):
                m.comparable(results, "windows")


class ContinuationTests(unittest.TestCase):
    def exercise(self, corrupt=False):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            acquisition = root / "acquired"
            acquisition.mkdir()
            m.save(acquisition / "acquisition.json", {})
            snapshot = {"native_sha256": "sealed", "rapier_sha256": "sealed"}
            observer = {"source": "observer"}
            roots = {arm: str(root / arm) for arm in ("G", "N")}
            for path in roots.values():
                Path(path).mkdir()
            prepared = {"status": "passed", "observer": observer, "platform": "linux", "acquisition_sha256": "sealed",
                        "godot_archive": str(root / "engine.zip"), "godot_archive_sha256": "sealed",
                        "producers": {"G": snapshot, "N": snapshot}, "roots": roots, "control_hashes": {}, "godot": "godot"}
            m.save(root / "prepared.json", prepared)
            args = SimpleNamespace(output=root / "results", acquired=acquisition, prepared=root / "prepared.json",
                                   expected_source="a" * 40, platform="linux")
            def query(path, *unused, **kwargs):
                return m.SOURCES[Path(path).name]
            summaries = [{"status": "failed"}, {"status": "passed"}, {"status": "passed"}, {"status": "passed"}]
            snapshot_effect = ValueError("drift") if corrupt else [snapshot] * 4
            with patch.object(m, "observer_identity", return_value=observer), patch.object(m, "sha", return_value="sealed"), \
                 patch.object(m, "git", side_effect=query), patch.object(m, "compare_producers"), \
                 patch.object(m.sys, "platform", "linux"), \
                 patch.object(m.platform, "platform", return_value="test-host"), \
                 patch.object(m.platform, "processor", return_value="test-processor"), \
                 patch.object(m, "run_snapshot", side_effect=snapshot_effect), \
                 patch.object(m, "summarize_arm", side_effect=summaries), \
                 patch.object(m.subprocess, "run", side_effect=[SimpleNamespace(returncode=x) for x in (1, 0, 0, 0)]) as launched:
                result = m.run(args)
            return result, read_json(root / "results/receipt.json"), launched.call_count

    def test_failed_original_does_not_suppress_independent_safe_arms(self):
        code, report, count = self.exercise()
        self.assertEqual((code, count, len(report["arms"])), (1, 4, 4))
        self.assertEqual(report["status"], "failed")
        self.assertNotIn("comparison", report)

    def test_source_or_runtime_drift_stops_following_arms(self):
        code, report, count = self.exercise(True)
        self.assertEqual((code, count, len(report["arms"])), (1, 1, 1))
        self.assertIn("drift", report["errors"][0])


def read_json(path):
    return json.loads(path.read_text())


if __name__ == "__main__":
    unittest.main()
