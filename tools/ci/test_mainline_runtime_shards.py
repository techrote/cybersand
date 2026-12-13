#!/usr/bin/env python3
"""Budget, producer and complete receipt refusal tests for runtime shards."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import shutil
import unittest
from unittest import mock

import mainline_runtime_shards as shards
from test_mainline_evaluator import RuntimeEvidenceTests as EvidenceFixture


def dump(path, value):
    path.write_bytes(shards.publication.canonical_bytes(value))


class PlanTests(unittest.TestCase):
    def test_every_source_case_has_original_watchdog_and_full_hosted_allowance(self):
        cases, plan = shards.cases_and_plan()
        self.assertEqual(len(plan), shards.SHARD_COUNT)
        self.assertEqual(sorted(name for row in plan for name in row["cases"]), sorted(shards.engine.CASE_MARKERS))
        for row in plan:
            self.assertLessEqual(row["complete_budget_seconds"], shards.JOB_SECONDS)
            self.assertGreater(row["complete_budget_seconds"], sum(row["case_watchdogs"].values()))
            self.assertEqual(row["case_watchdogs"], {name: cases[name].timeout for name in ["import", *row["cases"]]})

    def test_impossible_budget_fails_instead_of_dropping_cases_or_shortening_watchdogs(self):
        with mock.patch.object(shards, "JOB_SECONDS", 1), self.assertRaisesRegex(RuntimeError, "hosted shard budget"):
            shards.cases_and_plan()


class CompleteArtifactTests(unittest.TestCase):
    def setUp(self):
        # Reuse the retained real-Git/provenance fixture; its tiny PE header is a
        # custody unit fixture and is never passed off as executable native code.
        self.fixture = EvidenceFixture("test_valid_evidence_copies_exact_receipts_and_all_logs")
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.root = self.fixture.directory
        self.source = self.fixture.source
        self.build = self.fixture.bundle
        self.manifest = dict(self.fixture.manifest, status="built-not-executed")
        dump(self.fixture.manifest_path, self.manifest)
        self.downloads = self.root / "downloaded-shards"
        self.downloads.mkdir()
        self.jobs, self.artifacts = [], []
        self.add("build windows cumulative runtime", "mainline-convergence-build-windows", 1, 10)
        for index in range(shards.SHARD_COUNT):
            self.add(f"execute windows cumulative shard {index}", f"mainline-runtime-shard-windows-{index}", 1, 20 + index)
        self.custody = self.select()
        self.custody_path = self.root / "custody.json"
        dump(self.custody_path, self.custody)
        self.values = []
        for index, plan in enumerate(shards.cases_and_plan()[1]):
            selected = self.custody["shards"][str(index)]
            directory = self.downloads / selected["name"]
            directory.mkdir()
            names = ["import", *plan["cases"]]
            value = {"schema": shards.SCHEMA, "source_commit": self.source, "source_tree": self.manifest["source_tree"],
                "platform": "windows", "execution_platform": "win32", "runtime": self.fixture.runtime,
                "godot": self.fixture.report["godot"], "rapier_sha256": self.fixture.report["rapier_sha256"],
                "build_provenance_sha256": shards.digest(self.fixture.manifest_path),
                "native_publication_view_sha256": hashlib.sha256(shards.publication.canonical_bytes(
                    shards.publication.make_native_publication_view(self.fixture.manifest_path.read_bytes()))).hexdigest(),
                "workflow_run": self.manifest["workflow_run"], "workflow_attempt": "1",
                "shard_count": shards.SHARD_COUNT, "shard_index": index, "selection": plan,
                "status": "passed", "completed": True,
                "results": [copy.deepcopy(row) for row in self.fixture.report["results"] if row["name"] in names],
                "log_sha256": {name + ".log": self.fixture.report["log_sha256"][name + ".log"] for name in names}}
            for row in value["results"]:
                row["user_data_isolation"]["directory"] = f"{index}-" + row["name"]
                shutil.copyfile(self.build / (row["name"] + ".log"), directory / (row["name"] + ".log"))
            dump(directory / "shard.json", value)
            self.values.append((directory, value))
        self.output = self.root / "assembled"

    def add(self, name, prefix, attempt, artifact_id, conclusion="success", artifact=True):
        self.jobs.append({"id": 1000 + len(self.jobs), "name": name, "run_id": 1234, "run_attempt": attempt,
            "head_sha": self.source, "status": "completed", "conclusion": conclusion, "runner_name": "fixture",
            "started_at": f"2026-12-0{attempt}T00:00:00Z", "completed_at": f"2026-12-0{attempt}T00:01:00Z"})
        if artifact:
            self.artifacts.append({"id": artifact_id, "name": f"{prefix}-1234-{attempt}", "expired": False,
                "size_in_bytes": 50, "workflow_run": {"id": 1234, "head_sha": self.source}})

    def select(self, attempt=1):
        return shards.select_custody(self.jobs, self.artifacts, platform="windows", source=self.source,
                                     run_id="1234", attempt=attempt)

    def assemble(self):
        shards.assemble(argparse.Namespace(build_bundle=self.build, platform="windows", source_sha=self.source,
            custody=self.custody_path, shards=self.downloads, bundle=self.output))

    def test_complete_same_source_shards_produce_full_inherited_validated_bundle(self):
        self.assemble()
        result = shards.engine.verify_bundle(self.output, "windows", self.source, validated=True)
        self.assertEqual(result["status"], "validated-development-runtime")
        report = json.loads((self.output / "validation.json").read_text())
        self.assertEqual([row["name"] for row in report["results"]], ["import", *shards.engine.CASE_MARKERS])
        self.assertEqual(len(report["supplemental_files_sha256"]), 8)
        self.assertEqual(report["runtime_shards"]["producer_custody"], self.custody)
        # Packaged runtime evidence must include original producer receipts, not
        # merely the reassembled success summary.
        package = __import__("package_mainline_convergence").package
        delivery = self.root / "full-evidence-payload"
        (delivery / shards.engine.RUNTIMES["windows"]).parent.mkdir(parents=True)
        shutil.copyfile(self.build / Path(shards.engine.RUNTIMES["windows"]).name, delivery / shards.engine.RUNTIMES["windows"])
        evidence = package.stage_runtime_evidence(self.output, delivery, self.fixture.identity)
        self.assertEqual(len(evidence["supplemental"]), 8)

    def test_missing_artifact_and_mixed_source_are_refused(self):
        directory, value = self.values[1]
        value["source_commit"] = "f" * 40
        dump(directory / "shard.json", value)
        with self.assertRaisesRegex(RuntimeError, "foreign runtime shard"):
            self.assemble()
        shutil.rmtree(directory)
        with self.assertRaisesRegex(RuntimeError, "artifact inventory differs"):
            self.assemble()

    def test_smaller_watchdog_and_incomplete_windows_do_not_qualify(self):
        directory, original = self.values[0]
        for key, value in (("completed", False), ("status", "running"), ("workflow_attempt", "2"), ("execution_platform", "linux")):
            dump(directory / "shard.json", dict(original, **{key: value}))
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "foreign runtime shard"):
                self.assemble()
        value = copy.deepcopy(original)
        value["selection"]["case_watchdogs"]["import"] = 1
        dump(directory / "shard.json", value)
        with self.assertRaisesRegex(RuntimeError, "foreign runtime shard"):
            self.assemble()

    def test_changed_build_producer_or_engine_is_refused(self):
        directory, original = self.values[0]
        value = dict(original, build_provenance_sha256="0" * 64)
        dump(directory / "shard.json", value)
        with self.assertRaisesRegex(RuntimeError, "another build producer"):
            self.assemble()
        value = copy.deepcopy(original)
        value["godot"]["archive_sha512"] = "0" * 128
        dump(directory / "shard.json", value)
        with self.assertRaisesRegex(RuntimeError, "engine differs"):
            self.assemble()

    def test_rehashed_but_vacuous_case_cannot_pass_final_complete_contract(self):
        directory, value = self.values[0]
        name = value["selection"]["cases"][0]
        path = directory / (name + ".log")
        path.write_text("normal exit without required completion\n")
        value["log_sha256"][path.name] = shards.digest(path)
        dump(directory / "shard.json", value)
        with self.assertRaisesRegex(RuntimeError, "successful assertion summary"):
            self.assemble()
        self.assertFalse(shards.engine.manifest_path(self.output, "windows").exists())

    def test_source_log_mutation_and_supplemental_resealing_are_refused(self):
        directory, _ = self.values[0]
        (directory / "import.log").write_text("altered import\n")
        with self.assertRaisesRegex(RuntimeError, "log digest mismatch"):
            self.assemble()
        shutil.copyfile(self.build / "import.log", directory / "import.log")
        self.assemble()
        (self.output / "execution-shard-0.json").write_text("{}\n")
        with self.assertRaisesRegex(RuntimeError, "provenance digest mismatch"):
            shards.engine.verify_bundle(self.output, "windows", self.source, validated=True)

    def test_retained_attempt_is_selected_by_execution_not_largest_artifact_id(self):
        retained = [dict(job, id=3000 + number, run_attempt=2) for number, job in enumerate(self.jobs)]
        self.jobs.extend(retained)
        # Re-execute only shard one: the real new execution has a lower ID.
        self.jobs = [row for row in self.jobs if not (row["run_attempt"] == 2 and row["name"] == "execute windows cumulative shard 1")]
        self.add("execute windows cumulative shard 1", "mainline-runtime-shard-windows-1", 2, 2)
        selected = self.select(2)
        self.assertEqual(selected["runtime"]["producer_attempt"], "1")
        self.assertEqual([row["producer_attempt"] for row in selected["shards"].values()], ["1", "2", "1", "1"])

    def test_failed_newest_execution_missing_artifact_or_foreign_source_never_falls_back(self):
        self.add("execute windows cumulative shard 1", "mainline-runtime-shard-windows-1", 2, 2, conclusion="failure", artifact=False)
        with self.assertRaisesRegex(ValueError, "not successful"):
            self.select(2)
        self.jobs[-1]["conclusion"] = "success"
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous artifact"):
            self.select(2)
        self.jobs.pop()
        self.artifacts[-1]["workflow_run"]["head_sha"] = "f" * 40
        with self.assertRaises(ValueError):
            self.select()


if __name__ == "__main__":
    unittest.main()
