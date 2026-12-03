"""Focused negative controls for the read-only observer's input selection."""
import copy
import hashlib
import importlib.util
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import urllib.error

SPEC = importlib.util.spec_from_file_location("owner_byte_observer", Path(__file__).with_name("material-closure-003-owner-observer.py"))
observer = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(observer)
SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
RUN, ATTEMPT = 47066389080, 1


def metadata():
    return {"id": 123, "name": observer.PREFIXES["owner"] + f"-{SOURCE}-{RUN}-1",
        "expired": False, "size_in_bytes": 10, "digest": "sha256:" + "a" * 64,
        "workflow_run": {"id": RUN, "head_sha": SOURCE, "head_branch": observer.BRANCH,
            "repository_id": 1350077435, "head_repository_id": 1350077435}}


def jobs():
    return [{"id": index + 1, "name": name, "run_id": RUN, "run_attempt": ATTEMPT,
             "head_sha": SOURCE, "status": "completed", "conclusion": "success",
             "html_url": "https://github.com/techrote/cybersand/actions/runs/47066389080/job/" + str(index + 1),
             "steps": [{"name": observer.FULL_REPLAY_STEP, "status": "completed", "conclusion": "success"}]}
            for index, name in enumerate(observer.PRODUCERS.values())]


class Controls(unittest.TestCase):
    def test_accepts_only_explicit_producer_identity(self):
        value = metadata()
        self.assertEqual(observer.artifact_identity(value, "owner", SOURCE, RUN, ATTEMPT, 123), value)
        for key, replacement in (("id", 124), ("expired", True), ("digest", None), ("size_in_bytes", True)):
            changed = copy.deepcopy(value)
            changed[key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError):
                observer.artifact_identity(changed, "owner", SOURCE, RUN, ATTEMPT, 123)

    def test_refuses_wrong_source_run_attempt_and_role(self):
        value = metadata()
        for source, run, attempt, role in (("1" * 40, RUN, 1, "owner"), (SOURCE, RUN + 1, 1, "owner"),
                                           (SOURCE, RUN, 2, "owner"), (SOURCE, RUN, 1, "consumer")):
            with self.subTest(source=source, run=run, attempt=attempt, role=role), self.assertRaises(ValueError):
                observer.artifact_identity(value, role, source, run, attempt, 123)

    def test_requires_completed_original_consumer_and_full_replay(self):
        self.assertEqual(set(observer.producer_jobs(jobs(), SOURCE, RUN, ATTEMPT)), {"owner", "consumer", "relocated"})
        for field, replacement in (("status", "in_progress"), ("conclusion", "failure"), ("run_attempt", 2),
                                   ("head_sha", "1" * 40)):
            rows = jobs()
            rows[1][field] = replacement
            with self.subTest(field=field), self.assertRaises(ValueError):
                observer.producer_jobs(rows, SOURCE, RUN, ATTEMPT)
        rows = jobs()
        rows[1]["steps"][0]["conclusion"] = "skipped"
        with self.assertRaises(ValueError):
            observer.producer_jobs(rows, SOURCE, RUN, ATTEMPT)

    def test_relocated_consumer_must_independently_complete(self):
        rows = jobs()
        relocated = next(row for row in rows if row["name"] == observer.PRODUCERS["relocated"])
        for field, replacement in (("status", "in_progress"), ("conclusion", "failure"), ("run_attempt", 2)):
            changed = copy.deepcopy(rows)
            next(row for row in changed if row["id"] == relocated["id"])[field] = replacement
            with self.subTest(field=field), self.assertRaises(ValueError):
                observer.producer_jobs(changed, SOURCE, RUN, ATTEMPT)
        with self.assertRaises(ValueError):
            observer.producer_jobs([row for row in rows if row != relocated], SOURCE, RUN, ATTEMPT)

    def test_relocated_receipt_path_is_not_inherited_receipt(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            parent = root / "evidence" / "relocated-package"
            (parent / "inherited").mkdir(parents=True)
            (parent / "package-execution.json").write_text("{}")
            (parent / "inherited" / "package-execution.json").write_text("{}")
            self.assertEqual(observer.one(root, "relocated-package/package-execution.json"),
                             parent / "package-execution.json")

    def test_rejects_missing_and_duplicate_producers(self):
        rows = jobs()
        for changed in (rows[:1], rows + [rows[1]]):
            with self.assertRaises(ValueError):
                observer.producer_jobs(changed, SOURCE, RUN, ATTEMPT)

    def test_storage_redirect_receives_no_github_authorization(self):
        payload = b"actual synthetic transport control\r\n\x00"
        value = {"id": 123, "size_in_bytes": len(payload), "digest": "sha256:" + hashlib.sha256(payload).hexdigest()}
        seen = []
        def storage(request, timeout):
            seen.append(request)
            self.assertFalse(request.has_header("Authorization"))
            return io.BytesIO(payload)
        redirect = urllib.error.HTTPError("https://api.github.com/controlled", 302, "Found",
            {"Location": "https://storage.example.invalid/controlled"}, io.BytesIO())
        with tempfile.TemporaryDirectory() as temporary, patch.object(observer.urllib.request, "build_opener") as opener, \
                patch.object(observer.urllib.request, "urlopen", side_effect=storage):
            opener.return_value.open.side_effect = redirect
            output = Path(temporary) / "archive.zip"
            result = observer.API("synthetic-control-token").download(value, output)
            self.assertEqual(output.read_bytes(), payload)
            self.assertEqual(result["sha256"], hashlib.sha256(payload).hexdigest())
            self.assertEqual(len(seen), 1)
            api_request = opener.return_value.open.call_args.args[0]
            self.assertTrue(api_request.has_header("Authorization"))

    def test_changed_transport_digest_is_refused(self):
        payload = b"controlled bytes"
        value = {"id": 123, "size_in_bytes": len(payload), "digest": "sha256:" + "0" * 64}
        with tempfile.TemporaryDirectory() as temporary, patch.object(observer.urllib.request, "build_opener") as opener:
            opener.return_value.open.return_value = io.BytesIO(payload)
            with self.assertRaises(ValueError):
                observer.API("synthetic-control-token").download(value, Path(temporary) / "archive.zip")


if __name__ == "__main__":
    unittest.main()
