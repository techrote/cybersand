#!/usr/bin/env python3
"""Adversarial inventory controls, not product or graphical qualification."""
import copy
import json
from pathlib import Path
import sys
import tempfile
import subprocess
import unittest

import coverage_inventory as coverage

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
import godot_attempt_custody as custody
from check_ci_scheduling_policy import WorkflowLoader


class CoverageControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.descriptor = {"name": "one", "flags": ["--script", "res://tests/one.gd"],
            "timeout_seconds": 1200, "estimated_seconds": 15, "requires_display": True}
        self.history = [{"platform": "linux", "case": "one", "descriptor": self.descriptor, "P5_job": 4}]
        self.plans = {"linux": {"shard_count": 1, "case_count": 1,
            "shards": [{"index": 0, "cases": [copy.deepcopy(self.descriptor)]}]},
            "windows": {"shard_count": 0, "case_count": 0, "shards": []}}
        self.run = {"id": 7, "run_attempt": 2, "head_sha": "a" * 40,
                    "path": ".github/workflows/cumulative-foundation-full-002.yml"}
        self.job = {"id": 10, "run_id": 7, "run_attempt": 1, "name": "full-godot / linux regression shard 0",
            "head_sha": "a" * 40, "status": "completed", "conclusion": "success",
            "started_at": "2026-12-01T00:01:00Z", "completed_at": "2026-12-01T00:02:00Z", "runner_name": "test"}

    def bound(self, name, data, **fields):
        path = self.root / name
        path.write_text(json.dumps(data))
        return {"path": name, "sha256": coverage.digest(path), **fields}

    def inventory(self, jobs=None):
        jobs = jobs if jobs is not None else [self.job]
        data = {"runs": [{"run": self.bound("run.json", self.run),
            "jobs": [self.bound("jobs.json", {"total_count": len(jobs), "jobs": jobs}, page=1)],
            "artifacts": [self.bound("artifacts.json", {"total_count": 0, "artifacts": []}, page=1)]}]}
        path = self.root / "observations.json"
        path.write_text(json.dumps(data))
        return path, data

    def test_original_cases_preserve_complete_descriptor(self):
        rows = coverage.describe_cases(self.history, self.plans)
        self.assertEqual(rows[0]["descriptor_state"], "unchanged")
        self.assertEqual(rows[0]["terminal_status"], "not_observed")
        self.assertIsNone(rows[0]["artifact_sha256"])

    def test_same_count_cannot_hide_replaced_original(self):
        self.plans["linux"]["shards"][0]["cases"][0]["name"] = "replacement"
        rows = coverage.describe_cases(self.history, self.plans)
        self.assertEqual({row["descriptor_state"] for row in rows}, {"removed", "added"})

    def test_changed_watchdog_is_not_unchanged(self):
        self.plans["linux"]["shards"][0]["cases"][0]["timeout_seconds"] = 1400
        self.assertEqual(coverage.describe_cases(self.history, self.plans)[0]["descriptor_state"], "changed")

    def test_duplicate_descriptor_refused(self):
        self.plans["linux"]["shards"][0]["cases"].append(self.descriptor)
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            coverage.describe_cases(self.history, self.plans)

    def test_inherited_job_id_is_not_new_execution(self):
        retained = dict(self.job, id=11, run_attempt=2)
        path, _ = self.inventory([self.job, retained])
        runs, issues = coverage.load_inventory(path, custody)
        self.assertEqual(issues, [])
        self.assertEqual(runs[0]["actual_execution_ids"], [10])

    def test_new_failed_attempt_does_not_erase_old_success(self):
        failed = dict(self.job, id=11, run_attempt=2, conclusion="failure",
                      started_at="2026-12-01T00:03:00Z", completed_at="2026-12-01T00:04:00Z")
        path, _ = self.inventory([self.job, failed])
        runs, _ = coverage.load_inventory(path, custody)
        rows = coverage.describe_jobs([], self.plans, runs, "a" * 40, "b" * 40, custody)
        self.assertEqual([row["conclusion"] for row in rows[0]["current_observations"]], ["success", "failure"])

    def test_contradictory_success_stays_contradictory(self):
        path, _ = self.inventory([dict(self.job, status="in_progress")])
        runs, _ = coverage.load_inventory(path, custody)
        row = coverage.describe_jobs([], self.plans, runs, "a" * 40, "b" * 40, custody)[0]["current_observations"][0]
        self.assertEqual(row["status"], "in_progress")
        self.assertEqual(row["conclusion"], "success")
        self.assertTrue(row["contradictory_terminal_state"])

    def test_stale_source_cannot_be_current(self):
        path, _ = self.inventory()
        runs, _ = coverage.load_inventory(path, custody)
        row = coverage.describe_jobs([], self.plans, runs, "c" * 40, "d" * 40, custody)[0]["current_observations"][0]
        self.assertEqual(row["freshness"], "stale or foreign API source")

    def test_added_mandatory_native_family_cannot_disappear_behind_old_job_count(self):
        rows = coverage.describe_jobs([], self.plans, [], "c" * 40, "d" * 40, custody,
                                      native_families=("native-normal", "presentation-domain"))
        names = {row["name"] for row in rows}
        self.assertIn("full-native / Native family / presentation-domain", names)
        self.assertIn("full-native / Native family / native-normal", names)
        self.assertTrue(all(row["terminal_status"] == "not_observed" for row in rows))

    def test_reused_issue49_is_a_required_source_job_beyond_original104(self):
        directory=self.root/".github/workflows"; directory.mkdir(parents=True)
        (directory/"cumulative-foundation-full-002.yml").write_text(
            "jobs:\n  full-godot:\n    uses: ./.github/workflows/gdextension.yml\n"
            "  full-issue49:\n    uses: ./.github/workflows/issue49-water-apparatus.yml\n")
        (directory/"issue49-water-apparatus.yml").write_text("jobs:\n  apparatus:\n    runs-on: ubuntu-24.04\n")
        extra=coverage.additional_full_jobs(self.root,WorkflowLoader)
        self.assertEqual(extra,["full-issue49 / apparatus"])
        rows=coverage.describe_jobs([],self.plans,[],"a"*40,"b"*40,custody,additional_names=extra)
        self.assertIn("full-issue49 / apparatus",{row["name"] for row in rows})
        (directory/"issue49-water-apparatus.yml").write_text(
            "jobs:\n  apparatus:\n    strategy:\n      matrix:\n        mode: [one, two]\n")
        with self.assertRaisesRegex(ValueError,"dynamic"):
            coverage.additional_full_jobs(self.root,WorkflowLoader)

    def test_all_scoped_jobs_keep_failure_skip_retry_and_artifact_scope(self):
        self.run["path"]=".github/workflows/admission-003-completion-002.yml"
        failed=dict(self.job,id=12,run_attempt=2,conclusion="failure",status="in_progress",
                    started_at="2026-12-01T00:03:00Z",completed_at="2026-12-01T00:04:00Z")
        skipped=dict(self.job,id=13,name="conditional",conclusion="skipped")
        path,_=self.inventory([self.job,failed,skipped])
        runs,_=coverage.load_inventory(path,custody)
        rows=coverage.all_execution_rows(runs,"c"*40,"d"*40,custody)
        self.assertEqual([row["terminal_status"] for row in rows],["success","failure","skipped"])
        self.assertTrue(rows[1]["contradictory_terminal_state"])
        self.assertEqual(rows[0]["candidate"],"a"*40)
        self.assertEqual(rows[0]["current_candidate"],"c"*40)
        self.assertIsNone(rows[0]["artifact_sha256"])
        self.assertIsNotNone(rows[2]["skip_reason"])

    def test_complete_second_page_is_required_even_for_artifacts(self):
        path,data=self.inventory()
        artifacts=[{"id":index,"name":str(index)} for index in range(111)]
        data["runs"][0]["artifacts"]=[
            self.bound("artifact-page1.json",{"total_count":111,"artifacts":artifacts[:100]},page=1),
            self.bound("artifact-page2.json",{"total_count":111,"artifacts":artifacts[100:]},page=2)]
        path.write_text(json.dumps(data))
        runs,issues=coverage.load_inventory(path,custody)
        self.assertEqual(len(runs[0]["artifacts"]),111); self.assertEqual(issues,[])
        data["runs"][0]["artifacts"].pop(); path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError,"Incomplete"):
            coverage.load_inventory(path,custody)

    def test_added_windows_oracle_cannot_vanish_from_registration(self):
        directory=self.root/".github/workflows"; directory.mkdir(parents=True)
        population=self.root/"native/tests/test_presentation_material_domain.cpp"
        population.parent.mkdir(parents=True); population.write_text("// registration fixture\n")
        workflow=directory/"cumulative-foundation-full-002.yml"
        workflow.write_text("jobs:\n  native-windows-source:\n    steps:\n"
            "      - name: Build and execute complete immutable material-domain oracle with hosted MSVC\n"
            "        run: execute-the-complete-source-oracle\n")
        rows=coverage.windows_domain_registration(self.root,"a"*40,"b"*40,WorkflowLoader)
        self.assertEqual(len(rows),1); self.assertEqual(rows[0]["platform"],"windows")
        self.assertEqual(rows[0]["terminal_status"],"not_observed")
        self.assertEqual(rows[0]["population_sha256"],coverage.digest(population))
        workflow.write_text("jobs:\n  native-windows-source:\n    steps: []\n")
        with self.assertRaisesRegex(ValueError,"Ambiguous"):
            coverage.windows_domain_registration(self.root,"a"*40,"b"*40,WorkflowLoader)

    def test_missing_artifact_inventory_remains_missing(self):
        path, data = self.inventory()
        data["runs"][0]["artifacts"] = []
        path.write_text(json.dumps(data))
        runs, issues = coverage.load_inventory(path, custody)
        self.assertFalse(runs[0]["inventory_complete"])
        self.assertEqual(issues[0]["issue"], "missing_artifacts_inventory")

    def test_incomplete_jobs_page_is_refused(self):
        path, data = self.inventory()
        data["runs"][0]["jobs"] = [self.bound("incomplete.json", {"total_count": 2, "jobs": [self.job]}, page=1)]
        path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            coverage.load_inventory(path, custody)

    def test_pagination_gap_is_refused(self):
        path, data = self.inventory()
        data["runs"][0]["jobs"][0]["page"] = 2
        path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, "pagination"):
            coverage.load_inventory(path, custody)

    def test_changed_raw_bytes_are_refused(self):
        path, _ = self.inventory()
        (self.root / "jobs.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "bytes differ"):
            coverage.load_inventory(path, custody)

    def test_duplicate_json_key_is_refused(self):
        path = self.root / "duplicate.json"
        path.write_text('{"status":"failure","status":"success"}')
        with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
            coverage.strict_json(path)

    def test_nonfinite_json_is_refused(self):
        path = self.root / "nonfinite.json"
        path.write_text('{"seconds":NaN}')
        with self.assertRaisesRegex(ValueError, "Nonfinite"):
            coverage.strict_json(path)

    def test_self_consistent_new_manifest_is_not_owner_authentication(self):
        (self.root / "MANIFEST.json").write_text('{"entries":[]}')
        with self.assertRaisesRegex(ValueError, "external SHA256"):
            coverage.authenticate_history(self.root)

    def test_ignored_untracked_test_is_refused_but_tracked_companion_uid_is_generated(self):
        def git(*args):
            return subprocess.check_output(["git", "-C", str(self.root), *args], stderr=subprocess.STDOUT)
        git("init", "-q")
        (self.root / "godot/tests").mkdir(parents=True)
        (self.root / "godot/tests/original.gd").write_text("extends SceneTree\n")
        (self.root / ".gitignore").write_text("godot/tests/hidden.gd\n")
        git("add", ".")
        git("-c", "user.name=qualification test", "-c", "user.email=qualification@example.test", "commit", "-qm", "fixture")
        (self.root / "godot/tests/original.gd.uid").write_text("uid://generated\n")
        self.assertEqual(coverage.untracked_source(self.root), [])
        (self.root / "godot/tests/hidden.gd").write_text("extends SceneTree\n")
        self.assertEqual(coverage.untracked_source(self.root), ["godot/tests/hidden.gd"])
        (self.root / "godot/tests/orphan.gd.uid").write_text("uid://orphan\n")
        self.assertEqual(coverage.untracked_source(self.root), ["godot/tests/hidden.gd", "godot/tests/orphan.gd.uid"])


if __name__ == "__main__":
    unittest.main()
