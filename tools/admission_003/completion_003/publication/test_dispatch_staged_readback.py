#!/usr/bin/env python3
"""Adverse controls for the one-shot, initially unarmed observer activator."""
from __future__ import annotations
import base64
import copy
import io
import json
import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
import dispatch_staged_readback as target

def intent(armed=False):
    value = {"schema": "cybersand.completion003.publication-readback-intent.v1",
             "state": "armed" if armed else "unarmed", "observer_source": target.TARGET_SOURCE,
             "observer_tree": target.TARGET_TREE, "application_source": target.APPLICATION_SOURCE,
             "application_tree": target.APPLICATION_TREE}
    if armed:
        value["stage"] = {"run": 11, "attempt": 1, "source": "a" * 40, "tree": "b" * 40, "artifact_id": 12}
    return value

class IntentControls(unittest.TestCase):
    def test_unarmed_has_no_stage_identifiers(self):
        value = intent()
        self.assertEqual(target.validate_intent(value), value)
        self.assertNotIn("stage", value)
    def test_unarmed_stage_is_refused(self):
        value = intent()
        value["stage"] = None
        with self.assertRaisesRegex(ValueError, "no stage"):
            target.validate_intent(value)
    def test_complete_actual_arm_is_structurally_valid(self):
        value = intent(True)
        self.assertEqual(target.validate_intent(value), value)
    def test_missing_or_extra_stage_identity_refused(self):
        for key in list(intent(True)["stage"]) + ["invented"]:
            value = intent(True)
            if key == "invented":
                value["stage"][key] = 1
            else:
                del value["stage"][key]
            with self.subTest(key=key), self.assertRaises(ValueError):
                target.validate_intent(value)
    def test_positive_ids_are_not_booleans_or_strings(self):
        for key in ("run", "attempt", "artifact_id"):
            for replacement in (True, False, 0, -1, "11", None):
                value = intent(True)
                value["stage"][key] = replacement
                with self.subTest(key=key, replacement=replacement), self.assertRaises(ValueError):
                    target.validate_intent(value)
    def test_stage_source_and_tree_must_be_full_ids(self):
        for key in ("source", "tree"):
            for replacement in ("abcd", "A" * 40, "z" * 40, None):
                value = intent(True)
                value["stage"][key] = replacement
                with self.subTest(key=key, replacement=replacement), self.assertRaises(ValueError):
                    target.validate_intent(value)
    def test_foreign_frozen_source_is_refused(self):
        for key in ("observer_source", "observer_tree", "application_source", "application_tree"):
            value = intent()
            value[key] = "c" * 40
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "source differs"):
                target.validate_intent(value)
    def test_unknown_state_and_schema_are_refused(self):
        for key, replacement in (("state", "automatic"), ("schema", "another"), ("extra", 1)):
            value = intent()
            value[key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError):
                target.validate_intent(value)
    def test_duplicate_or_nonfinite_json_is_refused(self):
        for raw in (b'{"state":1,"state":2}', b'{"state":NaN}'):
            with self.assertRaises(ValueError):
                target.strict_json(raw)

