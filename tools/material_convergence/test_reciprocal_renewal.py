"""Custody counterexamples for the bounded reciprocal source-coherence renewal.

Synthetic ELF/PE headers and process receipts below test the reader only. They
are not native execution, qualification evidence, or publication inputs.
"""
from copy import deepcopy
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import reciprocal_renewal as subject

SOURCE = "a" * 40
PIN = {"sha256": "c" * 64, "bytes": 123, "version": "test archive fixture"}
NATIVE_MARKERS = {
    "test_assembly": "SWARM004_ASSEMBLY: PASS checks=1",
    "test_reciprocal_mosaic": "reciprocal MOSAIC tests: 1 passed, 0 failed, 1 checks",
    "test_reciprocal": "reciprocal checks=1 both=1 joints=1 complete=1",
    "test_swarm005": "SWARM005_NATIVE_PILOT: PASS tests=1/1 assertions=1",
    "test_swarm006_source": "SWARM006_SOURCE_OPPORTUNITIES: PASS tests=1/1 assertions=1",
    "test_swarm006_admission": "recovery admission tests: 1 passed, 0 failed, 1 assertions",
    "test_custody_hash": "custody hash: 1 assertions PASS",
    "test_swarm006_recovery": "SWARM006 recovery: 1 groups passed, 0 failed; 1 assertions",
}


def fixture_result(definition):
    return {"schema": 5, "type": "reciprocal_assembly", "source": SOURCE,
        "input": {owner: {"source": SOURCE, "definition": prefix + definition,
                          "seed": 605, "fixture": "island", "profile": {"name": "industrial"},
                          "width": 192, "height": 112}
                  for owner, prefix in (("frame", "frameweaver.frontier-growth-v0."),
                                        ("mosaic", "mosaic.prepared-regions-v0."))},
        "cells": [0] * (192 * 112), "status": "complete", "can_apply": True,
        "metrics": {"hard_violations": 0, "protected_violations": 0, "still_required": 0,
                    "total_charged_work": 4, "frame_work": 1, "mosaic_work": 1, "solver_work": 1, "shared_work": 1}}


