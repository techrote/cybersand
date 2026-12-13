"""Offline custody and refusal controls; these do not qualify a real artifact."""
from __future__ import annotations

import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest import mock
import urllib.error
import urllib.request
import zipfile

import download_evaluator as download


class Response(io.BytesIO):
    def __init__(self, data, headers=None):
        super().__init__(data)
        self.headers = headers or {}


class DownloadTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.output = Path(self.temporary.name) / "download"
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w") as archive:
            archive.writestr("evaluator.zip", b"test-only inner payload")
        self.payload = buffer.getvalue()
        self.row = download.selected(123, "evaluator-test", 456, "a" * 40,
                                     hashlib.sha256(self.payload).hexdigest())
        self.metadata = {"id": 123, "name": "evaluator-test", "expired": False,
                         "digest": "sha256:" + self.row["zip_sha256"],
                         "size_in_bytes": len(self.payload),
                         "workflow_run": {"id": 456, "head_sha": "a" * 40},
                         "archive_download_url": "https://example.invalid/signed-secret"}
        self.opened = []

    def factory(self, metadata=None, payload=None, headers=None):
        metadata = self.metadata if metadata is None else metadata
        payload = self.payload if payload is None else payload
        owner = self

        class FakeClient:
            def __init__(self, _token, _until):
                pass

            def open(self, endpoint):
                owner.opened.append(endpoint)
                if endpoint.endswith("/zip"):
                    return Response(payload, headers)
                return Response(json.dumps(metadata).encode())

        return FakeClient

    def receipt(self):
        return json.loads((self.output / "download.json").read_text(encoding="utf-8"))

    def test_success_preserves_exact_outer_bytes_and_custody(self):
        result = download.download(self.row, self.output, client_factory=self.factory())
        self.assertTrue(result["ok"])
        self.assertEqual(result["archive_sha256"], self.row["zip_sha256"])
        self.assertEqual((self.output / "published-artifact.zip").read_bytes(), self.payload)
        self.assertEqual(result["metadata"]["workflow_run"], self.metadata["workflow_run"])
        self.assertEqual(result["portable_qualification"], "not_executed")
        self.assertNotIn("signed-secret", json.dumps(self.receipt()))
        self.assertEqual(len(self.opened), 2)

    def test_metadata_identity_expiry_and_size_mismatches_stop_before_archive(self):
        mutations = ({"id": 124}, {"id": True}, {"name": "other"}, {"expired": True},
                     {"expired": None}, {"digest": "sha256:" + "b" * 64},
                     {"workflow_run": {"id": 457, "head_sha": "a" * 40}},
                     {"workflow_run": {"id": 456, "head_sha": "b" * 40}},
                     {"workflow_run": None}, {"size_in_bytes": 0},
                     {"size_in_bytes": True}, {"size_in_bytes": download.MAX_ARCHIVE_BYTES + 1})
        for index, changes in enumerate(mutations):
            with self.subTest(changes=changes):
                metadata = {**copy.deepcopy(self.metadata), **changes}
                output = self.output.with_name("mismatch-" + str(index))
                self.opened.clear()
                with self.assertRaises(download.DownloadError):
                    download.download(self.row, output, client_factory=self.factory(metadata=metadata))
                self.assertEqual(len(self.opened), 1)
                self.assertFalse((output / "published-artifact.zip").exists())
                self.assertFalse(json.loads((output / "download.json").read_text())["ok"])

    def test_changed_bytes_are_retained_but_fail_digest(self):
        changed = bytes([self.payload[0] ^ 1]) + self.payload[1:]
        with self.assertRaisesRegex(download.DownloadError, "SHA-256"):
            download.download(self.row, self.output, client_factory=self.factory(payload=changed))
        self.assertEqual((self.output / "published-artifact.zip").read_bytes(), changed)
        self.assertEqual(self.receipt()["status"], "failed")

    def test_truncated_archive_fails(self):
        with self.assertRaisesRegex(download.DownloadError, "size"):
            download.download(self.row, self.output, client_factory=self.factory(payload=self.payload[:-1]))
        self.assertFalse(self.receipt()["ok"])

    def test_provider_and_http_size_disagreement_fails(self):
        with self.assertRaisesRegex(download.DownloadError, "size"):
            download.download(self.row, self.output, client_factory=self.factory(
                headers={"Content-Length": str(len(self.payload) + 1)}))
        self.assertFalse(self.receipt()["ok"])

    def test_existing_output_is_never_reused(self):
        self.output.mkdir()
        sentinel = self.output / "sentinel.txt"
        sentinel.write_text("keep")
        with self.assertRaises(FileExistsError):
            download.download(self.row, self.output, client_factory=self.factory())
        self.assertEqual(sentinel.read_text(), "keep")
        self.assertEqual(self.opened, [])

    def test_non_zip_matching_digest_fails(self):
        data = b"not an archive"
        row = {**self.row, "zip_sha256": hashlib.sha256(data).hexdigest()}
        metadata = {**self.metadata, "digest": "sha256:" + row["zip_sha256"], "size_in_bytes": len(data)}
        with self.assertRaisesRegex(download.DownloadError, "ZIP"):
            download.download(row, self.output, client_factory=self.factory(metadata=metadata, payload=data))
        self.assertFalse(self.receipt()["ok"])

    def test_http_failure_does_not_disclose_signed_url(self):
        class FailingClient:
            def __init__(self, _token, _until):
                pass

            def open(self, _endpoint):
                raise urllib.error.HTTPError("https://example.invalid/signed-secret", 403,
                                             "private-value", {}, None)

        with self.assertRaises(urllib.error.HTTPError):
            download.download(self.row, self.output, client_factory=FailingClient)
        self.assertEqual(self.receipt()["error"], {"kind": "HTTPError", "http_status": 403})
        self.assertNotIn("secret", json.dumps(self.receipt()))


