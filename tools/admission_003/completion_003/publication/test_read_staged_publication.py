#!/usr/bin/env python3
"""Adversarial custody controls; synthetic rows confer no publication evidence."""
import io
import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
import read_staged_publication as target


def fixture():
    request = {"source": target.APPLICATION_SOURCE, "tree": target.APPLICATION_TREE,
               "qualification_run": 101, "qualification_attempt": 1, "fresh_run": 102, "fresh_attempt": 1}
    entries, prepared, objects, proofs = [], {}, {}, {}
    index = 1
    for platform in ("linux", "windows"):
        prepared[platform] = {"receipt": {
            "schema": "cybersand.rapier-production.publication-preparation.v1",
            "ok": True, "platform": platform, "runtime_paths_modified": False, "publication_performed": False,
            "frontier": {"source": request["source"], "tree": request["tree"],
                         "qualified_source": request["source"], "allowed_files": target.FRONTIER},
            "manifests_sha256": {}}}
        for kind in ("backend", "native"):
            digest, size = str(index) * 64, 2048 + index
            index += 1
            manifest = {"artifact": target.RUNTIMES[kind][platform], "sha256": digest, "size": size}
            raw = target.encode(manifest)
            prepared[platform][kind] = raw
            prepared[platform]["receipt"]["manifests_sha256"][kind + "-" + platform + ".json"] = target.sha(raw)
            entries += [
                {"path": target.PROVENANCE[kind][platform], "mode": "100644", "type": "blob", "content": raw.decode()},
                {"path": target.RUNTIMES[kind][platform], "mode": "100644", "type": "blob",
                 "content": "version https://git-lfs.github.com/spec/v1\noid sha256:" + digest + "\nsize " + str(size) + "\n"}]
            objects[digest] = size
        native = target.strict_json(prepared[platform]["native"])
        proofs[platform] = {"fresh_native_source": request["source"], "fresh_native_sha256": native["sha256"],
            "application_artifact": {"workflow_run": {"id": 101, "head_sha": request["source"]}},
            "fresh_native_artifact": {"workflow_run": {"id": 102, "head_sha": request["source"]}}}
    payload = {"repository_full_name": target.REPOSITORY, "base_tree_sha": request["tree"],
               "expected_parent": request["source"], "tree_elements": entries}
    stage = {"schema": "cybersand.admission003.lfs-stage.v1", "source": request["source"], "tree": request["tree"],
             "status": target.STAGE_STATUS, "publication_performed": False, "ref_mutation_performed": False,
             "disposition": "Experimental / Draft / HOLD", "selected_portable_failure": None,
             "objects": objects, "proofs": proofs}
    return payload, stage, prepared, request


