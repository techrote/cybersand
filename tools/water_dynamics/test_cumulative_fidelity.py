#!/usr/bin/env python3
"""Adverse controls for the original-source comparison's evidence boundary."""
import unittest
from unittest import mock
import copy
import io
import os
from pathlib import Path
import subprocess
import tempfile
import urllib.error
import urllib.request

from run_cumulative_fidelity import fixture_checkout_kind, one_marker, identity, same_recorded_inputs
from stage_original_reference import ARTIFACT, RUN, CARRIER, WORKFLOW, ARCHIVE_SHA, API, ScopedRedirect, api_open, verify_metadata, hydrate_checkout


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

    def test_completed_run_rejects_real_source_or_runtime_drift(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.DEVNULL)
            git("config", "user.name", "Water custody fixture")
            git("config", "user.email", "water-custody@example.invalid")
            source = root / "native/src/world.cpp"
            module = root / "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
            for path, data in ((source, b"original source\n"), (module, b"custody-only test bytes")):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
            git("add", ".")
            git("commit", "-qm", "Isolated source and file custody")
            before = identity(root)
            self.assertTrue(same_recorded_inputs(before, identity(root)))
            source.write_bytes(b"changed source\n")
            self.assertFalse(same_recorded_inputs(before, identity(root)))
            git("checkout", "--", "native/src/world.cpp")
            module.write_bytes(b"replaced custody-only test bytes")
            self.assertFalse(same_recorded_inputs(before, identity(root)))
            git("checkout", "--", "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll")
            self.assertTrue(same_recorded_inputs(before, identity(root)))
            git("commit", "--allow-empty", "-qm", "Changed revision")
            self.assertFalse(same_recorded_inputs(before, identity(root)))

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

    def test_artifact_api_request_uses_github_redirect_media_type(self):
        # The GitHub API returns a redirect to binary storage. Its own endpoint
        # still negotiates the documented GitHub JSON API media type.
        seen = []
        def endpoint(request, *, timeout):
            if request.get_header("Accept") != "application/vnd.github+json":
                raise urllib.error.HTTPError(request.full_url, 415, "Unsupported Media Type", {}, None)
            self.assertEqual(timeout, 120)
            self.assertEqual(request.get_header("Authorization"), "Bearer custody-test-token")
            seen.append(request.full_url)
            return io.BytesIO(b"unchanged archive response bytes")
        bad = urllib.request.Request(API + "/actions/artifacts/" + str(ARTIFACT) + "/zip",
                                     headers={"Accept": "application/octet-stream"})
        with self.assertRaises(urllib.error.HTTPError) as refused:
            endpoint(bad, timeout=120)
        self.assertEqual(refused.exception.code, 415)
        opener = mock.Mock()
        opener.open.side_effect = endpoint
        paths = (("/actions/runs/" + str(RUN), False),
                 ("/actions/artifacts/" + str(ARTIFACT), False),
                 ("/actions/artifacts/" + str(ARTIFACT) + "/zip", True))
        with mock.patch.dict(os.environ, {"GITHUB_TOKEN": "custody-test-token"}, clear=True), \
                mock.patch("stage_original_reference.urllib.request.build_opener", return_value=opener) as build:
            for path, archive in paths:
                with api_open(path, archive=archive) as response:
                    self.assertEqual(response.read(), b"unchanged archive response bytes")
            self.assertEqual(seen, [API + path for path, _ in paths])
            self.assertTrue(all(isinstance(call.args[0], ScopedRedirect) for call in build.call_args_list))

    def test_new_sparse_worktree_materializes_exact_selected_source(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            repository, reference = root / "repository", root / "reference"
            subprocess.run(["git", "init", "-q", str(repository)], check=True)
            def git(*args, cwd=repository, **kwargs):
                return subprocess.check_output(["git", "-C", str(cwd), *args], stderr=subprocess.DEVNULL, **kwargs)
            git("config", "user.name", "Water staging fixture")
            git("config", "user.email", "water-staging@example.invalid")
            for name in ("godot/selected.gd", "unrelated/history.txt"):
                path = repository / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"exact fixture\n")
            git("add", ".")
            git("commit", "-qm", "Isolated original source")
            source = git("rev-parse", "HEAD").decode().strip()
            git("worktree", "add", "--detach", "--no-checkout", str(reference), source)
            git("sparse-checkout", "set", "--no-cone", "--stdin", cwd=reference, input=b"/godot/\n")
            hydrate_checkout(reference, source, root / "hydrate.log", os.environ.copy())
            self.assertEqual((reference / "godot/selected.gd").read_bytes(), b"exact fixture\n")
            self.assertFalse((reference / "unrelated/history.txt").exists())
            self.assertEqual(git("rev-parse", "HEAD", cwd=reference).decode().strip(), source)


if __name__ == "__main__":
    unittest.main()
