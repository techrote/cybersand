"""Exact-ID collection must survive a full run inventory beyond 100 artifacts."""
import copy
import hashlib
import io
from pathlib import Path
import tempfile
import threading
import unittest
from unittest import mock
import zipfile

import download_godot_custody as downloader
import godot_attempt_custody as custody


def archive(name="execution-plan.json", payload=b"{}\n"):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w", zipfile.ZIP_DEFLATED) as output:
        output.writestr(name, payload)
    return stream.getvalue()


class Client:
    def __init__(self, metadata, data):
        self.metadata, self.data, self.calls = metadata, data, []
        self.run = {"id": 123, "run_attempt": 2, "head_sha": "b" * 40}

    def json(self, path):
        self.calls.append(path)
        if path.endswith("/actions/runs/123"):
            return self.run
        if path.endswith("?per_page=100&page=1"):
            return {"total_count": 101, "artifacts": [{"id": i} for i in range(2, 102)]}
        if path.endswith("?per_page=100&page=2"):
            return {"total_count": 101, "artifacts": [self.metadata]}
        if path.endswith("/actions/artifacts/1"):
            return self.metadata
        raise AssertionError("Unregistered or list-based download: " + path)

    def request(self, path, *, limit):
        self.calls.append(path)
        assert path.endswith("/actions/artifacts/1/zip")
        assert limit == downloader.MAX_ARCHIVE
        return self.data


class DownloadTests(unittest.TestCase):
    def setUp(self):
        self.data = archive()
        digest = "sha256:" + hashlib.sha256(self.data).hexdigest()
        self.row = {"artifact_id": 1, "name": "godot-execution-plan-123-1",
                    "api_head_sha": "b" * 40, "artifact_digest": digest}
        self.receipt = {"schema": "godot-artifact-custody-v1", "run_id": "123",
                        "source_sha": "a" * 40, "consumer_attempt": "2",
                        "plan": self.row, "runtime": self.row, "shards": {"0": self.row}}
        self.metadata = {"id": 1, "name": self.row["name"], "digest": digest,
                         "expired": False, "size_in_bytes": len(self.data),
                         "workflow_run": {"id": 123, "head_sha": "b" * 40}}
        self.client = Client(self.metadata, self.data)
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.output = Path(self.temporary.name) / "download"

    def run_download(self, group="plan", **overrides):
        return downloader.download(self.client, "owner/repository", self.receipt, group, self.output,
                                   **dict({"run_id": "123", "source": "a" * 40, "attempt": "2"}, **overrides))

    def test_old_artifact_beyond_first_100_downloads_by_its_exact_id(self):
        inventory = custody.inventory(self.client, "owner/repository", "123", "artifacts")
        self.assertEqual(len(inventory), 101)
        self.assertEqual(inventory[-1]["id"], 1)
        self.client.calls.clear()
        result = self.run_download()
        self.assertEqual((self.output / "execution-plan.json").read_bytes(), b"{}\n")
        self.assertEqual(result["artifacts"][0]["sha256"], self.row["artifact_digest"][7:])
        self.assertEqual(self.client.calls, ["/repos/owner/repository/actions/artifacts/1",
                                             "/repos/owner/repository/actions/artifacts/1/zip"])

    def test_shard_keeps_authenticated_artifact_directory(self):
        self.run_download("shards")
        self.assertTrue((self.output / self.row["name"] / "execution-plan.json").is_file())

    def test_wrong_source_run_or_attempt_is_rejected_before_network(self):
        for values in ({"source": "c" * 40}, {"run_id": "124"}, {"attempt": "1"}):
            with self.subTest(values=values), self.assertRaisesRegex(ValueError, "custody differs"):
                self.run_download(**values)
        self.assertEqual(self.client.calls, [])

    def test_changed_metadata_never_uses_other_artifact(self):
        mutations = [{"id": 2}, {"name": "other"}, {"expired": True}, {"digest": None},
                     {"workflow_run": {"id": 124, "head_sha": "b" * 40}},
                     {"workflow_run": {"id": 123, "head_sha": "c" * 40}}]
        for changes in mutations:
            self.client.metadata = dict(self.metadata, **changes)
            with self.subTest(changes=changes), self.assertRaisesRegex(ValueError, "metadata differs"):
                self.run_download()
            self.assertFalse(self.output.exists())

    def test_archive_corruption_and_wrong_size_are_rejected_atomically(self):
        for data in (self.data + b"x", self.data[:-1] + b"x"):
            self.client.data = data
            with self.subTest(length=len(data)), self.assertRaisesRegex(ValueError, "size or SHA-256"):
                self.run_download()
            self.assertFalse(self.output.exists())

    def test_existing_destination_is_not_replaced(self):
        self.output.mkdir()
        (self.output / "keep").write_text("existing")
        with self.assertRaisesRegex(ValueError, "already exists"):
            self.run_download()
        self.assertEqual((self.output / "keep").read_text(), "existing")

    def test_member_directory_validation_precedes_extraction(self):
        with self.assertRaisesRegex(ValueError, "Invalid artifact member path"):
            downloader.extract(archive("../invalid.txt"), self.output)
        self.assertFalse(self.output.exists())

    def test_provider_digest_is_required_not_just_advisory(self):
        self.receipt = copy.deepcopy(self.receipt)
        self.receipt["plan"]["artifact_digest"] = None
        with self.assertRaisesRegex(ValueError, "metadata differs"):
            self.run_download()


