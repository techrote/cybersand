"""Bounded-recovery adverse controls; no test dispatches a workflow."""

import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import godot_recovery_plan as subject
from test_godot_coverage_contract import fixture_plan, SOURCE


REPOSITORY = "owner/repository"
RUN = "1234"


def fixture_snapshot():
    snapshot = {"run": {"id": int(RUN), "run_attempt": 1, "head_sha": SOURCE,
                        "repository": {"full_name": REPOSITORY}, "status": "completed", "conclusion": "success"},
                "jobs": [], "artifacts": []}
    def add(name, prefix, platform=None):
        identity = len(snapshot["jobs"]) + 1
        job = {"id": identity, "name": name, "run_id": int(RUN), "run_attempt": 1,
               "head_sha": SOURCE, "status": "completed", "conclusion": "success", "runner_name": "fixture",
               "started_at": "2026-12-01T01:00:00Z", "completed_at": "2026-12-01T01:01:00Z",
               "steps": [{"name": "Check out exact source" if platform == "linux" else "Check out exact tested source",
                          "status": "completed", "conclusion": "success"}]}
        if platform:
            job["steps"].append({"name": subject.CASE_STEPS[platform], "status": "completed", "conclusion": "success"})
        snapshot["jobs"].append(job)
        snapshot["artifacts"].append({"id": 100 + identity, "name": f"{prefix}-{RUN}-1", "expired": False,
                                      "size_in_bytes": 1000, "digest": "sha256:" + "d" * 64,
                                      "workflow_run": {"id": int(RUN), "head_sha": SOURCE}})
    add("complete execution budgets", "godot-execution-plan")
    for platform in subject.contracts.PLATFORMS:
        add(*subject.PRODUCERS[platform])
        for index in range(2):
            add(f"{platform} regression shard {index}", f"{subject.PREFIXES[platform]}-{index}", platform)
    return snapshot


def fail_before_execution(snapshot, name="linux regression shard 1"):
    job = next(j for j in snapshot["jobs"] if j["name"] == name)
    job["conclusion"] = "failure"
    job["steps"][0]["conclusion"] = "failure"
    job["steps"][1]["conclusion"] = "skipped"
    snapshot["run"]["conclusion"] = "failure"
    snapshot["artifacts"] = [a for a in snapshot["artifacts"] if a["id"] != 100 + job["id"]]
    return job


