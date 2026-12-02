#!/usr/bin/env python3
"""File and Git custody regressions; these fixtures do not claim Godot execution."""
import copy
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package_production_convergence as package
from test_production_runtime_publication import SUCCESS_LOGS

engine = package.publication.engine


def dump(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


class PayloadTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.runtime = self.root / engine.RUNTIMES["windows"]
        self.runtime.parent.mkdir(parents=True)
        self.runtime.write_bytes(b"sealed-runtime-fixture")
        (self.root / "source.txt").write_bytes(b"sealed-source\n")
        self.manifest = {"mission": "PRODUCTION-CONVERGENCE-CLOSEOUT-001",
                         "owner_acceptance": "HOLD", "launcher": "Open Workbench.cmd",
                         "native_sha256": package.sha(self.runtime),
                         "files_sha256": package.files(self.root)}
        self.path = self.root / "candidate-manifest.json"
        dump(self.path, self.manifest)
        self.seal = package.sha(self.path)

    def test_complete_payload_verifies_without_modification(self):
        self.assertEqual(package.verify(self.root), self.manifest)
        package.verify_original_payload(self.root, self.manifest, self.seal)
        self.assertEqual(package.sha(self.path), self.seal)

    def test_missing_changed_or_extra_file_is_refused(self):
        path = self.root / "source.txt"
        for mutation in ("missing", "changed", "extra"):
            path.write_bytes(b"sealed-source\n")
            extra = self.root / "extra.txt"
            extra.unlink(missing_ok=True)
            if mutation == "missing":
                path.unlink()
            elif mutation == "changed":
                path.write_bytes(b"changed\n")
            else:
                extra.write_bytes(b"unexpected\n")
            with self.subTest(mutation=mutation), self.assertRaisesRegex(RuntimeError, "payload differs"):
                package.verify(self.root)

    def test_disposition_and_runtime_identity_cannot_be_relabelled(self):
        for change in ({"owner_acceptance": "ACCEPTED"}, {"mission": "foreign"},
                       {"launcher": "foreign.cmd"}, {"native_sha256": "0" * 64}):
            dump(self.path, self.manifest | change)
            with self.subTest(change=change), self.assertRaises(RuntimeError):
                package.verify(self.root)

    def test_resealing_changed_payload_cannot_replace_original_qualification_seal(self):
        (self.root / "source.txt").write_bytes(b"changed\n")
        dump(self.path, self.manifest | {"files_sha256": package.files(self.root)})
        with self.assertRaisesRegex(RuntimeError, "manifest changed during qualification"):
            package.verify_original_payload(self.root, self.manifest, self.seal)


class RuntimeEvidenceTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.source_root = self.directory / "source"
        self.source_root.mkdir()
        self.bundle = self.directory / "bundle"
        self.bundle.mkdir()
        self.destination = self.directory / "package"
        self.destination.mkdir()
        self.git("init", "--quiet")
        self.git("config", "user.name", "Evaluator custody fixture")
        self.git("config", "user.email", "evaluator-fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        for relative in engine.BUILD_EXACT | {"godot/native_extension/worker_poll_wait.hpp"}:
            path = self.source_root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            value = json.dumps(dict(engine.REQUEST_VALUE, request_sequence=1)) if relative == engine.REQUEST else "fixture"
            path.write_text(value + "\n", encoding="utf-8", newline="\n")
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "Custody fixture")
        self.source = self.git("rev-parse", "HEAD").decode().strip()
        patcher = mock.patch.object(engine, "ROOT", self.source_root)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch.dict(os.environ, {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + engine.BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + engine.WORKFLOW + "@refs/heads/" + engine.BRANCH,
            "GITHUB_SHA": self.source, "GITHUB_RUN_ID": "1234", "GITHUB_RUN_ATTEMPT": "1",
        })
        patcher.start()
        self.addCleanup(patcher.stop)
        # Only the format header is needed for a custody fixture, never execution.
        data = bytearray(160)
        data[:2] = b"MZ"
        struct.pack_into("<I", data, 60, 64)
        data[64:70] = b"PE\0\0\x64\x86"
        struct.pack_into("<H", data, 86, 0x2000)
        struct.pack_into("<H", data, 88, 0x20b)
        runtime = self.bundle / Path(engine.RUNTIMES["windows"]).name
        runtime.write_bytes(data)
        packaged = self.destination / engine.RUNTIMES["windows"]
        packaged.parent.mkdir(parents=True)
        packaged.write_bytes(data)
        self.runtime = engine.runtime_identity(runtime, "windows")
        context = engine.context(self.source)
        self.report = {
            "schema_version": 1, "source_commit": self.source, "platform": "windows",
            "workflow_run": context["workflow_run"], "workflow_attempt": "1",
            "runtime": self.runtime, "status": "passed", "completed": True,
            "scope": engine.EXECUTION_SCOPE, "results": [], "log_sha256": {},
            "godot": {"version": engine.GODOT_VERSION, "archive_sha512": engine.windows.GODOT_SHA512},
            "rapier_sha256": engine.RAPIER["windows"][1],
        }
        for name, value in {"import": "Clean import\n", **SUCCESS_LOGS}.items():
            log = self.bundle / (name + ".log")
            log.write_text(value, encoding="utf-8", newline="\n")
            self.report["log_sha256"][log.name] = package.sha(log)
            self.report["results"].append({
                "name": name, "status": "passed", "returncode": 0,
                "diagnostic_error": False, "launch_error": None, "skip_messages": [],
                "user_data_isolation": {"policy": "fresh-per-case-v1", "directory": name,
                                        "removed_after_exit": True},
            })
        dump(self.bundle / "validation.json", self.report)
        self.manifest = context | engine.input_ledgers(self.source) | self.runtime | {
            "schema_version": 1, "platform": "windows", "evidence": engine.EVIDENCE,
            "status": "validated-development-runtime", "build_attempt": "1", "toolchain": "fixture-only",
            "validation_output": "production-convergence-runtime-windows-1234-1/validation.json",
            "validation_sha256": package.sha(self.bundle / "validation.json"),
        }
        self.manifest_path = engine.manifest_path(self.bundle, "windows")
        dump(self.manifest_path, self.manifest)
        self.identity = {"source_commit": self.source, "native_sha256": self.runtime["sha256"]}

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.source_root), *args], stderr=subprocess.PIPE)

    def test_valid_evidence_copies_exact_receipts_and_all_logs(self):
        result = package.stage_runtime_evidence(self.bundle, self.destination, self.identity)
        self.assertEqual((self.destination / result["provenance"]).read_bytes(), self.manifest_path.read_bytes())
        self.assertEqual((self.destination / result["validation"]).read_bytes(),
                         (self.bundle / "validation.json").read_bytes())
        self.assertEqual(len(result["logs"]), 1 + len(SUCCESS_LOGS))
        for name in result["logs"]:
            self.assertEqual((self.destination / name).read_bytes(), (self.bundle / Path(name).name).read_bytes())

    def test_changed_packaged_dll_is_refused(self):
        (self.destination / engine.RUNTIMES["windows"]).write_bytes(b"changed")
        with self.assertRaisesRegex(RuntimeError, "differs from the packaged DLL"):
            package.stage_runtime_evidence(self.bundle, self.destination, self.identity)

    def test_changed_log_is_refused(self):
        (self.bundle / "test_wave_flow.log").write_text("changed\n", encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError, "log digest mismatch"):
            package.stage_runtime_evidence(self.bundle, self.destination, self.identity)

    def test_rehashed_incomplete_report_is_refused(self):
        report = copy.deepcopy(self.report)
        report["results"].pop()
        dump(self.bundle / "validation.json", report)
        dump(self.manifest_path, self.manifest | {"validation_sha256": package.sha(self.bundle / "validation.json")})
        with self.assertRaisesRegex(RuntimeError, "Incomplete focused case coverage"):
            package.stage_runtime_evidence(self.bundle, self.destination, self.identity)

    def test_foreign_source_provenance_is_refused(self):
        dump(self.manifest_path, self.manifest | {"source_commit": "f" * 40})
        with self.assertRaisesRegex(RuntimeError, "Runtime provenance mismatch"):
            package.stage_runtime_evidence(self.bundle, self.destination, self.identity)

    def test_retained_producer_attempt_passes_but_relabelled_artifact_does_not(self):
        with mock.patch.dict(os.environ, {"GITHUB_RUN_ATTEMPT": "2"}):
            engine.verify_bundle(self.bundle, "windows", self.source, validated=True)
            dump(self.manifest_path, self.manifest | {
                "validation_output": "production-convergence-runtime-windows-1234-2/validation.json"})
            with self.assertRaisesRegex(RuntimeError, "producer attempt"):
                engine.verify_bundle(self.bundle, "windows", self.source, validated=True)


if __name__ == "__main__":
    unittest.main()
