#!/usr/bin/env python3
"""Exercise real small Git transports; these are not hosted performance samples."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
import zlib

import exact_source_ancestry as subject


def command(root, *args, check=True):
    return subprocess.run(["git", "-C", str(root), *args], capture_output=True, check=check, timeout=15).stdout.decode().strip()


class ExactAncestryTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.upstream = self.directory / "upstream"
        self.upstream.mkdir()
        command(self.upstream, "init", "-q", "-b", "main")
        command(self.upstream, "config", "user.name", "CI fixture")
        command(self.upstream, "config", "user.email", "ci@example.invalid")
        (self.upstream / "historical-only.txt").write_text("retained baseline bytes\n")
        (self.upstream / "fixture.txt").write_text("ordinary current fixture\n")
        command(self.upstream, "add", ".")
        command(self.upstream, "commit", "-qm", "baseline")
        self.baseline = command(self.upstream, "rev-parse", "HEAD")
        self.old_blob = command(self.upstream, "rev-parse", "HEAD:historical-only.txt")
        command(self.upstream, "rm", "historical-only.txt")
        command(self.upstream, "commit", "-qm", "remove old file from current tree")
        command(self.upstream, "checkout", "-qb", "reviewed", self.baseline)
        (self.upstream / "reviewed.txt").write_text("retained reviewed source\n")
        command(self.upstream, "add", ".")
        command(self.upstream, "commit", "-qm", "reviewed transition")
        self.reviewed = command(self.upstream, "rev-parse", "HEAD")
        command(self.upstream, "checkout", "-q", "main")
        command(self.upstream, "merge", "-q", "--no-ff", "reviewed", "-m", "retain reviewed source ancestry")
        contract = self.upstream / subject.CONTRACT
        contract.parent.mkdir(parents=True)
        contract.write_text(f"BASELINE = {self.baseline!r}\nREVIEWED_TRANSITIONS = [{{'source_commit': {self.reviewed!r}}}]\nNATIVE_CAPABILITY_ROUTE: dict | None = {{'source_commit': {self.reviewed!r}}}\n")
        command(self.upstream, "add", ".")
        command(self.upstream, "commit", "-qm", "immutable history contract")
        self.source = command(self.upstream, "rev-parse", "HEAD")
        self.tree = command(self.upstream, "rev-parse", "HEAD^{tree}")
        command(self.upstream, "checkout", "-qb", "unrelated", self.baseline)
        (self.upstream / "unrelated.txt").write_text("other programme evidence\n" * 4096)
        command(self.upstream, "add", ".")
        command(self.upstream, "commit", "-qm", "unrelated branch")
        self.unrelated = command(self.upstream, "rev-parse", "HEAD")
        self.unrelated_blob = command(self.upstream, "rev-parse", "HEAD:unrelated.txt")
        command(self.upstream, "tag", "-a", "unrelated-tag", "-m", "other programme")
        command(self.upstream, "checkout", "-q", "main")
        self.origin = self.directory / "origin.git"
        command(self.directory, "clone", "-q", "--bare", "--no-hardlinks", str(self.upstream), str(self.origin))
        self.url = self.origin.as_uri()
        self.root = self.directory / "checkout"
        command(self.directory, "clone", "-q", "--no-tags", "--depth=1", "--single-branch", "--branch=main", self.url, str(self.root))

    def plan(self):
        return subject.prepare_plan(self.root, self.source, 42, 1, expected_origin=self.url)

    def fetch(self, plan):
        return subprocess.run(plan["fetch_command"], cwd=self.root, capture_output=True, timeout=15).returncode

    def verify(self, plan, code=0, **kwargs):
        return subject.verify(self.root, plan, kwargs.get("source", self.source), kwargs.get("run_id", 42),
                              kwargs.get("attempt", 1), code, expected_origin=self.url)

    def unpack_objects(self):
        packs = list((self.root / ".git/objects/pack").glob("*.pack"))
        packed = [(path, path.read_bytes()) for path in packs]
        for path, _ in packed:
            path.chmod(0o600)
            path.with_suffix(".idx").chmod(0o600)
            path.unlink()
            path.with_suffix(".idx").unlink()
        for _, raw in packed:
            subprocess.run(["git", "unpack-objects", "-r"], input=raw, cwd=self.root, check=True, capture_output=True, timeout=15)

    def test_complete_exact_source_retains_merge_and_deleted_bytes_without_unrelated_history(self):
        plan = self.plan()
        self.assertTrue(plan["fetch_required"])
        result = self.verify(plan, self.fetch(plan))
        self.assertEqual(result["source_state"]["tree"], self.tree)
        self.assertFalse(result["source_state"]["shallow"])
        self.assertEqual(result["qualification"], subject.QUALIFICATION)
        self.assertEqual(result["object_integrity"]["returncode"], 0)
        self.assertEqual(command(self.root, "show", self.baseline + ":historical-only.txt"), "retained baseline bytes")
        self.assertEqual(command(self.root, "show", self.reviewed + ":reviewed.txt"), "retained reviewed source")
        self.assertFalse((self.root / "historical-only.txt").exists())
        self.assertNotIn("unrelated", command(self.root, "for-each-ref", "--format=%(refname)"))
        for oid in (self.unrelated, self.unrelated_blob):
            self.assertNotEqual(subprocess.run(["git", "cat-file", "-e", oid], cwd=self.root, capture_output=True).returncode, 0)
        expected = set(command(self.upstream, "rev-list", "--objects", "--no-object-names", self.source).splitlines())
        stored = set(command(self.root, "cat-file", "--batch-all-objects", "--batch-check=%(objectname)").splitlines())
        self.assertEqual(stored, expected)
        self.assertEqual(result["reachable_object_count"], len(expected))

    def test_remote_branch_movement_does_not_change_frozen_source(self):
        plan = self.plan()
        command(self.origin, "update-ref", "refs/heads/main", self.unrelated)
        self.assertEqual(self.fetch(plan), 0)
        self.assertEqual(self.verify(plan)["source_state"]["source"], self.source)

    def test_original_nonzero_fetch_is_refused_even_with_a_complete_graph(self):
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        for code in (1, 128, -9, True, None):
            with self.subTest(code=code), self.assertRaises(ValueError):
                self.verify(plan, code)

    def test_missing_acquisition_cannot_pass(self):
        with self.assertRaises(ValueError):
            self.verify(self.plan())

    def test_wrong_source_origin_run_attempt_or_registration_refused(self):
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        for kwargs in ({"source": self.baseline}, {"run_id": 43}, {"attempt": 2}):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                self.verify(plan, **kwargs)
        for field, value in (("fetch_command", ["git", "fetch", "--all"]), ("fetch_required", False)):
            altered = copy.deepcopy(plan)
            altered[field] = value
            with self.assertRaises(ValueError):
                self.verify(altered)
        command(self.root, "remote", "set-url", "origin", self.url + "-other")
        with self.assertRaises(ValueError):
            self.verify(plan)

    def test_dirty_assumed_unchanged_or_missing_source_refused(self):
        fixture = self.root / "fixture.txt"
        for mode in ("edited", "assumed", "missing"):
            command(self.root, "update-index", "--no-assume-unchanged", "fixture.txt")
            command(self.root, "checkout", "--", "fixture.txt")
            if mode == "missing":
                fixture.unlink()
            else:
                fixture.write_text("changed fixture\n")
                if mode == "assumed":
                    command(self.root, "update-index", "--assume-unchanged", "fixture.txt")
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                self.plan()

    def test_unrelated_fetched_objects_fail_even_without_an_extra_ref(self):
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        command(self.root, "fetch", "-q", "--no-tags", "origin", self.unrelated)
        with self.assertRaisesRegex(ValueError, "objects extend beyond"):
            self.verify(plan)

    def test_missing_old_blob_is_refused_while_current_source_remains_available(self):
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        # Unpack this tiny fixture before removing just the historical blob.
        self.unpack_objects()
        old = self.root / ".git/objects" / self.old_blob[:2] / self.old_blob[2:]
        self.assertTrue(old.exists())
        old.chmod(0o600)
        old.unlink()
        self.assertEqual(command(self.root, "show", "HEAD:fixture.txt"), "ordinary current fixture")
        with self.assertRaises(ValueError):
            self.verify(plan)

    def test_valid_zlib_historical_content_under_wrong_object_id_is_refused(self):
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        self.unpack_objects()
        old = self.root / ".git/objects" / self.old_blob[:2] / self.old_blob[2:]
        original = zlib.decompress(old.read_bytes())
        replacement = original[:-1] + b"!"
        self.assertEqual(len(original), len(replacement))
        old.chmod(0o600)
        old.write_bytes(zlib.compress(replacement))
        self.assertEqual(command(self.root, "show", "HEAD:fixture.txt"), "ordinary current fixture")
        with self.assertRaises(subject.GitIntegrityError) as caught:
            self.verify(plan)
        original_check = caught.exception.original_git_result
        self.assertNotEqual(original_check["returncode"], 0)
        self.assertIn("hash", (original_check["stdout"] + original_check["stderr"]).lower())

    def test_shallow_upstream_cannot_supply_complete_history(self):
        shallow = self.directory / "shallow-origin.git"
        command(self.directory, "clone", "-q", "--bare", "--depth=1", "--single-branch", "--branch=main", self.url, str(shallow))
        url = shallow.as_uri()
        command(self.root, "remote", "set-url", "origin", url)
        plan = subject.prepare_plan(self.root, self.source, 42, 1, expected_origin=url)
        code = self.fetch(plan)
        with self.assertRaises(ValueError):
            subject.verify(self.root, plan, self.source, 42, 1, code, expected_origin=url)

    def test_promisor_grafted_or_borrowed_object_sources_are_not_silently_admitted(self):
        for name in ("info/grafts", "objects/info/alternates"):
            path = self.root / ".git" / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("unregistered\n")
            with self.subTest(name=name), self.assertRaises(ValueError):
                self.plan()
            path.unlink()
        command(self.root, "config", "remote.origin.promisor", "true")
        with self.assertRaises(ValueError):
            self.plan()
        command(self.root, "config", "--unset", "remote.origin.promisor")
        command(self.root, "config", "fsck.skipList", str(self.directory / "skip-list"))
        with self.assertRaisesRegex(ValueError, "Custom fsck"):
            self.plan()
        command(self.root, "config", "--unset", "fsck.skipList")
        self.assertEqual(self.fetch(self.plan()), 0)
        command(self.root, "replace", self.source, self.baseline)
        with self.assertRaises(ValueError):
            self.plan()

    def test_committed_nonancestor_requirement_is_refused(self):
        contract = self.upstream / subject.CONTRACT
        contract.write_text(f"BASELINE = {self.baseline!r}\nREVIEWED_TRANSITIONS = [{{'source_commit': {self.unrelated!r}}}]\nNATIVE_CAPABILITY_ROUTE = None\n")
        command(self.upstream, "add", ".")
        command(self.upstream, "commit", "-qm", "invalid nonancestor compatibility registration")
        self.source = command(self.upstream, "rev-parse", "HEAD")
        command(self.origin, "fetch", "-q", "--no-tags", str(self.upstream), self.source + ":refs/heads/main")
        self.root = self.directory / "nonancestor-checkout"
        command(self.directory, "clone", "-q", "--no-tags", "--depth=1", "--single-branch", "--branch=main", self.url, str(self.root))
        plan = self.plan()
        self.assertEqual(self.fetch(plan), 0)
        with self.assertRaisesRegex(ValueError, "compatibility commit"):
            self.verify(plan)

    def test_duplicate_or_nonfinite_plan_fields_refused(self):
        for raw in (b'{"run_id": "42", "run_id": "43"}', b'{"value": NaN}'):
            with self.assertRaises(ValueError):
                subject.strict_json(raw)
        self.assertEqual(subject.strict_json(json.dumps(self.plan()).encode())["run_id"], "42")
        for value in ([], None, "not a plan", {"schema": subject.SCHEMA, "source_state": []}):
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.verify(value)


if __name__ == "__main__":
    unittest.main()
