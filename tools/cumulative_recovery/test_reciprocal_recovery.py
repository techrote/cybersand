"""Recovery profile custody controls; synthetic records are reader tests only."""
from importlib.util import module_from_spec, spec_from_file_location
import os
from pathlib import Path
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

    def test_source_inventory_permits_only_new_generated_uids(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "source.gd").write_text("source")
            (root / "tracked.gd.uid").write_text("uid://original")
            original = consumer.inventory(root)
            (root / "new.gd.uid").write_text("uid://generated")
            self.assertEqual(consumer.inventory(root, original), original)
            (root / "tracked.gd.uid").write_text("uid://changed")
            self.assertNotEqual(consumer.inventory(root, original), original)
            (root / "tracked.gd.uid").write_text("uid://original")
            (root / "untracked.gd").write_text("unexpected source")
            self.assertNotEqual(consumer.inventory(root, original), original)


if __name__ == "__main__":
    unittest.main()
