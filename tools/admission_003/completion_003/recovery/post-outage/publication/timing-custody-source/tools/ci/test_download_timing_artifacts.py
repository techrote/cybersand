"""Timing transport adversaries; no application workload or pass predicate."""
import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import zipfile

import download_timing_artifacts as collector


SOURCE = "a" * 40
RUN = "123"


def job(index=0, *, platform="windows", attempt=1, conclusion="success", compiler=False):
    return {"id": index + 1000, "name": "full-godot / " +
            (("linux build x86_64" if platform == "linux" else "windows x86_64") if compiler
             else f"{platform} regression shard {index}"),
            "run_id": 123, "run_attempt": attempt, "head_sha": SOURCE,
            "status": "completed", "conclusion": conclusion,
            "started_at": f"2026-12-09T01:{index % 60:02}:00Z",
            "completed_at": f"2026-12-09T02:{index % 60:02}:00Z", "runner_name": f"host-{index}"}


def archive(name="performance.jsonl", content=b"{}\n"):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w") as out:
        out.writestr(name, content)
    return data.getvalue()


def artifact(producer, data=None):
    data = archive() if data is None else data
    prefix = collector.timing_prefix(producer["name"],
        "compiler" if "regression" not in producer["name"] else "godot", "full-godot / ")
    return {"id": producer["id"] + 10000, "name": f"{prefix}-{RUN}-{producer['run_attempt']}",
            "expired": False, "size_in_bytes": len(data),
            "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
            "workflow_run": {"id": 123, "head_sha": SOURCE}}


class Client:
    def __init__(self, jobs, artifacts, data=None, total=None):
        self.jobs, self.artifacts, self.data = jobs, artifacts, data or archive()
        self.total, self.calls = total, []

    def json(self, path):
        self.calls.append(path)
        if path == f"/repos/a/b/actions/runs/{RUN}":
            return {"id": 123, "run_attempt": 1, "head_sha": SOURCE, "event": "workflow_dispatch"}
        for kind, rows in (("jobs", self.jobs), ("artifacts", self.artifacts)):
            if f"/runs/{RUN}/{kind}?" in path:
                page = int(path.rsplit("page=", 1)[1])
                return {kind: rows[(page-1)*100:page*100],
                        "total_count": len(rows) if self.total is None else self.total}
        if "/actions/artifacts/" in path:
            identity = int(path.rsplit("/", 1)[1])
            return next(row for row in self.artifacts if row["id"] == identity)
        raise AssertionError(path)

    def request(self, path, *, limit):
        self.calls.append(path)
        return self.data


