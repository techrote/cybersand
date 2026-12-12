#!/usr/bin/env python3
"""Adverse controls for the original-source comparison's evidence boundary."""
import unittest
import copy
import urllib.request

from run_cumulative_fidelity import fixture_checkout_kind, one_marker
from stage_original_reference import ARTIFACT, RUN, CARRIER, WORKFLOW, ARCHIVE_SHA, ScopedRedirect, verify_metadata


class EvidenceBoundaryTests(unittest.TestCase):
    def test_checkout_conversion_does_not_change_geometry(self):
        original = b"1280 1024\n0 1 2 3 4\n"
        self.assertEqual(fixture_checkout_kind(original, original), "exact")
        self.assertEqual(fixture_checkout_kind(original.replace(b"\n", b"\r\n"), original),
                         "git-checkout-crlf-only")
        for changed in (original + b"\n", original.replace(b"1280", b"1281"),
                        original.replace(b"\n", b"\r"), b"\xef\xbb\xbf" + original):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                fixture_checkout_kind(changed, original)

    def test_terminal_must_be_present_once(self):
        marker = "RESULT "
        row = 'RESULT {"failures": []}\n'
        self.assertEqual(one_marker("startup\n" + row, marker), {"failures": []})
        for log in ("startup only", row + row):
            with self.subTest(log=log), self.assertRaises(ValueError):
                one_marker(log, marker)

    def test_reference_requires_original_artifact_and_producer(self):
        run = {"id": RUN, "head_sha": CARRIER, "path": WORKFLOW, "repository": {"full_name": "techrote/cybersand"},
               "status": "completed", "run_attempt": 1, "conclusion": "failure"}
        artifact = {"id": ARTIFACT, "expired": False, "name": "claude-fidelity-runtime-reference-48919013368-1",
                    "size_in_bytes": 2659140, "digest": "sha256:" + ARCHIVE_SHA,
                    "workflow_run": {"id": RUN, "head_sha": CARRIER, "repository_id": 1350077435,
                                     "head_repository_id": 1350077435}}
        verify_metadata(run, artifact)
        for key, value in (("id", RUN + 1), ("head_sha", "0" * 40), ("run_attempt", 2), ("conclusion", "success")):
            bad = copy.deepcopy(run)
            bad[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                verify_metadata(bad, artifact)
        for key, value in (("expired", True), ("id", ARTIFACT + 1), ("digest", "sha256:" + "0" * 64)):
            bad = copy.deepcopy(artifact)
            bad[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                verify_metadata(run, bad)

    def test_token_does_not_follow_artifact_host_redirect(self):
        request = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/actions/artifacts/1/zip",
                                         headers={"Authorization": "Bearer test-token"})
        handler = ScopedRedirect()
        redirected = handler.redirect_request(request, None, 302, "Found", {}, "https://example.invalid/artifact")
        self.assertIsNone(redirected.get_header("Authorization"))
        with self.assertRaises(ValueError):
            handler.redirect_request(request, None, 302, "Found", {}, "http://example.invalid/artifact")


if __name__ == "__main__":
    unittest.main()
