#!/usr/bin/env python3
"""Adversarial joins for the fixed, separate-source Linux producer."""
from __future__ import annotations
import copy
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock
import linux_native_producer as p


class SourceContract(unittest.TestCase):
    def setUp(self):
        self.observer = {"source": "a" * 40, "tree": "b" * 40}
        self.compiled = {"source": p.SOURCE, "tree": p.TREE}
        self.env = {"GITHUB_SHA": "a" * 40, "GITHUB_REF": "refs/heads/" + p.BRANCH,
                    "GITHUB_EVENT_NAME": "push", "GITHUB_REPOSITORY": "techrote/cybersand",
                    "GITHUB_JOB": "linux-build", "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1"}

    def check(self, changed=None):
        p.validate_source_contract(self.observer, self.compiled, self.env,
                                   list(p.FRONTIER) if changed is None else changed)

    def test_real_separate_source_contract(self):
        self.check()

    def test_foreign_compiled_source(self):
        self.compiled["source"] = "c" * 40
        with self.assertRaises(ValueError): self.check()

    def test_foreign_compiled_tree(self):
        self.compiled["tree"] = "c" * 40
        with self.assertRaises(ValueError): self.check()

    def test_source_identity_substitution(self):
        self.observer["source"] = p.SOURCE
        self.env["GITHUB_SHA"] = p.SOURCE
        with self.assertRaises(ValueError): self.check()

    def test_wrong_actual_provider_sha(self):
        self.env["GITHUB_SHA"] = p.SOURCE
        with self.assertRaises(ValueError): self.check()

    def test_wrong_branch(self):
        self.env["GITHUB_REF"] = "refs/heads/main"
        with self.assertRaises(ValueError): self.check()

    def test_wrong_provider_event(self):
        self.env["GITHUB_EVENT_NAME"] = "workflow_dispatch"
        with self.assertRaises(ValueError): self.check()

    def test_wrong_repository(self):
        self.env["GITHUB_REPOSITORY"] = "foreign/cybersand"
        with self.assertRaises(ValueError): self.check()

    def test_wrong_job(self):
        self.env["GITHUB_JOB"] = "other"
        with self.assertRaises(ValueError): self.check()

    def test_nonpositive_run_attempt(self):
        self.env["GITHUB_RUN_ATTEMPT"] = "0"
        with self.assertRaises(ValueError): self.check()

    def test_malformed_run(self):
        self.env["GITHUB_RUN_ID"] = "latest"
        with self.assertRaises(ValueError): self.check()

    def test_production_frontier_mutation(self):
        with self.assertRaises(ValueError): self.check(list(p.FRONTIER) + ["native/src/world.cpp"])

    def test_missing_observer_file(self):
        with self.assertRaises(ValueError): self.check(list(p.FRONTIER)[:-1])

    def test_duplicate_frontier(self):
        with self.assertRaises(ValueError): self.check(list(p.FRONTIER) + [p.HELPER])


class CapacityContract(unittest.TestCase):
    def setUp(self):
        SourceContract.setUp(self)
        self.record = {"schema": "cybersand-native-build-capacity-v1", "target": "linux",
                       "maximum_admitted_jobs": 4, "selected_scons_jobs": 2, "reason": "test",
                       "source": {"commit": self.observer["source"], "tree": self.observer["tree"],
                                  "tracked_delta_sha256": None, "run_id": "123",
                                  "run_attempt": "1", "job": "linux-build"}}

    def check_capacity(self):
        p.validate_capacity(self.record, self.observer, self.env, (2, "test"))

    def test_true_observer_capacity(self):
        self.check_capacity()

    def test_compiled_source_cannot_label_observer_capacity(self):
        self.record["source"]["commit"] = p.SOURCE
        with self.assertRaises(ValueError): self.check_capacity()

    def test_capacity_foreign_attempt(self):
        self.record["source"]["run_attempt"] = "2"
        with self.assertRaises(ValueError): self.check_capacity()

    def test_capacity_changed_source(self):
        self.record["source"]["tracked_delta_sha256"] = "c" * 64
        with self.assertRaises(ValueError): self.check_capacity()

    def test_capacity_predicate_disagrees(self):
        self.record["selected_scons_jobs"] = 4
        with self.assertRaises(ValueError): self.check_capacity()