class TimingCustodyTests(unittest.TestCase):
    def setUp(self):
        self.job = job()
        self.artifact = artifact(self.job)
        self.run = {"id": 123, "run_attempt": 1, "head_sha": SOURCE, "event": "workflow_dispatch"}

    def select(self, jobs=None, artifacts=None, **kwargs):
        args = {"run_id": RUN, "attempt": 1, "source": SOURCE,
                "group": "godot", "job_prefix": "full-godot / ", **kwargs}
        return collector.select(self.run, jobs or [self.job],
            [self.artifact] if artifacts is None else artifacts, **args)

    def test_complete_inventory_beyond_first_hundred(self):
        jobs = [job(i) for i in range(112)]
        client = Client(jobs, [artifact(j) for j in jobs])
        observed = collector.inventory(client, "a/b", RUN, "artifacts")
        self.assertEqual(112, len(observed))
        self.assertEqual(112, len(self.select(jobs, observed)["artifacts"]))
        self.assertTrue(any("page=2" in path for path in client.calls))

    def test_incomplete_inventory_refused(self):
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            collector.inventory(Client([self.job], [self.artifact], total=112), "a/b", RUN, "artifacts")

    def test_duplicate_inventory_ids_refused(self):
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            collector.inventory(Client([self.job], [self.artifact, self.artifact]), "a/b", RUN, "artifacts")

    def test_failed_producer_evidence_retained(self):
        self.job["conclusion"] = "failure"
        result = self.select()
        self.assertEqual("failure", result["artifacts"][0]["conclusion"])
        self.assertFalse(result["functional_status_changed"])

    def test_newer_failed_missing_does_not_use_older_success(self):
        later = job(0, attempt=2, conclusion="failure")
        later.update(id=2000, started_at="2026-12-09T03:00:00Z", completed_at="2026-12-09T04:00:00Z")
        self.run["run_attempt"] = 2
        result = self.select([self.job, later], attempt=2)
        self.assertEqual(1, len(result["artifacts"]))
        self.assertEqual("failure", result["missing"][0]["conclusion"])

    def test_retained_actual_execution_keeps_original_attempt(self):
        later = {**self.job, "id": 2000, "run_attempt": 2}
        self.run["run_attempt"] = 2
        result = self.select([self.job, later], attempt=2)
        self.assertEqual([1], [row["producer_attempt"] for row in result["artifacts"]])
        self.assertFalse(result["missing"])

    def test_foreign_nonpr_source_refused(self):
        with self.assertRaisesRegex(ValueError, "Non-PR"):
            self.select(source="b" * 40)

    def test_pull_request_merge_and_api_head_remain_distinct(self):
        self.run["event"] = "pull_request"
        result = self.select(source="b" * 40)
        self.assertEqual(SOURCE, result["api_head_sha"])
        self.assertEqual("b" * 40, result["source_sha"])

    def test_changed_current_attempt_refused(self):
        self.run["run_attempt"] = 2
        with self.assertRaisesRegex(ValueError, "identity changed"):
            self.select()

    def test_boolean_attempt_refused(self):
        self.run["run_attempt"] = True
        with self.assertRaises(ValueError):
            self.select()

    def test_foreign_artifact_source_refused(self):
        self.artifact["workflow_run"]["head_sha"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "foreign"):
            self.select()

    def test_foreign_artifact_run_refused(self):
        self.artifact["workflow_run"]["id"] = 124
        with self.assertRaisesRegex(ValueError, "foreign"):
            self.select()

    def test_foreign_producer_source_refused(self):
        self.job["head_sha"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "another source"):
            self.select()

    def test_incomplete_producer_refused(self):
        self.job["status"] = "in_progress"
        with self.assertRaisesRegex(ValueError, "unfinished"):
            self.select()

    def test_expired_artifact_refused(self):
        self.artifact["expired"] = True
        with self.assertRaisesRegex(ValueError, "Unavailable"):
            self.select()

    def test_missing_digest_refused(self):
        self.artifact.pop("digest")
        with self.assertRaisesRegex(ValueError, "Unavailable"):
            self.select()

    def test_ambiguous_artifact_name_refused(self):
        with self.assertRaisesRegex(ValueError, "Ambiguous"):
            self.select(artifacts=[self.artifact, {**self.artifact, "id": 98765}])

    def test_missing_input_explicit(self):
        result = self.select(artifacts=[])
        self.assertEqual([], result["artifacts"])
        self.assertEqual(self.job["id"], result["missing"][0]["job_id"])

    def test_skipped_prerequisite_not_fabricated(self):
        self.job["conclusion"] = "skipped"
        result = self.select(artifacts=[])
        self.assertEqual([], result["artifacts"])
        self.assertEqual(1, len(result["skipped"]))

    def test_skipped_with_conflicting_artifact_refused(self):
        self.job["conclusion"] = "skipped"
        with self.assertRaisesRegex(ValueError, "conflicting"):
            self.select()

    def test_compiler_prefixes_exact(self):
        jobs = [job(0, platform="linux", compiler=True), job(1, compiler=True)]
        result = self.select(jobs, [artifact(j) for j in jobs], group="compiler")
        self.assertEqual(["godot-build-timing-linux-123-1", "godot-build-timing-windows-123-1"],
                         [r["name"] for r in result["artifacts"]])

    def test_unregistered_prefix_refused(self):
        with self.assertRaisesRegex(ValueError, "Unregistered"):
            self.select(job_prefix="alternate / ")

    def test_unrelated_artifacts_do_not_become_timing(self):
        other = {**self.artifact, "id": 98765, "name": "not-a-timing-artifact"}
        self.assertEqual(1, len(self.select(artifacts=[other, self.artifact])["artifacts"]))

    def test_real_exact_id_zip_download(self):
        client = Client([self.job], [self.artifact])
        with tempfile.TemporaryDirectory() as temporary:
            destination = Path(temporary) / "result"
            result = collector.collect(client, "a/b", destination, run_id=RUN, attempt=1,
                source=SOURCE, group="godot", job_prefix="full-godot / ")
            self.assertEqual("collected", result["status"])
            self.assertEqual(b"{}\n", (destination/self.artifact["name"]/"performance.jsonl").read_bytes())
            self.assertIn(f"/repos/a/b/actions/artifacts/{self.artifact['id']}/zip", client.calls)

    def test_tampered_zip_refused(self):
        client = Client([self.job], [self.artifact], data=archive(content=b"altered"))
        with tempfile.TemporaryDirectory() as temporary, self.assertRaisesRegex(ValueError, "SHA-256"):
            collector.collect(client, "a/b", Path(temporary)/"result", run_id=RUN, attempt=1,
                source=SOURCE, group="godot", job_prefix="full-godot / ")

    def test_unsafe_zip_refused(self):
        data = archive("../escape")
        client = Client([self.job], [artifact(self.job, data)], data=data)
        with tempfile.TemporaryDirectory() as temporary, self.assertRaisesRegex(ValueError, "path"):
            collector.collect(client, "a/b", Path(temporary)/"result", run_id=RUN, attempt=1,
                source=SOURCE, group="godot", job_prefix="full-godot / ")

    def test_missing_failure_preserves_other_downloads_and_receipt(self):
        later = job(1, conclusion="failure")
        client = Client([self.job, later], [self.artifact])
        with tempfile.TemporaryDirectory() as temporary:
            destination = Path(temporary)/"result"
            with self.assertRaisesRegex(ValueError, "missing"):
                collector.collect(client, "a/b", destination, run_id=RUN, attempt=1,
                    source=SOURCE, group="godot", job_prefix="full-godot / ")
            result = json.loads((destination/"timing-artifact-custody.json").read_text())
            self.assertEqual("incomplete", result["status"])
            self.assertEqual(1, len(result["downloads"]))
            self.assertEqual("failure", result["missing"][0]["conclusion"])

    def test_invalid_repository_before_any_api(self):
        client = Client([], [])
        with tempfile.TemporaryDirectory() as temporary, self.assertRaisesRegex(ValueError, "repository"):
            collector.collect(client, "a/b/foreign", Path(temporary)/"result", run_id=RUN, attempt=1,
                source=SOURCE, group="godot", job_prefix="full-godot / ")
        self.assertFalse(client.calls)


if __name__ == "__main__":
    unittest.main()