class RecoveryTests(unittest.TestCase):
    def plan(self, snapshot=None, plan=None, **overrides):
        arguments = {"repository": REPOSITORY, "source": SOURCE, "run_id": RUN, "attempt": 1}
        arguments.update(overrides)
        return subject.recovery_plan(snapshot or fixture_snapshot(), plan or fixture_plan(), **arguments)

    def test_complete_metadata_is_not_execution_qualification(self):
        result = self.plan()
        self.assertEqual(result["status"], "planned")
        self.assertEqual(result["qualification_status"], "not_evaluated")
        self.assertEqual(result["counts"]["retained_successful_producers"], 4)
        self.assertEqual(result["renewals"], [])
        self.assertTrue(result["read_only"])

    def test_failed_checkout_selects_only_missing_producer_and_keeps_failure(self):
        snapshot = fixture_snapshot()
        failed = fail_before_execution(snapshot)
        result = self.plan(snapshot)
        self.assertEqual(result["counts"]["renewal_shards"], 1)
        self.assertEqual(result["counts"]["renewal_cases"], 1)
        self.assertEqual(result["renewals"][0]["job_id"], failed["id"])
        self.assertIn(f"--job {failed['id']}", result["renewals"][0]["command"])
        self.assertEqual(result["workflow_conclusion"], "failure")
        self.assertEqual(result["original_failures"][0]["conclusion"], "failure")

    def test_started_failed_or_unknown_case_execution_never_gets_automatic_retry(self):
        for case_step in ("failure", "success", "unknown", "null_step"):
            with self.subTest(case_step=case_step):
                snapshot = fixture_snapshot(); failed = fail_before_execution(snapshot)
                if case_step == "unknown": failed["steps"].pop()
                elif case_step == "null_step": failed["steps"].insert(0, None)
                else: failed["steps"][1]["conclusion"] = case_step
                result = self.plan(snapshot)
                self.assertEqual(result["status"], "blocked")
                self.assertEqual(result["renewals"], [])
                self.assertEqual(result["blocked"][0]["reason"], "case_or_harness_failure_requires_investigation")

    def test_failed_harness_runtime_identity_and_unknown_setup_are_not_transient_checkout_failures(self):
        for name in ("Validate Windows execution harness", "Verify and install candidate without changing retained provenance",
                     "Verify committed Windows Rapier bytes and producer custody", "Validate Linux execution harness",
                     "Verify native ABI", "Download exact runtime and verify digest", "Unknown preparation step"):
            with self.subTest(step=name):
                snapshot = fixture_snapshot(); failed = fail_before_execution(snapshot)
                failed["steps"][0]["name"] = name
                result = self.plan(snapshot)
                self.assertEqual(result["status"], "blocked")
                self.assertEqual(result["renewals"], [])
                self.assertEqual(result["blocked"][0]["reason"], "case_or_harness_failure_requires_investigation")
        snapshot = fixture_snapshot(); failed = fail_before_execution(snapshot)
        failed["steps"].insert(1, {"name": "Validate Linux execution harness", "status": "completed", "conclusion": "failure"})
        result = self.plan(snapshot)
        self.assertEqual(result["status"], "blocked")
        self.assertEqual(result["renewals"], [])

    def test_new_failed_execution_cannot_be_hidden_by_earlier_success(self):
        snapshot = fixture_snapshot()
        old = next(j for j in snapshot["jobs"] if j["name"] == "linux regression shard 1")
        new = copy.deepcopy(old); new.update(id=999, run_attempt=2, conclusion="failure", started_at="2026-12-01T02:00:00Z",
                                            completed_at="2026-12-01T02:05:00Z")
        new["steps"][0]["conclusion"] = "failure"; new["steps"][1]["conclusion"] = "skipped"
        snapshot["jobs"].append(new); snapshot["run"]["run_attempt"] = 2
        snapshot["run"]["conclusion"] = "failure"
        result = self.plan(snapshot, attempt=2)
        self.assertEqual(result["renewals"][0]["job_id"], 999)
        self.assertNotIn(old["id"], [row["job_id"] for row in result["retained_successful_producers"]])
        self.assertEqual(result["original_failures"][0]["job_id"], 999)

    def test_missing_or_expired_shard_artifact_recommends_exact_producer(self):
        for expired in (False, True):
            with self.subTest(expired=expired):
                snapshot = fixture_snapshot()
                if expired: snapshot["artifacts"][-1]["expired"] = True
                else: snapshot["artifacts"].pop()
                result = self.plan(snapshot)
                self.assertEqual(result["counts"]["renewal_shards"], 1)
                self.assertEqual(result["renewals"][0]["reason"], "successful_producer_artifact_unavailable")

    def test_missing_runtime_blocks_reuse_of_that_platform(self):
        snapshot = fixture_snapshot()
        snapshot["artifacts"] = [a for a in snapshot["artifacts"] if not a["name"].startswith("linux-runtime-")]
        fail_before_execution(snapshot)
        result = self.plan(snapshot)
        self.assertEqual(result["status"], "blocked")
        self.assertEqual(result["blocked"][0]["kind"], "runtime_producer_unavailable")
        self.assertEqual(result["renewals"], [])
        self.assertEqual(result["counts"]["retained_successful_producers"], 2)

    def test_missing_plan_producer_cannot_fall_back(self):
        snapshot = fixture_snapshot(); snapshot["artifacts"].pop(0)
        result = self.plan(snapshot)
        self.assertEqual(result["status"], "blocked")
        self.assertEqual(result["blocked"][0]["kind"], "plan_producer_unavailable")
        self.assertEqual(result["renewals"], [])

    def test_wrong_source_runtime_source_and_digest_refuse(self):
        with self.assertRaisesRegex(ValueError, "Incorrect plan source"):
            self.plan(source="f" * 40)
        snapshot = fixture_snapshot()
        snapshot["artifacts"][1]["workflow_run"]["head_sha"] = "e" * 40
        result = self.plan(snapshot)
        self.assertEqual(result["status"], "blocked")
        self.assertEqual(result["blocked"][0]["kind"], "runtime_producer_unavailable")
        snapshot = fixture_snapshot(); snapshot["artifacts"][-1]["digest"] = "bad"
        with self.assertRaisesRegex(ValueError, "digest"):
            self.plan(snapshot)

    def test_missing_duplicate_or_foreign_job_and_platform_matrix_refuse(self):
        for mutation in ("missing", "duplicate", "head", "platform", "run", "repository", "attempt_boolean", "null_job", "null_artifact", "null_repository"):
            with self.subTest(mutation=mutation):
                snapshot = fixture_snapshot()
                if mutation == "missing": snapshot["jobs"].pop()
                if mutation == "duplicate": snapshot["jobs"].append(copy.deepcopy(snapshot["jobs"][0]))
                if mutation == "head": snapshot["jobs"][-1]["head_sha"] = "e" * 40
                if mutation == "platform": snapshot["jobs"][-1]["name"] = "linux regression shard 9"
                if mutation == "run": snapshot["jobs"][-1]["run_id"] = 5678
                if mutation == "repository": snapshot["run"]["repository"]["full_name"] = "other/repository"
                if mutation == "attempt_boolean": snapshot["run"]["run_attempt"] = True
                if mutation == "null_job": snapshot["jobs"][-1] = None
                if mutation == "null_artifact": snapshot["artifacts"][-1] = None
                if mutation == "null_repository": snapshot["run"]["repository"] = None
                with self.assertRaises(ValueError):
                    self.plan(snapshot)

    def test_pending_execution_is_not_restarted_or_counted_passed(self):
        snapshot = fixture_snapshot(); job = snapshot["jobs"][-1]
        job.update(status="in_progress", conclusion=None, completed_at=None)
        result = self.plan(snapshot)
        self.assertEqual(result["status"], "waiting")
        self.assertEqual(result["counts"]["pending"], 1)
        self.assertEqual(result["renewals"], [])

    def test_cli_rejects_corrupt_plan_and_writes_nonpassing_receipt(self):
        with tempfile.TemporaryDirectory() as directory:
            directory = Path(directory)
            plan, snapshot, output = (directory / name for name in ("plan.json", "inventory.json", "out.json"))
            plan.write_text(json.dumps(fixture_plan())); snapshot.write_text(json.dumps(fixture_snapshot()))
            arguments = ["--inventory", str(snapshot), "--execution-plan", str(plan), "--plan-sha256", "0" * 64,
                         "--source", SOURCE, "--repository", REPOSITORY, "--run-id", RUN, "--attempt", "1",
                         "--output", str(output)]
            self.assertEqual(subject.main(arguments), 1)
            self.assertEqual(json.loads(output.read_text())["status"], "failed")
            arguments[arguments.index("--plan-sha256") + 1] = hashlib.sha256(plan.read_bytes()).hexdigest()
            self.assertEqual(subject.main(arguments), 0)
            self.assertEqual(json.loads(output.read_text())["qualification_status"], "not_evaluated")


if __name__ == "__main__":
    unittest.main()