class NativeContract(unittest.TestCase):
    def setUp(self):
        self.before = {"schema": "cybersand.cumulative-native-input-custody.v1",
                       "source_commit": p.SOURCE, "source_tree": p.TREE,
                       "scopes": ["native"], "inputs": {"native/source.cpp": {"sha256": "b"*64}}}
        self.manifest = {"source_commit": p.SOURCE, "source_tree": p.TREE, "platform": "linux",
                         "artifact": p.NATIVE, "sha256": "a"*64, "size": 4096,
                         "source_inputs": {"native/source.cpp": "b"*64},
                         "accepted_runtime_publication": False}
        self.custody = dict(copy.deepcopy(self.before), platform="linux",
                            native_manifest_sha256="c"*64, native_sha256="a"*64,
                            accepted_runtime_publication=False)
        self.files = {p.NATIVE: {"bytes": 4096, "sha256": "a"*64},
                      p.RAPIER: {"bytes": 4096, "sha256": p.RAPIER_SHA}}

    def check(self):
        p.validate_native_join(self.before, self.custody, self.manifest, "c"*64, self.files)

    def test_original_native_full_generic_joins(self):
        self.check()

    def test_changed_complete_inputs(self):
        self.custody["inputs"]["native/source.cpp"]["sha256"] = "d"*64
        with self.assertRaises(ValueError): self.check()

    def test_foreign_native_source(self):
        self.manifest["source_commit"] = "d"*40
        with self.assertRaises(ValueError): self.check()

    def test_false_publication_credit(self):
        self.manifest["accepted_runtime_publication"] = True
        with self.assertRaises(ValueError): self.check()

    def test_wrong_manifest_digest(self):
        self.custody["native_manifest_sha256"] = "d"*64
        with self.assertRaises(ValueError): self.check()

    def test_wrong_native_bytes(self):
        self.files[p.NATIVE]["sha256"] = "d"*64
        with self.assertRaises(ValueError): self.check()

    def test_wrong_native_size(self):
        self.files[p.NATIVE]["bytes"] = 4095
        with self.assertRaises(ValueError): self.check()

    def test_wrong_backend_bytes(self):
        self.files[p.RAPIER]["sha256"] = "d"*64
        with self.assertRaises(ValueError): self.check()

    def test_extra_runtime_file(self):
        self.files["foreign.so"] = {"bytes": 4, "sha256": "d"*64}
        with self.assertRaises(ValueError): self.check()

    def test_empty_complete_capture(self):
        self.before["inputs"] = {}
        self.custody["inputs"] = {}
        with self.assertRaises(ValueError): self.check()


class MetadataContract(unittest.TestCase):
    def test_expired_budget_refuses_before_git(self):
        with mock.patch.object(p.time, "monotonic", side_effect=[1, 182]):
            b = p.Metadata()
            with mock.patch.object(p.subprocess, "run") as run:
                with self.assertRaises(ValueError): b.git(Path("."), "status")
                run.assert_not_called()

    def test_late_zero_exit_still_refuses(self):
        with mock.patch.object(p.time, "monotonic", side_effect=[1, 2, 182]):
            b = p.Metadata()
            with mock.patch.object(p.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"ok")):
                with self.assertRaises(ValueError): b.git(Path("."), "status")

    def test_two_git_calls_share_remaining_budget(self):
        with mock.patch.object(p.time, "monotonic", side_effect=[1, 2, 160, 170, 180]):
            b = p.Metadata()
            with mock.patch.object(p.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"ok")) as run:
                b.git(Path("."), "status")
                b.git(Path("."), "status")
                self.assertEqual([c.kwargs["timeout"] for c in run.call_args_list], [30.0, 11])


class RealGitBoundary(unittest.TestCase):
    def test_actual_two_checkout_source_record_and_untracked_refusal(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            compiled, observer = root/"compiled", root/"observer"
            compiled.mkdir()
            def git(at, *args):
                return subprocess.check_output(["git", "-C", str(at), *args], stderr=subprocess.DEVNULL).decode().strip()
            git(compiled, "init")
            git(compiled, "config", "user.email", "qualification@example.invalid")
            git(compiled, "config", "user.name", "qualification")
            for path in (p.ORIGINAL_WORKFLOW, p.CAPACITY, "tools/ci/execution_telemetry.py",
                         "tools/ci/execution_policy.py", "godot/tests/support/ci_execution_policy.json"):
                dest = compiled/path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_text("source fixture\n")
            git(compiled, "add", ".")
            git(compiled, "commit", "-m", "immutable compiled fixture")
            source, tree = git(compiled, "rev-parse", "HEAD"), git(compiled, "rev-parse", "HEAD^{tree}")
            subprocess.check_call(["git", "clone", "--quiet", str(compiled), str(observer)])
            git(observer, "config", "user.email", "qualification@example.invalid")
            git(observer, "config", "user.name", "qualification")
            for path in sorted(p.FRONTIER):
                dest = observer/path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_text("observer fixture\n")
            git(observer, "add", ".")
            git(observer, "commit", "-m", "only observer frontier")
            env = {"GITHUB_SHA": git(observer, "rev-parse", "HEAD"),
                   "GITHUB_REF": "refs/heads/"+p.BRANCH, "GITHUB_EVENT_NAME": "push",
                   "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_RUN_ID": "123",
                   "GITHUB_RUN_ATTEMPT": "1", "GITHUB_JOB": "linux-build"}
            with mock.patch.object(p, "SOURCE", source), mock.patch.object(p, "TREE", tree):
                record = p.source_record(observer, compiled, p.Metadata(), env)
                self.assertEqual(record["compiled"], {"source": source, "tree": tree})
                self.assertNotEqual(record["observer"]["source"], source)
                (compiled/"foreign.py").write_text("raise RuntimeError\n")
                with self.assertRaises(ValueError):
                    p.source_record(observer, compiled, p.Metadata(), env)


if __name__ == "__main__":
    unittest.main()