class PayloadControls(unittest.TestCase):
    def setUp(self):
        self.payload, self.stage, self.prepared, self.request = fixture()
    def validate(self):
        return target.validate_payload(self.payload, self.stage, self.prepared, self.request)
    def test_exact_eight_paths_are_preserved(self):
        entries, manifests = self.validate()
        self.assertEqual(sorted(entries), target.FRONTIER)
        self.assertEqual(set(manifests), {(p, k) for p in ("linux", "windows") for k in ("backend", "native")})
    def test_foreign_application_source(self):
        self.payload["expected_parent"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "source/tree"):
            self.validate()
    def test_foreign_base_tree(self):
        self.payload["base_tree_sha"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "source/tree"):
            self.validate()
    def test_extra_frontier_path(self):
        self.payload["tree_elements"].append({"path": "godot/project.godot", "mode": "100644", "type": "blob", "content": "changed"})
        with self.assertRaisesRegex(ValueError, "frontier"):
            self.validate()
    def test_missing_frontier_path(self):
        self.payload["tree_elements"].pop()
        with self.assertRaisesRegex(ValueError, "frontier"):
            self.validate()
    def test_duplicate_frontier_path(self):
        self.payload["tree_elements"][-1] = dict(self.payload["tree_elements"][0])
        with self.assertRaisesRegex(ValueError, "frontier"):
            self.validate()
    def test_wrong_mode_or_type(self):
        for key, value in (("mode", "100755"), ("type", "commit")):
            with self.subTest(key=key):
                row = self.payload["tree_elements"][0]
                previous = row[key]
                row[key] = value
                with self.assertRaisesRegex(ValueError, "Git entry"):
                    self.validate()
                row[key] = previous
    def test_unexpected_entry_field(self):
        self.payload["tree_elements"][0]["sha"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "Git entry"):
            self.validate()
    def test_manifest_payload_tampering(self):
        self.payload["tree_elements"][0]["content"] += " "
        with self.assertRaisesRegex(ValueError, "provenance bytes"):
            self.validate()
    def test_preparation_hash_tampering(self):
        self.prepared["linux"]["receipt"]["manifests_sha256"]["backend-linux.json"] = "a" * 64
        with self.assertRaisesRegex(ValueError, "provenance bytes"):
            self.validate()
    def test_pointer_hash_tampering(self):
        row = self.payload["tree_elements"][1]
        row["content"] = row["content"].replace("1" * 64, "a" * 64)
        with self.assertRaisesRegex(ValueError, "LFS pointer"):
            self.validate()
    def test_pointer_size_tampering(self):
        self.payload["tree_elements"][1]["content"] += "\n"
        with self.assertRaisesRegex(ValueError, "LFS pointer"):
            self.validate()
    def test_staged_object_set_tampering(self):
        self.stage["objects"]["a" * 64] = 2048
        with self.assertRaisesRegex(ValueError, "object set"):
            self.validate()
    def test_premature_or_uncertain_stage_is_refused(self):
        for value in ("upload_attempted; outcome not yet known", "running", "passed", "failed"):
            with self.subTest(value=value):
                self.stage["status"] = value
                with self.assertRaisesRegex(ValueError, "premature"):
                    self.validate()
    def test_existing_publication_or_ref_mutation_is_refused(self):
        for key in ("publication_performed", "ref_mutation_performed"):
            with self.subTest(key=key):
                self.stage[key] = True
                with self.assertRaisesRegex(ValueError, "premature"):
                    self.validate()
                self.stage[key] = False
    def test_historical_selected_rejection_is_not_accepted(self):
        self.stage["selected_portable_failure"] = {"status": "prelaunch rejection"}
        with self.assertRaisesRegex(ValueError, "premature"):
            self.validate()
    def test_foreign_stage_source(self):
        self.stage["source"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "foreign"):
            self.validate()
    def test_foreign_preparation_frontier(self):
        self.prepared["linux"]["receipt"]["frontier"]["tree"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "preparation"):
            self.validate()
    def test_fresh_native_byte_join_cannot_be_substituted(self):
        self.stage["proofs"]["windows"]["fresh_native_sha256"] = "a" * 64
        with self.assertRaisesRegex(ValueError, "native byte"):
            self.validate()
    def test_foreign_fresh_producer(self):
        self.stage["proofs"]["windows"]["fresh_native_artifact"]["workflow_run"]["head_sha"] = "a" * 40
        with self.assertRaisesRegex(ValueError, "foreign original producer"):
            self.validate()
    def test_foreign_selected_application_run(self):
        self.stage["proofs"]["linux"]["application_artifact"]["workflow_run"]["id"] = 999
        with self.assertRaisesRegex(ValueError, "foreign original producer"):
            self.validate()
    def test_duplicate_and_nonfinite_json_are_refused(self):
        for raw in ('{"x":1,"x":2}', '{"x":NaN}'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                target.strict_json(raw)


class ProviderControls(unittest.TestCase):
    def setUp(self):
        self.source, self.digest = "a" * 40, "b" * 64
        self.name = "exact-source-lfs-stage-20-1"
        self.run = {"id": 20, "run_attempt": 1, "head_sha": self.source, "head_branch": target.RELAY_BRANCH,
                    "event": "push", "path": target.RELAY_WORKFLOW, "status": "completed", "conclusion": "success"}
        self.jobs = [{"id": index, "name": name, "run_id": 20, "run_attempt": 1,
                      "head_sha": self.source, "status": "completed", "conclusion": "success"}
                     for index, name in ((1, "request"), (2, "stage-lfs"))]
        self.artifact = {"id": 30, "name": self.name, "expired": False, "size_in_bytes": 4096,
                         "digest": "sha256:" + self.digest, "workflow_run": {"id": 20, "head_sha": self.source}}
        self.log = self.name + "\nArtifact ID 30\nSHA256 digest of uploaded artifact zip is " + self.digest + "\n"
    def validate(self):
        return target.provider_join(self.run, self.jobs, self.artifact, self.log, run_id=20, attempt=1,
                                    stage_source=self.source, artifact_id=30)
    def test_exact_provider_join(self):
        self.assertEqual(self.validate()["artifact_id"], 30)
    def test_foreign_or_unfinished_run(self):
        for key, value in (("head_sha", "c" * 40), ("head_branch", "main"), ("status", "in_progress"),
                           ("conclusion", "failure"), ("run_attempt", 2), ("event", "workflow_dispatch")):
            with self.subTest(key=key):
                original = self.run[key]
                self.run[key] = value
                with self.assertRaisesRegex(ValueError, "Stage workflow"):
                    self.validate()
                self.run[key] = original
    def test_missing_or_duplicate_stage_job(self):
        self.jobs.append(dict(self.jobs[1]))
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            self.validate()
    def test_failed_or_foreign_stage_job(self):
        for key, value in (("head_sha", "c" * 40), ("run_attempt", 2), ("conclusion", "failure")):
            with self.subTest(key=key):
                previous = self.jobs[1][key]
                self.jobs[1][key] = value
                with self.assertRaisesRegex(ValueError, "job did not succeed"):
                    self.validate()
                self.jobs[1][key] = previous
    def test_artifact_identity_and_digest_are_required(self):
        for key, value in (("id", 31), ("expired", True), ("name", "another"),
                           ("digest", ""), ("size_in_bytes", True)):
            with self.subTest(key=key):
                previous = self.artifact[key]
                self.artifact[key] = value
                with self.assertRaisesRegex(ValueError, "artifact identity"):
                    self.validate()
                self.artifact[key] = previous
    def test_upload_log_requires_id_name_and_digest(self):
        for fragment in (self.name, "Artifact ID 30", self.digest):
            with self.subTest(fragment=fragment):
                previous = self.log
                self.log = self.log.replace(fragment, "removed")
                with self.assertRaisesRegex(ValueError, "upload log"):
                    self.validate()
                self.log = previous
    def test_complete_inventory_and_refusals(self):
        class Client:
            def __init__(self, values):
                self.values = iter(values)
            def json(self, _):
                return next(self.values)
        self.assertEqual(len(target.pages(Client([{"total_count": 2, "jobs": [{"id": 1}]},
            {"total_count": 2, "jobs": [{"id": 2}]}]), "/jobs", "jobs")), 2)
        for rows in ([{"total_count": 2, "jobs": []}],
                     [{"total_count": 2, "jobs": [{"id": 1}, {"id": 1}]}],
                     [{"total_count": 2, "jobs": [{"id": 1}]}, {"total_count": 3, "jobs": [{"id": 2}]}]):
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                target.pages(Client(rows), "/jobs", "jobs")


class ImmutableWriteControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory, self.expected = Path(self.temp.name), "a" * 40
    class Opener:
        def __init__(self, raw=None, error=None):
            self.raw, self.error, self.calls = raw, error, []
        def open(self, request, timeout):
            self.calls.append((request, timeout))
            if self.error:
                raise self.error
            return io.BytesIO(self.raw)
    def writer(self, opener):
        return target.ImmutableWriter("not-a-real-token", self.directory, opener=opener)
    def test_only_immutable_endpoints_are_allowed(self):
        for endpoint in ("git/commits", "git/refs/heads/main", "issues/1/comments"):
            opener = self.Opener()
            with self.subTest(endpoint=endpoint), self.assertRaisesRegex(ValueError, "outside immutable"):
                self.writer(opener).post(endpoint, {}, self.expected)
            self.assertEqual(opener.calls, [])
    def test_exact_object_result_and_post_method(self):
        opener = self.Opener(target.encode({"sha": self.expected}))
        result = self.writer(opener).post("git/blobs", {"encoding": "utf-8", "content": "value"}, self.expected)
        self.assertEqual(result["sha"], self.expected)
        self.assertEqual(len(opener.calls), 1)
        self.assertEqual(opener.calls[0][0].get_method(), "POST")
        self.assertEqual(target.strict_json((self.directory / "01-write.json").read_bytes())["status"], "created_or_already_present")
    def test_uncertain_post_is_persisted_and_never_retried(self):
        opener = self.Opener(error=TimeoutError("synthetic unavailable response"))
        with self.assertRaises(TimeoutError):
            self.writer(opener).post("git/blobs", {}, self.expected)
        self.assertEqual(len(opener.calls), 1)
        record = target.strict_json((self.directory / "01-write.json").read_bytes())
        self.assertEqual(record["status"], "attempted; outcome unknown")
        self.assertFalse(record["retry_permitted"])
    def test_wrong_remote_object_is_refused(self):
        opener = self.Opener(target.encode({"sha": "b" * 40}))
        with self.assertRaisesRegex(ValueError, "locally computed"):
            self.writer(opener).post("git/trees", {}, self.expected)
        self.assertEqual(len(opener.calls), 1)
        self.assertEqual(target.strict_json((self.directory / "01-write.json").read_bytes())["status"], "attempted; outcome unknown")
    def test_redirect_is_refused(self):
        with self.assertRaisesRegex(ValueError, "redirect"):
            target.NoRedirect().redirect_request(None, None, 302, "", {}, "https://example.invalid/")
    def test_blob_hash_is_actual_git_identity(self):
        self.assertEqual(target.blob_oid(b"hello\n"), "ce013625030ba8dba906f756967f9e9ca394464a")
    def test_expired_metadata_budget_is_refused(self):
        with patch.object(target.time, "monotonic", side_effect=[100, 131]):
            deadline = target.Deadline(30)
            with self.assertRaisesRegex(ValueError, "exhausted"):
                deadline.remaining()


if __name__ == "__main__":
    unittest.main()
