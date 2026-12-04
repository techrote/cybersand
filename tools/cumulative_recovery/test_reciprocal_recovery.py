"""Recovery profile custody controls; synthetic records are reader tests only."""
from importlib.util import module_from_spec, spec_from_file_location
import io
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest
from unittest.mock import patch

import reciprocal_renewal as profile
import reciprocal_consumer as consumer


class RecoveryProfile(unittest.TestCase):
    def test_original_profile_remains_separately_owned(self):
        spec = spec_from_file_location("_original_reciprocal_reader_test",
            profile.ROOT / "tools/material_convergence/reciprocal_renewal.py")
        original = module_from_spec(spec)
        spec.loader.exec_module(original)
        self.assertEqual(original.BRANCH, "integration/material-renaissance-performance-closure-004")
        self.assertEqual(original.WORKFLOW, ".github/workflows/material-performance-closure-004.yml")
        self.assertNotEqual(profile.renewal.QUALIFICATION, original.QUALIFICATION)
        self.assertEqual(profile.renewal.GENERATOR_REFERENCE, original.GENERATOR_REFERENCE)
        self.assertEqual(profile.renewal.TESTS, original.TESTS)
        self.assertEqual(profile.renewal.LINKS, original.LINKS)
        self.assertEqual(profile.renewal.FIXTURE, original.FIXTURE)

    def test_current_actual_hosted_identity_required(self):
        source = "a" * 40
        environment = {"GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_REF": "refs/heads/" + profile.BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + profile.WORKFLOW + "@refs/heads/" + profile.BRANCH,
            "GITHUB_SHA": source, "GITHUB_EVENT_NAME": "push", "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1"}
        with patch.dict(os.environ, environment, clear=True), patch.object(profile.renewal, "git", return_value=(source + "\n").encode()):
            self.assertEqual(profile.renewal.context(source)["branch"], profile.BRANCH)
            for key, value in (("GITHUB_REF", "refs/heads/integration/cumulative-production-admission-closure-001"),
                               ("GITHUB_WORKFLOW_REF", "techrote/cybersand/other.yml@refs/heads/" + profile.BRANCH),
                               ("GITHUB_SHA", "b" * 40), ("GITHUB_RUN_ID", "0"), ("GITHUB_EVENT_NAME", "pull_request")):
                with self.subTest(key=key), patch.dict(os.environ, {key: value}), self.assertRaises(ValueError):
                    profile.renewal.context(source)

    def test_foreign_readback_cannot_be_relabelled_as_recovery(self):
        source = "a" * 40
        row = {"repository": "techrote/cybersand", "branch": profile.BRANCH, "workflow": profile.WORKFLOW,
               "source_commit": source, "run_id": 123, "run_attempt": 1, "job": "test-only",
               "host_os": "Windows", "machine": "AMD64"}
        profile.renewal.verify_context(row, source, "Windows")
        for key, value in (("branch", "integration/material-renaissance-performance-closure-004"),
                           ("workflow", ".github/workflows/material-performance-closure-004.yml"),
                           ("host_os", "Linux"), ("run_attempt", 0)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                profile.renewal.verify_context({**row, key: value}, source, "Windows")

    def test_recovery_controller_and_actual_workflow_are_bound(self):
        self.assertTrue(set(profile.EXTRA_INPUTS).issubset(profile.renewal.BUILD_HELPERS))
        self.assertNotIn(".github/workflows/material-performance-closure-004.yml", profile.renewal.BUILD_HELPERS)
        self.assertTrue(all((profile.ROOT / name).is_file() for name in profile.renewal.BUILD_HELPERS))

    def test_source_inventory_permits_only_new_sidecars_of_original_resources(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "source.gd").write_text("source")
            (root / "image.png").write_bytes(b"source image")
            (root / "tracked.png.import").write_text("original import")
            (root / "tracked.gd.uid").write_text("uid://original")
            original = consumer.inventory(root)
            (root / "source.gd.uid").write_text("uid://generated")
            (root / "image.png.import").write_text("generated import")
            self.assertEqual(consumer.inventory(root, original), original)
            audit = consumer.audit_stage(root, original)
            self.assertEqual(audit["status"], "passed")
            self.assertEqual(set(audit["generated_resource_sidecars_sha256"]),
                             {"source.gd.uid", "image.png.import"})
            (root / "unexpected.png.import").write_text("no original backing resource")
            self.assertNotEqual(consumer.inventory(root, original), original)
            (root / "unexpected.png.import").unlink()
            (root / "tracked.png.import").write_text("changed import")
            self.assertNotEqual(consumer.inventory(root, original), original)
            (root / "tracked.png.import").write_text("original import")
            (root / "tracked.gd.uid").write_text("uid://changed")
            self.assertNotEqual(consumer.inventory(root, original), original)
            (root / "tracked.gd.uid").write_text("uid://original")
            (root / "untracked.gd").write_text("unexpected source")
            self.assertNotEqual(consumer.inventory(root, original), original)
            self.assertIn("untracked.gd", consumer.audit_stage(root, original)["added"])

    def test_canonical_archive_preserves_lfs_pointer_under_ambient_smudge(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            def git(*args, env=None):
                return subprocess.check_output(["git", "-C", str(root), *args], env=env)
            git("init", "-q")
            git("config", "user.name", "Archive control")
            git("config", "user.email", "archive@example.invalid")
            git("lfs", "install", "--local")
            (root / "godot").mkdir()
            (root / ".gitattributes").write_text("godot/binary filter=lfs diff=lfs merge=lfs -text\n")
            payload = b"original materialized LFS payload\n"
            (root / "godot/binary").write_bytes(payload)
            git("add", ".")
            git("commit", "-qm", "source fixture")
            pointer = git("show", "HEAD:godot/binary")
            self.assertTrue(pointer.startswith(b"version https://git-lfs.github.com/spec/v1\n"))
            ambient_env = dict(os.environ)
            ambient_env.pop("GIT_LFS_SKIP_SMUDGE", None)
            ambient = git("archive", "--format=tar", "HEAD", "godot", env=ambient_env)
            canonical = git(*consumer.ARCHIVE_GIT_OPTIONS, "archive", "--format=tar", "HEAD", "godot",
                            env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "1"})
            with tarfile.open(fileobj=io.BytesIO(ambient)) as archive:
                self.assertEqual(archive.extractfile("godot/binary").read(), payload)
            with tarfile.open(fileobj=io.BytesIO(canonical)) as archive:
                self.assertEqual(archive.extractfile("godot/binary").read(), pointer)


if __name__ == "__main__":
    unittest.main()
