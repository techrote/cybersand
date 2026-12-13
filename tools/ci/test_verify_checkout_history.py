"""Actual Git transfer/ancestry controls for exact-SHA complete checkout."""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import verify_checkout_history as subject


def git(root, *args, data=None, check=True):
    environment = {key: value for key, value in os.environ.items()
                   if key not in subject.GIT_LOCATION_VARIABLES}
    environment.update(GIT_AUTHOR_NAME="checkout fixture", GIT_AUTHOR_EMAIL="fixture@invalid",
        GIT_COMMITTER_NAME="checkout fixture", GIT_COMMITTER_EMAIL="fixture@invalid",
        GIT_AUTHOR_DATE="2001-01-01T00:00:00+00:00", GIT_COMMITTER_DATE="2001-01-01T00:00:00+00:00")
    return subprocess.run(["git", "-C", str(root), *args], input=data, capture_output=True,
                          check=check, timeout=30, env=environment)


def remove_tree(root):
    # Loose Git objects are read-only on Windows.
    def retry(function, path, _):
        os.chmod(path, 0o700)
        function(path)
    shutil.rmtree(root, onerror=retry)


class CheckoutHistoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.root = Path(tempfile.mkdtemp(prefix="checkout-history-"))
        cls.addClassCleanup(remove_tree, cls.root)
        cls.origin = cls.root / "origin.git"
        cls.origin.mkdir()
        git(cls.origin, "init", "--bare", "--quiet")

        def commit(contents, *parents):
            blob = git(cls.origin, "hash-object", "-w", "--stdin", data=contents).stdout.decode().strip()
            tree = git(cls.origin, "mktree", data=f"100644 blob {blob}\tproof.txt\n".encode()).stdout.decode().strip()
            return git(cls.origin, "commit-tree", tree, *[item for parent in parents for item in ("-p", parent)],
                       "-m", "history fixture").stdout.decode().strip()

        cls.baseline = commit(b"root\n")
        cls.left = commit(b"main parent\n", cls.baseline)
        cls.right = commit(b"source head\n", cls.baseline)
        # Like a PR merge whose base is already included, its tree can equal the
        # API head while the tested commit and two-parent topology remain distinct.
        cls.merge = commit(b"source head\n", cls.left, cls.right)
        cls.unrelated = commit(b"unrelated branch payload\n" * 8192)
        git(cls.origin, "update-ref", "refs/heads/main", cls.left)
        git(cls.origin, "update-ref", "refs/heads/feature", cls.right)
        git(cls.origin, "update-ref", "refs/heads/unrelated", cls.unrelated)
        git(cls.origin, "update-ref", "refs/tags/unrelated-tag", cls.unrelated)
        git(cls.origin, "update-ref", "refs/pull/17/merge", cls.merge)
        git(cls.origin, "symbolic-ref", "HEAD", "refs/heads/main")

    def setUp(self):
        self.target = Path(tempfile.mkdtemp(prefix="consumer-", dir=self.root))
        self.addCleanup(remove_tree, self.target)
        git(self.target, "init", "--quiet")
        git(self.target, "remote", "add", "origin", self.origin.as_uri())

    def fetch(self, sha=None, depth=subject.INFINITE_DEPTH):
        sha = sha or self.merge
        git(self.target, "-c", "protocol.version=2", "fetch", "--no-tags", "--prune",
            "--no-recurse-submodules", f"--depth={depth}", "origin", sha)
        git(self.target, "checkout", "--quiet", "--detach", "FETCH_HEAD")
        return sha

    def test_exact_pr_merge_fetch_keeps_both_parents_and_original_blobs(self):
        self.fetch()
        proof = subject.verify(self.target, self.merge)
        self.assertEqual(proof["status"], "passed")
        self.assertEqual(proof["reachable_commits"], 4)
        self.assertEqual(proof["merge_commits"], 1)
        for sha in (self.baseline, self.left, self.right, self.merge):
            self.assertEqual(git(self.target, "show", sha + ":proof.txt").stdout,
                             git(self.origin, "show", sha + ":proof.txt").stdout)
            self.assertEqual(git(self.target, "merge-base", "--is-ancestor", sha, self.merge).returncode, 0)

    def test_unrelated_branch_and_tag_are_not_acquired(self):
        self.fetch()
        self.assertNotEqual(git(self.target, "cat-file", "-e", self.unrelated, check=False).returncode, 0)
        self.assertEqual(git(self.target, "for-each-ref", "--format=%(refname)", "refs/tags").stdout, b"")
        self.assertEqual(git(self.target, "for-each-ref", "--format=%(refname)", "refs/remotes").stdout, b"")

    def test_exact_branch_head_and_merge_ancestors_are_distinct_complete_routes(self):
        self.fetch(self.left)
        proof = subject.verify(self.target, self.left)
        self.assertEqual(proof["reachable_commits"], 2)
        self.assertEqual(proof["merge_commits"], 0)

    def test_api_head_with_identical_tree_is_not_tested_merge_identity(self):
        self.fetch()
        self.assertEqual(git(self.target, "rev-parse", self.merge + "^{tree}").stdout,
                         git(self.target, "rev-parse", self.right + "^{tree}").stdout)
        with self.assertRaisesRegex(ValueError, "exact tested source"):
            subject.verify(self.target, self.right)

    def test_shallow_checkout_is_refused_before_any_compatibility_claim(self):
        self.fetch(depth=1)
        with self.assertRaisesRegex(ValueError, "checkout is shallow"):
            subject.verify(self.target, self.merge)

    def test_infinite_depth_restores_complete_history_from_shallow_retry(self):
        self.fetch(depth=1)
        self.fetch()
        self.assertEqual(subject.verify(self.target, self.merge)["reachable_commits"], 4)

    def test_missing_parent_objects_cannot_pass_by_removing_shallow_marker(self):
        self.fetch(depth=1)
        (self.target / ".git/shallow").unlink()
        with self.assertRaisesRegex(ValueError, "could not verify"):
            subject.verify(self.target, self.merge)

    def test_subdirectory_is_not_accepted_as_the_source_root(self):
        self.fetch()
        nested = self.target / "nested"
        nested.mkdir()
        with self.assertRaisesRegex(ValueError, "not the repository root"):
            subject.verify(nested, self.merge)

    def test_replacement_ref_cannot_rewrite_ancestry(self):
        self.fetch()
        git(self.target, "replace", self.merge, self.right)
        with self.assertRaisesRegex(ValueError, "Replacement refs"):
            subject.verify(self.target, self.merge)

    def test_grafts_cannot_rewrite_ancestry(self):
        self.fetch()
        (self.target / ".git/info/grafts").write_text(self.merge + "\n")
        with self.assertRaisesRegex(ValueError, "Grafts"):
            subject.verify(self.target, self.merge)

    def test_git_location_environment_cannot_redirect_the_guard(self):
        self.fetch()
        with mock.patch.dict(os.environ, {"GIT_DIR": str(self.origin),
                "GIT_SHALLOW_FILE": str(self.root / "unrelated-shallow-file")}):
            proof = subject.verify(self.target, self.merge)
        self.assertEqual(proof["reachable_commits"], 4)

    def test_invalid_source_and_allowance_refuse_before_git(self):
        with mock.patch.object(subject.subprocess, "check_output") as child:
            for sha in ("main", self.merge[:12], self.merge.upper(), "", None):
                with self.subTest(sha=sha), self.assertRaisesRegex(ValueError, "exact lowercase"):
                    subject.verify(self.target, sha)
            for seconds in (0, -1, float("nan"), float("inf"), True, "30"):
                with self.subTest(seconds=seconds), self.assertRaisesRegex(ValueError, "finite positive"):
                    subject.verify(self.target, self.merge, allowance_seconds=seconds)
        child.assert_not_called()

    def test_cli_preserves_failed_receipt_and_refuses_to_overwrite_it(self):
        self.fetch(depth=1)
        output = self.target / "evidence/checkout.json"
        command = [sys.executable, str(Path(subject.__file__).resolve()), "--root", str(self.target),
                   "--source-sha", self.merge, "--output", str(output)]
        first = subprocess.run(command, capture_output=True, timeout=30)
        self.assertEqual(first.returncode, 1)
        original = output.read_bytes()
        self.assertEqual(json.loads(original)["status"], "failed")
        self.fetch()
        second = subprocess.run(command, capture_output=True, timeout=30)
        self.assertNotEqual(second.returncode, 0)
        self.assertEqual(output.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
