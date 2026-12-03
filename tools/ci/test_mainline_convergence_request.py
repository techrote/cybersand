#!/usr/bin/env python3
"""Real temporary Git histories prove request-only admission and refusal."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import mainline_convergence_request as request


class RequestTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="mainline-request-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.git("config", "user.name", "Qualification fixture")
        self.git("config", "user.email", "qualification@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        (self.root / "source.txt").write_text("frozen source\n")
        self.commit("frozen implementation")
        self.parent = self.git("rev-parse", "HEAD")
        self.path = self.root / request.REQUEST
        self.path.parent.mkdir(parents=True)
        self.value = request.request_value(self.parent, 1)
        self.write()
        self.commit("explicit request")
        self.source = self.git("rev-parse", "HEAD")
        root_patch = mock.patch.object(request, "ROOT", self.root)
        root_patch.start()
        self.addCleanup(root_patch.stop)
        ancestry_patch = mock.patch.object(request, "REQUIRED_ANCESTORS", {"fixture": self.parent})
        ancestry_patch.start()
        self.addCleanup(ancestry_patch.stop)
        self.environment = {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + request.BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + request.WORKFLOW + "@refs/heads/" + request.BRANCH,
            "GITHUB_SHA": self.source,
        }
        env_patch = mock.patch.dict(os.environ, self.environment)
        env_patch.start()
        self.addCleanup(env_patch.stop)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args],
                                       text=True, stderr=subprocess.PIPE).strip()

    def commit(self, message):
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", message)

    def write(self):
        self.path.write_text(json.dumps(self.value) + "\n")

    def amend(self):
        self.git("add", ".")
        self.git("commit", "--quiet", "--amend", "--no-edit")
        self.source = self.git("rev-parse", "HEAD")
        os.environ["GITHUB_SHA"] = self.source

    def test_request_only_commit_binds_actual_source_tree_and_implementation_parent(self):
        value = request.check(self.source)
        self.assertEqual(value["source_sha"], self.source)
        self.assertEqual(value["source_tree"], self.git("rev-parse", "HEAD^{tree}"))
        self.assertEqual(value["implementation_parent"], self.parent)
        self.assertEqual(value["qualification_status"], "admitted-not-executed")
        self.assertEqual(value["owner_acceptance"], "HOLD")

    def test_foreign_branch_workflow_repository_or_event_is_refused(self):
        for key in self.environment:
            with self.subTest(key=key), mock.patch.dict(os.environ, {key: "foreign"}):
                with self.assertRaisesRegex(RuntimeError, "context differs"):
                    request.check(self.source)

    def test_source_code_change_cannot_hide_in_request_commit(self):
        (self.root / "source.txt").write_text("changed source\n")
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "changed inputs beyond"):
            request.check(self.source)

    def test_changed_or_staged_inputs_are_refused(self):
        for stage in (False, True):
            with self.subTest(stage=stage):
                (self.root / "source.txt").write_text("unqualified modification\n")
                if stage:
                    self.git("add", "source.txt")
                with self.assertRaisesRegex(RuntimeError, "inputs are dirty"):
                    request.check(self.source)

    def test_wrong_frozen_parent_is_refused(self):
        self.value["expected_parent"] = "f" * 40
        self.write()
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "not a child"):
            request.check(self.source)

    def test_unreachable_donor_is_refused(self):
        with mock.patch.object(request, "REQUIRED_ANCESTORS", {"missing": "f" * 40}):
            with self.assertRaisesRegex(RuntimeError, "Missing history-preserving"):
                request.check(self.source)

    def test_scope_cannot_be_reduced(self):
        self.value["scope"] = "native-only"
        self.write()
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "registered full scope"):
            request.check(self.source)

    def test_unknown_request_fields_are_refused(self):
        self.value["skip_tests"] = True
        self.write()
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "Unexpected qualification request"):
            request.check(self.source)

    def test_initial_sequence_cannot_skip(self):
        self.value["request_sequence"] = 2
        self.write()
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "Initial qualification"):
            request.check(self.source)

    def test_followup_request_advances_exactly_once(self):
        for sequence in (1, 3, 2):
            with self.subTest(sequence=sequence):
                self.git("reset", "--hard", self.source)
                self.value = request.request_value(self.source, sequence)
                self.write()
                self.commit("followup")
                followup = self.git("rev-parse", "HEAD")
                with mock.patch.dict(os.environ, {"GITHUB_SHA": followup}):
                    if sequence == 2:
                        self.assertEqual(request.check(followup)["implementation_parent"], self.source)
                    else:
                        with self.assertRaisesRegex(RuntimeError, "advance exactly once"):
                            request.check(followup)

    def test_nonpositive_or_boolean_sequence_is_refused(self):
        for sequence in (True, 0, -1, None, "1"):
            with self.subTest(sequence=sequence), self.assertRaisesRegex(RuntimeError, "positive integer"):
                request.request_value(self.parent, sequence)

    def paired_request(self, **changes):
        value = request.publication_request_value(self.parent, 1) | changes
        path = self.root / request.PUBLICATION_REQUEST
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value) + "\n")
        self.amend()
        return value

    def test_atomic_pair_binds_one_source_tree_and_one_implementation_parent(self):
        publication = self.paired_request()
        value = request.check(self.source)
        self.assertTrue(value["paired_publication_requested"])
        self.assertEqual(value["publication_request"], publication)
        self.assertEqual(value["request"]["expected_parent"], publication["expected_parent"])
        self.assertEqual(request.validate(self.source, require_publication=True), value)

    def test_publication_cannot_change_parent_scope_sequence_or_fields(self):
        for changes in ({"expected_parent": "f" * 40}, {"scope": "smoke"}, {"request_sequence": 2}, {"extra": True}):
            self.paired_request(**changes)
            with self.subTest(changes=changes), self.assertRaises(RuntimeError):
                request.check(self.source)

    def test_atomic_pair_still_refuses_every_non_request_change(self):
        self.paired_request()
        (self.root / "source.txt").write_text("changed simulation\n")
        self.amend()
        with self.assertRaisesRegex(RuntimeError, "changed inputs beyond"):
            request.check(self.source)

    def test_qualification_only_checkpoint_cannot_arm_publication(self):
        self.assertFalse(request.check(self.source)["paired_publication_requested"])
        with self.assertRaisesRegex(RuntimeError, "atomic paired request"):
            request.validate(self.source, require_publication=True)


if __name__ == "__main__":
    unittest.main()