class StreamAndRedirectTests(unittest.TestCase):
    def test_stream_rejects_bytes_over_limit(self):
        destination = io.BytesIO()
        with self.assertRaisesRegex(download.DownloadError, "streamed byte bound"):
            download.copy_bounded(Response(b"12345"), destination, limit=4,
                                  until=time.monotonic() + 30)

    def test_stream_rejects_early_eof_and_invalid_content_length(self):
        for length in ("4", "-1", "not-a-size", "1" * 100):
            with self.subTest(length=length), self.assertRaises(download.DownloadError):
                download.copy_bounded(Response(b"123", {"Content-Length": length}), io.BytesIO(),
                                      limit=8, until=time.monotonic() + 30)

    def test_stream_rejects_late_read_and_late_eof(self):
        for payload in (b"123", b""):
            with self.subTest(payload=payload), mock.patch.object(download.time, "monotonic", side_effect=[0, 11]):
                with self.assertRaisesRegex(download.DownloadError, "deadline"):
                    download.copy_bounded(Response(payload), io.BytesIO(), limit=8, until=10)

    def test_expired_deadline_stops_before_read(self):
        response = mock.Mock()
        response.headers = {}
        with self.assertRaisesRegex(download.DownloadError, "deadline"):
            download.copy_bounded(response, io.BytesIO(), limit=8, until=time.monotonic() - 1)
        response.read.assert_not_called()

    def test_duplicate_or_nonfinite_metadata_is_rejected(self):
        for data in (b'{"id":1,"id":2}', b'{"id":NaN}', b"[]", b"not json", b"\xff"):
            with self.subTest(data=data), self.assertRaises(download.DownloadError):
                download.strict_json(data)

    def test_cross_host_redirect_strips_authorization(self):
        handler = download.BoundedRedirect(time.monotonic() + 30)
        request = urllib.request.Request(download.fetch_builds.API + "/actions/artifacts/123/zip",
                                         headers={"Authorization": "Bearer do-not-export"})
        result = handler.redirect_request(request, None, 302, "Found", {},
                                          "https://storage.example.invalid/blob?signature=private")
        self.assertIsNone(result.get_header("Authorization"))
        self.assertEqual(request.get_header("Authorization"), "Bearer do-not-export")

    def test_same_origin_redirect_retains_api_authorization(self):
        handler = download.BoundedRedirect(time.monotonic() + 30)
        request = urllib.request.Request(download.fetch_builds.API + "/actions/artifacts/123",
                                         headers={"Authorization": "Bearer keep-on-api"})
        result = handler.redirect_request(request, None, 302, "Found", {},
                                          download.fetch_builds.API + "/actions/artifacts/123/zip")
        self.assertEqual(result.get_header("Authorization"), "Bearer keep-on-api")

    def test_unsafe_redirects_are_refused(self):
        handler = download.BoundedRedirect(time.monotonic() + 30)
        request = urllib.request.Request(download.fetch_builds.API + "/actions/artifacts/123")
        for destination in ("http://storage.example.invalid/blob", "https://user:password@storage.example.invalid/blob",
                            "https://storage.example.invalid:444/blob", "file:///tmp/archive.zip"):
            with self.subTest(destination=destination), self.assertRaises(download.DownloadError):
                handler.redirect_request(request, None, 302, "Found", {}, destination)

    def test_initial_client_refuses_other_repositories_before_request(self):
        client = download.Client("private-token", time.monotonic() + 30)
        client.opener = mock.Mock()
        with self.assertRaises(download.DownloadError):
            client.open("https://api.github.com/repos/another/project/actions/artifacts/123")
        client.opener.open.assert_not_called()

    def test_selected_requires_exact_ids_source_and_upload_digest(self):
        valid = (123, "artifact", 456, "a" * 40, "b" * 64)
        for index, bad in ((0, True), (0, -1), (1, "../artifact"), (2, 0),
                           (3, "abcdef"), (4, "not-a-digest")):
            args = list(valid)
            args[index] = bad
            with self.subTest(index=index, bad=bad), self.assertRaises(download.DownloadError):
                download.selected(*args)
        self.assertEqual(download.selected(*valid)["zip_sha256"], "b" * 64)
        self.assertEqual(download.selected(*valid[:-1], "sha256:" + "b" * 64)["zip_sha256"], "b" * 64)


if __name__ == "__main__":
    unittest.main()