class ProducerDownloadTests(unittest.TestCase):
    def setUp(self):
        self.data = archive("source-sha.txt", ("a" * 40 + "\n").encode())
        self.digest = hashlib.sha256(self.data).hexdigest()
        self.metadata = {"id": 1, "name": "native-candidate-windows-123-1", "digest": "sha256:" + self.digest,
                         "expired": False, "size_in_bytes": len(self.data),
                         "workflow_run": {"id": 123, "head_sha": "b" * 40}}
        self.client = Client(self.metadata, self.data)
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.output = Path(self.temporary.name) / "download"

    def run_download(self, **overrides):
        arguments = {"artifact_id": 1, "prefix": "native-candidate-windows", "digest": self.digest,
                     "producer_attempt": "1", "producer_source": "a" * 40,
                     "run_id": "123", "source": "a" * 40, "attempt": "2"}
        return downloader.download_producer(self.client, "owner/repository", self.output,
                                            **dict(arguments, **overrides))

    def test_late_shard_consumes_retained_producer_beyond_100_without_listing(self):
        # Simulate the observed large-run inventory, then consume immutable
        # producer outputs rather than relying on its first page.
        inventory = custody.inventory(self.client, "owner/repository", "123", "artifacts")
        self.assertEqual(len(inventory), 101)
        self.client.calls.clear()
        receipt = self.run_download()
        self.assertEqual((self.output / "source-sha.txt").read_text(), "a" * 40 + "\n")
        self.assertEqual(receipt["producer_attempt"], "1")
        self.assertEqual(receipt["consumer_attempt"], "2")
        self.assertEqual(receipt["source_sha"], "a" * 40)
        self.assertEqual(receipt["api_head_sha"], "b" * 40)  # PR merge checkout remains distinct.
        self.assertEqual(self.client.calls, ["/repos/owner/repository/actions/runs/123",
            "/repos/owner/repository/actions/artifacts/1", "/repos/owner/repository/actions/artifacts/1/zip"])

    def test_missing_or_foreign_prerequisite_outputs_refuse_before_network(self):
        mutations = [{"artifact_id": 0}, {"prefix": "foreign"}, {"digest": ""},
                     {"producer_source": "c" * 40}, {"producer_attempt": "3"}, {"source": "main"}]
        for values in mutations:
            with self.subTest(values=values), self.assertRaises(ValueError):
                self.run_download(**values)
        self.assertEqual(self.client.calls, [])
        self.assertFalse(self.output.exists())

    def test_changed_run_attempt_or_provider_source_refuses(self):
        original = dict(self.client.run)
        for changes in ({"id": 124}, {"run_attempt": 3}, {"head_sha": "main"}, {"head_sha": "c" * 40}):
            self.client.run = dict(original, **changes)
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.run_download()
            self.assertFalse(self.output.exists())

    def test_producer_digest_is_independent_of_provider_metadata(self):
        with self.assertRaisesRegex(ValueError, "metadata differs"):
            self.run_download(digest="0" * 64)
        self.assertFalse(self.output.exists())

    def test_replaced_attempt_name_never_selects_another_artifact(self):
        self.client.metadata = dict(self.metadata, name="native-candidate-windows-123-2")
        with self.assertRaisesRegex(ValueError, "metadata differs"):
            self.run_download()
        self.assertNotIn("/repos/owner/repository/actions/artifacts/1/zip", self.client.calls)


class ParallelClient:
    """Immutable synthetic payloads; optional barriers prove actual overlap."""

    def __init__(self, count=4, barrier=None):
        self.data = {number: archive("case.txt", f"case {number}\n".encode())
                     for number in range(1, count + 1)}
        self.metadata = {number: {"id": number, "name": f"shard-{number}",
            "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
            "expired": False, "size_in_bytes": len(data),
            "workflow_run": {"id": 123, "head_sha": "b" * 40}}
            for number, data in self.data.items()}
        self.rows = [{"artifact_id": number, "name": meta["name"],
            "api_head_sha": "b" * 40, "artifact_digest": meta["digest"]}
            for number, meta in self.metadata.items()]
        self.barrier = barrier
        self.lock = threading.Lock()
        self.active = self.maximum_active = self.forks = 0
        self.calls = []

    def fork(self):
        # This fake holds no HTTP handlers; mutation is solely guarded telemetry.
        with self.lock:
            self.forks += 1
        return self

    def json(self, path):
        number = int(path.rsplit("/", 1)[1])
        with self.lock:
            self.calls.append(path)
        return self.metadata[number]

    def request(self, path, *, limit):
        assert limit == downloader.MAX_ARCHIVE
        number = int(path.rsplit("/", 2)[1])
        with self.lock:
            self.active += 1
            self.maximum_active = max(self.maximum_active, self.active)
            self.calls.append(path)
        try:
            if self.barrier is not None:
                self.barrier.wait(timeout=5)
            return self.data[number]
        finally:
            with self.lock:
                self.active -= 1


class ParallelDownloadTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.output = self.root / "download"
        self.client = ParallelClient()

    def run_download(self, *, workers=2, rows=None, output=None):
        return downloader.download_artifacts(self.client, "owner/repository",
            self.client.rows if rows is None else rows,
            self.output if output is None else output, run_id="123",
            separate_directories=True, workers=workers)

    def assert_atomic_refusal(self):
        self.assertFalse(self.output.exists())
        self.assertEqual(list(self.root.glob("godot-artifact-*")), [])
        self.assertEqual(self.client.active, 0)

    def test_bounded_overlap_preserves_order_and_every_original_payload(self):
        original = self.run_download(workers=1, output=self.root / "serial")
        self.client.barrier = threading.Barrier(2)
        parallel = self.run_download(workers=2)
        self.assertEqual(parallel, original)
        self.assertEqual(self.client.maximum_active, 2)
        self.assertEqual(self.client.forks, 2)
        for row in self.client.rows:
            name = row["name"] + "/case.txt"
            self.assertEqual((self.output / name).read_bytes(), (self.root / "serial" / name).read_bytes())

    def test_singleton_stays_serial_without_fork_requirement(self):
        self.client.fork = None
        result = self.run_download(workers=4, rows=self.client.rows[:1])
        self.assertEqual(len(result), 1)
        self.assertEqual(self.client.maximum_active, 1)

    def test_invalid_workers_reject_before_network_or_writes(self):
        for workers in (0, -1, 5, True, "2", 1.5):
            with self.subTest(workers=workers), self.assertRaisesRegex(ValueError, "worker bound"):
                self.run_download(workers=workers)
        self.assertEqual(self.client.calls, [])
        self.assert_atomic_refusal()

    def test_parallel_transport_must_preserve_original_deadline(self):
        self.client.fork = None
        with self.assertRaisesRegex(ValueError, "collection deadline"):
            self.run_download()
        self.assertEqual(self.client.calls, [])
        self.assert_atomic_refusal()

    def test_cross_platform_directory_aliases_refuse_before_any_transfer(self):
        for name in ("shard-1", "SHARD-1"):
            rows = copy.deepcopy(self.client.rows)
            rows[1]["name"] = name
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "Aliased artifact directory"):
                self.run_download(rows=rows)
        self.assertEqual(self.client.calls, [])
        self.assert_atomic_refusal()

    def test_failed_metadata_in_any_worker_discards_all_staged_siblings(self):
        original = copy.deepcopy(self.client.metadata[3])
        changes = ({"id": 999}, {"name": "other-platform-3"}, {"expired": True},
            {"digest": "sha256:" + "0" * 64}, {"size_in_bytes": 0},
            {"workflow_run": {"id": 124, "head_sha": "b" * 40}},
            {"workflow_run": {"id": 123, "head_sha": "c" * 40}})
        for mutation in changes:
            self.client.metadata[3] = dict(original, **mutation)
            with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "metadata differs"):
                self.run_download()
            self.assert_atomic_refusal()

    def test_missing_artifact_refuses_complete_collection(self):
        del self.client.metadata[3]
        with self.assertRaises(KeyError):
            self.run_download()
        self.assert_atomic_refusal()

    def test_corrupt_worker_payload_never_publishes_successful_siblings(self):
        self.client.data[3] += b"corrupt"
        with self.assertRaisesRegex(ValueError, "size or SHA-256"):
            self.run_download()
        self.assert_atomic_refusal()

    def test_invalid_archive_path_refuses_even_with_authentic_provider_digest(self):
        data = archive("../invalid.txt")
        self.client.data[3] = data
        digest = "sha256:" + hashlib.sha256(data).hexdigest()
        self.client.metadata[3].update(digest=digest, size_in_bytes=len(data))
        self.client.rows[2]["artifact_digest"] = digest
        with self.assertRaisesRegex(ValueError, "Invalid artifact member path"):
            self.run_download()
        self.assert_atomic_refusal()

    def test_cumulative_expansion_bound_remains_enforced_in_parallel(self):
        with mock.patch.object(downloader, "MAX_EXPANDED", 1):
            with self.assertRaisesRegex(ValueError, "Expanded artifact exceeds bound"):
                self.run_download()
        self.assert_atomic_refusal()

    def test_failed_transfer_does_not_overwrite_existing_collection(self):
        self.output.mkdir()
        (self.output / "keep").write_text("prior evidence")
        with self.assertRaisesRegex(ValueError, "already exists"):
            self.run_download()
        self.assertEqual((self.output / "keep").read_text(), "prior evidence")
        self.assertEqual(self.client.calls, [])


if __name__ == "__main__":
    unittest.main()
