#!/usr/bin/env python3
"""Adversarial evidence/disposition guards; synthetic intervals are not a run."""
from __future__ import annotations

import copy
import importlib.util
import json
from pathlib import Path
import shutil
import tempfile
import unittest

import performance_status as status

_spec = importlib.util.spec_from_file_location(
    "registered_material_benchmark", status.ROOT / "tools/material_renaissance/benchmark.py")
assert _spec and _spec.loader
benchmark = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(benchmark)


def synthetic_registered_matrix(directory: Path, source: str, sparse_candidate_ms: float = 1.0) -> None:
    """Give the unchanged predecessor reducer a complete, explicitly synthetic matrix."""
    directory.mkdir()
    config = dict(sizes=[512, 1024, 2048], workers=[1, 4], repeats=3, ticks=128,
                  sparse_ticks=4096, warmup=32, mature_warmup=1024, seed=807)
    rows = []
    for scene in benchmark.UNCHANGED + benchmark.NEW:
        for side in config["sizes"]:
            for workers in config["workers"]:
                for repeat in range(3):
                    roles = (("baseline", "candidate") if repeat % 2 == 0 else ("candidate", "baseline")) if scene in benchmark.UNCHANGED else ("candidate",)
                    for role in roles:
                        ticks = 4096 if scene == "sparse_rest" else 128
                        warmup = 1024 if scene == "mature_ecology" else 32
                        interval = sparse_candidate_ms if scene == "sparse_rest" and role == "candidate" else 1.0
                        rows.append(dict(scene=scene, side=side, workers=workers, role=role, repeat=repeat,
                            warmup_ticks=warmup, seed=807, semantic_ticks=ticks, first_tick=warmup, last_tick=warmup + ticks,
                            tick_ms=[interval] * ticks, elapsed_ms=interval * ticks, ticks_per_second=1000.0 / interval,
                            median_tick_ms=interval, p95_tick_ms=interval, p99_tick_ms=interval, maximum_tick_ms=interval,
                            peak_process_rss_bytes=1024, mean_active_blocks=4, maximum_active_blocks=8,
                            resident_chunks=16, zero_work_ticks=0, living_cells=0, nano_cells=0, observed_workers=workers,
                            setup_tuple_digest="1" * 64, final_tuple_digest="2" * 64))
    groups = [benchmark.reduce_group(scene, side, workers,
              [row for row in rows if (row["scene"], row["side"], row["workers"]) == (scene, side, workers)])
              for scene in benchmark.UNCHANGED + benchmark.NEW for side in config["sizes"] for workers in config["workers"]]
    parity = [{"scene": scene, "side": side, "pass": True}
              for scene in benchmark.UNCHANGED + benchmark.NEW for side in config["sizes"]]
    hard = all(row["median_throughput_gate_pass"] and row["tuple_identity_pass"]
               for row in groups if row["unchanged_default_workload"])
    tail = any(row["tail_review_required"] for row in groups if row["unchanged_default_workload"])
    report = {"schema": "cybersand.material-renaissance.performance.v1", "completed": True,
        "baseline_source": benchmark.BASELINE_SOURCE, "candidate_source": source,
        "compiler_description": "synthetic receipt fixture; no execution claim", "configuration": config,
        "registration": {"minimum_median_throughput_retention": 0.95, "tail_review_ratio": 1.10},
        "groups": groups, "candidate_worker_parity": parity, "registered_coverage_complete": True,
        "mandatory_numeric_and_identity_gates_pass": hard, "tail_review_required": tail,
        "disposition": ("HOLD_FOR_TAIL_REVIEW" if tail else "NUMERIC_GATES_PASS") if hard else "GATE_FAILURE_OR_INCOMPLETE_COVERAGE"}
    (directory / "performance.json").write_text(json.dumps(report), encoding="utf-8")
    (directory / "performance.runs.jsonl").write_text("".join(json.dumps(row) + "\n" for row in rows), encoding="utf-8")
    (directory / "candidate-build.log").write_text("synthetic build log, not runtime evidence\n", encoding="utf-8")


class PerformanceStatusGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.evidence = self.root / "evidence"
        self.source = "a" * 40

    def test_registered_pass_remains_separate_from_publication(self):
        synthetic_registered_matrix(self.evidence, self.source)
        value = status.evaluate(self.source, self.evidence, "success")
        original = value["registered_performance_status"]
        self.assertEqual(original["disposition"], "NUMERIC_GATES_PASS")
        self.assertTrue(original["runtime_publication_eligible"])
        self.assertTrue(value["registered_performance_eligible"])
        self.assertFalse(value["runtime_publication_eligible"])
        self.assertFalse(value["production_promotion"])
        self.assertTrue(value["experimental_gallery"])
        self.assertEqual(value["minimum_throughput_retention"], 0.95)
        self.assertEqual(status.verify(value, self.source, self.evidence), value)
        relocated = self.root / "relocated"
        shutil.copytree(self.evidence, relocated)
        self.assertEqual(status.verify(value, self.source, relocated), value)

    def test_real_registered_failure_and_original_reason_are_retained(self):
        synthetic_registered_matrix(self.evidence, self.source, sparse_candidate_ms=2.0)
        value = status.evaluate(self.source, self.evidence, "failure")
        self.assertEqual(value["disposition"], "HOLD_PERFORMANCE_GATE")
        self.assertFalse(value["registered_performance_eligible"])
        self.assertIn("throughput", value["reason"])
        self.assertEqual(value["reason"], value["registered_performance_status"]["reason"])
        status.verify(value, self.source, self.evidence)

    def test_failed_workflow_cannot_use_a_numeric_pass_as_eligibility(self):
        synthetic_registered_matrix(self.evidence, self.source)
        value = status.evaluate(self.source, self.evidence, "failure")
        self.assertFalse(value["registered_performance_eligible"])
        self.assertIn("mandatory performance job", value["reason"])
        status.verify(value, self.source, self.evidence)

    def test_missing_download_remains_honest_and_survives_relocation(self):
        value = status.evaluate(self.source, self.evidence, "success")
        self.assertEqual(value["files_sha256"], {})
        self.assertEqual(value["disposition"], "HOLD_PERFORMANCE_GATE")
        self.assertFalse(value["registered_performance_eligible"])
        status.verify(value, self.source, self.root / "other-missing-directory")
        status.verify(value, self.source, None)

    def test_unevaluated_fallback_never_claims_a_numeric_result(self):
        for directory in (None, self.evidence):
            value = status.not_evaluated(self.source, directory)
            self.assertEqual(value["disposition"], "HOLD_NOT_EVALUATED")
            self.assertIsNone(value["registered_performance_status"])
            status.verify(value, self.source, directory)
            value["disposition"] = "NUMERIC_GATES_PASS"
            with self.assertRaises(ValueError): status.verify(value, self.source, directory)

    def test_all_retained_files_including_userdata_names_are_sealed(self):
        self.evidence.mkdir()
        (self.evidence / "userdata-intervals.log").write_text("retained failure", encoding="utf-8")
        value = status.not_evaluated(self.source, self.evidence)
        self.assertEqual(set(value["files_sha256"]), {"userdata-intervals.log"})
        status.verify(value, self.source, self.evidence)
        (self.evidence / "userdata-intervals.log").write_text("substituted pass", encoding="utf-8")
        with self.assertRaises(ValueError): status.verify(value, self.source, self.evidence)

    def test_missing_extra_and_omitted_files_are_refused(self):
        self.evidence.mkdir()
        path = self.evidence / "original.log"
        path.write_text("retained original", encoding="utf-8")
        value = status.not_evaluated(self.source, self.evidence)
        for change in ("missing", "extra", "omitted"):
            trial = copy.deepcopy(value)
            with self.subTest(change=change):
                if change == "missing": path.unlink()
                elif change == "extra": (self.evidence / "contrary.log").write_text("additional result", encoding="utf-8")
                else: trial["files_sha256"] = {}
                with self.assertRaises(ValueError): status.verify(trial, self.source, self.evidence)
                path.write_text("retained original", encoding="utf-8")
                (self.evidence / "contrary.log").unlink(missing_ok=True)

    def test_resealed_changed_intervals_cannot_reuse_a_pass(self):
        synthetic_registered_matrix(self.evidence, self.source)
        value = status.evaluate(self.source, self.evidence, "success")
        path = self.evidence / "performance.runs.jsonl"
        rows = [json.loads(line) for line in path.read_text().splitlines()]
        rows[0]["tick_ms"][0] = 9.0
        path.write_text("".join(json.dumps(row) + "\n" for row in rows), encoding="utf-8")
        value["files_sha256"] = status.evidence_files(self.evidence)
        value["registered_performance_status"]["files_sha256"] = dict(value["files_sha256"])
        with self.assertRaisesRegex(ValueError, "no longer reproduces"):
            status.verify(value, self.source, self.evidence)

    def test_other_source_owner_acceptance_or_publication_is_refused(self):
        value = status.not_evaluated(self.source)
        for key, replacement in (("source_commit", "b" * 40), ("owner_acceptance", "PASSED"),
                                  ("runtime_publication_eligible", True), ("production_promotion", True),
                                  ("experimental_gallery", 1), ("registered_performance_eligible", 0)):
            trial = copy.deepcopy(value)
            trial[key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError): status.verify(trial, self.source, None)

    def test_evidence_cannot_use_external_symlinks(self):
        self.evidence.mkdir()
        outside = self.root / "outside.log"
        outside.write_text("outside input", encoding="utf-8")
        link = self.evidence / "linked.log"
        try:
            link.symlink_to(outside)
        except OSError:
            self.skipTest("This platform cannot create a symlink in the test directory")
        with self.assertRaises(ValueError): status.evidence_files(self.evidence)

    def test_missing_file_reason_relocates_across_windows_and_linux(self):
        windows = r"C:\source\evidence"
        linux = "/tmp/relocated/evidence"
        win_reason = str(FileNotFoundError(2, "No such file or directory", windows + r"\performance.json"))
        linux_reason = str(FileNotFoundError(2, "No such file or directory", linux + "/performance.json"))
        self.assertEqual(status._relocated_reason(win_reason, windows), status._relocated_reason(linux_reason, linux))


if __name__ == "__main__":
    unittest.main()