class LeaseControls(unittest.TestCase):
    def setUp(self):
        self.source = "d" * 40
        self.pr = {"number": 966, "state": "open", "draft": True, "merged": False,
                   "head": {"sha": target.APPLICATION_SOURCE, "ref": target.PRINCIPAL_BRANCH,
                            "repo": {"full_name": target.REPOSITORY}}}
        self.refs = [{"ref": "refs/heads/" + branch, "object": {"type": "commit", "sha": source}}
                     for branch, source in ((target.PRINCIPAL_BRANCH, target.APPLICATION_SOURCE),
                         (target.TARGET_BRANCH, target.TARGET_SOURCE), (target.BRANCH, self.source))]
    def check(self):
        return target.validate_lease(self.pr, *self.refs, self.source)
    def test_exact_draft_and_three_ref_leases(self):
        self.assertTrue(self.check()["draft"])
    def test_ready_merged_closed_or_foreign_pr_is_refused(self):
        for key, value in (("draft", False), ("merged", True), ("state", "closed"), ("number", 967)):
            previous = self.pr[key]
            self.pr[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check()
            self.pr[key] = previous
    def test_foreign_pr_source_branch_or_repository_is_refused(self):
        for key, value in (("sha", "e" * 40), ("ref", "main"), ("repo", {"full_name": "foreign/repo"})):
            previous = self.pr["head"][key]
            self.pr["head"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check()
            self.pr["head"][key] = previous
    def test_every_ref_is_exact(self):
        for index in range(3):
            previous = copy.deepcopy(self.refs[index])
            for key, value in (("sha", "f" * 40), ("type", "tag")):
                self.refs[index]["object"][key] = value
                with self.subTest(index=index, key=key), self.assertRaises(ValueError):
                    self.check()
                self.refs[index] = copy.deepcopy(previous)
    def test_ref_name_substitution_is_refused(self):
        self.refs[1]["ref"] = "refs/heads/main"
        with self.assertRaises(ValueError):
            self.check()

class InventoryControls(unittest.TestCase):
    def test_only_actual_push_test_run_is_eligible(self):
        self.assertEqual(target.refuse_prior([{"id": target.READY_RUN, "head_sha": target.TARGET_SOURCE,
                                              "event": "push"}])["prior_manual_dispatches"], [])
    def test_every_prior_manual_conclusion_blocks_retry(self):
        for conclusion in ("success", "failure", "cancelled", None):
            with self.subTest(conclusion=conclusion), self.assertRaisesRegex(ValueError, "already exists"):
                target.refuse_prior([{"id": 9, "head_sha": target.TARGET_SOURCE,
                                     "event": "workflow_dispatch", "conclusion": conclusion}])
    def test_same_head_foreign_branch_does_not_hide_prior_dispatch(self):
        with self.assertRaises(ValueError):
            target.refuse_prior([{"id": 9, "head_sha": target.TARGET_SOURCE,
                                 "head_branch": "another", "event": "workflow_dispatch"}])
    def test_unrelated_source_is_not_target_dispatch(self):
        self.assertEqual(target.refuse_prior([{"id": 9, "head_sha": "e" * 40,
                                               "event": "workflow_dispatch"}])["count"], 1)
    def test_duplicate_or_malformed_inventory_is_refused(self):
        for value in ([{"id": 1}, {"id": 1}], [{"id": True}], [{"id": 0}], [{}], None):
            with self.subTest(value=value), self.assertRaises(ValueError):
                target.refuse_prior(value)
    def test_all_pages_must_join_total_and_unique_ids(self):
        class Client:
            def __init__(self, values):
                self.values = iter(values)
            def json(self, _):
                return next(self.values)
        rows = [{"total_count": 2, "workflow_runs": [{"id": 1}]},
                {"total_count": 2, "workflow_runs": [{"id": 2}]}]
        self.assertEqual(len(target.observer.pages(Client(rows), "/runs", "workflow_runs")), 2)
        for wrong in ([{"total_count": 1, "workflow_runs": []}],
                      [{"total_count": 2, "workflow_runs": [{"id": 1}, {"id": 1}]}],
                      [{"total_count": 2, "workflow_runs": [{"id": 1}]},
                       {"total_count": 3, "workflow_runs": [{"id": 2}]}]):
            with self.subTest(wrong=wrong), self.assertRaises(ValueError):
                target.observer.pages(Client(wrong), "/runs", "workflow_runs")
    def test_workflow_is_exact_registered_active_route(self):
        row = {"id": target.TARGET_WORKFLOW_ID, "path": target.TARGET_WORKFLOW, "state": "active"}
        target.validate_workflow(row)
        for key, value in (("id", 1), ("path", ".github/workflows/another.yml"), ("state", "disabled_manually")):
            bad = dict(row)
            bad[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                target.validate_workflow(bad)

class ReadyControls(unittest.TestCase):
    def setUp(self):
        self.run = {"id": target.READY_RUN, "run_attempt": target.READY_ATTEMPT,
                    "head_sha": target.TARGET_SOURCE, "head_branch": target.TARGET_BRANCH,
                    "workflow_id": target.TARGET_WORKFLOW_ID, "event": "push", "path": target.TARGET_WORKFLOW,
                    "status": "completed", "conclusion": "success"}
        common = {"run_id": target.READY_RUN, "run_attempt": target.READY_ATTEMPT,
                  "head_sha": target.TARGET_SOURCE, "status": "completed"}
        self.jobs = [{**common, "id": target.READY_JOB, "name": "Publication readback adverse controls",
                      "conclusion": "success"},
                     {**common, "id": 99, "name": "Verify stage and prepare immutable Git objects",
                      "conclusion": "skipped"}]
        self.log = "2026-12-08T22:39:26Z Ran 36 tests in 0.008s\n2026-12-08T22:39:26Z OK\n"
    def check(self):
        return target.validate_ready(self.run, self.jobs, self.log)
    def test_actual_completed_36_test_proof(self):
        self.check()
    def test_foreign_or_failed_ready_run_is_refused(self):
        for key, value in (("id", 1), ("run_attempt", 2), ("head_sha", "a" * 40),
                           ("head_branch", "main"), ("event", "workflow_dispatch"),
                           ("status", "in_progress"), ("conclusion", "failure")):
            previous = self.run[key]
            self.run[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check()
            self.run[key] = previous
    def test_missing_or_changed_ready_job_is_refused(self):
        for key, value in (("id", 1), ("head_sha", "a" * 40), ("run_attempt", 2), ("conclusion", "failure")):
            previous = self.jobs[0][key]
            self.jobs[0][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check()
            self.jobs[0][key] = previous
    def test_original_push_must_not_have_run_readback(self):
        self.jobs[1]["conclusion"] = "success"
        with self.assertRaises(ValueError):
            self.check()
    def test_skip_source_and_population_must_match(self):
        self.jobs[1]["head_sha"] = "a" * 40
        with self.assertRaises(ValueError):
            self.check()
        self.jobs[1]["head_sha"] = target.TARGET_SOURCE
        self.jobs.append(dict(self.jobs[1]))
        with self.assertRaises(ValueError):
            self.check()
    def test_missing_or_wrong_test_terminal_is_refused(self):
        for value in ("", self.log.replace("36", "360"), self.log.replace("Z OK", "Z FAILED")):
            with self.subTest(value=value), self.assertRaises(ValueError):
                target.validate_ready(self.run, self.jobs, value)

class WriteControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.out = Path(self.temp.name)
    class Response(io.BytesIO):
        def __init__(self, raw=b"", status=204):
            super().__init__(raw)
            self.status = status
    class Opener:
        def __init__(self, response=None, error=None):
            self.response, self.error, self.calls = response, error, []
        def open(self, request, timeout):
            self.calls.append((request, timeout))
            if self.error:
                raise self.error
            return self.response
    def test_exact_once_only_post_body_and_endpoint(self):
        opener = self.Opener(self.Response())
        result = target.once(intent(True), self.out, "test-token", opener=opener)
        self.assertEqual(len(opener.calls), 1)
        request, timeout = opener.calls[0]
        self.assertEqual(request.get_method(), "POST")
        self.assertEqual(request.full_url, "https://api.github.com" + target.PREFIX +
                         "/actions/workflows/" + str(target.TARGET_WORKFLOW_ID) + "/dispatches")
        self.assertEqual(timeout, 60)
        body = json.loads(request.data)
        self.assertEqual(body, {"ref": target.TARGET_BRANCH, "inputs": {"stage_run": "11",
            "stage_attempt": "1", "stage_source": "a" * 40, "artifact_id": "12"}})
        self.assertFalse(result["retry_permitted"])
    def test_uncertain_write_is_persisted_and_never_retried(self):
        opener = self.Opener(error=TimeoutError("synthetic unavailable reply"))
        with self.assertRaises(TimeoutError):
            target.once(intent(True), self.out, "test-token", opener=opener)
        self.assertEqual(len(opener.calls), 1)
        record = target.strict_json((self.out / "attempted-dispatch.json").read_bytes())
        self.assertEqual(record["status"], "attempted; outcome unknown")
        self.assertFalse(record["retry_permitted"])
    def test_repeated_local_attempt_refuses_before_post(self):
        (self.out / "attempted-dispatch.json").write_text("{}")
        opener = self.Opener(self.Response())
        with self.assertRaisesRegex(ValueError, "already attempted"):
            target.once(intent(True), self.out, "test-token", opener=opener)
        self.assertEqual(opener.calls, [])
    def test_unarmed_intent_cannot_post(self):
        opener = self.Opener(self.Response())
        with self.assertRaisesRegex(ValueError, "Unarmed"):
            target.once(intent(), self.out, "test-token", opener=opener)
        self.assertEqual(opener.calls, [])
    def test_non204_or_nonempty_reply_is_uncertain(self):
        for index, response in enumerate((self.Response(status=200), self.Response(b"unexpected"))):
            out = self.out / str(index)
            out.mkdir()
            opener = self.Opener(response)
            with self.assertRaisesRegex(ValueError, "uncertain"):
                target.once(intent(True), out, "test-token", opener=opener)
            self.assertEqual(len(opener.calls), 1)
            self.assertEqual(target.strict_json((out / "attempted-dispatch.json").read_bytes())["status"],
                             "attempted; outcome unknown")
    def test_redirect_cannot_retarget_mutation(self):
        with self.assertRaises(ValueError):
            target.observer.NoRedirect().redirect_request(None, None, 302, "", {}, "https://example.invalid/")

class RemoteFileControls(unittest.TestCase):
    def setUp(self):
        self.raw = b"trusted source\n"
        self.path = "tools/example.py"
        self.row = {"type": "file", "encoding": "base64", "path": self.path, "size": len(self.raw),
                    "sha": target.observer.blob_oid(self.raw),
                    "content": base64.b64encode(self.raw).decode() + "\n"}
    class Client:
        def __init__(self, row):
            self.row, self.calls = row, []
        def json(self, endpoint):
            self.calls.append(endpoint)
            return self.row
    def test_actual_git_blob_and_source_are_bound(self):
        client = self.Client(self.row)
        self.assertEqual(target.remote_file(client, "a" * 40, self.path), self.raw)
        self.assertEqual(client.calls, [target.PREFIX + "/contents/" + self.path + "?ref=" + "a" * 40])
    def test_foreign_path_mode_or_size_is_refused(self):
        for key, value in (("type", "dir"), ("path", "elsewhere"), ("size", True),
                           ("size", len(self.raw) + 1), ("encoding", "utf-8")):
            bad = dict(self.row)
            bad[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                target.remote_file(self.Client(bad), "a" * 40, self.path)
    def test_changed_blob_identity_is_refused(self):
        self.row["sha"] = "f" * 40
        with self.assertRaises(ValueError):
            target.remote_file(self.Client(self.row), "a" * 40, self.path)

if __name__ == "__main__":
    unittest.main()