class ReciprocalCustody(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.definition = subject.swarm_check.definition_inputs(subject.ROOT)[0]
        cls.dry_logs = {}
        for target in ("linux", "windows"):
            command = subject.make_command("make", "/usr/bin/g++", subject.ROOT,
                                           Path("/producer/bundle/objects"), target)
            command.insert(1, "--dry-run")
            cls.dry_logs[target] = subprocess.check_output(command, text=True, timeout=30)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bundle, self.execution = self.root / "bundle", self.root / "execution"
        self.identity = {"source_commit": SOURCE, "source_tree": "b" * 40,
            "source_inputs_sha256": {"native/test.cpp": subject.sha(b"reader fixture\n")},
            "build_inputs_sha256": {"tools/test.py": subject.sha(b"controller fixture\n")},
            "native_definition_sha256": self.definition,
            "native_definition_inputs_sha256": {"native/test.cpp": subject.sha(b"reader fixture\n")}}
        for target, raw in (("native/test.cpp", b"reader fixture\n"), ("tools/test.py", b"controller fixture\n")):
            path = self.bundle / "sources" / target
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(raw)
        for path in (self.bundle / "logs", self.bundle / "payload", self.bundle / "objects", self.execution):
            path.mkdir()
        self.enterContext(patch.object(subject, "source_identity", return_value=self.identity))
        self.enterContext(patch.object(subject.swarm_check, "definition_inputs",
                                      return_value=(self.definition, self.identity["native_definition_inputs_sha256"])))
        self.enterContext(patch.object(subject, "windows_toolchain_pin", return_value=PIN))

    def process(self, directory, label, command, text, timeout, cwd):
        log = directory / (label + ".log")
        log.write_text(text)
        row = {"command": list(map(str, command)), "cwd": str(cwd), "timeout_seconds": timeout,
               "process_id": 999, "returncode": 0, "wall_seconds": .01, "log": log.name,
               "log_sha256": subject.digest(log)}
        subject.write(log.with_suffix(".receipt.json"), row)
        return row

    def fixture(self, target):
        context = {"repository": "techrote/cybersand", "branch": subject.BRANCH, "workflow": subject.WORKFLOW,
                   "source_commit": SOURCE, "run_id": 123, "run_attempt": 1, "job": "fixture-only",
                   "host_os": "Linux", "machine": "x86_64"}
        report = {"schema": "cybersand.material-closure-004.reciprocal-build.v1", "status": "built-not-executed",
                  **self.identity, "build_commit": SOURCE, "platform": target, "build_context": context,
                  "qualification_programme": subject.QUALIFICATION,
                  "cli": subject.expected_files(target)[0], "files": {}, "processes": {}}
        header = bytearray(128)
        if target == "linux":
            header[:6] = b"\x7fELF\x02\x01"
            struct.pack_into("<H", header, 18, 62)
        else:
            header[:2] = b"MZ"
            struct.pack_into("<I", header, 0x3c, 64)
            header[64:70] = b"PE\0\0\x64\x86"
        for name in subject.expected_files(target):
            raw = header + name.encode()
            for directory in ("payload", "objects"):
                (self.bundle / directory / name).write_bytes(raw)
            report["files"][name] = {"sha256": subject.sha(raw), "bytes": len(raw)}
        compiler, stage, objects = "/usr/bin/g++", PurePosixPath("/producer/bundle/sources"), PurePosixPath("/producer/bundle/objects")
        report["toolchain"] = {"compiler_path": compiler, "compiler_binary_sha256": "d" * 64,
            "version": "g++ (Ubuntu) 13.3.0" if target == "linux" else "clang version 23.1.0",
            "target": "x86_64-linux-gnu" if target == "linux" else "x86_64-w64-windows-gnu"}
        if target == "windows": report["toolchain"]["archive"] = PIN
        for label, option, field in (("compiler-version", "--version", "version"), ("compiler-target", "-dumpmachine", "target")):
            report["processes"][label] = self.process(self.bundle / "logs", label, [compiler, option],
                                                      report["toolchain"][field], 60, "/producer/repository")
        command = subject.make_command("make", compiler, stage, objects, target)
        report["processes"]["make"] = self.process(self.bundle / "logs", "make", command,
                                                   self.dry_logs[target], 2700, "/producer/repository")
        compilation = subject.compiler_commands(self.dry_logs[target], compiler, objects, target, self.definition)
        report["compiler_commands"] = compilation["commands"]
        report["object_files"] = {}
        for name in compilation["objects"]:
            raw = ("synthetic reader fixture " + name).encode()
            (self.bundle / "objects" / name).write_bytes(raw)
            report["object_files"][name] = {"sha256": subject.sha(raw), "bytes": len(raw)}
        if target == "linux":
            text = "(GLIBC_2.34) (GLIBCXX_3.4.30) (CXXABI_1.3.9)"
            report["processes"]["linux-floor"] = self.process(self.bundle / "logs", "linux-floor",
                ["objdump", "-T", "/producer/bundle/payload/gentek_reciprocal"], text, 60, "/producer/repository")
            report["linux_floor"] = subject.floor.symbol_versions(text)
        subject.write(self.bundle / subject.MANIFEST, report)
        path = PureWindowsPath if target == "windows" else PurePosixPath
        consumer_bundle = path(r"D:\download\bundle" if target == "windows" else "/consumer/download/bundle")
        consumer_execution = path(r"D:\unrelated\execution" if target == "windows" else "/consumer/unrelated/execution")
        context = {**context, "host_os": "Windows" if target == "windows" else "Linux", "job": "independent-fixture-only"}
        result = {"schema": "cybersand.material-closure-004.reciprocal-execution.v1", "status": "passed",
            "source_commit": SOURCE, "platform": target, "build_manifest_sha256": subject.digest(self.bundle / subject.MANIFEST),
            "context": context, "bundle_directory": str(consumer_bundle), "execution_directory": str(consumer_execution),
            "full_original_test_population_complete": True, "repeated_cli_bytes_equal": True, "tests": [], "cli_runs": []}
        suffix = ".exe" if target == "windows" else ""
        for name, marker in NATIVE_MARKERS.items():
            row = self.process(self.execution, name, [consumer_bundle / "payload" / (name + suffix)],
                               marker, 180, consumer_execution)
            result["tests"].append({"name": name, "process": row, "binary_sha256": report["files"][name + suffix]["sha256"]})
        native = fixture_result(self.definition)
        native["input"]["options"] = {"rounds": 4}
        raw = json.dumps(native).encode()
        for index in (0, 1):
            (self.execution / f"single-{index}.json").write_bytes(raw)
            row = self.process(self.execution, f"single-{index}", [consumer_bundle / "payload" / report["cli"], "single",
                consumer_execution / f"single-{index}.json", SOURCE, *subject.FIXTURE], "fixture-only", 180, consumer_execution)
            result["cli_runs"].append({"process": row, "binary_sha256": report["files"][report["cli"]]["sha256"],
                                       "result": subject.single_result(raw, SOURCE, self.definition)})
        subject.write(self.execution / subject.EXECUTION, result)
        subject.write(self.execution / "binding.json", subject.binding(report, subject.digest(self.execution / subject.EXECUTION)))
        return report, result

    def test_original_makefile_target_inventory_and_strict_compile_commands(self):
        for target, text in self.dry_logs.items():
            result = subject.compiler_commands(text, "/usr/bin/g++", PurePosixPath("/producer/bundle/objects"), target, self.definition)
            self.assertEqual(len(result["commands"]), 35)
            self.assertEqual(len(result["objects"]), 26)
            for forged in (text.replace("-Werror", ""), text.replace("-O2", "-O3"), text + text,
                           text.replace(self.definition, "0" * 64)):
                with self.assertRaises(ValueError):
                    subject.compiler_commands(forged, "/usr/bin/g++", PurePosixPath("/producer/bundle/objects"), target, self.definition)

    def test_portable_linux_build_and_execution_custody(self):
        self.fixture("linux")
        result = subject.verify(SOURCE, self.bundle, self.execution)
        self.assertEqual(result["status"], "passed")
        self.assertFalse(result["binding"]["reciprocal_research_acceptance"])
        self.assertEqual(result["cli_payload"], str(self.bundle / "payload/gentek_reciprocal"))

    def test_portable_windows_execution_is_readable_on_linux(self):
        self.fixture("windows")
        self.assertEqual(subject.verify(SOURCE, self.bundle, self.execution)["status"], "passed")

    def test_008_route_preserves_complete_portable_consumer_custody(self):
        report, result = self.fixture("windows")
        for context in (report["build_context"], result["context"]):
            context.update(branch=subject.MEGAFLORA_BRANCH, workflow=subject.MEGAFLORA_WORKFLOW)
        subject.write(self.bundle / subject.MANIFEST, report)
        result["build_manifest_sha256"] = subject.digest(self.bundle / subject.MANIFEST)
        subject.write(self.execution / subject.EXECUTION, result)
        subject.write(self.execution / "binding.json", subject.binding(report, subject.digest(self.execution / subject.EXECUTION)))
        self.assertEqual("passed", subject.verify(SOURCE, self.bundle, self.execution)["status"])
        # Both routes are allowed individually; their receipts cannot be joined.
        result["context"].update(branch=subject.BRANCH, workflow=subject.WORKFLOW)
        subject.write(self.execution / subject.EXECUTION, result)
        subject.write(self.execution / "binding.json", subject.binding(report, subject.digest(self.execution / subject.EXECUTION)))
        with self.assertRaisesRegex(ValueError, "producer join differs"):
            subject.verify(SOURCE, self.bundle, self.execution)

    def test_portable_reader_rejects_wrong_binary_source_object_and_log(self):
        self.fixture("linux")
        for relative in ("payload/gentek_reciprocal", "objects/gentek_reciprocal", "objects/reciprocal.o",
                         "sources/native/test.cpp", "logs/compiler-version.log", "logs/make.log"):
            path = self.bundle / relative
            original = path.read_bytes()
            path.write_bytes(original + b"changed")
            with self.subTest(path=relative), self.assertRaises(ValueError):
                subject.verify(SOURCE, self.bundle, self.execution)
            path.write_bytes(original)

    def test_same_basename_elsewhere_does_not_prove_shipped_executable_ran(self):
        report, result = self.fixture("windows")
        run = result["tests"][0]["process"]
        run["command"][0] = r"D:\unqualified\test_assembly.exe"
        subject.write((self.execution / run["log"]).with_suffix(".receipt.json"), run)
        subject.write(self.execution / subject.EXECUTION, result)
        subject.write(self.execution / "binding.json", subject.binding(report, subject.digest(self.execution / subject.EXECUTION)))
        with self.assertRaisesRegex(ValueError, "actual test binary"):
            subject.verify(SOURCE, self.bundle, self.execution)

    def test_foreign_source_workflow_host_or_attempt_cannot_join(self):
        report, result = self.fixture("windows")
        for field, value in (("source_commit", "b" * 40), ("workflow", "other.yml"), ("host_os", "Linux"),
                             ("run_id", 456), ("run_attempt", 0)):
            forged = deepcopy(result)
            forged["context"][field] = value
            subject.write(self.execution / subject.EXECUTION, forged)
            with self.subTest(field=field), self.assertRaises(ValueError):
                subject.verify(SOURCE, self.bundle, self.execution)
        subject.write(self.execution / subject.EXECUTION, result)
        report["build_context"]["workflow"] = "other.yml"
        subject.write(self.bundle / subject.MANIFEST, report)
        with self.assertRaises(ValueError):
            subject.verify_build(self.bundle, SOURCE)

    def test_wrong_native_definition_protocol_or_material_cannot_pass(self):
        value = fixture_result(self.definition)
        value["input"]["options"] = {"rounds": 4}
        for case in ("source", "schema", "definition", "material", "apply", "geometry"):
            forged = deepcopy(value)
            if case == "source": forged["source"] = "b" * 40
            if case == "schema": forged["schema"] = 6
            if case == "definition": forged["input"]["frame"]["definition"] += "stale"
            if case == "material": forged["cells"][0] = 10
            if case == "apply": forged["can_apply"] = False
            if case == "geometry": forged["metrics"]["protected_violations"] = 1
            with self.subTest(case=case), self.assertRaises(ValueError):
                subject.single_result(json.dumps(forged).encode(), SOURCE, self.definition)

    def test_native_failure_or_missing_original_test_is_not_qualification(self):
        _, result = self.fixture("linux")
        result["tests"].pop()
        subject.write(self.execution / subject.EXECUTION, result)
        with self.assertRaises(ValueError):
            subject.verify(SOURCE, self.bundle, self.execution)

    def test_missing_measured_closure_is_refused_but_sparse_diagnostics_stay_absent(self):
        value = fixture_result(self.definition)
        value["input"]["options"] = {"rounds": 4}
        del value["metrics"]["hard_violations"]
        del value["metrics"]["protected_violations"]
        actual = subject.single_result(json.dumps(value).encode(), SOURCE, self.definition)
        self.assertEqual(actual["sparse_failure_diagnostic_flags"], {"hard_violations": None, "protected_violations": None})
        for case in ("empty metrics", "missing closure", "missing work", "boolean work", "mosaic dimensions"):
            forged = deepcopy(value)
            if case == "empty metrics":
                forged.update(status="blocked", can_apply=False, metrics={})
            if case == "missing closure": del forged["metrics"]["still_required"]
            if case == "missing work": del forged["metrics"]["total_charged_work"]
            if case == "boolean work": forged["metrics"]["total_charged_work"] = True
            if case == "mosaic dimensions": forged["input"]["mosaic"]["width"] = 1
            with self.subTest(case=case), self.assertRaises(ValueError):
                subject.single_result(json.dumps(forged).encode(), SOURCE, self.definition)


class ExactHostedRoutes(unittest.TestCase):
    def environment(self, branch, workflow):
        return {"GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_REF": "refs/heads/" + branch,
                "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + workflow + "@refs/heads/" + branch,
                "GITHUB_SHA": SOURCE, "GITHUB_EVENT_NAME": "workflow_dispatch",
                "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1", "GITHUB_JOB": "fixture-only"}

    def test_only_registered_exact_pairs_accept_for_both_reader_and_execution(self):
        with patch.object(subject, "git", return_value=(SOURCE + "\n").encode()):
            for branch, workflow in subject.HOSTED_ROUTES.items():
                with self.subTest(branch=branch), patch.dict(subject.os.environ, self.environment(branch, workflow), clear=True):
                    value = subject.context(SOURCE)
                    subject.verify_context(value, SOURCE, value["host_os"])
                    self.assertEqual((branch, workflow), (value["branch"], value["workflow"]))
                    helpers = subject.build_helpers(workflow)
                    self.assertEqual([workflow], [path for path in helpers if path.startswith(".github/workflows/")])

    def test_mismatched_pairs_unregistered_branches_and_wrong_head_refuse(self):
        pairs = ((subject.BRANCH, subject.MEGAFLORA_WORKFLOW),
                 (subject.MEGAFLORA_BRANCH, subject.WORKFLOW),
                 ("integration/unregistered", subject.MEGAFLORA_WORKFLOW))
        with patch.object(subject, "git", return_value=(SOURCE + "\n").encode()):
            for branch, workflow in pairs:
                with self.subTest(branch=branch, workflow=workflow), patch.dict(subject.os.environ, self.environment(branch, workflow), clear=True):
                    with self.assertRaisesRegex(ValueError, "exact-source hosted workflow"):
                        subject.context(SOURCE)
                    with self.assertRaisesRegex(ValueError, "hosted source/run/target context differs"):
                        subject.verify_context({"repository": "techrote/cybersand", "branch": branch,
                                                "workflow": workflow}, SOURCE, "Linux")
        with patch.dict(subject.os.environ, self.environment(subject.MEGAFLORA_BRANCH, subject.MEGAFLORA_WORKFLOW), clear=True):
            with patch.object(subject, "git", return_value=("b" * 40 + "\n").encode()):
                with self.assertRaisesRegex(ValueError, "checkout differs"):
                    subject.context(SOURCE)
        with self.assertRaisesRegex(ValueError, "unregistered source-coherence workflow"):
            subject.build_helpers(".github/workflows/unregistered.yml")


if __name__ == "__main__":
    unittest.main()
