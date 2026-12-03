"""Failure-sensitive source and experiment controls; no actual game qualification."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import regression_checkout_experiment as subject

ARCHIVE = "docs/research/ambient-002/evidence/example/original.zip.part-000"


def command(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.PIPE).decode().strip()


class CheckoutTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        command(self.root, "init", "--quiet")
        command(self.root, "config", "user.name", "Synthetic CI control")
        command(self.root, "config", "user.email", "ci-control@example.invalid")
        command(self.root, "config", "core.autocrlf", "false")
        for name, data in {ARCHIVE: "retained original archive bytes\n",
                           "native/core.cpp": "original source\n", "godot/fixture.gd": "fixture input\n",
                           "docs/audits/required-transition.md": "required transition\n"}.items():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(data)
        policy = self.root / subject.POLICY_PATH
        policy.parent.mkdir(parents=True, exist_ok=True)
        policy.write_text(json.dumps({"schema": subject.POLICY_SCHEMA, "excluded_archives": [ARCHIVE]}))
        command(self.root, "add", ".")
        command(self.root, "commit", "--quiet", "-m", "original inputs")
        self.old_blob = command(self.root, "rev-parse", "HEAD:native/core.cpp")
        (self.root / "native/core.cpp").write_text("reviewed current source\n")
        command(self.root, "commit", "--quiet", "-am", "reviewed transition")
        self.source = command(self.root, "rev-parse", "HEAD")

    def sparse(self):
        subprocess.run(["git", "-C", str(self.root), "sparse-checkout", "set", "--no-cone", "--stdin"],
                       input=("/*\n!/" + ARCHIVE + "\n").encode(), check=True, capture_output=True)

    def test_sparse_preserves_complete_objects_required_files_and_source(self):
        full = subject.inspect_checkout(self.root, self.source, "full")
        archived_bytes = (self.root / ARCHIVE).stat().st_size
        self.sparse()
        sparse = subject.inspect_checkout(self.root, self.source, "sparse")
        self.assertFalse((self.root / ARCHIVE).exists())
        self.assertTrue((self.root / "docs/audits/required-transition.md").is_file())
        self.assertEqual(command(self.root, "show", "HEAD:" + ARCHIVE), "retained original archive bytes")
        for field in ("commit", "tree", "tracked_files", "head_tree_manifest_sha256", "reachable_object_inventory_sha256"):
            self.assertEqual(full[field], sparse[field])
        self.assertEqual(full["materialized_tracked_bytes"] - sparse["materialized_tracked_bytes"], archived_bytes)
        self.assertEqual(sparse["skipped_archives"], [ARCHIVE])

    def test_wrong_source_and_wrong_arm_refused(self):
        with self.assertRaisesRegex(ValueError, "frozen execution source"):
            subject.inspect_checkout(self.root, "b" * 40, "full")
        self.sparse()
        with self.assertRaisesRegex(ValueError, "Sparse index"):
            subject.inspect_checkout(self.root, self.source, "full")

    def test_missing_required_file_refused(self):
        self.sparse()
        (self.root / "godot/fixture.gd").unlink()
        with self.assertRaisesRegex(ValueError, "materialization"):
            subject.inspect_checkout(self.root, self.source, "sparse")

    def test_extra_source_exclusion_refused(self):
        self.sparse()
        command(self.root, "update-index", "--skip-worktree", "native/core.cpp")
        (self.root / "native/core.cpp").unlink()
        with self.assertRaisesRegex(ValueError, "Sparse index"):
            subject.inspect_checkout(self.root, self.source, "sparse")

    def test_assumed_unchanged_source_cannot_hide_edits(self):
        command(self.root, "update-index", "--assume-unchanged", "native/core.cpp")
        (self.root / "native/core.cpp").write_text("unreviewed source\n")
        with self.assertRaisesRegex(ValueError, "assumed-unchanged"):
            subject.inspect_checkout(self.root, self.source, "full")

    def test_dirty_index_or_source_refused(self):
        for staged in (False, True):
            with self.subTest(staged=staged):
                command(self.root, "reset", "--hard", "HEAD")
                (self.root / "native/core.cpp").write_text("unreviewed source\n")
                if staged:
                    command(self.root, "add", "native/core.cpp")
                with self.assertRaisesRegex(ValueError, "differs from frozen commit"):
                    subject.inspect_checkout(self.root, self.source, "full")

    def test_absent_historical_blob_refused_even_when_current_tree_exists(self):
        (self.root / ".git/objects" / self.old_blob[:2] / self.old_blob[2:]).unlink()
        with self.assertRaisesRegex(ValueError, "historical Git object"):
            subject.inspect_checkout(self.root, self.source, "full")

    def test_shallow_history_refused(self):
        (self.root / ".git/shallow").write_text(self.source + "\n")
        with self.assertRaisesRegex(ValueError, "Full retained ancestry"):
            subject.inspect_checkout(self.root, self.source, "full")

    def test_policy_cannot_exclude_sources_or_expand_to_unbounded_scope(self):
        for paths in (["native/core.cpp"], ["docs/research/ambient-002/evidence/../source.zip.part-000"],
                      [ARCHIVE, ARCHIVE], [], [None]):
            (self.root / subject.POLICY_PATH).write_text(json.dumps({"schema": subject.POLICY_SCHEMA, "excluded_archives": paths}))
            with self.subTest(paths=paths), self.assertRaises(ValueError):
                subject.read_policy(self.root)


def receipts():
    rows = []
    for sequence, mode in enumerate(subject.ORDERS["Linux"], 1):
        rows.append({"schema": subject.SCHEMA, "status": "passed", "sequence": sequence, "mode": mode,
            "host": {"os": "Linux", "name_sha256": "e" * 64}, "run_id": "100", "run_attempt": "1",
            "plan_sha256": "a" * 64, "protected_input_sha256": "b" * 64, "protected_input_count": 4,
            "case_counts": {"linux": 565, "windows": 533}, "shard_counts": {"linux": 36, "windows": 34},
            "checkout_envelope_seconds": 20 if mode == "full" else 15, "guard_seconds": 1,
            "compatibility_seconds": 2, "plan_seconds": 1, "control_envelope_seconds": 5,
            "validated_preparation_seconds": 25 if mode == "full" else 20,
            "checkout": {"commit": "a" * 40, "tree": "b" * 40, "policy_sha256": "c" * 64,
                "head_tree_manifest_sha256": "d" * 64, "reachable_object_count": 30,
                "materialized_tracked_bytes": 1000, "git_directory_bytes": 2000,
                "fetched_refs_sha256": "f" * 64,
                "reachable_object_inventory_sha256": "e" * 64, "tracked_files": 10,
                "complete_retained_history": True, "skipped_archives": [ARCHIVE] if mode == "sparse" else []}})
    return rows


class ReductionTests(unittest.TestCase):
    def reduce(self, rows, **kwargs):
        with tempfile.TemporaryDirectory() as directory:
            paths = []
            for index, row in enumerate(rows):
                path = Path(directory) / f"{index}.json"
                path.write_text(json.dumps(row))
                paths.append(path)
            return subject.reduce_trials(paths, expected_source=kwargs.get("source", "a" * 40),
                expected_tree=kwargs.get("tree", "b" * 40),
                run_id=kwargs.get("run_id", "100"), attempt=kwargs.get("attempt", "1"), policy=({ARCHIVE}, "c" * 64))

    def test_complete_experiment_never_grants_behavioral_qualification(self):
        result = self.reduce(receipts())
        self.assertEqual(result["medians"]["full"]["validated_preparation_seconds"], 25)
        self.assertEqual(result["medians"]["sparse"]["validated_preparation_seconds"], 20)
        self.assertEqual(result["qualification"], "input-preparation-only-not-behavioral-qualification")
        self.assertEqual(len(result["input_sha256"]), 6)
        self.assertEqual(result["fetched_refs_comparability"], "stable")

    def test_other_branch_drift_is_disclosed_separately_from_frozen_source(self):
        rows = receipts()
        rows[1]["checkout"]["fetched_refs_sha256"] = "9" * 64
        result = self.reduce(rows)
        self.assertEqual(result["fetched_refs_comparability"], "changed-between-arms")
        self.assertEqual(result["source"], "a" * 40)
        self.assertEqual(result["qualification"], "input-preparation-only-not-behavioral-qualification")

    def test_matching_malformed_tree_digest_and_inventory_claims_refused(self):
        for patch in ({"tree": "malformed"}, {"tree": "c" * 40},
                      {"head_tree_manifest_sha256": "not-a-digest"}, {"reachable_object_inventory_sha256": ""},
                      {"tracked_files": 0}, {"materialized_tracked_bytes": -1}, {"git_directory_bytes": True}):
            rows = receipts()
            for row in rows:
                row["checkout"].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                self.reduce(rows)
        rows = receipts()
        rows[1]["protected_input_count"] += 1
        with self.assertRaises(ValueError):
            self.reduce(rows)

    def test_contradictory_nested_timings_refused_with_small_rounding_tolerance(self):
        for patch in ({"validated_preparation_seconds": 0}, {"validated_preparation_seconds": 24.99},
                      {"control_envelope_seconds": 3.5}):
            rows = receipts()
            rows[0].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                self.reduce(rows)
        rows = receipts()
        rows[0]["validated_preparation_seconds"] = 24.999998
        self.assertEqual(self.reduce(rows)["status"], "complete-input-experiment")

    def test_missing_duplicate_or_failed_trials_refused(self):
        original = receipts()
        variants = [original[:-1], original + [original[0]]]
        for patch in ({"status": "failed"}, {"sequence": 2}, {"mode": "sparse"}):
            rows = copy.deepcopy(original)
            rows[0].update(patch)
            variants.append(rows)
        for rows in variants:
            with self.assertRaises(ValueError):
                self.reduce(rows)

    def test_source_host_run_attempt_and_input_mismatch_refused(self):
        for patch in ({"host": {"os": "Linux", "name_sha256": "f" * 64}}, {"run_id": "101"},
                      {"run_attempt": "2"}, {"plan_sha256": "f" * 64}, {"protected_input_sha256": "f" * 64}):
            rows = receipts()
            rows[1].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                self.reduce(rows)
        for kwargs in ({"source": "b" * 40}, {"run_id": "101"}, {"attempt": "2"}):
            with self.assertRaises(ValueError):
                self.reduce(receipts(), **kwargs)

    def test_missing_history_and_wrong_exclusion_receipts_refused(self):
        for patch in ({"complete_retained_history": False}, {"skipped_archives": []},
                      {"policy_sha256": "f" * 64}, {"reachable_object_count": 0}):
            rows = receipts()
            rows[1]["checkout"].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_invalid_timing_and_empty_case_inventory_refused(self):
        for patch in ({"guard_seconds": -1}, {"checkout_envelope_seconds": float("nan")},
                      {"validated_preparation_seconds": True}, {"case_counts": {}}, {"protected_input_count": 0}):
            rows = receipts()
            rows[0].update(patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                self.reduce(rows)


class LogTimingTests(unittest.TestCase):
    def test_original_fetch_and_checkout_groups_remain_separate(self):
        raw = b"2026-12-02T00:00:00.000Z ##[group]Unrelated setup\n2026-12-02T00:00:01.000Z ##[endgroup]\n2026-12-02T00:00:02.000Z ##[group]Fetching the repository\n2026-12-02T00:00:19.000Z ##[endgroup]\n2026-12-02T00:00:20.000Z ##[group]Checking out the ref\n2026-12-02T00:00:23.500Z ##[endgroup]\n"
        result = subject.checkout_log_metrics(raw, 1, 0)
        self.assertEqual([g["seconds"] for g in result["groups"]], [17, 3.5])
        self.assertEqual(result["log_sha256"], subject.sha(raw))
        self.assertEqual(result["qualification"], "not-established-by-log-timing")

    def test_missing_incomplete_and_negative_group_clocks_refused(self):
        for raw in (b"", b"2026-12-02T00:00:00Z ##[group]Fetching the repository\n",
                    b"2026-12-02T00:00:02Z ##[group]Fetching the repository\n2026-12-02T00:00:01Z ##[endgroup]\n"):
            with self.assertRaises(ValueError):
                subject.checkout_log_metrics(raw, 1, 0)


class WorkflowRegistrationTests(unittest.TestCase):
    def test_literal_exclusions_source_history_and_budget_match_registration(self):
        import yaml
        import check_ci_scheduling_policy as policy
        root = Path(__file__).resolve().parents[2]
        workflow = yaml.load((root / ".github/workflows/ci-checkout-archive-experiment.yml").read_text(), Loader=policy.WorkflowLoader)
        self.assertEqual(set(workflow["jobs"]), {"linux-checkout", "windows-checkout"})
        self.assertEqual(workflow["jobs"]["linux-checkout"]["runs-on"], "ubuntu-24.04")
        self.assertEqual(workflow["jobs"]["windows-checkout"]["runs-on"], "windows-2022")
        self.assertEqual(workflow["jobs"]["windows-checkout"]["needs"], ["linux-checkout"])
        job = workflow["jobs"]["linux-checkout"]
        self.assertEqual(job["strategy"]["max-parallel"], "1")
        self.assertEqual(job["strategy"]["fail-fast"], "false")
        self.assertEqual(workflow["on"]["push"]["branches"], ["ci/qualification-checkout-experiment-001"])
        excluded, _ = subject.read_policy(root)
        self.assertEqual(len(excluded), 25)
        checkouts = [s for j in workflow["jobs"].values() for s in j["steps"] if s.get("uses", "").startswith("actions/checkout@")]
        self.assertEqual(len(checkouts), 24)
        for step in checkouts:
            self.assertEqual(step["uses"], "actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683")
            config = step["with"]
            self.assertEqual(config["fetch-depth"], "0")
            self.assertEqual(config["ref"], "${{ github.sha }}")
            self.assertEqual(config["persist-credentials"], "false")
            self.assertIn("outcome == 'success'", step["if"])
            if step["id"].startswith("sparse_"):
                self.assertEqual(config["filter"], "blob:limit=1073741824")
                self.assertEqual(config["sparse-checkout-cone-mode"], "false")
                self.assertEqual(set(config["sparse-checkout"].splitlines()), {"/*", *["!/" + p for p in excluded]})
            else:
                self.assertNotIn("filter", config)
        for matrix in [row for j in workflow["jobs"].values() for row in j["strategy"]["matrix"]["include"]]:
            os_name = "Windows" if matrix["runner"] == "windows-2022" else "Linux"
            self.assertEqual(tuple(matrix[f"arm{i}"] for i in range(1, 7)), subject.ORDERS[os_name])
        cleanups = [s for j in workflow["jobs"].values() for s in j["steps"] if s["name"].startswith("Remove only experiment checkout")]
        self.assertEqual(len(cleanups), 12)
        self.assertTrue(all(s["if"] == "always()" and 'target.resolve().parent != work' in s["run"] for s in cleanups))


if __name__ == "__main__":
    unittest.main()
