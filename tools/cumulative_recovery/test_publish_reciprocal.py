"""Counterexamples for the explicit recovery helper publication boundary."""
from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import publish_reciprocal as subject


def request(source="a" * 40):
    return {"schema": 1, "programme": subject.PROGRAMME, "action": "publish-reciprocal-helpers",
            "request_id": "reader-fixture-only", "expected_parent_sha": source,
            "qualification_source_sha": source, "qualification_run_id": 123, "qualification_run_attempt": 1,
            "artifacts": {role: {"id": index, "sha256": str(index) * 64, "bytes": 100}
                          for index, role in enumerate(subject.ROLES, 1)}}


def remote_fixture(value):
    source = value["qualification_source_sha"]
    run = {"id": 123, "run_attempt": 1, "head_sha": source, "head_branch": subject.BRANCH,
           "event": "push", "status": "completed", "conclusion": "success", "workflow_id": 9,
           "repository": {"full_name": "techrote/cybersand"}, "head_repository": {"full_name": "techrote/cybersand"}}
    workflow = {"id": 9, "path": subject.QUALIFICATION_WORKFLOW}
    jobs = [{"name": name, "run_id": 123, "status": "completed", "conclusion": "success"} for name in subject.JOB_NAMES]
    artifacts = [{"id": value["artifacts"][role]["id"],
                  "name": f"cumulative-recovery-reciprocal-{suffix}-{source}-123-1",
                  "size_in_bytes": 100, "digest": "sha256:" + value["artifacts"][role]["sha256"], "expired": False,
                  "workflow_run": {"id": 123, "head_sha": source, "head_branch": subject.BRANCH}}
                 for role, suffix in subject.ROLES.items()]
    return run, workflow, jobs, artifacts


class RemotePublication(unittest.TestCase):
    def test_complete_original_metadata_only(self):
        value = request()
        selected = subject.verify_remote(value, *remote_fixture(value))
        self.assertEqual(set(selected), set(subject.ROLES))

    def test_failed_rerun_foreign_source_or_other_branch_refused(self):
        value = request()
        for key, replacement in (("conclusion", "failure"), ("status", "in_progress"), ("head_sha", "b" * 40),
                                 ("head_branch", "main"), ("run_attempt", 2)):
            fixture = list(remote_fixture(value))
            fixture[0][key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.verify_remote(value, *fixture)

    def test_missing_actual_os_job_or_expired_substituted_artifact_refused(self):
        value = request()
        for mutation in ("missing-job", "failed-job", "expired", "id", "digest", "producer", "duplicate"):
            fixture = list(remote_fixture(value))
            if mutation == "missing-job": fixture[2].pop()
            elif mutation == "failed-job": fixture[2][0]["conclusion"] = "failure"
            elif mutation == "expired": fixture[3][0]["expired"] = True
            elif mutation == "id": fixture[3][0]["id"] += 10
            elif mutation == "digest": fixture[3][0]["digest"] = "sha256:" + "f" * 64
            elif mutation == "producer": fixture[3][0]["workflow_run"]["head_sha"] = "b" * 40
            else: fixture[3].append(deepcopy(fixture[3][0]))
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                subject.verify_remote(value, *fixture)

    def test_duplicate_request_keys_refused(self):
        with self.assertRaises(ValueError):
            json.loads('{"schema":1,"schema":1}', object_pairs_hook=subject.unique_object)


class RealRequestHistory(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.enterContext(patch.object(subject.renewal, "ROOT", self.root))
        self.enterContext(patch.object(subject.renewal, "source_identity", return_value={"scope": "separately tested reader"}))
        self.git("init", "-q")
        self.git("config", "user.name", "Reader fixture")
        self.git("config", "user.email", "reader@example.invalid")
        self.write("godot/product.gd", "original source\n")
        self.source = self.commit("initial")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True).strip()

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def commit(self, label):
        self.git("add", ".")
        self.git("commit", "-qm", label)
        return self.git("rev-parse", "HEAD")

    def publish_request(self, change_product=False):
        parent = self.git("rev-parse", "HEAD")
        value = {**request(self.source), "expected_parent_sha": parent}
        self.write(subject.REQUEST, json.dumps(value))
        if change_product: self.write("godot/product.gd", "changed application\n")
        head = self.commit("explicit publication request")
        event = {"ref": "refs/heads/" + subject.BRANCH, "after": head, "before": parent,
                 "created": False, "deleted": False, "forced": False}
        return head, event, value

    def test_documentation_checkpoint_then_isolated_request_is_admitted(self):
        self.write("docs/audit.md", "recovered evidence\n")
        self.commit("docs only")
        head, event, value = self.publish_request()
        self.assertEqual(subject.verify_request(head, event, value)["execution_sha"], head)

    def test_changed_application_in_intervening_commit_is_refused(self):
        self.write("godot/product.gd", "unqualified application\n")
        self.commit("product changed")
        with self.assertRaisesRegex(ValueError, "qualified product"):
            subject.verify_request(*self.publish_request())

    def test_request_with_product_change_or_wrong_lease_is_refused(self):
        with self.assertRaisesRegex(ValueError, "only its explicit request"):
            subject.verify_request(*self.publish_request(change_product=True))


class RealPublicationIndex(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.enterContext(patch.object(subject, "ROOT", self.root))
        self.enterContext(patch.object(subject.renewal, "ROOT", self.root))
        self.value = request()
        self.enterContext(patch.object(subject, "current_request", return_value=self.value))
        self.git("init", "-q")
        self.git("config", "user.name", "Reader fixture")
        self.git("config", "user.email", "reader@example.invalid")
        self.git("lfs", "install", "--local")
        (self.root / ".gitattributes").write_text("godot/tools/gentek_reciprocal* filter=lfs diff=lfs merge=lfs -text\n")
        for name in subject.PATHS:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"old retained bytes\n")
        self.git("add", ".")
        self.git("commit", "-qm", "original helper fixture")
        self.payload = self.root / "verified-payload"
        for index, name in enumerate(subject.PATHS):
            path = self.payload / name
            path.parent.mkdir(parents=True, exist_ok=True)
            raw = ("new verified fixture " + str(index) + "\n").encode()
            path.write_bytes(raw)
            (self.root / name).write_bytes(raw)
            (self.root / name).chmod(0o755 if name == subject.PATHS[0] else 0o644)
        plan = {"request": self.value, "allowed_paths": list(subject.PATHS),
                "files_sha256": {name: subject.renewal.digest(self.payload / name) for name in subject.PATHS}}
        (self.payload / "publication-plan.json").write_text(json.dumps(plan))
        self.git("add", "--", *subject.PATHS)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True).strip()

    def test_actual_four_path_lfs_index_matches_verified_payload(self):
        self.assertEqual(subject.check_index(self.payload)["status"], "passed")

    def test_substituted_lfs_index_and_unrelated_stage_are_refused(self):
        replacement = subprocess.check_output(["git", "-C", str(self.root), "hash-object", "-w", "--stdin"],
                                              input=b"not the verified LFS pointer\n").decode().strip()
        self.git("update-index", "--cacheinfo", "100755," + replacement + "," + subject.PATHS[0])
        with self.assertRaisesRegex(ValueError, "index payload/LFS pointer"):
            subject.check_index(self.payload)
        self.git("add", "--", subject.PATHS[0])
        (self.root / "unrelated.txt").write_text("outside exact publication scope\n")
        self.git("add", "unrelated.txt")
        with self.assertRaisesRegex(ValueError, "four exact helper paths"):
            subject.check_index(self.payload)


if __name__ == "__main__":
    unittest.main()
