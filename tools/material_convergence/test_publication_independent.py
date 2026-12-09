"""Independent negative controls for the exact eight-path publication boundary.

These are synthetic reader fixtures, never runtime admission evidence.
"""
from copy import deepcopy
import json
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import documentation
import publication as subject
import publication_scope as scope

SOURCE = "a" * 40


class IndexBoundary(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.enterContext(patch.object(subject, "ROOT", self.root))
        self.enterContext(patch.object(subject, "BRANCH", subject.CLOSURE_BRANCH))
        self.context = self.enterContext(patch.object(subject.engine, "context"))
        self.reciprocal = self.enterContext(patch.object(subject, "reciprocal_files"))
        self.paths = set(scope.paths(scope.CLOSURE_REF))
        self.modes = {name: "100755" if name == scope.RECIPROCAL_RUNTIMES["linux"] else "100644" for name in self.paths}
        self.pointer = b"version https://git-lfs.github.com/spec/v1\noid sha256:" + b"b" * 64 + b"\nsize 123\n"
        self.staged = {}
        for target, relative in subject.engine.RUNTIMES.items():
            manifest = {"source_commit": SOURCE, "status": "validated-development-runtime", "sha256": "b" * 64, "size": 123}
            raw = (json.dumps(manifest) + "\n").encode()
            name = subject.engine.MANIFESTS[target]
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(raw)
            self.staged[name] = raw
            self.staged[relative] = self.pointer
        self.enterContext(patch.object(subject.engine, "runtime_identity", return_value={"sha256": "b" * 64, "size": 123}))
        self.enterContext(patch.object(subject.custody, "git", side_effect=self.git))

    def git(self, root, *args):
        if args[:3] == ("diff", "--cached", "--name-only"):
            return b"\0".join(name.encode() for name in sorted(self.paths)) + b"\0"
        if args[:2] == ("ls-files", "--stage"):
            name = args[-1]
            return f"{self.modes[name]} {'c' * 40} 0\t{name}\n".encode()
        if args[0] == "show": return self.staged[args[1][1:]]
        raise AssertionError(args)

    def check(self):
        subject.check_index(SimpleNamespace(source_sha=SOURCE))

    def test_exact_eight_paths_preserve_linux_executable_mode(self):
        self.check()
        self.context.assert_called_once_with(SOURCE)
        self.reciprocal.assert_called_once_with(SOURCE)
        self.assertEqual(self.modes[scope.RECIPROCAL_RUNTIMES["linux"]], "100755")
        self.modes[scope.RECIPROCAL_RUNTIMES["linux"]] = "100644"
        with self.assertRaisesRegex(ValueError, "stage-zero"):
            self.check()

    def test_extra_or_missing_path_is_refused_before_byte_access(self):
        original = self.paths.copy()
        for changed in (original | {"native/src/world.cpp"}, original - {scope.RECIPROCAL_BINDINGS["windows"]}):
            self.paths = changed
            with self.assertRaisesRegex(ValueError, "exactly its eight"):
                self.check()
        self.reciprocal.assert_not_called()

    def test_altered_staged_pointer_or_manifest_cannot_publish(self):
        name = subject.engine.RUNTIMES["linux"]
        self.staged[name] = self.pointer.replace(b"size 123", b"size 124")
        with self.assertRaisesRegex(ValueError, "LFS object"):
            self.check()
        self.staged[name] = self.pointer
        name = subject.engine.MANIFESTS["windows"]
        self.staged[name] += b" "
        with self.assertRaisesRegex(ValueError, "Staged native manifest"):
            self.check()

    def test_other_routes_keep_original_engine_and_four_paths(self):
        self.assertEqual(scope.paths(None), scope.NATIVE_PATHS)
        self.assertEqual(scope.paths("refs/heads/unrelated-programme"), scope.NATIVE_PATHS)
        with patch.object(subject, "BRANCH", subject.LEGACY_BRANCH), patch.object(subject.engine, "check_index") as legacy:
            self.check()
            legacy.assert_called_once()
        self.context.assert_not_called()


class PublisherContext(unittest.TestCase):
    def test_current_run_attempt_and_actual_producer_jobs_are_required(self):
        class ReachedMatched(Exception): pass
        args = SimpleNamespace(source_sha=SOURCE, admission=Path("reader-fixture"), snapshot=[Path("reader-fixture")],
            findings=None, performance=Path("reader-fixture"), amd_cohort=Path("reader-fixture"),
            extended_forest=Path("reader-fixture"), matched=[],
            reciprocal_linux_bundle=Path("linux"), reciprocal_linux_execution=Path("linux-exec"),
            reciprocal_windows_bundle=Path("windows"), reciprocal_windows_execution=Path("windows-exec"))
        outcomes = {target: {"status": "passed", "platform": target,
            "build_context": {"run_id": 123, "run_attempt": 1, "job": "reciprocal-linux" if target == "linux" else "reciprocal-windows-build"},
            "execution_context": {"run_id": 123, "run_attempt": 2, "job": "reciprocal-" + target}}
            for target in ("linux", "windows")}
        actual = deepcopy(outcomes)
        def private(name, *unused):
            if name == "extended_admission": return SimpleNamespace(replay=lambda *a: {"status": "passed"})
            if name == "renewal": return SimpleNamespace(joint_cohort=lambda *a: ({"status": "passed"}, []))
            if name == "reciprocal_renewal": return SimpleNamespace(verify=lambda source, bundle, execution: actual[str(bundle)])
            return SimpleNamespace()
        with patch.object(subject, "BRANCH", subject.CLOSURE_BRANCH), \
             patch.dict(os.environ, {"GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "2"}), \
             patch.object(subject, "check_source"), patch.object(subject.custody, "git", return_value=b""), \
             patch.object(subject, "read", return_value={}), patch.object(subject, "verify_admission", return_value={}), \
             patch.object(subject.performance_status, "evaluate", return_value={"registered_performance_eligible": True}), \
             patch.object(subject, "private_module", side_effect=private), \
             patch.object(subject, "verify_matched", side_effect=ReachedMatched):
            with self.assertRaises(ReachedMatched): subject.stage(args)
            for context, key, value in (("build_context", "run_id", 456), ("execution_context", "run_id", 456),
                                        ("build_context", "run_attempt", 3), ("execution_context", "run_attempt", 0),
                                        ("build_context", "job", "unrelated"), ("execution_context", "job", "unrelated")):
                actual = deepcopy(outcomes)
                actual["windows"][context][key] = value
                with self.subTest(context=context, key=key), self.assertRaisesRegex(ValueError, "current publisher producer run"):
                    subject.stage(args)


class CommittedSourceBoundary(unittest.TestCase):
    def test_real_single_parent_eight_path_commit_is_only_admitted_on_explicit_route(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
            git("init", "-q")
            git("config", "user.name", "Reader fixture")
            git("config", "user.email", "reader-fixture@example.invalid")
            for name in scope.paths(scope.CLOSURE_REF):
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("source fixture\n")
            git("add", "."); git("commit", "-qm", "source fixture")
            source = git("rev-parse", "HEAD")
            for name in scope.paths(scope.CLOSURE_REF):
                (root / name).write_text("runtime fixture\n")
            git("add", "."); git("commit", "-qm", "scoped runtime fixture")
            published = git("rev-parse", "HEAD")
            with patch.dict(os.environ, {"GITHUB_REF": scope.CLOSURE_REF}):
                receipt = documentation.source_scope(root, source, True)
                self.assertEqual(receipt["checked_commit"], published)
                with self.assertRaisesRegex(ValueError, "sole-parent"):
                    documentation.source_scope(root, published, True)
            with patch.dict(os.environ, {"GITHUB_REF": "refs/heads/unrelated-programme"}):
                with self.assertRaisesRegex(ValueError, "sole-parent"):
                    documentation.source_scope(root, source, True)


if __name__ == "__main__": unittest.main()
