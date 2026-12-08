"""Adversarial tests of the new pair contract, not substitute native qualification.

Original native readers are explicit test doubles here. Their real source/runtime
proofs run unmodified in the producer and consumer; these tests isolate the new
cross-checkout provider, shared dependency and original-process receipt joins.
"""
from __future__ import annotations

import copy
import json
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
from unittest.mock import patch

import matched_windows_native_pair as pair


class PairContract(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.expected = "f" * 40
        self.roots = {arm: self.root / (arm + "-source") for arm in pair.SOURCES}
        self.calls = []
        self.provider = {"observer_source": self.expected, "observer_tree": "a" * 40,
                         "run_id": 12, "attempt": 3, "job_key": pair.JOB_KEY, "job_name": pair.JOB_NAME,
                         "workflow": pair.WORKFLOW, "branch": pair.BRANCH, "event": "push",
                         "compiled_sources_are_distinct_from_workflow_head": True}
        (self.root / "shared").mkdir()
        archive = self.root / "shared" / pair.STATIC
        archive.write_bytes(b"Test-only archive bytes; no compiled runtime claim.\n")
        self.shared = {"godot_cpp_commit": pair.GODOT_CPP, "library_sha256": pair.sha(archive),
                       "library_bytes": archive.stat().st_size, "header_inputs": {"include/test.hpp": "b" * 64},
                       "compiler_sha256": "c" * 64, "llvm_archive_sha256": pair.LLVM_ARCHIVE}
        self.process(self.root / "shared/dependency-build", "G", 3600)
        for arm in pair.SOURCES:
            directory = self.root / arm
            directory.mkdir()
            inputs = {f"native/test-only-input-{n}.cpp": "1" * 64 for n in range(151)}
            inputs.update({p: h if arm == "N" else "2" * 64 for p, h in pair.original.WORLD_INPUTS.items()})
            manifest = {"source_commit": pair.SOURCES[arm], "source_tree": pair.TREES[arm],
                        "source_inputs": inputs, "sha256": "3" * 64,
                        "accepted_runtime_publication": False,
                        "toolchain": {"godot_cpp_library_sha256": self.shared["library_sha256"], "compiler": "same pinned compiler"},
                        "build_inputs": {"tools/build_native_extension_windows.sh": "4" * 64}}
            pair.save(directory / "native-candidate.json", manifest)
            pair.save(directory / "candidate-provenance.json", {"sha256": manifest["sha256"], "source_inputs": inputs})
            captured = {"schema": "test-only-input-fixture", "source_commit": pair.SOURCES[arm],
                        "source_tree": pair.TREES[arm], "scopes": ["test-only"], "inputs": inputs}
            pair.save(directory / "input-before.json", captured)
            pair.save(directory / "native-input-custody.json", {**captured, "platform": "windows"})
            (directory / "source-sha.txt").write_text(pair.SOURCES[arm] + "\n")
            (directory / "runtime.sha256").write_text(manifest["sha256"] + "  " + pair.DLL + "\n")
            (directory / "toolchain.txt").write_text("godot_cpp_commit=" + pair.GODOT_CPP + "\nllvm_mingw_sha256=" + pair.LLVM_ARCHIVE
                + "\ngodot_cpp_library_sha256=" + self.shared["library_sha256"] + "\n")
            self.process(directory / "extension-build", arm, 3600)
            for phase in ("before", "after"):
                self.process(directory / ("metadata-" + phase), arm, 300)
                pair.save(directory / (phase + "-identity.json"), {"provider": self.provider, "shared_dependency": self.shared,
                          "source": {"commit": pair.SOURCES[arm], "tree": pair.TREES[arm], "native_inputs": captured}})
        self.document = {"schema": pair.SCHEMA, "status": "passed", "provider": self.provider,
                         "compiled_sources": pair.SOURCES, "compiled_trees": pair.TREES,
                         "shared_dependency": self.shared, "accepted_runtime_publication": False, "admission": False}
        self.seal()
        def git(root, *args):
            if root == pair.ROOT:
                self.assertEqual(args, ("rev-parse", self.expected + "^{tree}"))
                return "a" * 40
            arm = next(k for k, v in self.roots.items() if v == root)
            return pair.SOURCES[arm] if args == ("rev-parse", "HEAD") else pair.TREES[arm]
        def native(root, manifest, target):
            self.calls.append(("native", root, target))
            return {"manifest": json.loads(manifest.read_text()), "library": str(manifest.parent / pair.DLL)}
        def custody(root, record, manifest, target):
            self.calls.append(("custody", root, target))
            return {"inputs": 163}
        def generic(root, directory):
            self.calls.append(("generic", root, "windows"))
            return json.loads((directory / "candidate-provenance.json").read_text())
        for target, replacement in (("git", git), ("original.native_runtime.verify", native),
                                    ("original.custody.verify", custody),
                                    ("original.native_runtime.native_candidate_identity.verify", generic)):
            mocked = patch("matched_windows_native_pair." + target, replacement)
            mocked.start()
            self.addCleanup(mocked.stop)

    def process(self, directory, arm, seconds):
        directory.mkdir(parents=True)
        (directory / "command.log").write_text("Synthetic process receipt fixture only.\n")
        record = {"status": "passed", "returncode": 0, "natural_completion": True, "timed_out": False,
                  "complete": True, "timeout_seconds": seconds,
                  "source": {"commit": pair.SOURCES[arm], "tree": pair.TREES[arm], "run_id": "12",
                             "run_attempt": "3", "job": pair.JOB_KEY, "tracked_delta_sha256": None},
                  "log_sha256": pair.sha(directory / "command.log")}
        pair.save(directory / "receipt.json", record)

    def seal(self):
        self.document["members"] = {p.relative_to(self.root).as_posix(): {"sha256": pair.sha(p), "bytes": p.stat().st_size}
                                    for p in self.root.rglob("*") if p.is_file() and p.relative_to(self.root).as_posix() != "pair.json"}
        pair.save(self.root / "pair.json", self.document)

    def verify(self):
        return pair.verify_payload(self.root, self.roots, self.expected, 12, 3)

    def mutate(self, relative, key, value):
        path = self.root / relative
        record = json.loads(path.read_text())
        cursor = record
        for part in key[:-1]:
            cursor = cursor[part]
        cursor[key[-1]] = value
        pair.save(path, record)
        self.seal()

    def test_positive_calls_original_readers_for_both_real_source_slots(self):
        result = self.verify()
        self.assertEqual(set(result["runtime_custody"]), {"G", "N"})
        self.assertEqual(self.calls, [(reader, self.roots[arm], "windows")
                                    for arm in ("G", "N") for reader in ("native", "custody", "generic")])

    def test_provider_adversaries(self):
        for key, value in (("observer_source", pair.BASE), ("run_id", 13), ("attempt", 4),
                           ("job_key", "native-build"), ("job_name", "native-build (windows)"),
                           ("workflow", ".github/workflows/cumulative-runtime-delivery-001.yml"),
                           ("branch", "integration/cumulative-foundation-performance-closure-002"),
                           ("event", "pull_request"), ("compiled_sources_are_distinct_from_workflow_head", False)):
            with self.subTest(key=key):
                before = copy.deepcopy(self.document)
                self.document["provider"][key] = value
                self.seal()
                with self.assertRaises(ValueError):
                    self.verify()
                self.document = before
                self.seal()

    def test_compiled_source_is_not_workflow_source(self):
        self.document["compiled_sources"] = {**pair.SOURCES, "G": self.expected}
        self.seal()
        with self.assertRaises(ValueError):
            self.verify()

    def test_compiled_tree_refusal(self):
        self.document["compiled_trees"] = {**pair.TREES, "N": "f" * 40}
        self.seal()
        with self.assertRaises(ValueError):
            self.verify()

    def test_publication_scope_refusal(self):
        self.document["accepted_runtime_publication"] = True
        self.seal()
        with self.assertRaises(ValueError):
            self.verify()

    def test_archive_change_even_with_new_member_inventory_refuses(self):
        (self.root / "shared" / pair.STATIC).write_bytes(b"Different dependency")
        self.seal()
        with self.assertRaises(ValueError):
            self.verify()

    def test_new_hidden_named_member_refuses(self):
        (self.root / "G/pair.json").write_text("{}")
        with self.assertRaises(ValueError):
            self.verify()

    def test_per_arm_archive_mismatch(self):
        self.mutate("N/native-candidate.json", ("toolchain", "godot_cpp_library_sha256"), "0" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_shared_dependency_changed_after_build(self):
        self.mutate("N/after-identity.json", ("shared_dependency", "compiler_sha256"), "0" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_prebuild_capture_must_equal_sealed_inputs(self):
        self.mutate("N/input-before.json", ("inputs", "native/test-only-input-0.cpp"), "f" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_after_identity_must_keep_complete_prebuild_inputs(self):
        self.mutate("N/after-identity.json", ("source", "native_inputs", "inputs", "native/test-only-input-0.cpp"), "f" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_build_failure_timeout_incomplete_or_unknown_retirement_refuses(self):
        path = self.root / "N/extension-build/receipt.json"
        original_record = json.loads(path.read_text())
        for key, value in (("status", "failed"), ("returncode", 1), ("natural_completion", False),
                           ("timed_out", True), ("complete", False), ("timeout_seconds", 1201)):
            with self.subTest(key=key):
                record = {**original_record, key: value}
                pair.save(path, record)
                self.seal()
                with self.assertRaises(ValueError):
                    self.verify()

    def test_build_cannot_claim_observer_as_compiled_source(self):
        self.mutate("G/extension-build/receipt.json", ("source", "commit"), self.expected)
        with self.assertRaises(ValueError):
            self.verify()

    def test_metadata_original300_clock_is_required(self):
        self.mutate("G/metadata-before/receipt.json", ("timeout_seconds",), 600)
        with self.assertRaises(ValueError):
            self.verify()

    def test_build_log_mutation_refuses_even_with_new_inventory(self):
        (self.root / "G/extension-build/command.log").write_text("Altered")
        self.seal()
        with self.assertRaises(ValueError):
            self.verify()

    def test_generic_native_identity_mismatch(self):
        self.mutate("N/candidate-provenance.json", ("sha256",), "f" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_third_compiled_difference_refuses(self):
        key = "native/test-only-input-0.cpp"
        self.mutate("N/native-candidate.json", ("source_inputs", key), "f" * 64)
        self.mutate("N/candidate-provenance.json", ("source_inputs", key), "f" * 64)
        with self.assertRaises(ValueError):
            self.verify()


class MetadataBudget(unittest.TestCase):
    def test_shared_remaining_budget_caps_each_git_call(self):
        observed = []
        def command(args, **kwargs):
            observed.append(kwargs["timeout"])
            return subprocess.CompletedProcess(args, 0)
        with patch.object(subprocess, "run", command):
            with pair.metadata_budget(60, "adverse-shared"):
                subprocess.run(["git", "--version"], timeout=180)
                time.sleep(.002)
                subprocess.run(["git", "--version"], timeout=180)
        self.assertTrue(0 < observed[1] < observed[0] <= 60)
        self.assertIsNone(pair._METADATA_DEADLINE)

    def test_expired_budget_refuses_before_launch(self):
        with patch.object(subprocess, "run") as command:
            with self.assertRaises(ValueError):
                with pair.metadata_budget(.001, "adverse-expired"):
                    time.sleep(.005)
                    subprocess.run(["git", "--version"], timeout=180)
            command.assert_not_called()
        self.assertIsNone(pair._METADATA_DEADLINE)

    def test_compilers_cannot_enter_new_metadata_budget(self):
        with patch.object(subprocess, "run") as command:
            with self.assertRaises(ValueError):
                with pair.metadata_budget(60, "adverse-compiler"):
                    subprocess.run(["clang++", "-c", "world.cpp"], timeout=3600)
            command.assert_not_called()

    def test_hashing_observes_same_expired_deadline(self):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp)/'input'
            file.write_bytes(b'test')
            with self.assertRaises(ValueError):
                with pair.metadata_budget(.001, "adverse-hash"):
                    time.sleep(.005)
                    pair.sha(file)


if __name__ == "__main__":
    unittest.main()
